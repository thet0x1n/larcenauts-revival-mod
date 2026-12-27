// Windows x64, no CRT, no hooks. Read only the VR interfaces already in use.
// ABI reference: Valve OpenVR IVRSystem_022 and IVRInput_010 C function tables.
typedef unsigned int U;
typedef unsigned long long H;
typedef unsigned char B;
typedef struct { U packet,pad; H pressed,touched; float axis[10]; } State;
typedef struct { B active,pad[7]; H origin; B state,changed,reserved[2]; float time; } Digital;
typedef char CheckSize[(sizeof(State)==64 && sizeof(Digital)==24)?1:-1];
typedef void **(*Interface)(const char*,int*);
typedef U (*Role)(int);
typedef int (*Property)(U,int,int*);
typedef B (*Read)(U,State*,U);
typedef int (*Action)(const char*,H*);
typedef int (*Button)(H,Digital*,U,H);
extern void *GetModuleHandleA(const char*);
extern void *GetProcAddress(void*,const char*);

static int actionState(void **input,const char *path){
    H handle=0;
    Digital data={0};
    if(!input || ((Action)input[2])(path,&handle) || !handle) return -1;
    if(((Button)input[5])(handle,&data,sizeof data,0) || !data.active) return -1;
    return data.state ? 1:0;
}
// Lua passes five status strings. Return the corresponding suffix of its
// existing argument stack so there is no dependency on UE4SS's Lua ABI.
// First result: 5 physical down, 4 action down, 3 physical up, 2 action up,
// 1 unavailable. Only call via the five-argument wrapper in main.lua.
static int sample(int side){
    void *mod=GetModuleHandleA("openvr_api.dll");
    if(!mod) return 1;
    Interface get=(Interface)GetProcAddress(mod,"VR_GetGenericInterface");
    if(!get) return 1;
    int error=0,physical=-1;
    void **system=get("FnTable:IVRSystem_022",&error);
    if(system && !error){
        U dev=((Role)system[17])(side);
        State s={0};
        if(dev<64 && ((Read)system[33])(dev,&s,sizeof s)){
            for(U i=0;i<5;i++){
                int e=0;
                int type=((Property)system[23])(dev,3002+i,&e);
                if(!e && type==2){
                    physical=0;
                    if(s.pressed & (1ULL<<(32+i))) return 5;
                }
            }
        }
    }
    error=0;
    void **input=get("FnTable:IVRInput_010",&error);
    if(input && !error){
        int a=actionState(input,side==1?"/actions/main/in/leftstickclick":"/actions/main/in/rightstickclick");
        if(a==1) return 4;
        if(a==0) return physical==0?3:2;
        int b=actionState(input,"/actions/main/in/sprinthold");
        if(b<0) b=actionState(input,"/actions/main/in/sprint");
        if(b==1) return 4;
        if(b==0 && physical<0) return 2;
    }
    return physical==0?3:1;
}
int RevivalLeft(void *L){(void)L;return sample(1);}
int RevivalRight(void *L){(void)L;return sample(2);}

// Lua supplies "rising", "up", "neutral", "other", "offline". Read the right
// joystick only, never the touchpad, trigger or click.
#ifdef _MSC_VER
int _fltused=0;
#endif
typedef struct { B active,pad[7]; H origin; float x,y,z,dx,dy,dz,time; } Analog;
typedef int (*Axis)(H,Analog*,U,H);
static int direction(float x,float y){
    if(y>=.74f && x>-.48f && x<.48f) return 4;
    if(y>0 && x>-.48f && x<.48f && x*x+y*y>=.09f) return 5;
    if(x*x+y*y<.09f) return 3;
    return 2;
}
// Read only our installer-generated action name beside the game executable.
typedef unsigned short W;
typedef U (*ModuleName)(void*,W*,U);
typedef U (*Profile)(const W*,const W*,const W*,W*,U,const W*);
static char binding[128];
static int checked;
static void loadBinding(void){
    if(checked) return;
    checked=1;
    void *k=GetModuleHandleA("kernel32.dll");
    if(!k) return;
    ModuleName filename=(ModuleName)GetProcAddress(k,"GetModuleFileNameW");
    Profile read=(Profile)GetProcAddress(k,"GetPrivateProfileStringW");
    if(!filename || !read) return;
    W path[640],value[128];
    U n=filename(0,path,600);
    if(!n || n>=600) return;
    while(n && path[n-1]!='\\' && path[n-1]!='/') n--;
    if(!n) return;
    const char *leaf="RevivalJump.ini";
    while(*leaf) path[n++]=(W)*leaf++;
    path[n]=0;
    const W group[]={'J','u','m','p',0}, key[]={'A','x','i','s',0}, empty[]={0};
    n=read(group,key,empty,value,128,path);
    if(n<18 || n>=127) return;
    for(U i=0;i<n;i++) binding[i]=(char)value[i];
    binding[n]=0;
}
int RevivalJump(void *L){
    (void)L;
    void *mod=GetModuleHandleA("openvr_api.dll");
    if(!mod) return 1;
    Interface get=(Interface)GetProcAddress(mod,"VR_GetGenericInterface");
    if(!get) return 1;
    int err=0;
    void **input=get("FnTable:IVRInput_010",&err);
    if(!err && input){
        loadBinding();
        const char *paths[]={binding,"/actions/main/in/rightaxis","/actions/main/in/rightstick_axis2d","/actions/main/in/rightthumbstick_axis2d"};
        for(U i=0;i<4;i++){
            H h=0;
            Analog data={0};
            if(*paths[i] && !((Action)input[2])(paths[i],&h) && h &&
               !((Axis)input[6])(h,&data,sizeof data,0) && data.active)
                return direction(data.x,data.y);
        }
    }
    err=0;
    void **sys=get("FnTable:IVRSystem_022",&err);
    if(!sys || err) return 1;
    U dev=((Role)sys[17])(2);
    State state={0};
    if(dev>=64 || !((Read)sys[33])(dev,&state,sizeof state)) return 1;
    for(U i=0;i<5;i++){
        err=0;
        if(((Property)sys[23])(dev,3002+i,&err)==2 && !err)
            return direction(state.axis[2*i],state.axis[2*i+1]);
    }
    return 1;
}
