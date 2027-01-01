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
local slide=assert(load(code.."\nreturn crouchSlide"))()
local now,ground,speed,count,manual=0,true,500,0,false
local m={}
function m:IsValid()return true end
function m:GetFullName()return "CharacterMovement /test" end
function StaticFindObject(path) if path=="/test" then return m end end
function m:IsMovingOnGround()return ground end
local pos,wall,added=0,false,0
function p:K2_GetActorLocation()return {X=pos,Y=0,Z=10} end
function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
    assert(sweep and not teleport and d.X>0 and d.X<=56 and d.Y==0 and d.Z==0)
    count=count+1
    if wall then hit.bBlockingHit=true return end
    pos=pos+d.X
    added=added+d.X
end
p.CharacterMovement=m
function pc:GetWorld()return {GameState={GetServerWorldTimeSeconds=function()return now end}} end
function p:GetVelocity()return {X=speed,Y=0,Z=0} end
local match,lobby=nil,{}
local function step(alpha,sprint,n)
    p.CrouchAlpha,p.bSprinting,p.bManualCrouch=alpha,sprint,manual
    for i=1,n or 1 do now=now+.05 pos=pos+speed*.05 slide.sample(pc,match,lobby) end
end
step(0,false) step(1,false) assert(count==0)
speed=609 step(0,true) speed=151 step(1,false)
local start=pos
for i=1,72 do now=now+1/120 pos=pos+speed/120 slide.sample(pc,match,lobby) end
assert(added>270 and pos-start>360 and slide.active())
print("Simulated crouch, cm added",added,"total over 600ms",pos-start)
step(1,false,18) assert(not slide.active())
local n=count
step(1,false,30) assert(count==n)
speed=610 step(0,true) step(.54,true) speed=1400 step(1,false) assert(count==n)
speed=160 step(1,false) assert(count==n+1)
n=count
step(0,false) step(.8,false,30) assert(count==n)
match,lobby={motionEnabled=true},nil
speed=630 step(0,true) manual=true speed=150 step(0,false,2) assert(count==n+1)
manual=false n=count
ground=false step(.8,false) ground=true step(.9,true,35) assert(count==n)
step(0,true) speed=0 step(.7,true,3) assert(count==n)
speed=600 step(0,true) wall=true speed=160 step(1,false,10) assert(count==n+1)
wall=false n=count
speed=600 step(0,true) speed=160 step(.8,false,4) assert(count==n)
pc.remote=true step(0,true,30) step(.8,true,2) assert(count==n)
pc.remote=false speed=630 step(0,true) p.bIsDead=true step(.8,true,2) assert(count==n)
p.bIsDead=false match,lobby=nil,{travel=true}
step(0,true,30) step(.8,true,2) assert(count==n)
lobby.travel=false
m.IsMovingOnGround=nil m.MovementMode=1
step(0,true) speed=160 step(.8,false,2) assert(count==n+1)
print("Lobby, match, travel, obstruction, ground fallback and sprint slide tests passed")


for _,hz in ipairs({75,90,120,144}) do
    slide.reset()
    speed=630 step(0,true) speed=160 step(1,false)
    local before=added
    local peak,late,elapsed=0,0,0
    for i=1,2*hz do
        if not slide.active() then break end
        local prev=pos
        now=now+1/hz pos=pos+speed/hz slide.sample(pc,match,lobby)
        elapsed=i/hz
        local velocity=(pos-prev)*hz
        if elapsed<.14 then peak=math.max(peak,velocity) end
        if elapsed>.30 then late=math.max(late,velocity) end
    end
    print("Dive",hz,added-before,peak,late,elapsed)
    assert(peak>2519 and peak<=2521 and late<605 and elapsed>=1 and elapsed<1.02)
    assert(not slide.active() and added-before>500 and added-before<800)
end
local file=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=file:read("*a") file:close()
assert(select(2,src:gsub("LoopAsync%(",""))==1)
local timer,frame,regular,fast=nil,nil,0,0
function LoopAsync(ms,fn) assert(ms==10 and not timer) timer=fn end
function ExecuteInGameThread(fn) assert(not frame) frame=fn end
local active=false
local function dispatch(main,only)
    if only then fast=fast+1 else regular=regular+1 end
end
assert(load([[local queued,generation,waiting,step=false,0,0,0
local skipPolls,sprintWorld,dispatch,crouchSlide=0,true,...
]]..src:match('local interval=crouchSlide.active.*$')))(dispatch,{active=function()return active end})
for cycle=1,100 do
    active=cycle%2==1
    for j=1,60 do
        timer()
        if frame then local cb=frame frame=nil cb() end
    end
end
assert(regular==1200 and fast==2400)
active=true timer()
local saved=frame
for j=1,12 do timer() assert(frame==saved) end
print("Single queue, 50 slide cycles, no duplicate pending callback passed")

local z,grade,stopAtWall=0,0,false
function p:K2_GetActorLocation()return {X=pos,Y=0,Z=z} end
function m:GetWalkableFloorZ()return .71 end
local function normal(g)
    local nz=1/math.sqrt(1+g*g)
    return {X=-g*nz,Y=0,Z=nz}
