local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v0%.72%.'));f:close()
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
    function settings:RemoveActionMapping(m,r) assert(r and rows.SprintHold and rows.LeftStickClick) rows[m.ActionName]=nil end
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
    assert(rows.SprintHold==key and not rows.LeftStickClick)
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
    assert(rows.LeftStickClick==key and not rows.SprintHold)
    p.immersive=false
    poll("action",1)
    assert(rows.SprintHold==key and not rows.LeftStickClick)
    package.loadlib=original
    print("SteamVR action, physical stick priority, release and disconnect passed")
end
