local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local hold=assert(load(code.."\nreturn holdSprint"))()
function FName(k)return k end
local pc,p={},{}
function pc:IsValid()return true end
function pc:GetFullName()return "Local PlayerController" end
function pc:IsLocalController()return not self.remote end
function pc:K2_GetPawn()return p end
function pc:IsInputKeyDown(key)return self.key==key.KeyName end
function p:IsValid()return true end
function p:GetFullName()return "Vampire_PlayerCharacterBP_C local" end
function p:GetController()return pc end
function p:IsUsingImmersiveSprint()return self.immersive end
function p:CanSprint()return not self.blocked end
local jump=assert(load(code.."\nreturn stickJump"))()
local old=package.loadlib
local state,n,t="up",0,0
package.loadlib=function(file,id)
 assert(id=="RevivalJump")
 return function(a,b,c,d,e)
  assert(a=="rising" and b=="up" and c=="neutral" and d=="other" and e=="offline")
  return state
 end
end
local m={MovementMode=1}
function m:IsValid()return true end
function m:GetFullName()return "Movement" end
p.CharacterMovement=m
function pc:GetWorld()return {GameState={GetServerWorldTimeSeconds=function()return t end}} end
function p:LaunchCharacter(v,xy,z)
 assert(not p.bSprinting)
 assert(v.X==0 and v.Y==0 and math.abs((v.Z^2-360^2*1.5)/(2*(m.expected or 980))-75)<.0001 and xy==false and z==true)
 n=n+1
end
local function move(v,k)
 state=v
 for i=1,k or 1 do t=t+.05 jump.sample(pc) end
end
move("up") move("neutral") move("other") move("up") assert(n==0)
p.bSprinting=true
move("neutral") move("rising",2) move("up",20) assert(n==1)
m.MovementMode=3 move("neutral") move("up") m.MovementMode=1 move("up",8) assert(n==1)
m.expected=1470
m.GravityScale=1.5
move("neutral") move("up") move("neutral") move("up") assert(n==2)
m.expected=750
function m:GetGravityZ() return -750 end
move("neutral",15) move("offline") move("up") assert(n==2)
move("neutral") move("rising",8) move("up") assert(n==2)
pc.remote=true move("neutral") move("up") pc.remote=false move("up") assert(n==2)
move("neutral") move("up") assert(n==3)
package.loadlib=old
print("Jump, neutral rearm, turns, cooldown, airborne, remote and reconnect passed")

