// ESP32 Robot Remote Controller - standalone firmware for classic ESP32. See README.md before powering actuators.
#include <Arduino.h>
#include <WiFi.h>
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

// Wedge, shoulder, elbow, gripper. These angles are commands, not sensor data.
constexpr int homeAngle[4] = {90,45,45,45};
constexpr int maximum[4] = {180,90,90,90};
constexpr float rate[4] = {90,60,80,90};
constexpr float accel[4] = {630,260,380,450}; // degrees/s^2
constexpr int windowFrames[4] = {1,4,3,2};
constexpr int startGapFrames = 3; // 60 ms between new arm starts
constexpr int innerWheelPercent = 25;
constexpr uint32_t driveExpiryMs = 600;

struct Motion {
  float position[4], goal[4];
  Motion(){
    for(int i=0;i<4;i++)position[i]=goal[i]=homeAngle[i];
    hold();
  }
  float velocity[4] = {};
  float reference[4], history[4][3];
  bool moving[4] = {};
  int startGap=0;
  int level=3;
  char drive='S', turn='S';

  // Signed duty for the left (A) or right (B) wheel. Positive is forward.
  int wheel(bool left,int duty)const{
    if(drive=='S')return 0;
    if(drive=='L'||drive=='R')return (left==(drive=='L'))?-duty:duty;
    const bool inside=turn==(left?'L':'R');
    const int magnitude=inside?duty*innerWheelPercent/100:duty;
    return drive=='B'?-magnitude:magnitude;
  }
  uint32_t lastDrive=0;
  bool centering=false;

  void hold(){
    centering=false;
    startGap=0;
    for(int i=0;i<4;i++){
      goal[i]=reference[i]=position[i];
      for(float &sample:history[i])sample=position[i];
      moving[i]=false;
      velocity[i]=0;
    }
  }

  bool command(const char* msg, uint32_t now){
    if(!strcmp(msg,"HOLD")){
      drive=turn='S';
      hold();
      return true;
    }
    if(!strcmp(msg,"CENTER")){
      drive=turn='S';
      hold();
      centering=true;
      for(int i=0;i<4;i++)goal[i]=homeAngle[i];
      return true;
    }
    const size_t n=strlen(msg);
    if(n==4 && msg[0]=='D' && msg[1]==':' && strchr("FB",msg[2]) && strchr("LR",msg[3])){
      if(centering)return false;
      drive=msg[2];
      turn=msg[3];
      lastDrive=now;
      return true;
    }
    if(n==3 && msg[1]==':'){
      if(msg[0]=='D' && strchr("FBLRS",msg[2])){
        if(centering && msg[2]!='S')return false;
        drive=msg[2];
        turn='S';
        lastDrive=now;
        return true;
      }
      if(msg[0]=='L' && msg[2]>='1' && msg[2]<='3'){
        level=msg[2]-'0';
        return true;
      }
    }
    if(n<4 || n>9 || msg[0]!='S' || msg[1]<'0' || msg[1]>'3' || msg[2]!=':' || centering)return false;
    const int i=msg[1]-'0';
    // Parse whole, tenth or hundredth degree targets without accepting
    // malformed decimals or silently clamping a command beyond travel.
    size_t j=3;
    int whole=0, fraction=0;
    while(j<n && msg[j]>='0' && msg[j]<='9'){
      if(j>=6)return false;
      whole=whole*10+msg[j++]-'0';
    }
    if(j==3)return false;
    if(j<n){
      if(msg[j++]!='.' || j==n || n-j>2)return false;
      int place=10;
      while(j<n){
        if(msg[j]<'0'||msg[j]>'9')return false;
        fraction+=(msg[j++]-'0')*place;
        place=1;
      }
    }
    const int hundredths=whole*100+fraction;
    if(hundredths>maximum[i]*100)return false;
    goal[i]=hundredths/100.f;
    // Flush queued samples when a new target is behind the ramp. Do not
    // continue the previous motion for several frames after a reversal.
    if(i && moving[i] && (goal[i]-reference[i])*(reference[i]-position[i])<0){
      reference[i]=position[i];
      velocity[i]=0;
      for(float &sample:history[i])sample=position[i];
    }
    return true;
  }

