#pragma once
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












