// Linux test double for the game's two OpenVR tables. No hardware required.
#include <string.h>
#include "Stick.c"
static int mode=0;
static U role(int side){return side==1?5:6;}
static int prop(U dev,int key,int *err){*err=0;return key==3004?2:0;}
static B readState(U dev,State *s,U size){
    if(dev==6 && size==64 && mode==3){s->axis[5]=.9f;return 1;}
    if(size!=64 || dev!=5 || mode==5 || mode==6) return 0;
    s->pressed=1ULL<<(mode==1?34:32);
    s->touched=1ULL<<34;
    return 1;
}
static int resolve(const char *name,H *h){
    if(!strcmp(name,"/actions/main/in/test_axis2d")){*h=8;return 0;}
    *h=!strcmp(name,"/actions/main/in/leftstickclick")?7:0;
    return !*h;
}
static int digital(H h,Digital *v,U size,H device){
    if(h!=7 || size!=24 || device) return 1;
    v->active=1;
    v->state=mode==2 || mode==5;
    return 0;
}
static int analog(H h,Analog *a,U size,H device){
    if(h!=8 || size!=48 || device || mode>=3) return 1;
    a->active=1;
    a->x=mode==2?.9f:0;
    a->y=mode==1?.9f:mode==2?.85f:0;
    return 0;
}
static void **interfaces(const char *name,int *e){
    static void *sys[34]={[17]=role,[23]=prop,[33]=readState};
    static void *in[7]={[2]=resolve,[5]=digital,[6]=analog};
    if(!strcmp(name,"FnTable:IVRSystem_022"))return sys;
    if(!strcmp(name,"FnTable:IVRInput_010"))return in;
    *e=1;return 0;
}
void *GetModuleHandleA(const char *name){return mode==4?0:(void*)1;}
static U filename(void *mod,W *out,U n){out[0]=47;out[1]=97;out[2]=0;return 2;}
static U config(const W*g,const W*k,const W*d,W*out,U n,const W*path){
    const char *p="/actions/main/in/test_axis2d";
    U i=0;while(p[i]){out[i]=p[i];i++;}return i;
}
void *GetProcAddress(void *h,const char *name){
    if(!strcmp(name,"GetModuleFileNameW"))return filename;
    if(!strcmp(name,"GetPrivateProfileStringW"))return config;
    return !strcmp(name,"VR_GetGenericInterface")?interfaces:0;}
int test_next(void *L){mode++;return 0;}
