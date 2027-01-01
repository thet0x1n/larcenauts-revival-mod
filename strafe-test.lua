-- Mock UE4SS reflection and gameplay, including both teams and a human patient.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local api=assert(load(code.."\nreturn teamWeapons"))()
local function obj(n)
 return {GetFullName=function()return n end,IsValid=function()return true end}
end
local function fn(args,action)
 local o={}
 function o:ForEachProperty(cb)
    for _,a in ipairs(args) do
        local function field(n) return {GetFName=function()return {ToString=function()return n end}end} end
        local p=field(a[1]); p.GetClass=function()return field(a[2])end
        cb(p)
    end
 end
 return setmetatable(o,{__call=function(_,...) return action(...) end})
end
local w=obj("world")
local roster={}
function FindAllOf(k) if k=="PlayerState" then return roster end return {} end
local function row(id,team,hp,x,person)
 local ps=obj("state "..id)
 local c=obj((person and "PlayerController " or "BotAIController ")..id)
 local p=obj(id.." "..team)
 local r={id=id,c=c,ps=ps,team=team,human=person,live=true,h={body=p:GetFullName(),stable=4},pos={X=x,Y=0,Z=0}}
 c.PlayerState=ps
 function ps:GetOwner()return c end
 function ps:GetWorld()return w end
 function ps:GetTeam()return r.team end
 function c:K2_GetPawn()return p end
 function c:LineOfSightTo(other)return not other.hidden end
 function c:K2_SetFocus(a)self.focus=a end
 function c:GetFocusActor()return self.focus end
 function c:K2_ClearFocus()self.focus=nil end
 function p:GetController()return c end
 p.hp=hp
 function p:GetHealth()return self.hp end
 function p:GetMaxHealth()return 100 end
 function p:K2_GetActorLocation()return r.pos end
 p.slots={}
 function p:GetWeaponInAttachSlot(i)return self.slots[i]end
 p.SwapAttachmentSlots_Common=fn({{"Slot1","ByteProperty"},{"Slot2","ByteProperty"}},function(self,i,j)
    assert(not person)
    if self.reject then return false end
    self.slots[i],self.slots[j]=self.slots[j],self.slots[i]
 end)
 roster[#roster+1]=ps
 return r,p
end
local nav=obj("nav")
function StaticFindObject()return nav end
function nav:K2_ProjectPointToNavigation(world,a,out) out.ProjectedLocation=a return not self.ledge end
function nav:NavigationRaycast()return self.wall==true end
local blue,p=row("Blue",0,100,0)
local red,q=row("Red",1,100,1000)
local human,h=row("Human",0,100,-900,true)
local vod,v=row("VOD_PlayerCharacter",1,100,1800)
local players,live={}, {blue,red,human,vod}
for _,r in ipairs(live) do players[r.ps:GetFullName()]=r.ps end
local function setup(p)
    p.left,p.right,p.n=0,0,0
    function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
        assert(sweep and not teleport and d.Z==0 and math.abs(d.X)<.01 and math.abs(d.Y)<=12)
        self.n=self.n+1
        if d.Y>0 then self.left=self.left+1 else self.right=self.right+1 end
    end
end
setup(p) setup(q) setup(v) setup(h)
blue.c.focus=q red.c.focus=p
local s={}
local function simulate(t)
    api.duels(s,live,t)
    for i=1,40 do api.motion(s,w,t+i*.05,players) end
end
for i=1,5 do simulate(i*2) end
assert(p.left*p.right*q.left*q.right>0 and v.n==0 and h.n==0)
assert(p.n<190 and q.n<190)
local n=p.n+q.n
nav.wall=true simulate(12)
nav.wall=false nav.ledge=true simulate(14) nav.ledge=false
blue.ps.bDoingObjective=true s.weaponJobs={["state Red"]={heal=true}} simulate(16)
blue.ps.bDoingObjective=false s.weaponJobs=nil
p.hidden=true q.hidden=true h.hidden=true v.hidden=true simulate(18)
assert(p.n+q.n==n)
print("Both teams reverse and pause, human, VOD, healing, objective, walls, ledges and hidden targets passed")
do
 local r,b=row("Mobility",2,100,0)
 local enemy,z=row("Target",3,100,650)
 local group={r,enemy}
 local solo={ffa=true}; api.duels(solo,group,5); assert(solo.duels[r.ps:GetFullName()] and solo.duels[enemy.ps:GetFullName()])
 local map={[r.ps:GetFullName()]=r.ps}
 local s={active=0}
 nav.ledge=false nav.wall=false
 b.CharacterMovement={MovementMode=1}
 local jumps,slides,crouches=0,0,0
 function b:GetVelocity()return {X=400,Y=0,Z=0}end
 function b:LaunchCharacter(v,x,y)assert(v.Z>584 and v.Z<585 and not x and y) jumps=jumps+1 end
 function b:SetManualCrouching(on)self.bManualCrouch=on if on then crouches=crouches+1 end end
 function b:K2_AddActorWorldOffset(d,sweep)assert(sweep and d.X<=22)slides=slides+1 end
 for i=1,100 do
    local t=i*12
    api.evade(s,r,group,t)
    api.evasionTick(s,w,t+.05,map,false)
    api.evasionTick(s,w,t+2,map,false)
    assert(not b.bManualCrouch)
 end
 assert(jumps>0 and slides>0 and crouches>slides)
 local hits=jumps+crouches
 r.ps.bDoingObjective=true
 for i=101,130 do api.evade(s,r,group,i*12) end
 assert(hits==jumps+crouches)
 r.ps.bDoingObjective=false
 nav.ledge=true
 local old=slides
 for i=131,160 do api.evade(s,r,group,i*12) api.evasionTick(s,w,i*12+.05,map,false) api.evasionTick(s,w,i*12+.1,map,true) end
 assert(slides==old and not b.bManualCrouch)
end
do
 local r,b=row("Slider",0,100,0)
 local k=r.ps:GetFullName()
 b.CharacterMovement={MovementMode=1}
 nav.ledge=false nav.wall=false
 function b:GetVelocity()return {X=0,Y=0,Z=0}end
 function b:SetManualCrouching(on)self.low=on end
 function b:K2_AddActorWorldOffset(d,sweep)assert(sweep and d.X<=22)r.pos.X=r.pos.X+d.X end
 local s={evasion={[k]={id="slider",body=r.h.body,controller=r.c:GetFullName(),botSlide=true,x=1,y=0,speed=600,start=1,expires=2,origin={X=0,Y=0}}}}
 for i=1,21 do api.evasionTick(s,w,1+i*.05,{[k]=r.ps},false) if i==1 then assert(math.abs(r.pos.X-120)<.01) end end
 assert(r.pos.X>650 and r.pos.X<730 and b.low==false,r.pos.X)
end
do
 local r,b=row("Runner",0,100,0)
 local key=r.ps:GetFullName()
 local s={active=0}
 b.CharacterMovement={MovementMode=1}
 nav.ledge=false nav.wall=false
 function b:GetVelocity()return {X=0,Y=510,Z=0}end
 function b:SetManualCrouching(on)self.low=on end
 function b:K2_AddActorWorldOffset(d,sweep)assert(sweep and d.X==0 and d.Y<=22)r.pos.Y=r.pos.Y+d.Y end
 api.evade(s,r,{r},10.5)
 assert(not s.evasion)
 api.evade(s,r,{r},12)
 assert(s.evasion[key].route and b.low)
 for i=1,21 do api.evasionTick(s,w,12+i*.05,{[key]=r.ps},false) end
 assert(r.pos.Y>400 and r.pos.X==0 and not b.low)
 api.evade(s,r,{r},13)
 assert(not s.evasion[key])
end
do
 roster={}
 local r,b=row("Rush",0,100,0)
 local k=r.ps:GetFullName()
 local s={active=0,history={[r.c:GetFullName()]=r.h}}
 r.h.id="Rush"
 b.CharacterMovement={MovementMode=1}
 function b:GetVelocity()return {X=500,Y=0,Z=0}end
 function b:SetManualCrouching(on)self.low=on end
 function b:K2_AddActorWorldOffset(d,sweep)assert(sweep)r.pos.X=r.pos.X+d.X end
 local prev,n=nil,0
 for i=1,240 do
    local t=i/20
    api.evasionTick(s,w,t,{[k]=r.ps},false)
    if i%5==0 then
        api.travelCheck(s,w,t)
        local j=s.evasion and s.evasion[k]
        if j and j.start==t then
            assert(j.route and (not prev or t-prev>=2.4 and t-prev<3.6))
            prev,n=t,n+1
        end
    end
 end
 assert(n>=3 and n<=5,n)
 local e=row("Threat",1,100,r.pos.X+500)
 function b:GetVelocity()return {X=0,Y=0,Z=0}end
 function b:LaunchCharacter()end
 api.evasionTick(s,w,14,{[k]=r.ps},true)
 local count=0
 for i=1,60 do
    api.evade(s,r,{r,e},20+4*i)
    local j=s.evasion[k]
    if j and j.combat then assert(r.h.routeSlideAt<=20+4*i+2.25) assert(j.x<0 and math.abs(j.y)>.8) count=count+1 end
    api.evasionTick(s,w,21+4*i,{[k]=r.ps},true)
 end
 assert(count>0)
end
assert(api.harderBots)
api.harderBots=false
local disabled={active=1,duels={old={}}}
api.duels(disabled,{blue,red},4)
assert(not disabled.duels)
local bot,body=row("Optional",0,100,0)
body.CharacterMovement={MovementMode=1}
function body:GetVelocity()return {X=500,Y=0,Z=0}end
function body:LaunchCharacter()error("jump when disabled")end
function body:SetManualCrouching()error("crouch when disabled")end
for t=5,60 do api.evade(disabled,bot,{bot,red},t) end
assert(not disabled.evasion and not bot.h.routeSlideAt)