end
function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
    assert(sweep and not teleport and d.X>0 and d.X<=56 and d.Y==0)
    if stopAtWall and d.Z>0 then
        hit.bBlockingHit=true hit.ImpactNormal={X=-1,Y=0,Z=0} return
    end
    if d.Z<grade*d.X-1e-6 then
        hit.bBlockingHit=true hit.ImpactNormal=normal(grade)
        -- Already on the ramp, so contact occurs immediately.
    else
        pos=pos+d.X z=z+d.Z
    end
end
local function start(g)
    slide.reset() z=0 grade=g stopAtWall=false
    m.CurrentFloor={bWalkableFloor=true,HitResult={ImpactNormal=normal(g)}}
    speed=630 step(0,true) speed=160 step(1,false)
end
local function tick()
    now=now+.01 pos=pos+1.6 z=z+1.6*grade
    slide.sample(pc,match,lobby)
end
for _,g in ipairs({.15,.5,.9,-.5}) do
    start(g)
    for i=1,60 do
        local x0,z0=pos,z
        tick()
        assert(slide.active() and math.abs(z-z0-(pos-x0)*g)<1e-5)
    end
    for i=1,42 do tick() end
    assert(not slide.active())
end
start(.5) tick() grade=0 local crest=z tick() assert(z==crest and slide.active())
start(2) tick() assert(not slide.active())
start(.5) stopAtWall=true tick() assert(not slide.active())
start(.5) tick() grade=0 m.MovementMode=3 tick() assert(slide.active())
print("Ramps, crest, steep face, wall and ledge passed")
m.MovementMode=1
m.bCanWalkOffLedges=true
m.bCanWalkOffLedgesWhenCrouching=false
function p:LaunchCharacter()error("unexpected launch") end
m.MaxAcceleration=2048
m.AirControl,m.AirControlBoostMultiplier,m.FallingLateralFriction=1,2,0
m.BrakingDecelerationFalling,m.bUseSeparateBrakingFriction=0,true
start(0)
assert(m.bCanWalkOffLedgesWhenCrouching)
for i=1,6 do tick() end
m.MovementMode=3
tick() tick()
assert(slide.active() and m.AirControl==1450/2048 and not m.bCanWalkOffLedgesWhenCrouching and m.bCanWalkOffLedges)
assert(m.AirControlBoostMultiplier==1 and m.FallingLateralFriction==.2 and m.BrakingDecelerationFalling==80 and not m.bUseSeparateBrakingFriction)
m.MovementMode=1 tick()
assert(m.AirControl==1 and m.AirControlBoostMultiplier==2 and m.FallingLateralFriction==0 and m.BrakingDecelerationFalling==0 and m.bUseSeparateBrakingFriction)
start(0) step(0,false)
assert(not m.bCanWalkOffLedgesWhenCrouching)
start(2) tick()
assert(not m.bCanWalkOffLedgesWhenCrouching)
print("Ledge momentum, native gravity, no launch and flag restoration passed")

-- Reproduce the recorded 5.30 of 24.3 cm ramp contact, and a raised edge.
local surface,baseX,baseZ
function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
    assert(sweep and not teleport and d.Y==0)
    if d.X==0 then
        assert(math.abs(d.Z)<=15)
        z=math.max(baseZ,z+d.Z)
    elseif surface=="ramp" and d.Z==0 then
        local nz=.93908143043518
        hit.ImpactNormal={X=-math.sqrt(1-nz*nz),Y=0,Z=nz}
        hit.bStartPenetrating=1
        pos=pos+d.X*5.30/24.3
    elseif surface~="ramp" and z-baseZ<surface then
        hit.bBlockingHit=true hit.ImpactNormal={X=-1,Y=0,Z=0}
        pos=math.min(pos+d.X,baseX+2)
    else
        pos=pos+d.X z=z+d.Z
    end
end
for _,case in ipairs({"ramp",10,100}) do
    start(0) surface=case baseZ=z baseX=pos+1.6
    tick()
    if case=="ramp" then assert(slide.active() and z>0 and pos>baseX+5)
    elseif case==10 then
        assert(slide.active() and pos>baseX+5 and z==baseZ)
        surface=0
        for i=1,5 do tick() end
        m.MovementMode=3 tick() assert(slide.active() and m.AirControl==1450/2048)
        m.MovementMode=1
    else assert(not slide.active() and pos<=baseX+2 and z==baseZ) end
end
print("Partial ramp, rim to fall, tall wall passed")
m.MovementMode=1 surface=0 tick()
for _,hz in ipairs({75,90,120,144}) do
    local function distance(edge)
        start(0)
        local origin=pos
        for i=1,hz+1 do
            if i/hz>=edge then m.MovementMode=3 p.CrouchAlpha=0 end
            now=now+1/hz pos=pos+speed/hz
            slide.sample(pc,match,lobby)
        end
        assert(not slide.active())
        if edge<1 then assert(m.AirControl==1450/2048) end
        local d=pos-origin
        m.MovementMode=1 tick() assert(m.AirControl==1)
        return d
    end
    local flat=distance(2)
    for _,edge in ipairs({.053,.093,.25,.5}) do
        local d=distance(edge)
        print("Distance",hz,edge,flat,d)
        assert(math.abs(flat-d)<.01)
    end
end
