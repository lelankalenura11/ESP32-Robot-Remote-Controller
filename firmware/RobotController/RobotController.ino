#include <Arduino.h>
#include <WiFi.h>
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include "Motion.h"
#include "ControllerPage.h"

// =========================================================================
// 1. PIN CONFIGURATION (Edit pin numbers here if hardware wiring changes)
// =========================================================================

// L298N Motor Driver Pins
const int PIN_ENA = 25;   // Motor A Speed (PWM)
const int PIN_IN1 = 27;   // Motor A Direction 1
const int PIN_IN2 = 26;   // Motor A Direction 2

const int PIN_IN3 = 12;   // Motor B Direction 1
const int PIN_IN4 = 14;   // Motor B Direction 2
const int PIN_ENB = 13;   // Motor B Speed (PWM)

// Servo Motor Pins (4 Servos)
const int PIN_SERVO_WEDGE    = 4;  // Front Forklift / Wedge
const int PIN_SERVO_SHOULDER = 5;   // Robotic Arm - Shoulder
const int PIN_SERVO_ELBOW    = 18;  // Robotic Arm - Elbow
const int PIN_SERVO_GRIPPER  = 19;  // Robotic Arm - Gripper

// =========================================================================
// 2. SPEED LEVELS, SERVO LIMITS & Wi-Fi SETTINGS
// =========================================================================

// 3-Step Motor Speed Values (0 - 255)
const int SPEED_LOW    = 115; // Level 1: LOW
const int SPEED_MEDIUM = 175; // Level 2: MEDIUM
const int SPEED_HIGH   = 255; // Level 3: HIGH (100% Direct Full Power)

// Wi-Fi Access Point Credentials
const char* AP_SSID = "ESP32_Robot_Remote";
const char* AP_PASS = "12345678";

// Arduino-ESP32 3.x/4.x, classic ESP32. Check polarity and pulse calibration
// with horns disconnected before installing this reconstructed sketch.
const uint8_t pins[]={PIN_SERVO_WEDGE,PIN_SERVO_SHOULDER,PIN_SERVO_ELBOW,PIN_SERVO_GRIPPER};
const int duty[]={0,SPEED_LOW,SPEED_MEDIUM,SPEED_HIGH};
const int lowUs[]={544,544,544,544}, highUs[]={2400,2400,2400,2400};
AsyncWebServer server(80);
AsyncWebSocket ws("/ws");
SemaphoreHandle_t lockState;
Motion motion;
uint32_t owner=0;
bool claimed=false, running=false;

constexpr uint8_t servoBits=18;
constexpr uint32_t servoHz=50;

void outputServo(int i){
  float pulse=lowUs[i]+(highUs[i]-lowUs[i])*motion.position[i]/180.f;
  ledcWrite(pins[i],lroundf(pulse*(1UL<<servoBits)*servoHz/1000000.f));
}

void outputWheel(int enable,int in1,int in2,int previous,int next){
  if(previous==next)return;
  if((next>0)!=(previous>0)||(next<0)!=(previous<0)){
    ledcWrite(enable,0);
    digitalWrite(in1,next>0);
    digitalWrite(in2,next<0);
  }
  ledcWrite(enable,abs(next));
}

void outputDrive(){
  static int oldA=0,oldB=0;
  const int a=motion.wheel(true,duty[motion.level]);
  const int b=motion.wheel(false,duty[motion.level]);
  outputWheel(PIN_ENA,PIN_IN1,PIN_IN2,oldA,a);
  outputWheel(PIN_ENB,PIN_IN3,PIN_IN4,oldB,b);
  oldA=a;
  oldB=b;
}

String snapshot(){
  String result=String("SYNC:")+motion.level;
  for(int i=0;i<4;i++){
    int value=lroundf(motion.position[i]*100.f);
    result+=","+String(value/100);
    if(value%100){
      result+=".";
      if(value%100<10)result+="0";
      result+=String(value%100);
    }
  }
  return result;
}

void onSocket(AsyncWebSocket*,AsyncWebSocketClient* client,AwsEventType event,void* arg,uint8_t* data,size_t len){
  String reply;
  bool reject=false;
  xSemaphoreTake(lockState,portMAX_DELAY);
  if(event==WS_EVT_CONNECT){
    if(claimed)reject=true;
    else{
      claimed=true;
      owner=client->id();
      reply=snapshot();
    }
  }else if(claimed && client->id()==owner){
    if(event==WS_EVT_DISCONNECT || event==WS_EVT_ERROR){
      motion.command("HOLD",millis());
      claimed=false;
    }else if(event==WS_EVT_DATA){
      AwsFrameInfo* frame=static_cast<AwsFrameInfo*>(arg);
      if(frame->final && !frame->index && frame->len==len && frame->opcode==WS_TEXT &&
          len>0 && len<=9 && !memchr(data,0,len)){
        char msg[10]={};
        memcpy(msg,data,len);
        if(motion.command(msg,millis()) && !strcmp(msg,"HOLD"))reply=snapshot();
      }
    }
  }
  xSemaphoreGive(lockState);
  if(reject)client->close();
  else if(reply.length()){
    if(event==WS_EVT_CONNECT){client->text("CAP:HOLD");client->text("CAP:RC10");client->text("CAP:RC100");}
    client->text(reply);
  }
}

void setup(){
  Serial.begin(115200);
  lockState=xSemaphoreCreateMutex();
  const int motorPins[]={PIN_IN1,PIN_IN2,PIN_IN3,PIN_IN4,PIN_ENA,PIN_ENB};
  for(int pin:motorPins){
    pinMode(pin,OUTPUT);
    digitalWrite(pin,LOW);
  }
  // Channels 0..3 share servo timers. The two motor channels use other timers.
  if(!lockState || !ledcAttachChannel(PIN_ENA,500,8,4) ||
      !ledcAttachChannel(PIN_ENB,500,8,6))return;
  outputDrive();
  for(int i=0;i<4;i++){
    // Space the first arm pulses while drive outputs are still off.
    // The first target is open-loop, so support the arm before power-up.
    if(i>=2)delay(120);
    if(!ledcAttachChannel(pins[i],servoHz,servoBits,i))return;
    outputServo(i);
  }
  WiFi.mode(WIFI_AP);
  if(!WiFi.softAP(AP_SSID,AP_PASS))return;
  ws.onEvent(onSocket);
  server.addHandler(&ws);
  server.on("/",HTTP_GET,[](AsyncWebServerRequest* request){
    request->send(200,"text/html",index_html);
  });
  server.begin();
  running=true;
}

void loop(){
  static uint32_t lastTick=0,lastCleanup=0;
  if(!running){delay(100);return;}
  uint32_t now=millis();
  if(now-lastTick>=20){
    lastTick=now;
    String reply;
    uint32_t recipient=0;
    xSemaphoreTake(lockState,portMAX_DELAY);
    bool centering=motion.centering;
    motion.tick(millis());
    outputDrive();
    for(int i=0;i<4;i++)outputServo(i);
    if(centering && !motion.centering && claimed){
      reply=snapshot();
      recipient=owner;
    }
    xSemaphoreGive(lockState);
    if(reply.length())ws.text(recipient,reply);
  }
  if(now-lastCleanup>=500){lastCleanup=now;ws.cleanupClients();}
  delay(1);
}








