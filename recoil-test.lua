-- Lua 5.4, run in the extracted source folder. Simulated objects only.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=f:read("*a");f:close()
local code=assert(src:match('^(.-)log%("Loaded v0%.72%.'))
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
