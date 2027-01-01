-- Run from the source root with Lua 5.4.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=f:read("*a") f:close()
local hit,shot=assert(load(src:match('^(.-)log%("Loaded v1%.54%.').."\nreturn impact,shotSample"))()
local function obj(id)
 return {GetFullName=function()return id end,IsValid=function()return true end}
end
local p,pc,attacker,lib=obj("player"),obj("pc"),obj("enemy"),obj("lib")
local output,stop={},{}
local function reset()output={} stop={} end
function FString(x)return x end
function lib:SubmitBytes(k,pos,b,ms)
 assert(#b==20 and (pos==201 or pos==202))
 for _,n in ipairs(b)do assert(n>=0 and n<=100)end
 output[#output+1]={key=k,pos=pos,b=b,ms=ms}
end
function lib:TurnOffRegisteredFeedback(k)stop[k]=true end
local yaw,hp,armor=0,100,50
function p:K2_GetActorLocation()return {X=500,Y=500,Z=0}end
function p:K2_GetActorRotation()return {Yaw=yaw}end
function p:GetHealth()return hp end
function p:GetMaxHealth()return 100 end
function p:GetCurrentArmor()return armor end
function attacker:K2_GetActorLocation()return {X=600,Y=500,Z=0}end
local data={DamageTime=0,DamageAmount=12}
p.LastReceivedDamage=data
p.LastReceivedDamage_Weak={InstigatorPawn=attacker}
local rec={hands={},specialist="Test"}
local function poll(t)hit.poll(rec,p,pc,t,lib)end
local g=obj("Shotgun_WeaponBP_C test")
g.clip=8
function g:GetAmmoInClip()return self.clip end
local function fire(t)shot(rec,g,"R",t,lib)end
poll(1);fire(1);g.clip=7;fire(1.05)
assert(#output==1 and output[1].key=="RevivalShotR")
reset()
hp=88;data.DamageTime=1.1
poll(1.1)
assert(stop.RevivalShotL and stop.RevivalShotR and #output==1)
assert(output[1].pos==201 and output[1].b[10]==100 and output[1].b[11]==100)
g.clip=6;fire(1.15);fire(1.25);poll(1.30);fire(1.41)
assert(#output==1,"shot or delayed decay during hit")
g.clip=5;fire(1.5)
assert(#output==2 and output[2].key=="RevivalShotR")
reset()
yaw=90;armor=45;data.DamageTime=1.55;poll(1.55)
assert(#output==2 and output[1].b[9]==100 and output[2].b[9]==100)
reset()
yaw=180;data.DamageTime=1.65;poll(1.65)
assert(#output==1 and output[1].pos==202)
reset()
p.LastReceivedDamage_Weak=nil
data.HitDirection={X=0,Y=-1};yaw=0;data.DamageTime=1.75;poll(1.75)
assert(#output==2 and output[1].b[12]==100 and output[2].b[12]==100)
reset()
hp=100;poll(1.85);poll(1.95);assert(#output==0)
hp=96;poll(2.05)
assert(#output==2 and output[1].b[9]==output[1].b[12])
reset()
rec={hands={}};poll(2.15);assert(#output==0)
for angle=0,359 do
 local _,a=hit.panel(angle,false,100)
 local _,b=hit.panel(angle,true,100)
 assert(math.max(a,b)==100,angle)
end
local binds={}
Key={F7=7,F8=8,F10=10}
function RegisterKeyBind(k,fn)binds[k]=fn end
hit.bind()
rec={hands={},lobby=true}
binds[7]()
for i=0,3 do poll(3+.75*i) end
assert(#output==6 and output[1].pos==201 and output[4].pos==202)
binds[8]();binds[10]()
assert(hit.panel(90,false,100)[9]==100 and hit.panel(90,true,100)[9]==100)
print("360 angles, facing rotation, simultaneous shooting, armor, recovery, respawn, calibration passed")
local hit2,fx=assert(load(src:match('^(.-)log%("Loaded v1%.54%.').."\nreturn impact,cameraFX"))()
fx.enabled=true
rec={hands={}}
local function check(t)hit2.poll(rec,p,pc,t,lib)end
reset()
hp=92 check(10)
hp=110
for i=1,5 do check(10+i*.05) end
local seen={}
assert(#output==10)
for _,v in ipairs(output) do
 assert(v.ms==50 and v.key:find("RevivalHeal"))
 for i,n in ipairs(v.b)do
  if n>0 then
   local k=v.pos*100+i
   assert(not seen[k])
   seen[k]=true
  end
 end
end
for i=1,20 do assert(seen[20100+i] and seen[20200+i]) end
reset()
for i=1,10 do hp=110-i check(10.3+i*.05) end
assert(#output==0 and not rec.kick)
hp=125 check(10.9)
reset()
hp=118 data.DamageTime=11 check(11)
assert(#output>0 and rec.kick and stop.RevivalHeal1 and stop.RevivalHeal2)
reset()
rec={hands={},noVest=true}
check(12) hp=112 check(12.1)
assert(not rec.kick and #output==0)