  // A speed-limited ramp with discrete braking distance. Average successive
  // positions to soften acceleration changes without restarting on slider input.
  void stepArm(int i){
    constexpr float dt=.02f;
    const float error=goal[i]-reference[i];
    const float a=centering?180.f:accel[i];
    const float cap=centering?(i==1?36.f:45.f):rate[i];
    const float dv=a*dt;
    const float brake=sqrtf(2*a*fabsf(error)+.25f*dv*dv)-.5f*dv;
    const float target=copysignf(fminf(cap,brake),error);
    velocity[i]+=fmaxf(-dv,fminf(dv,target-velocity[i]));
    // Discard forward momentum on reversal. Never run the ramp past a limit.
    if(velocity[i]*error<=0)velocity[i]=0;
    const float step=velocity[i]*dt;
    if(fabsf(error)<=fmaxf(.001f,fabsf(step))){
      reference[i]=goal[i];
      velocity[i]=0;
    }else reference[i]+=step;

    float sum=reference[i];
    bool settled=reference[i]==goal[i];
    for(int j=windowFrames[i]-2;j>=0;--j){
      sum+=history[i][j];
      settled=settled && history[i][j]==goal[i];
      history[i][j]=j?history[i][j-1]:reference[i];
    }
    position[i]=settled?goal[i]:sum/windowFrames[i];
    moving[i]=!settled;
  }

  // Fixed 20 ms step. Never skip directly to the goal after a delayed frame.
  void tick(uint32_t now){
    if(now-lastDrive>=driveExpiryMs)drive=turn='S';
    if(startGap>0)--startGap;
    bool pending=false;
    for(int i=0;i<4;i++){
      const float error=goal[i]-position[i];
      if(error==0 && !moving[i])continue;
      pending=true;
      if(i!=0){
        if(!moving[i]){
          if(startGap)continue;
          startGap=startGapFrames;
        }
        stepArm(i);
        if(centering)break;
        continue;
      }
      // Original wedge controller.
      const float cap=centering?(i==1?36.f:45.f):rate[i];
      // Critically damped tracking smooths incoming targets.
      const float omega=centering?14.f:(i==1 ? 18.f : 22.f);
      const float slew=centering?225.f:accel[i];
      const float change=omega*omega*error-2*omega*velocity[i];
      velocity[i]+=0.02f*fmaxf(-slew,fminf(slew,change));
      velocity[i]=fmaxf(-cap,fminf(cap,velocity[i]));
      if(velocity[i]*error<0)velocity[i]=0;
      const float step=velocity[i]*.02f;
      // Center has integer endpoints. Avoid spending extra frames settling
      // below its original threshold on each of the four sequential axes.
      const float tolerance=centering?.02f:.003f;
      if(fabsf(error)<=fmaxf(tolerance,fabsf(step))){
        position[i]=goal[i];
        velocity[i]=0;
      }else position[i]+=step;
      if(centering)break;
    }
    if(!pending)centering=false;
  }
};
extern const char index_html[] PROGMEM;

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