function pc:GetInputAnalogKeyState(k) return k.KeyName:match("_Y$") and self.y or 0 end
pc.y=0 move("neutral",12) pc.y=.9 move("neutral") assert(n==4)
pc.y=0 move("neutral",12) pc.key="ValveIndex_Right_Thumbstick_Up" move("neutral") assert(n==5)
print("Index engine axis and digital up fallback passed")
do
    local api=assert(load(code.."\nreturn stickJump"))()
    local plays,stands=0,0
    local sounds={RevivalTakeoff=0,RevivalLanding=0}
    local model="Infiltrator"
    function p:GetFullName()return model.."_PlayerCharacterBP_C local" end
    local assets,map={},{}
    local function asset(id)
        local path="/Game/Audio/"..id.."."..id
        local a={IsValid=function()return true end,GetFullName=function()return "SoundCue "..path end}
        map[path]=a assets[#assets+1]=a
        return a
    end
    local gua=asset("snd_Foley_Crouch_Gua")
    local guastep=asset("Footstep_Walk_Gua")
    asset("Footstep_Land_Inf")
    asset("Footstep_Sprint_Inf")
    local inf=asset("snd_Foley_Crouch_Inf")
    local infstep=asset("snd_footstep_inf")
    local drop=asset("Impact_Inf")
    local observed=asset("snd_Foley_Crouch_Local")
    local component={IsPlaying=function()return true end,Sound=observed,GetOwner=function()return pc end}
    local observing=false
    local expectedTake,expectedLand

    local fn={}
    function fn:ForEachProperty(cb)
        for _,k in ipairs({"Sound","VolumeMultiplier","PitchMultiplier"}) do
            cb({GetFName=function()return {ToString=function()return k end}end})
        end
    end
    pc.ClientPlaySound=setmetatable(fn,{__call=function(_,c,a,v,pitch)
        assert(c==pc and v==1 and pitch==1)
        local key
        if a==(expectedTake or (model=="Guardian" and gua or inf)) then key="RevivalTakeoff"
        elseif a==(expectedLand or (model=="Guardian" and guastep or infstep)) then key="RevivalLanding"
        else plays=plays+1 return end
        sounds[key]=sounds[key]+1
    end})
    package.loadlib=function(path,id)
        assert(id=="RevivalJump")
        return function()return "neutral" end
    end
    function FindAllOf(c)return c=="SoundCue" and assets or c=="AudioComponent" and observing and {component} or {} end
    function StaticFindObject(path) return map[path] end
    assert(not code:find("PlaySound2D",1,true))
    function p:SetManualCrouching(x) assert(x==false) self.bManualCrouch=false end
    function p:UnCrouch() stands=stands+1 self.bIsCrouched=false end
    pc.PlayerCameraManager={GetCameraRotation=function()return {Pitch=-85}end}
    m.MaxAcceleration,m.AirControl,m.AirControlBoostMultiplier=4096,1,2
    m.FallingLateralFriction,m.BrakingDecelerationFalling,m.bUseSeparateBrakingFriction=6,1800,true
    p.bEnableCrouchTracking=true
    jump=api
    pc.key=nil pc.y=0
    function pc:GetInputAnalogKeyState(k)return k.KeyName:match("_Y$") and self.y or 0 end
    local function flick()
        pc.y=0 move("neutral",10)
        pc.y=.95 move("up")
    end
    p.bManualCrouch=true flick()
    p.bIsCrouched=true flick()
    p.CrouchAlpha=.85 flick()
    assert(sounds.RevivalTakeoff==0 and sounds.RevivalLanding==0)
    assert(stands==3 and plays==0 and n==5)
    p.CrouchAlpha=0 flick()
    assert(n==6 and plays==0 and m.AirControl<.4 and not p.bEnableCrouchTracking)
    m.MovementMode=3 flick()
    assert(n==6 and plays==0 and m.FallingLateralFriction==.2)
    m.MovementMode=1 pc.y=0 move("neutral")
    assert(plays==0)
    assert(m.AirControl==1 and m.AirControlBoostMultiplier==2 and p.bEnableCrouchTracking)
    assert(m.FallingLateralFriction==6 and m.BrakingDecelerationFalling==1800 and m.bUseSeparateBrakingFriction)
    flick() jump.reset(p)
    assert(plays==0)
    assert(n==7 and plays==0 and m.AirControl==1 and p.bEnableCrouchTracking)
    for i=1,100 do
        flick()
        m.MovementMode=3 move("neutral",12)
        m.MovementMode=1 move("neutral",2)
        assert(plays==0 and n==7+i and m.AirControl==1 and p.bEnableCrouchTracking)
    end
    package.loadlib=old
    assert(sounds.RevivalTakeoff==102 and sounds.RevivalLanding==101)
    model="Guardian"
    flick() m.MovementMode=3 move("neutral",12) m.MovementMode=1 move("neutral",2)
    assert(sounds.RevivalTakeoff==103 and sounds.RevivalLanding==102 and plays==0)
    model="Bosun"
    flick() m.MovementMode=3 move("neutral",12) m.MovementMode=1 move("neutral",2)
    assert(sounds.RevivalTakeoff==103 and sounds.RevivalLanding==102 and plays==0)
    observing=true p.CrouchAlpha=.8 move("neutral",3)
    observing=false p.CrouchAlpha=0
    expectedTake,expectedLand=observed,drop
    p.LandingSoundCue=drop
    local height=0
    function p:K2_GetActorLocation()return {X=0,Y=0,Z=height} end
    flick() m.MovementMode=3 move("neutral",12) m.MovementMode=1 move("neutral",2)
    assert(sounds.RevivalTakeoff==104 and sounds.RevivalLanding==103 and plays==0)
    flick() m.MovementMode=3 move("neutral",12) height=-105 m.MovementMode=1 move("neutral",2)
    assert(sounds.RevivalTakeoff==105 and sounds.RevivalLanding==103 and plays==0)
    print("Reported signature, specialist switches, observed crouch, native landing and high drop passed")
end
