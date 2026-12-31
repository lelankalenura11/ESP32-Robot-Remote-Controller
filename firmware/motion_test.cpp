#include "RobotController/Motion.h"
#include <cassert>
#include <initializer_list>
#include <cstdio>
int main(){
 {
   Motion arm;
   arm.command("S1:90",0);
   arm.command("S2:0",0);
   arm.command("S3:90",0);
   for(int frame=0;frame<14;++frame){
     arm.tick(frame*20);
     assert(arm.position[1]>45);
     assert((arm.position[2]<45)==(frame>=3));
     assert((arm.position[3]>45)==(frame>=6));
   }
   float shoulder=arm.position[1];
   arm.command("S1:0",280);
   arm.tick(280);
   assert(arm.position[1]<=shoulder);
   for(int frame=15;frame<150;++frame)arm.tick(frame*20);
   assert(arm.position[1]==0 && arm.position[2]==0 && arm.position[3]==90);
   arm.command("S1:45",3000);
   arm.command("S2:45",3000);
   arm.tick(3000);
   arm.command("HOLD",3001);
   shoulder=arm.position[1];
   for(int frame=151;frame<240;++frame)arm.tick(frame*20);
   assert(arm.position[1]==shoulder && arm.position[2]==0);
 }
 Motion m;
 assert(m.command("D:L",0));
 assert(m.wheel(true,200)==-200 && m.wheel(false,200)==200);
 assert(m.command("D:R",0));
 assert(m.wheel(true,200)==200 && m.wheel(false,200)==-200);
 assert(m.command("D:S",0));
 assert(!m.wheel(true,200)&&!m.wheel(false,200));
 assert(m.command("S1:44.99",0)&&m.goal[1]==44.99f);
 assert(m.command("S0:179.99",0)&&m.goal[0]==179.99f);
 assert(m.command("S2:0.01",0)&&m.goal[2]==.01f);
 assert(!m.command("S2:90.01",0)&&!m.command("S3:0.111",0));
 m.hold();
 for(auto command:{"D:FL","D:FR","D:BL","D:BR"}){
   assert(m.command(command,0));
   int sign=command[2]=='F'?1:-1;
   assert(m.wheel(true,200)==sign*(command[3]=='L'?50:200));
   assert(m.wheel(false,200)==sign*(command[3]=='R'?50:200));
   m.tick(600);
   assert(!m.wheel(true,200)&&!m.wheel(false,200));
 }
 assert(m.command("S1:44.9",0)&&m.goal[1]==44.9f);
 assert(m.command("S0:179.9",0)&&m.goal[0]==179.9f);
 assert(!m.command("S1:90.1",0)&&!m.command("S3:.1",0)&&!m.command("S2:9..9",0));
 m.hold();
 for(int i=0;i<4;i++)assert(m.position[i]==(i?45:90));
 assert(!m.command("S1:91",0)&&!m.command("S3:-5",0)&&!m.command("S2:180",0));
 assert(m.command("D:F",0));
 assert(m.command("S1:90",500));
 m.tick(600);
 assert(m.drive=='S');
 for(int t=0;t<70;t++){
  float prev=m.position[1];
  m.tick(620+t*20);
  assert(m.position[1]>=prev && m.position[1]-prev<1.201f);
 }
 assert(m.position[1]==90);
 m.command("S0:180",0);
 m.command("S2:0",0);
 m.command("S3:90",0);
 for(int i=0;i<500;i++)m.tick(i*20);
 m.command("CENTER",0);
 assert(!m.command("D:F",0));
 for(int i=0;i<400;i++){
  float prev[4];memcpy(prev,m.position,sizeof(prev));m.tick(i*20);
  int changed=0;
  for(int j=0;j<4;j++){
   changed+=m.position[j]!=prev[j];
   assert(fabsf(m.position[j]-prev[j])<.901f);
  }
  assert(changed<=1);
 }
 assert(!m.centering);
 for(int i=0;i<4;i++)assert(m.position[i]==homeAngle[i]);
 m.command("S1:0",0);
 for(int i=0;i<25;i++)m.tick(i*20);
 m.command("HOLD",500);
 const float stopped=m.position[1];
 for(int i=0;i<200;i++)m.tick(520+i*20);
 assert(m.position[1]==stopped);
 puts("Firmware motion tests passed");
}






