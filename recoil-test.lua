-- Lua 5.4, run in the extracted source folder. Simulated objects only.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=f:read("*a");f:close()
local code=assert(src:match('^(.-)log%("Loaded v1%.54%.'))
local sample,held,poll=assert(load(code.."\nreturn shotSample,heldShots,recoilPoll"))()
function FString(x) return x end
local function obj(n)
 return {GetFullName=function() return n end, IsValid=function() return true end}
end
local function gun(n)
 local g=obj(n.."BP_C test")
 g.clip=22
 function g:GetAmmoInClip()return self.clip end
 return g
end
local output={}
local lib=obj("request")
function lib:IsDeviceConnected(p) return p==201 end
function lib:SubmitBytes(key,pos,b,ms)
 assert(#b==20 and pos==201)
 output[#output+1]={key=key,b=b,ms=ms}
end
function StaticFindObject(path) if path:find("Bhaptics") then return lib end end
local cases={Pistol="pistol",HandCannon="cannon",SubmachineGun="smg",AssaultRifle="rifle",BraveHammer="machine",Shotgun="shotgun",SniperRifle="sniper",WorLad="launcher",Bow="bow",Crossbow="crossbow",Beam="beam",Plasma="energy",Unknown="standard"}
local specs={"Evander","Salters","Chi","Calima","Bosun","Thal","ARC-L6","VOD","Imperia"}
local signatures={}
local tested=0
for n,kind in pairs(cases) do
 for _,spec in ipairs(specs) do
  local rec={hands={},specialist=spec}
  local g=gun(n)
  local before=#output
  sample(rec,g,"R",0,lib)
  assert(#output==before and rec.hands.R.kind==kind,n)
  g.clip=21
  sample(rec,g,"R",.04,lib)
  assert(#output==before+1)
  local pulse=output[#output]
  assert(pulse.key=="RevivalShotR" and pulse.b[4]>pulse.b[1])
  local key=pulse.ms..table.concat(pulse.b,",")
  assert(not signatures[key] or signatures[key]==kind)
  signatures[key]=kind
  tested=tested+1
 end
end
local p=obj("test_PlayerCharacterBP_C")
local a,b=gun("SMG"),gun("Pistol")
function p:GetWeaponInAttachSlot(k) if k==1 then return a else return b end end
function p:GetSelectedWeapon()return a end
local h={hands={},specialist="sim"}
output={}
held(h,p,0,lib)
a.clip=21;b.clip=21
held(h,p,.08,lib)
assert(#output==2 and output[2].b[1]>output[2].b[4])
a.clip=22;b.clip=0
held(h,p,.16,lib)
b.bSimulatingWeaponFire=true
held(h,p,.24,lib)
assert(#output==2)
a=gun("Shotgun")
held(h,p,.32,lib)
assert(#output==2)
a.clip=21
held(h,p,.4,lib)
held(h,p,.52,lib)
assert(#output==4 and output[4].b[4]<output[3].b[4])
local pc=obj("player")
local gs=obj("game")
gs.MatchState={ToString=function()return "InProgress" end}
function gs:GetServerWorldTimeSeconds()return 10 end
function pc:GetWorld() return {GameState=gs} end
function pc:IsLocalController() return self.localPlayer end
function pc:K2_GetPawn() return p end
function p:GetController() return pc end
function FindFirstOf()return pc end
function FindAllOf()return {} end
local s={time=10,shotPlayer="player",weaponOwner=p:GetFullName()}
poll(s)
assert(not s.shots)
pc.localPlayer=true
poll(s)
assert(s.shots)
pc.localPlayer=false
a.clip=20
poll(s)
assert(not s.shots and #output==4)
local g=gun("beam")
g.bSimulatingWeaponFire=true
sample(h,g,"R",1,lib)
for j=1,25 do sample(h,g,"R",1+j*.04,lib) end
assert(#output>=11 and #output<=14)
print("Passed "..tested.." synthetic combinations, mirrored dual wield, reload, dry fire, swap, tail, nonlocal controller and beam")
local n=#output
local fixed=gun("Shotgun")
local rec={hands={},specialist="Infiltrator"}
sample(rec,fixed,"R",5,lib)
fixed.bSimulatingWeaponFire=true
sample(rec,fixed,"R",5.04,lib)
assert(#output==n+1)
print("Unchanged clip match recoil passed")
local fx,hit,fire=assert(load(code.."\nreturn cameraFX,impact,shotSample"))()
local r={hands={},specialist="Hunter",noVest=true}
fx.shot(r,"launcher") assert(not r.kick)
fx.enabled=true
local mag=gun("SniperRifle")
fire(r,mag,"R",1,nil) assert(not r.kick)
mag.clip=21 fire(r,mag,"R",1.1,nil)
local heavy=r.kick r.kick=nil fx.shot(r,"smg") assert(heavy==.78 and r.kick==.15)
function p:GetHealth()return self.hp end
p.hp=100 hit.poll(r,p,pc,1,nil)
p.hp=60 hit.poll(r,p,pc,1.2,nil) assert(math.abs(r.kick-1.45)<.0001)
local ac=obj("AudioComponent smoke")
ac.Sound=obj("SoundCue /Game/Bomb.Explosion_Cue")
ac.bAllowSpatialization=true
function ac:IsPlaying()return true end
function ac:K2_GetComponentLocation()return {X=160,Y=0,Z=0} end
function p:K2_GetActorLocation()return {X=0,Y=0,Z=0} end
function FindAllOf()return {ac} end
fx.blast(r,p,1.2) assert(r.kick==2.25)
local template=obj("template")
template.OscillationDuration=0 template.OscillationBlendInTime=0 template.OscillationBlendOutTime=0
local function axes()return {X={Amplitude=0,Frequency=0,InitialOffset=0},Z={Amplitude=0,Frequency=0,InitialOffset=0}} end
template.LocOscillation=axes()
local live=obj("shake")
live.LocOscillation=axes()
live.OscillatorTimeRemaining=0
function StaticFindObject(path)return path:find("Default__") and template or obj("class") end
local calls=0
pc.PlayerCameraManager={StartCameraShake=function(_,cls,level)
 calls=calls+1 assert(template.OscillationDuration==.145 and level==2.25)
 return live end}
fx.flush(r,pc,1.2) assert(calls==1 and r.shakeOK and template.OscillationDuration==0)
assert(live.OscillatorTimeRemaining==.145 and live.LocOscillation.X.Amplitude==-10.8 and live.LocOscillation.Z.Amplitude==5.7 and template.LocOscillation.X.Amplitude==0)
fx.queue(r,.6) fx.flush(r,pc,1.25) assert(calls==1)
fx.blast(r,p,1.4) assert(not r.kick)
pc.PlayerCameraManager.StartCameraShake=function()error("failed start")end
fx.shot(r,"rifle") fx.flush(r,pc,2) assert(not r.shakeOK and template.LocOscillation.X.Amplitude==0)
local scans=0
function FindAllOf()scans=scans+1 return {ac}end
local lobby={lobby=true}
ac.Sound=obj("SoundCue /Game/x.snd_grenade_roll_impact_cc")
for j=0,19 do fx.blast(lobby,p,10+j*.05) end
assert(not lobby.kick and scans==4)
fx.sliding=true fx.blast(lobby,p,11) assert(scans==4)
fx.sliding=false
ac.Sound=obj("SoundCue /Game/x.prof5_gren_explosion_cue")
lobby.nextKick=11.12
fx.blast(lobby,p,11.01)
assert(not lobby.kick and lobby.pendingBlast==2.25)
fx.blast(lobby,p,11.13)
assert(lobby.kick==2.25 and not lobby.pendingBlast)