// Embedded web controller
const char index_html[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover" />
  <title>Remote Controller | ESP32 Robot</title>
  <style>
    :root {
      --bg: #080c14;
      --card: #111827;
      --card-border: #1e293b;
      --cyan: #00e5ff;
      --cyan-glow: rgba(0, 229, 255, 0.25);
      --amber: #ff9f1c;
      --amber-glow: rgba(255, 159, 28, 0.25);
      --emerald: #10b981;
      --danger: #ef4444;
      --text: #f1f5f9;
      --muted: #94a3b8;
    }

    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
      user-select: none;
      -webkit-user-select: none;
      -webkit-touch-callout: none;
    }

    html, body {
      width: 100%;
      height: 100%;
      background: var(--bg);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      overflow-x: hidden;
    }

    body {
      display: flex;
      flex-direction: column;
      padding: 8px 12px;
      gap: 8px;
    }

    /* Header Bar */
    .header {
      background: var(--card);
      border: 1px solid var(--card-border);
      border-radius: 12px;
      padding: 6px 12px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      flex-shrink: 0;
    }

    .brand {
      display: flex;
      align-items: baseline;
      gap: 8px;
    }

    .brand h1 {
      font-size: 1rem;
      font-weight: 800;
      letter-spacing: 1.5px;
      color: var(--cyan);
      text-shadow: 0 0 10px var(--cyan-glow);
    }

    .brand span {
      font-size: 0.65rem;
      color: var(--muted);
      letter-spacing: 0.8px;
    }

    .header-actions {
      display: flex;
      align-items: center;
      gap: 8px;
    }

    .hdr-btn {
      background: #172033;
      color: var(--text);
      border: 1px solid #2c3b59;
      padding: 5px 10px;
      border-radius: 8px;
      font-size: 0.68rem;
      font-weight: 700;
      cursor: pointer;
      display: flex;
      align-items: center;
      gap: 4px;
    }

    .hdr-btn:active {
      border-color: var(--cyan);
      color: var(--cyan);
    }

    .hdr-btn.danger {
      background: rgba(239, 68, 68, 0.14);
      border-color: rgba(239, 68, 68, 0.4);
      color: #fca5a5;
    }

    .status-pill {
      display: flex;
      align-items: center;
      gap: 5px;
      background: #0b101b;
      padding: 5px 9px;
      border-radius: 20px;
      border: 1px solid var(--card-border);
      font-size: 0.68rem;
      font-weight: 700;
    }

    .dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--danger);
      box-shadow: 0 0 6px var(--danger);
    }

    .dot.online {
      background: var(--emerald);
      box-shadow: 0 0 6px var(--emerald);
    }

    /* Main Workspace */
    .workspace {
      display: flex;
      flex-direction: column;
      gap: 10px;
      flex: 1;
      min-height: 0;
    }

    .col-left, .col-right {
      display: flex;
      flex-direction: column;
      gap: 10px;
    }

    /* Landscape Mode: Fit everything onto 1 screen without scrolling */
    @media (orientation: landscape) {
      body {
        height: 100dvh;
        overflow: hidden;
        padding: 6px 10px;
        gap: 6px;
      }
      .workspace {
        flex-direction: row;
        gap: 8px;
      }
      .col-left {
        width: 40%;
        height: 100%;
      }
      .col-right {
        width: 60%;
        height: 100%;
        gap: 8px;
      }
      .card {
        padding: 10px 12px !important;
      }
      .card-drive {
        height: 100%;
        justify-content: space-between;
      }
      .card-wedge {
        flex-shrink: 0;
      }
      .card-arm {
        flex: 1;
        justify-content: space-between;
      }
      .dpad {
        grid-template-columns: repeat(3, 52px) !important;
        grid-template-rows: repeat(3, 52px) !important;
        gap: 6px !important;
      }
      .pad-btn {
        font-size: 1.2rem !important;
        border-radius: 12px !important;
      }
    }

    /* Cards */
    .card {
      background: var(--card);
      border: 1px solid var(--card-border);
      border-radius: 14px;
      padding: 12px 14px;
      display: flex;
      flex-direction: column;
      box-shadow: 0 4px 18px rgba(0,0,0,0.35);
    }

    .card-title {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 8px;
      padding-bottom: 5px;
      border-bottom: 1px solid rgba(255,255,255,0.06);
    }

    .card-title h2 {
      font-size: 0.76rem;
      text-transform: uppercase;
      letter-spacing: 1px;
      color: var(--muted);
    }

    .badge {
      font-size: 0.65rem;
      padding: 2px 7px;
      border-radius: 5px;
      font-weight: 700;
    }

    .badge-cyan { background: rgba(0,229,255,0.12); color: var(--cyan); }
    .badge-amber { background: rgba(255,159,28,0.15); color: var(--amber); }
    .badge-green { background: rgba(16,185,129,0.15); color: var(--emerald); }

    /* D-Pad */
    .dpad-area {
      display: flex;
      justify-content: center;
      align-items: center;
      flex: 1;
      margin: 4px 0;
    }

    .dpad {
      display: grid;
      grid-template-columns: repeat(3, 64px);
      grid-template-rows: repeat(3, 64px);
      gap: 8px;
    }

    .pad-btn {
      background: linear-gradient(145deg, #182238, #101726);
      border: 1px solid #283655;
      border-radius: 14px;
      color: var(--text);
      font-size: 1.4rem;
      display: flex;
      align-items: center;
      justify-content: center;
      cursor: pointer;
      touch-action: none;
    }

    .pad-btn.active, .pad-btn:active {
      transform: scale(0.93);
      border-color: var(--cyan);
      color: var(--cyan);
      box-shadow: 0 0 14px var(--cyan-glow), inset 0 0 8px var(--cyan-glow);
    }

    .pad-stop {
      background: rgba(239, 68, 68, 0.12);
      border-color: rgba(239, 68, 68, 0.35);
      color: var(--danger);
      font-size: 0.7rem;
      font-weight: 800;
    }

    /* 3-Level Speed Control */
    .speed-box {
      width: 100%;
    }

    .slider-head {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 5px;
      font-size: 0.78rem;
      font-weight: 600;
    }

    .val-tag {
      font-family: monospace;
      font-size: 0.78rem;
      font-weight: 700;
      padding: 1px 7px;
      border-radius: 5px;
      background: #0a0f1a;
      border: 1px solid var(--card-border);
    }

    input[type="range"] {
      -webkit-appearance: none;
      width: 100%;
      height: 10px;
      border-radius: 6px;
      background: #0a0f1a;
      border: 1px solid #23304d;
      outline: none;
      touch-action: none;
    }

    input[type="range"]::-webkit-slider-thumb {
      -webkit-appearance: none;
      width: 24px;
      height: 24px;
      border-radius: 50%;
      cursor: pointer;
      border: 2px solid #fff;
    }

    .slider-cyan::-webkit-slider-thumb { background: var(--cyan); box-shadow: 0 0 10px var(--cyan-glow); }
    .slider-amber::-webkit-slider-thumb { background: var(--amber); box-shadow: 0 0 10px var(--amber-glow); }
    .slider-green::-webkit-slider-thumb { background: var(--emerald); }

    .speed-ticks {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 6px;
      margin-top: 6px;
    }

    .lvl-btn {
      padding: 5px 4px;
      border-radius: 7px;
      background: #0d1424;
      border: 1px solid #23304d;
      color: var(--muted);
      font-size: 0.68rem;
      font-weight: 800;
      letter-spacing: 0.5px;
      cursor: pointer;
      text-align: center;
    }

    .lvl-btn.active {
      background: rgba(0, 229, 255, 0.16);
      border-color: var(--cyan);
      color: var(--cyan);
      box-shadow: 0 0 10px var(--cyan-glow);
    }

    /* Servo Rows */
    .servo-row {
      margin-bottom: 8px;
    }
    .servo-row:last-child {
      margin-bottom: 0;
    }

    .inline-presets {
      display: flex;
      gap: 6px;
      margin-top: 6px;
    }

    .preset-btn {
      flex: 1;
      padding: 5px;
      border-radius: 7px;
      background: #162035;
      border: 1px solid #283655;
      color: var(--text);
      font-size: 0.68rem;
      font-weight: 700;
      cursor: pointer;
    }

    .preset-btn:active {
      border-color: var(--emerald);
      color: var(--emerald);
    }

    .arm-grid {
      display: flex;
      flex-direction: column;
      gap: 8px;
      justify-content: space-around;
      flex: 1;
    }
  </style>
</head>
<body>

  <!-- Header -->
  <div class="header">
    <div class="brand">
      <h1>REMOTE CONTROLLER</h1>
      <span>CONSOLE</span>
    </div>
    <div class="header-actions">
      <button class="hdr-btn" id="fsBtn" onclick="toggleFullScreen()">&#x26F6; FULL SCREEN</button>
      <button class="hdr-btn danger" onclick="resetAll()">CENTER</button>
      <div class="status-pill">
        <div id="wsDot" class="dot"></div>
        <span id="wsText">OFFLINE</span>
      </div>
    </div>
  </div>

  <!-- Main Workspace -->
  <div class="workspace">

    <!-- LEFT COLUMN: DRIVE + 3-LEVEL SPEED -->
    <div class="col-left">
      <div class="card card-drive">
        <div class="card-title">
          <h2>Chassis Drive</h2>
          <span class="badge badge-cyan">L298N</span>
        </div>

        <div class="dpad-area">
          <div class="dpad">
            <div></div>
            <button class="pad-btn" data-dir="F">&#9650;</button>
            <div></div>

            <button class="pad-btn" data-dir="L">&#9664;</button>
            <button class="pad-btn pad-stop" data-dir="S">STOP</button>
            <button class="pad-btn" data-dir="R">&#9654;</button>

            <div></div>
            <button class="pad-btn" data-dir="B">&#9660;</button>
            <div></div>
          </div>
        </div>

        <div class="speed-box">
          <div class="slider-head">
            <span>Drive Speed</span>
            <span class="val-tag" style="color:var(--cyan)" id="val-speed">HIGH</span>
          </div>
          <input type="range" id="slider-speed" class="slider-cyan" min="1" max="3" step="1" value="3" />
          <div class="speed-ticks">
            <button class="lvl-btn" id="lvl-1" onclick="setSpeedLevel(1)">LOW</button>
            <button class="lvl-btn" id="lvl-2" onclick="setSpeedLevel(2)">MEDIUM</button>
            <button class="lvl-btn active" id="lvl-3" onclick="setSpeedLevel(3)">HIGH</button>
          </div>
        </div>
      </div>
    </div>

    <!-- RIGHT COLUMN: WEDGE + 3-DOF ARM -->
    <div class="col-right">

      <!-- Front Wedge / Forklift (Standard Slider without Angle Labels) -->
      <div class="card card-wedge">
        <div class="card-title">
          <h2>Front Wedge / Forklift</h2>
          <span class="badge badge-amber">LIFT</span>
        </div>
        <div class="servo-row">
          <div class="slider-head">
            <span>Wedge Control</span>
          </div>
          <input type="range" id="slider-s0" class="slider-amber" step="0.01" min="0" max="180" value="90" />
        </div>
      </div>

      <!-- 3-DOF Robotic Arm -->
      <div class="card card-arm">
        <div class="card-title">
          <h2>3-DOF Robotic Arm</h2>
          <span class="badge badge-green">ARM</span>
        </div>

        <div class="arm-grid">
          <!-- Shoulder: 0 to 90 degrees max -->
          <div class="servo-row">
            <div class="slider-head">
              <span>1. Shoulder (Max 90&deg;)</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s1">45&deg;</span>
            </div>
            <input type="range" id="slider-s1" class="slider-green" step="0.01" min="0" max="90" value="45" />
          </div>

          <!-- Elbow: 0 to 90 degrees -->
          <div class="servo-row">
            <div class="slider-head">
              <span>2. Elbow</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s2">45&deg;</span>
            </div>
            <input type="range" id="slider-s2" class="slider-green" step="0.01" min="0" max="90" value="45" />
          </div>

          <!-- Gripper: 0 to 90 degrees -->
          <div class="servo-row">
            <div class="slider-head">
              <span>3. Gripper</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s3">45&deg;</span>
            </div>
            <input type="range" id="slider-s3" class="slider-green" step="0.01" min="0" max="90" value="45" />

          </div>
        </div>
      </div>

    </div>
  </div>

  <script>
    let ws;
    let lastSend = 0;
    const levelNames = { 1: 'LOW', 2: 'MEDIUM', 3: 'HIGH' };

    function connectWS() {
      ws = new WebSocket(`ws://${window.location.hostname}/ws`);

      ws.onopen = () => {
        document.getElementById('wsDot').classList.add('online');
        document.getElementById('wsText').innerText = 'ONLINE';
      };

      ws.onclose = () => {
        stopDrive();
        document.getElementById('wsDot').classList.remove('online');
        document.getElementById('wsText').innerText = 'OFFLINE';
        setTimeout(connectWS, 1500);
      };

      ws.onmessage = (event) => {
        if (event.data.startsWith('SYNC:')) {
          const parts = event.data.substring(5).split(',');
          if (parts.length === 5) {
            updateSpeedUI(parseInt(parts[0]));
            updateServoUI(0, parts[1]);
            updateServoUI(1, 90 - Number(parts[2]));
            updateServoUI(2, parts[3]);
            updateServoUI(3, parts[4]);
          }
        }
      };
    }

    function sendCmd(cmd, force = false) {
      const now = Date.now();
      if (!force && now - lastSend < 25) return;
      lastSend = now;
      if (ws && ws.readyState === WebSocket.OPEN) {
        ws.send(cmd);
      }
    }

    // Full Screen + Landscape Lock Helper
    function toggleFullScreen() {
      const docEl = document.documentElement;
      const isFS = document.fullscreenElement || document.webkitFullscreenElement;

      if (!isFS) {
        const req = docEl.requestFullscreen || docEl.webkitRequestFullscreen;
        if (req) {
          req.call(docEl).then(() => {
            if (screen.orientation && screen.orientation.lock) {
              screen.orientation.lock('landscape').catch(() => {});
            }
          }).catch(() => {});
        }
      } else {
        const exit = document.exitFullscreen || document.webkitExitFullscreen;
        if (exit) exit.call(document);
      }
    }

    function updateFSButton() {
      const isFS = document.fullscreenElement || document.webkitFullscreenElement;
      document.getElementById('fsBtn').innerHTML = isFS ? '&#x2715; EXIT FULL' : '&#x26F6; FULL SCREEN';
    }
    document.addEventListener('fullscreenchange', updateFSButton);
    document.addEventListener('webkitfullscreenchange', updateFSButton);

    const held={drive:null,steer:null};
    let refresh;
    function publish(){
      clearInterval(refresh);
      if(!held.drive&&!held.steer){sendCmd('D:S',true);return;}
      const frame='D:'+(held.drive?.btn.dataset.dir??'')+(held.steer?.btn.dataset.dir??'');
      sendCmd(frame,true);
      refresh=setInterval(()=>sendCmd(frame,true),180);
    }
    function stopDrive(){
      for(const axis of ['drive','steer']){
        held[axis]?.btn.classList.remove('active');
        held[axis]=null;
      }
      publish();
    }
    document.querySelectorAll('.pad-btn').forEach(btn=>{
      const axis='LR'.includes(btn.dataset.dir)?'steer':'drive';
      btn.onpointerdown=e=>{
        e.preventDefault();
        if(btn.dataset.dir==='S'){stopDrive();sendCmd('HOLD',true);return;}
        if(held[axis]||ws.readyState!==WebSocket.OPEN)return;
        btn.setPointerCapture(e.pointerId);
        held[axis]={btn,id:e.pointerId};btn.classList.add('active');
        publish();
      };
      const release=e=>{
        if(held[axis]?.id!==e.pointerId||held[axis].btn!==btn)return;
        held[axis]=null;btn.classList.remove('active');publish();
      };
      btn.onlostpointercapture=btn.onpointercancel=btn.onpointerup=release;
      btn.onpointermove=e=>{
        const r=btn.getBoundingClientRect();
        if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)release(e);
      };
    });
    window.addEventListener('blur',stopDrive);
    document.addEventListener('visibilitychange',()=>{if(document.hidden)stopDrive();});

    // 3-Level Speed Control
    const speedSlider = document.getElementById('slider-speed');
    function updateSpeedUI(lvl) {
      if (lvl < 1 || lvl > 3) lvl = 3;
      speedSlider.value = lvl;
      document.getElementById('val-speed').innerText = levelNames[lvl];
      [1, 2, 3].forEach(i => {
        document.getElementById(`lvl-${i}`).classList.toggle('active', i === lvl);
      });
    }

    function setSpeedLevel(lvl) {
      updateSpeedUI(lvl);
      sendCmd(`L:${lvl}`, true);
    }

    speedSlider.addEventListener('input', (e) => {
      setSpeedLevel(parseInt(e.target.value));
    });

    // Servo Sliders
    function updateServoUI(idx, val) {
      document.getElementById(`slider-s${idx}`).value = val;
      const label = document.getElementById(`val-s${idx}`);
      if (label) {
        label.innerHTML = `${Number(val).toFixed(2)}&deg;`;
      }
    }

    function setServo(idx, val) {
      updateServoUI(idx, val);
      sendCmd(`S${idx}:${(idx === 1 ? 90 - val : val).toFixed(2)}`, true);
    }

    [0, 1, 2, 3].forEach(idx => {
      const el=document.getElementById('slider-s'+idx);
      el.addEventListener('input',()=>setServo(idx,Number(el.value)));
      if(idx!==0)el.addEventListener('pointerdown',e=>{
        const rect=el.getBoundingClientRect();
        const thumb=12+(rect.width-24)*Number(el.value)/Number(el.max);
        if(Math.abs(e.clientX-rect.left-thumb)>15)e.preventDefault();
      });
    });
    function resetAll(){
      stopDrive();
      if(confirm('Slowly center all four servos?'))sendCmd('CENTER',true);
    }
    connectWS();
  </script>
</body>
</html>
)rawliteral";
