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
local stops=0
function p:EndSprint()stops=stops+1 end
function p:OnRep_Sprinting()end
for _,device in ipairs({"ValveIndex","OculusTouch","MixedReality","Cosmos"})do
    p.bSprinting=false
    pc.key=device.."_Left_Thumbstick_Touch"
    hold.sample(pc)
    assert(not p.bSprinting)
    pc.key=device.."_Left_Thumbstick_Click"
    p.bSprinting=true
    hold.sample(pc)
    assert(hold.active() and p.bSprinting)
    p.bSprinting=false
    p.blocked=true
    hold.sample(pc)
    assert(not p.bSprinting)
    p.blocked=false
    hold.sample(pc)
    assert(p.bSprinting)
    pc.key=nil
    hold.sample(pc)
    assert(not hold.active() and not p.bSprinting)
    hold.sample(pc)
end
assert(stops==4)
pc.key="ValveIndex_Left_Thumbstick_Click"
p.immersive=true
hold.sample(pc)
assert(not p.bSprinting)
p.immersive=false
pc.remote=true
hold.sample(pc)
assert(not p.bSprinting)
pc.remote=false
pc.key="ValveIndex_Right_Thumbstick_Click"
hold.sample(pc)
assert(not p.bSprinting)
print("Local hold, release, touch, immersive, remote and sprint restriction tests passed")
for _,mode in ipairs({"mapped","unavailable","time","engineKey"}) do
    local key="ValveIndex_Left_Thumbstick_Click"
    local function binding(act,id)
        return {ActionName=act,Key={KeyName=id,engine=true}}
    end
    local rows={binding("Sprint",key),binding("Sprint","LeftShift"),binding("Jump","ValveIndex_Right_Thumbstick_Click")}
    local settings={ActionMappings={}}
    function settings:IsValid()return true end
    function settings:GetFullName()return "InputSettings Default" end
    function settings.ActionMappings:ForEach(fn)
        for i,item in ipairs(rows) do fn(i,{get=function()return item end}) end
    end
    function settings:AddActionMapping(m,rebuild)
        assert(rebuild and m.ActionName=="SprintHold" and m.Key.KeyName==key)
        if mode~="unavailable" then rows[#rows+1]=binding(m.ActionName,m.Key.KeyName) end
    end
    function settings:RemoveActionMapping(m,rebuild)
        assert(mode~="unavailable" and rebuild and m.ActionName=="Sprint" and m.Key.KeyName==key)
        table.remove(rows,1)
    end
    function StaticFindObject(path)
        if path=="/Script/Engine.Default__InputSettings" then return settings end
    end
    local h=assert(load(code.."\nreturn holdSprint"))()
    function pc:IsInputKeyDown(k)
        if mode=="engineKey" and not k.engine then error("unsupported key table") end
        return mode~="time" and k.KeyName==self.key
    end
    function pc:GetInputKeyTimeDown(k)
        return mode=="time" and k.KeyName==self.key and .23 or 0
    end
    pc.key=key
    p.bSprinting=false
    h.sample(pc)
    assert(h.active() and p.bSprinting)
    assert(#rows==3)
    if mode=="unavailable" then assert(rows[1].ActionName=="Sprint")
    else assert(rows[1].Key.KeyName=="LeftShift" and rows[2].ActionName=="Jump" and rows[3].ActionName=="SprintHold") end
    pc.key=nil
    h.sample(pc)
    assert(not h.active() and not p.bSprinting)
    p.bSprinting=true
    h.sample(pc)
    assert(not p.bSprinting)
end
print("SprintHold mapping, failed binding retention, held time, engine keys and delayed toggle passed")
do
    local original=package.loadlib
    local state="offline"
    package.loadlib=function(path,symbol)
        assert(path:match("RevivalStick.dll$") and symbol=="RevivalLeft")
        return function(a,b,c,d,e)
            assert(a=="stick" and b=="action" and c=="stick-up" and d=="action-up" and e=="offline")
            return state
        end
    end
    local key="ValveIndex_Left_Thumbstick_Click"
    local rows={LeftStickClick=key}
    local settings={ActionMappings={}}
    function settings:IsValid()return true end
    function settings:GetFullName()return "InputSettings Default" end
    function settings.ActionMappings:ForEach(fn)
        for a,k in pairs(rows) do fn(1,{get=function()return {ActionName=a,Key={KeyName=k}} end}) end
    end
    function settings:AddActionMapping(m,r) assert(r) rows[m.ActionName]=m.Key.KeyName end
    function settings:RemoveActionMapping(m,r) assert(r and rows.RevivalTrackedRun and rows.LeftStickClick) rows[m.ActionName]=nil end
    function StaticFindObject(path) if path:find("InputSettings") then return settings end end
    local h=assert(load(code.."\nreturn holdSprint"))()
    pc.key=nil
    p.bSprinting=false
    local starts=0
    function p:OnRep_Sprinting() if self.bSprinting then starts=starts+1 end end
    local function poll(v,n)
        state=v
        for i=1,n do h.sample(pc) end
    end
    p.bSprinting=true
    poll("action",8)
    local before=stops
    for _,n in ipairs({2,1,2,1,3}) do
        poll("action-up",n)
        poll("action",4)
        assert(h.active() and p.bSprinting and stops==before and starts==0)
    end
    poll("action-up",4)
    assert(not h.active() and not p.bSprinting and stops==before+1)
    p.blocked=true
    poll("action",5)
    assert(not p.bSprinting)
    p.blocked=false
    poll("action",3)
    assert(rows.RevivalTrackedRun==key and not rows.SprintHold and not rows.LeftStickClick)
    poll("action",40)
    assert(starts==0 and not p.bSprinting)
    p.bSprinting=true
    poll("offline",1)
    assert(not h.active() and not p.bSprinting)
    p.bSprinting=true
    poll("stick",3)
    poll("action",4)
    assert(not p.bSprinting)
    p.immersive=true
    poll("action",1)
    assert(rows.LeftStickClick==key and not rows.RevivalTrackedRun)
    p.immersive=false
    poll("action",1)
    assert(rows.RevivalTrackedRun==key and not rows.SprintHold and not rows.LeftStickClick)
    package.loadlib=original
    print("SteamVR action, physical stick priority, release and disconnect passed")
end
do
    local clock=10
    function pc:GetWorld()return {GameState={GetServerWorldTimeSeconds=function()return clock end}} end
    p.CharacterMovement={MovementMode=3}
    pc.remote,p.immersive,p.bSprinting=false,false,true
    pc.key="ValveIndex_Left_Thumbstick_Click"
    local pair=assert(load(code.."\nreturn {holdSprint,stickJump}"))()
    local function sample(t,mode)
        clock=t
        p.CharacterMovement.MovementMode=mode
        pair[1].sample(pc)
    end
    sample(10,3)
    sample(10.14,3)
    assert(p.bSprinting)
    sample(10.145,1)
    sample(10.2,3)
    sample(10.349,3)
    assert(p.bSprinting)
    sample(10.35,3)
    assert(not p.bSprinting)
    p.bSprinting=true
    sample(10.45,3)
    assert(not p.bSprinting)
    sample(10.5,1)
    assert(not pair[2].blockSprint(pc,p))
end

do
 local arms=assert(load(code.."\nreturn sprintArms"))()
 local a={SprintLeftArmBlend=.75,SprintRightArmBlend=.5,SprintArmsBlend=1,bStandardSprinting=true,bSprinting=true,HandBlendMode=1}
 local c={IsValid=function()return true end,GetFullName=function()return "LocalPC"end}
 local b={IsValid=c.IsValid,GetFullName=function()return "PlayerCharacter_C"end,bSprinting=true,MeshFirstPerson={GetAnimInstance=function()return a end}}
 a.IsValid=c.IsValid
 function a:GetFullName()return "FPAnim_C player"end
 function c:IsLocalController()return not self.remote end
 function c:K2_GetPawn()return b end
 function b:GetController()return c end
 function b:IsUsingImmersiveSprint()return self.immersive end
 function b:IsStandardSprinting()return self.bSprinting end
 arms.sample(c)
 assert(arms.active and a.SprintLeftArmBlend==0 and a.SprintRightArmBlend==0 and a.SprintArmsBlend==0)
 assert(not a.bStandardSprinting and not a.bSprinting and b.bSprinting and a.HandBlendMode==0)
 a.HandBlendMode=2
 b.IsStandardSprinting=nil b.immersive=false
 for _,v in ipairs({{b,"immersive"},{c,"remote"},{b,"bIsDead"}}) do
    a.SprintArmsBlend=1 v[1][v[2]]=true arms.sample(c)
    assert(not arms.active and a.SprintArmsBlend==1)
    v[1][v[2]]=false
 end
 b.bSprinting=false arms.sample(c) assert(not arms.active and a.SprintArmsBlend==1)
 b.bSprinting=true arms.sample(c) assert(a.SprintArmsBlend==0 and a.HandBlendMode==2)
end
do
 local old=package.loadlib
 local input,axis,clock="stick","neutral",10
 package.loadlib=function(_,id)return function()if id=="RevivalJump" then return axis end return input end end
 local controls=assert(load(code.."\nreturn {holdSprint,stickJump}"))()
 local h,j=controls[1],controls[2]
 local m={MovementMode=1}
 function m:IsValid()return true end
 function m:GetFullName()return "Movement"end
 p.CharacterMovement=m
 function pc:GetWorld()return {GameState={GetServerWorldTimeSeconds=function()return clock end}}end
 function p:LaunchCharacter()assert(not self.bSprinting) m.MovementMode=3 end
 p.bSprinting=true p.blocked=false
 local function tick()clock=clock+.05 h.sample(pc) j.sample(pc) end
 tick() axis="rising" tick() axis="up" tick()
 assert(m.MovementMode==3 and not p.bSprinting)
 axis="neutral" tick() tick() assert(not p.bSprinting)
 m.MovementMode=1 tick() assert(p.bSprinting)
 p.bManualCrouch=true p.bSprinting=false tick() tick() assert(not p.bSprinting)
 p.bManualCrouch=false p.blocked=true tick() assert(not p.bSprinting)
 p.blocked=false tick() assert(p.bSprinting)
 m.MovementMode=3 for i=1,6 do tick()end assert(not p.bSprinting)
 m.MovementMode=1 tick() assert(p.bSprinting)
 p.bIsCrouched=true p.bSprinting=false tick() input="stick-up"
 for i=1,5 do tick() end
 p.bIsCrouched=false tick() assert(not p.bSprinting)
 package.loadlib=old
end
-- Simulate the Index action remaining down even though the game clears
-- bSprinting after every frame, including a brief post-landing restriction.
do
 local original=package.loadlib
 local input,axis,time,x="action","neutral",1,0
 package.loadlib=function(_,id)return function()if id=="RevivalJump" then return axis end return input end end
 local api=assert(load(code.."\nreturn {holdSprint,stickJump,trackedRun}"))()
 local h,j,r=table.unpack(api)
 local m=p.CharacterMovement
 m.MovementMode=1
 p.bSprinting=true p.bIsCrouched=false p.blocked=false
 function pc:GetWorld()return {GameState={GetServerWorldTimeSeconds=function()return time end}}end
 function p:GetVelocity()return {X=310,Y=0,Z=0}end
 function p:K2_GetActorLocation()return {X=x,Y=0,Z=0}end
 function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
    assert(sweep and not teleport and d.X<=12 and d.Y==0 and d.Z==0)
    if not self.wall then x=x+d.X end
 end
 local function run(n)
    local before=x
    for i=1,n do
        time=time+.01
        if i%5==1 then h.sample(pc) j.sample(pc) else r.step(pc) end
        assert(not p.bSprinting)
    end
    return x-before
 end
 assert(run(50)>150)
 p.bManualCrouch=true assert(run(50)==0)
 p.bManualCrouch=false assert(run(50)>150)
 local launches=0
 m.MaxWalkSpeed=330
 function p:LaunchCharacter(v,xy,z)
    assert(not xy and z and math.abs(v.X-330)<.01 and v.Y==0 and v.Z>584 and v.Z<585)
    launches=launches+1
    m.MovementMode=3
 end
 axis="rising" run(5) axis="up" run(5) axis="neutral"
 assert(launches==1 and m.MaxWalkSpeed==640)
 assert(m.MovementMode==3 and run(50)==0)
 m.MovementMode=1 p.blocked=true assert(run(20)==0 and launches==1 and m.MaxWalkSpeed==330)
 p.blocked=false assert(run(50)>150)
 local ledges=0
 function p:LaunchCharacter(v,xy,z)
    assert(not xy and not z and v.Z==0 and math.abs(v.X-330)<.01)
    ledges=ledges+1
 end
 m.MovementMode=3 time=time+.01 h.quickPress(pc)
 assert(run(30)==0 and ledges==1 and m.MaxWalkSpeed==640)
 m.MovementMode=1 assert(run(25)>0 and m.MaxWalkSpeed==330)
 m.MovementMode=3 assert(run(30)==0 and ledges==2)
 m.MovementMode=1 assert(run(25)>0 and m.MaxWalkSpeed==330)
 p.wall=true assert(run(20)==0) p.wall=false
 m.MovementMode=3 assert(run(40)==0) m.MovementMode=1 assert(run(50)>150)
 p.bManualCrouch=true input="action-up" run(30)
 p.bManualCrouch=false assert(run(30)==0)
 local before=x
 input="action" time=time+.01 h.quickPress(pc)
 assert(math.abs(x-before-330/120)<.001 and not p.bSprinting and h.active())
 h.quickPress(pc) assert(x<before+4)
 local stands=0
 function p:SetManualCrouching(on)self.bManualCrouch=on end
 function p:UnCrouch(sim)assert(not sim) self.bIsCrouched=false stands=stands+1 end
 p.bManualCrouch=true p.bIsCrouched=true
 run(15) assert(stands==0)
 input="action-up" h.quickPress(pc)
 input="action" h.quickPress(pc) assert(stands==0)
 input="action-up" for i=1,4 do h.quickPress(pc) end
 input="action" h.quickPress(pc)
 assert(stands==1 and not p.bManualCrouch and not p.bIsCrouched)
 assert(run(20)>50 and stands==1)
 p.bManualCrouch=true run(10)
 input="action-up" run(30) assert(stands==1)
 input="action" run(15) assert(stands==2 and not p.bManualCrouch)
 local slots={}
 function p:GetWeaponInAttachSlot(slot)return slots[slot]end
 for _,slot in ipairs({1,4}) do
    local g={ammo=8}
    function g:IsValid()return true end
    function g:GetFullName()return "Pistol_C test"..slot end
    function g:GetAmmoInClip()return self.ammo end
    slots[slot]=g
    assert(run(10)>0)
    g.bSimulatingWeaponFire=true
    local start=x
    h.quickPress(pc)
    assert(not h.active() and not r.held and x==start)
    g.bSimulatingWeaponFire=false
    assert(run(30)==0)
    input="action-up" run(20)
    g.bSimulatingWeaponFire=true input="action"
    assert(run(20)==0)
    g.bSimulatingWeaponFire=false
    assert(run(20)==0)
    input="action-up" run(20) input="action"
    assert(run(15)>0)
    g.ammo=7
    assert(run(15)==0)
    input="action-up" run(20) input="action"
    assert(run(15)>0)
 end
 function p:IsFiringAWeapon()return self.shooting end
 p.shooting=true m.MovementMode=3 run(10)
 p.shooting=false m.MovementMode=1 assert(run(20)==0)
 input="action-up" run(20) input="action" assert(run(10)>0)
 function p:IsInArmor() return self.armored end
 p.armored=true h.quickPress(pc)
 assert(not r.held and run(20)==0)
 input="action-up" run(20) input="action" assert(run(20)==0)
 p.armored=false assert(run(20)==0)
 local steps=0
 r.footstep=function()steps=steps+1 end
 input="action-up" run(20) input="action" assert(run(100)>0)
 assert(steps>=3 and steps<=5)
 local old=steps
 p.wall=true run(50) p.wall=false
 m.MovementMode=3 run(50) m.MovementMode=1
 assert(steps==old)
 p.IsInArmor=nil
 local originalName=p.GetFullName
 function p:GetFullName()return "Guardian_PlayerCharacterBP_C local" end
 function p:IsQuickSkillActive()return self.raised end
 input="action-up" run(20) input="action" assert(run(20)>0)
 assert(r.speed==610)
 p.raised=true h.quickPress(pc)
 assert(not r.held and run(20)==0)
 input="action-up" run(20) input="action" assert(run(20)==0)
 p.raised=false assert(run(20)==0)
 input="action-up" run(20) input="action" assert(run(20)>0)
 local shield={IsValid=function()return true end,IsShieldEnabled=function(self)return self.up end,up=true}
 p.QuickSkill={IsValid=shield.IsValid,SpawnedShieldActor=shield}
 assert(run(20)==0)
 shield.up=false input="action-up" run(20) input="action" assert(run(20)>0)
 p.GetFullName=originalName p.raised=true
 input="action-up" run(20) input="action" assert(run(20)>0)
 p.QuickSkill=nil p.IsQuickSkillActive=nil
 function p:GetFullName()return "Bosun_PlayerCharacterBP_C local" end
 function p:IsQuickSkillActive()return self.raised end
 input="action-up" run(20) input="action" assert(run(20)==0)
 function p:GetFullName()return "Hunter_PlayerCharacterBP_C local" end
 local calls=0
 p.QuickSkill={IsValid=shield.IsValid,bIsFullCloak=true,DeactivateSkill=function()calls=calls+1 end}
 input="action-up" run(20) input="action" assert(run(20)>0 and r.speed==640)
 p.QuickSkill.bIsFullCloak=false h.quickPress(pc)
 assert(not r.held and run(20)==0 and calls==0)
 input="action-up" run(20) input="action" assert(run(20)==0 and calls==1)
 p.raised=false assert(run(20)>0 and calls==1)
 p.QuickSkill=nil p.IsQuickSkillActive=nil
 function p:GetFullName()return "Guardian_PlayerCharacterBP_C second" end
 p.SprintSpeedCurve={IsValid=shield.IsValid,GetFloatValue=function()return 555 end}
 input="action-up" run(20) input="action" assert(run(20)>0 and r.speed==555)
 p.SprintSpeedCurve=nil p.GetFullName=originalName
 package.loadlib=original
end
do
 local r=assert(load(code.."\nreturn trackedRun"))()
 local pc2={IsValid=function()return true end,GetFullName=function()return "LocalController" end}
 local b={IsValid=pc2.IsValid,GetFullName=function()return "Runner105 Player"end,CharacterMovement={MovementMode=1},ForcedSprintingDisabled=false}
 function pc2:K2_GetPawn()return b end
 function pc2:IsLocalController()return true end
 function b:GetController()return pc2 end
 local t,x,blocked=1,0,false
 function pc2:GetWorld()return {DeltaTimeSeconds=setmetatable({},{__lt=function()error("attempt to compare TrivialObject with number")end}),GameState={GetServerWorldTimeSeconds=function()return t end}}end
 function b:CanSprint()return not blocked and not self.ForcedSprintingDisabled end
 function b:GetVelocity()return {X=231,Y=0,Z=0}end
 function b:K2_GetActorLocation()return {X=x,Y=0,Z=0}end
 function b:K2_AddActorWorldOffset(d,sweep)assert(sweep) x=x+d.X end
 r.native(b,true)
 assert(b.ForcedSprintingDisabled)
 r.held,r.body=true,b:GetFullName()
 r.step(pc2)
 assert(math.abs(x-409/120)<.001 and r.speed==640)
 r.native(b,false) assert(not b.ForcedSprintingDisabled)
 blocked=true
 for i=1,30 do t=1+i/120 r.step(pc2) assert(r.speed==640) end
 t=1.4 r.step(pc2) assert(not r.speed)
 b.ForcedSprintingDisabled=true r.native(b,true) r.native(b,false) assert(b.ForcedSprintingDisabled)
 b.ForcedSprintingDisabled=false r.native(b,true) assert(b.ForcedSprintingDisabled)
 function b:GetVelocity()error("simulated movement failure")end
 t=t+.01 r.step(pc2) assert(not b.ForcedSprintingDisabled and not r.held and r.failed==b:GetFullName())
end
do
 local r=assert(load(code.."\nreturn trackedRun"))()
 local cue={IsValid=function()return true end,GetFullName=function()return "SoundCue /Game/Audio/WAVs/Footsteps_Foley/snd_footstep_inf.snd_footstep_inf" end}
 function FindAllOf(c)return c=="SoundCue" and {cue} or {} end
 function StaticFindObject(path)if path==cue:GetFullName():sub(10) then return cue end end
 function p:GetFullName()return "Infiltrator_PlayerCharacterBP_C local" end
 local played=0
 pc.ClientPlaySound=setmetatable({ForEachProperty=function(_,visit)
 for _,key in ipairs({"Sound","VolumeMultiplier","PitchMultiplier"}) do
 visit({GetFName=function()return {ToString=function()return key end} end})
 end end},{__call=function(_,controller,obj)assert(controller==pc and obj==cue) played=played+1 end})
 r.footstep(p,15)
 assert(played==1)
end
