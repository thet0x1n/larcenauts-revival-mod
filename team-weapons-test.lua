-- Mock UE4SS reflection and gameplay, including both teams and a human patient.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v0%.72%.'));f:close()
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
local function weapon(n,ammo)
 local g=obj(n.."_WeaponBP_C")
 function g:GetAmmoInClip()return ammo end
 g.AI_Fire=fn({},function(self)self.firing=true end)
 g.AI_StopFire=fn({},function(self)self.firing=false end)
 return g
end
for k=0,1 do
 roster={}
 local s={active=0}
 local r,p=row("Bones_PlayerCharacterBP",k,100,0)
 local a,ap=row("ally",k,72,200)
 local b,bp=row("wounded",k,25,800,k==0)
 local z,zp=row("enemy",1-k,5,600)
 local live={r,a,b,z}
 local gun,beam=weapon("SMG",20),weapon("HealingGun",5)
 p.slots[1],p.slots[3]=gun,beam
 assert(api.plan(s,r,live,5))
 api.service(s,w,5.25,false)
 assert(r.c.focus==bp and p.slots[1]==beam)
 api.service(s,w,5.5,false)
 assert(beam.firing and not gun.firing)
 bp.hp=100 -- simulated external health change
 api.service(s,w,5.75,false)
 assert(not beam.firing and not r.c.focus and p.slots[1]==gun)
 assert(api.plan(s,r,live,11))
 api.service(s,w,11.25,false)
 api.service(s,w,11.5,false)
 assert(beam.firing and r.c.focus==ap)
 ap.hidden=true
 api.service(s,w,11.75,false)
 assert(not beam.firing and p.slots[1]==gun)
 ap.hidden=false;p.reject=true
 assert(not api.plan(s,r,live,17))
 assert(not beam.firing and not gun.firing and not r.c.focus)
 p.reject=false
 assert(api.plan(s,r,live,25))
 api.service(s,w,25.25,false);api.service(s,w,25.5,false)
 assert(beam.firing)
 a.team=1-k
 api.service(s,w,25.75,false)
 assert(not beam.firing and not r.c.focus)
 a.team=k
 assert(api.plan(s,r,live,32))
 api.service(s,w,32.25,false);api.service(s,w,32.5,false)
 api.service(s,w,32.75,true)
 assert(not beam.firing and not r.c.focus)
 local shot=weapon("Shotgun",6)
 ap.hp=100;p.slots[3]=shot
 assert(api.plan(s,r,live,40))
 api.service(s,w,40.25,false);api.service(s,w,40.5,false)
 assert(shot.firing and r.c.focus==zp)
 api.service(s,w,41,false)
 assert(not shot.firing and p.slots[1]==gun)
 p.slots[1],p.slots[3]=weapon("Rifle",0),weapon("Pistol",9)
 assert(api.plan(s,r,live,50))
 assert(p.slots[1]:GetAmmoInClip()==9)
 assert(not api.plan(s,{human=true},live,50))
end
print("Both teams: medic priority, human patient, LOS, recovery, rejection, role switch, flush, close combat and empty clip passed")
for team=0,1 do
 for _,role in ipairs({"Vampire","Bones"})do
    roster={}
    local s={active=0}
    local r,p=row(role.."_PlayerCharacterBP_C",team,100,0)
    local z,zp=row("enemy",1-team,100,200)
    local live={r,z}
    local g=weapon(role=="Vampire" and "Bow" or role=="Bones" and "HandCannon" or "Gauntlet",5)
    p.slots[1]=g
    if role=="Vampire" then
        g.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)g.firing=v>0 end)
    else p.slots[3]=weapon("HealingGun",5) end
    assert(api.plan(s,r,live,7))
    api.service(s,w,7.25,false)
    api.service(s,w,7.5,false)
    assert(g.firing and r.c.focus==zp)
    api.service(s,w,8,false)
    if role=="Vampire" then assert(g.firing) end
    api.service(s,w,8.75,false)
    api.service(s,w,9,false)
    assert(not g.firing and not r.c.focus)
    zp.hidden=true
    assert(not api.plan(s,r,live,13))
 end
end
for team=0,1 do
 roster={}
 local s={active=0}
 local r,p=row("Profession8_PlayerCharacterBP_C",team,100,0)
 local z,zp=row("opponent",1-team,100,801)
 local hands,gunCalls,moved={},0,false
 function StaticFindObject()return {SimpleMoveToActor=function(_,c,target)moved=c==r.c and target==zp end}end
 function p:GetWeaponInAttachSlot()gunCalls=gunCalls+1 end
 function r.c:FireEquippedWeapon()gunCalls=gunCalls+1 end
 function p:CanFireWeapons()return false end
 for _,key in ipairs({"MeleeLHSkill","MeleeRHSkill"})do
    local arm=obj("PlayerMeleeSkill "..key)
    p[key]=arm
    function arm:CanActivate()return self.blocked and 7 or 0 end
    function arm:IsSkillActive()return self.busy==true end
    arm.ActivateSkill=fn({},function(self)hands[#hands+1]=key self.busy=true end)
    arm.DeactivateSkill=fn({},function(self)self.busy=false end)
 end
 assert(not api.plan(s,r,{r,z},4) and moved)
 z.pos.X=180
 assert(api.plan(s,r,{r,z},8))
 for i=1,4 do api.service(s,w,8+i*.25,false) end
 assert(hands[1]=="MeleeRHSkill" and hands[2]=="MeleeLHSkill" and not p.MeleeRHSkill.busy)
 zp.hidden=true
 api.service(s,w,9.5,false)
 assert(not p.MeleeLHSkill.busy and not r.c.focus)
 zp.hidden=false
 p.MeleeLHSkill.blocked=true
 assert(api.plan(s,r,{r,z},11))
 api.service(s,w,11.25,false);api.service(s,w,11.5,false)
 assert(hands[3]=="MeleeRHSkill")
 z.team=team
 api.service(s,w,11.75,false)
 assert(not p.MeleeRHSkill.busy)
 z.team=1-team
 p.MeleeLHSkill,p.MeleeRHSkill=nil,nil
 assert(api.plan(s,r,{r,z},13))
 api.service(s,w,13.25,false);api.service(s,w,13.5,false)
 assert(#hands==3 and gunCalls==0)
 local archer,arch=row("Vampire_PlayerCharacterBP_C",team,100,0)
 local bow=weapon("Bow_weaponBP_C",4)
 local tr=obj("trigger")
 local point
 function tr:GetCurrentChargePct()return self.charge end
 function tr:GetBurstCounterValue()return self.bursts or 0 end
 bow.PrimaryTrigger=tr
 bow.ProjectileSpeed=6000
 tr.FiringParameters={MaximumChargeTime=1.4}
 bow.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)
    bow.held=v
    if v==0 then tr.bursts=(tr.bursts or 0)+1 end
 end)
 arch.slots[1]=bow
 archer.c.GetFullName=function()return "BowBotAIController test"end
 archer.c.K2_SetFocalPoint=fn({{"FP","StructProperty"}},function(self,v)point=v self.focus=nil end)
 function zp:GetVelocity()return {X=0,Y=300,Z=0}end
 z.pos.X=5200
 assert(api.plan(s,archer,{archer,z},14))
 api.service(s,w,14.25,false);api.service(s,w,14.5,false)
 tr.charge=.4
 api.service(s,w,14.75,false)
 assert(point and point.Y>0 and point.Y<=165 and bow.held==1)
 tr.charge=.98
 api.service(s,w,15,false);api.service(s,w,15.25,false)
 assert(bow.held==0 and tr.bursts==1 and next(s.weaponJobs)==nil)
 z.pos.X=180
 local sniper,sp=row("Hunter_PlayerCharacterBP_C",team,100,0)
 sp.slots[1],sp.slots[3]=weapon("Sniper",4),weapon("Sidearm",12)
 assert(not api.plan(s,sniper,{sniper,z},10))
 assert(sp.slots[1]:GetAmmoInClip()==4)
 local b,bp=row("Vampire_PlayerCharacterBP_C",team,100,0)
 local a,ap=row("ally36",team,45,1200)
 function b.c:GetMoveStatus()return 0 end
 local regroup
 function StaticFindObject()return {SimpleMoveToActor=function(_,c,v)regroup=c==b.c and v==ap end}end
 assert(api.plan(s,b,{b,a},12) and regroup)
 for _,healer in ipairs({true,false})do
    local actor,body=b,bp
    if healer then actor,body=row("Bones_PlayerCharacterBP_C",team,100,0) end
    local g=weapon(healer and "HealingGun36" or "Bow36",10)
    g.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,x)g.trigger=x end)
    body.slots[1]=healer and weapon("HandCannon",10) or g
    body.slots[3]=healer and g or nil
    local live={actor,a,z}
    assert(api.plan(s,actor,live,20))
    api.service(s,w,20.25,false);api.service(s,w,20.50,false)
    assert(g.trigger==1)
    actor.c.focus=nil
    api.service(s,w,20.75,false)
    assert(actor.c.focus==(healer and ap or zp) and g.trigger==1)
    api.service(s,w,21,true)
    assert(g.trigger==0)
    if healer then
        assert(api.plan(s,actor,live,22) and body.slots[1]==g)
        api.service(s,w,22.25,true)
    end
 end
 local bot,body=row("Thrower36",team,75,0)
 local bag=obj("GrenadePouchBP_C")
 local item,vel
 body.GetActorInAttachSlot=fn({{"Slot","EnumProperty"}},function(_,i)if i==6 then return bag end end)
 body.GetCurrentGrenadeCount=fn({},function()return 1 end)
 bag.GetNextAvailableGrenade=fn({},function()return item end)
 body.ServerThrowAbsorbable=fn({{"AbsorbableToThrow","ObjectProperty"},{"InitialLocation","StructProperty"},{"InitialVelocity","StructProperty"},{"ServerTimeWhenThrown","FloatProperty"}},function(_,o,start,v,t) if o==item and start.Z==45 and t>=30 then vel=v end end)
 z.pos.X=-1200
 local time=10
 local function check(id,sign)
    item=obj(id.."_GrenadeBP_C")
    vel=nil
    time=time+20
    api.plan(s,bot,{bot,a,z},time)
    assert((not sign and not vel) or (sign and vel and (sign==0 and vel.X==0 or sign*vel.X>0)),id)
    vel=nil
    api.plan(s,bot,{bot,a,z},time+1)
    assert(not vel)
 end
 check("Halemar",1)
 ap.hp=100
 check("Halemar",0)
 for _,id in ipairs({"Animax","Leech","Vulnerability","Fungal","Phonon","Target","Plasma","Smoke"}) do check(id,-1) end
 for _,id in ipairs({"Soul","HE","Chain","Marking"}) do
    item=obj("HandGrenade_"..id.."_C")
    vel=nil
    time=time+20
    api.plan(s,bot,{bot,a,z},time)
    assert(vel and vel.X<0,id)
 end
 check("Unknown",nil)
 a.pos.X=-1100
 check("TeamBoost",-1)
 check("Phonon",nil)
end
print("Both teams passed melee without weapons, charging and leading arrows, primary preference, regroup, sustained triggers, repeat support, grenade targeting and cooldown")

-- Replay the 21:23 report through the match tick rather than calling plan directly.
-- Both Heist specialists are replacements on an otherwise full 6v6 roster.
do
 local oldFind=FindFirstOf
 local step=assert(load(code..[[
 boot=nil
 stableWeaponOwner=function()return false end
 podium=false
 shuffleBots=false
 return function(i)tick(i) return session end
 ]]))()
 w=obj("World PL_ZeroKelvin_P")
 local gm=obj("TeamPayload_GameModeBP_C")
 gm.NumPlayers,gm.NumBots=1,11
 local gs=obj("Zero Kelvin game state")
 w.AuthorityGameMode,w.GameState=gm,gs
 gs.MatchState={ToString=function()return "InProgress"end}
 function gs:GetServerWorldTimeSeconds()return self.t end
 function gs:IsMatchBetweenRounds()return self.pause end
 function gs:GetCurrentRound()return self.round or 1 end
 roster={}
 local me,localPawn=row("Infiltrator_PlayerCharacterBP_C",0,100,0,true)
 local vod,v=row("Profession8_PlayerCharacterBP_C",1,100,180)
 local imp,b=row("Vampire_PlayerCharacterBP_C",0,100,1700)
 for j=1,9 do local x,y=row("Extra"..j,j<=4 and 0 or 1,100,9000+j*500);y.hidden=true end
 for _,state in ipairs(roster)do
    local c=state:GetOwner()
    function c:GetWorld()return w end
 end
 function me.c:IsLocalController()return true end
 function me.c:GetViewTarget()return localPawn end
 function FindFirstOf(n)if n=="PlayerController"then return me.c end end
 local punches,draws,releases=0,0,0
 for _,side in ipairs({"MeleeRHSkill","MeleeLHSkill"})do
    local hand=obj("MeleeSkill "..side)
    v[side]=hand
    function hand:CanActivate()return 0 end
    function hand:IsSkillActive()return self.busy==true end
    hand.ActivateSkill=fn({},function(self)punches=punches+1 self.busy=true end)
    hand.DeactivateSkill=fn({},function(self)self.busy=false end)
 end
 local bow=weapon("Bow",5)
 bow.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,val)
    if val==1 then draws=draws+1 else releases=releases+1 end
 end)
 b.slots[1]=bow
 local function run(i)
    gs.t=25+i*.25
    local session=step(i+1)
    assert(session and session.index==20 and session.count==0 and not session.skip)
    return session
 end
 for j=0,27 do run(j) end
 assert(punches>0 and draws>0 and releases>0,"zero markers blocked VOD or Imperia combat")
 gs.pause=true
 run(28)
 local count=punches+draws
 for j=29,36 do run(j) end
 assert(count==punches+draws,"attack during intermission")
 gs.pause=false;gs.round=2
 for j=37,64 do run(j) end
 assert(count<punches+draws and draws>=2 and releases>=2,"combat failed to resume")
 FindFirstOf=oldFind
 print("Zero Kelvin 12-player replay passed with zero generated markers",punches,draws,releases)
end
for team=0,1 do
 for _,role in ipairs({"Vampire","Profession8"}) do
    roster={}
    local bot=row(role.."_PlayerCharacterBP_C",team,100,0)
    local ally,body=row("Friendly",team,100,1400)
    local foe,target=row("Enemy",1-team,100,250)
    target.hidden=true
    local moves=0
    function bot.c:GetMoveStatus()return 0 end
    function StaticFindObject()
        return {SimpleMoveToActor=function(_,c,a)
            if c==bot.c and a==target then moves=moves+1 end
        end}
    end
    local s={active=0,count=0}
    local live={bot,ally,foe}
    assert(api.plan(s,bot,live,10) and moves==1)
    api.plan(s,bot,live,11)
    assert(moves==1 and not s.weaponJobs)
    bot.ps.bDoingObjective=true
    api.plan(s,bot,live,20)
    assert(moves==1)
 end
end
print("Both specialists on both teams requested movement with no visible enemy and respected objective and movement cooldown")
for _,kind in ipairs({"fist","arrow"}) do
 for _,reason in ipairs({"hit","native","lost","team","dodge","transition","signal","withdraw"}) do
    roster={}
    local s={active=0}
    local r,p=row((kind=="fist" and "Profession8" or "Vampire").."_PlayerCharacterBP_C",1,100,0)
    local z,t=row("opponent41",0,100,kind=="fist" and (reason=="dodge" and 750 or 800) or 2100)
    local calls,ai=0,0
    t.ApplyDamage=fn({{"DamageAmount","FloatProperty"},{"DamageEvent","StructProperty"},{"EventInstigator","ObjectProperty"},
        {"DamageCauser","ObjectProperty"}},function(victim,n,event,c,src)
        assert(event.Damage==n and event.DamageEventType==0 and event.DamageTypeClass)
        assert(victim==t and c==r.c and src==p and n==(kind=="fist" and 52 or 34))
        calls=calls+1
        return n
    end)
    function StaticFindObject(path)
        if path:find("DamageType") then return obj("DamageType") end
    end
    local arm=obj("Melee41")
    local fist=obj("MeleeActorBP_C")
    fist.MaxPowerLevel,fist.PunchIndex=1,255
    local swings=0
    fist.OnRep_NewPunch=fn({},function(self)
        assert(self.PunchIndex==0 and self.PunchDirection.Yaw==0 and self.PunchPowerLevel>0)
        swings=swings+1
    end)
    if reason~="signal" then arm.MeleeActor=fist end
    p.TrackedHeadLocation={X=0,Y=0,Z=160}
    p.TrackedController1Location={X=0,Y=0,Z=160}
    p.TrackedController2Location={X=0,Y=0,Z=160}
    p.MeleeRHSkill=arm
    function arm:CanActivate()return 0 end
    function arm:IsSkillActive()return self.busy==true end
    arm.ActivateSkill=fn({},function(self)self.busy=true end)
    arm.DeactivateSkill=fn({},function(self)self.busy=false end)
    local anim=obj("MTPlayerVODAnimBP_C")
    anim.RHPunch=false
    p.Mesh={GetAnimInstance=function()return anim end}
    local g=weapon("Bow41",1)
    g.AI_Fire=fn({},function(self)ai=ai+1 self.firing=true end)
    p.slots[1]=g
    assert(api.plan(s,r,{r,z},10))
    api.service(s,w,10.25,false)
    if kind=="arrow" then api.service(s,w,10.5,false) end
    if kind=="arrow" then
        assert(ai==1 and g.firing)
        for i=3,7 do api.service(s,w,10+i*.25,false) end
        assert(not g.firing)
    else
        assert(anim.RHPunch and arm.busy and swings==(reason=="signal" and 0 or 1))
        assert(p.TrackedController1Location.Y<0 and p.TrackedController2Location.Y>0)
        assert(p.TrackedController2Location.X>p.TrackedController1Location.X)
    end
    assert(calls==0)
    if reason=="native" then t.hp=75
    elseif reason=="lost" then t.hidden=true
    elseif reason=="team" then z.team=1
    elseif reason=="dodge" then z.pos.Y=160
    elseif reason=="withdraw" then z.pos.X=kind=="fist" and 801 or 2500
    elseif reason=="signal" then
        arm.MeleeActor=obj("native fist")
        function g:GetAmmoInClip()return 0 end
    end
    for i=kind=="fist" and 2 or 8,kind=="fist" and 3 or 11 do
        api.service(s,w,10+i*.25,reason=="transition")
    end
    api.service(s,w,13,true)
    assert(calls==((reason=="hit" or (kind=="fist" and reason=="signal")) and 1 or 0),kind.." "..reason.." "..calls)
    assert(not anim.RHPunch and not arm.busy and not g.firing)
 end
end
print("16 specialist fallback scenarios passed including 8 m contact and 8.01 m withdrawal")
do
    roster={}
    local r=row("Vampire_PlayerCharacterBP_C",0,100,0)
    local foe,t=row("behind rock",1,100,1800)
    t.hidden=true
    local s={active=0}
    local nav=obj("nav")
    function nav:K2_GetRandomReachablePointInRadius(world,o,out,radius)
        out.X,out.Y,out.Z=600,200,-105
        return true
    end
    local seeks,routes=0,0
    function nav:SimpleMoveToActor(c,v)if c==r.c and v==t then seeks=seeks+1 end end
    function StaticFindObject()return nav end
    local args={}
    for i=1,15 do args[i]={i==13 and "BeforeStartVelocity" or "param"..i,"StructProperty"} end
    r.c.MoveToLocation=fn(args,function(self,q,...)
        local rest={...}
        if q.X==600 and q.Y==200 and #rest==14 and rest[12].X==0 then routes=routes+1 end
        return 2
    end)
    for _,time in ipairs({10,12,14}) do
        if time==14 then r.pos.X=400 end
        assert(api.plan(s,r,{r,foe},time))
    end
    assert(seeks==2 and routes==1 and not s.weaponJobs)
    print("Stationary archer repath and movement recovery passed")
end
do
    roster={}
    local s={active=0}
    local r,p=row("Profession8_PlayerCharacterBP_C",0,100,0)
    local z,t=row("target42",1,100,1200)
    p.bSprinting=false
    function p:CanSprint()return true end
    local toggles=0
    function p:OnRep_Sprinting()toggles=toggles+1 end
    api.plan(s,r,{r,z},10)
    api.service(s,w,10.25,false)
    assert(p.bSprinting and toggles==1)
    z.pos.X=300
    api.service(s,w,10.50,false)
    assert(not p.bSprinting and toggles==2)
    z.pos.X=1300
    api.service(s,w,10.75,false)
    assert(p.bSprinting)
    api.service(s,w,11,true)
    assert(not p.bSprinting and not next(s.brawlers))
    print("Sprint pursuit, braking and transition passed")
end
do
    roster={}
    local s={active=0}
    local r,p=row("Vampire_PlayerCharacterBP_C",0,100,0)
    local z,t=row("bowTarget",1,100,900)
    p.TrackedHeadLocation={X=0,Y=0,Z=160}
    p.TrackedController1Location={X=0,Y=10,Z=130}
    p.TrackedController2Location={X=0,Y=-10,Z=130}
    local g=weapon("Bow42",1)
    local a=obj("WeaponTrigger")
    g.PrimaryAction=a
    a.MaximumChargeTime=.75
    a.shots=0
    function a:GetBurstCounterValue()return self.shots end
    function a:GetCurrentChargePct()return 0 end
    g.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)
        if v==0 then
            a.shots=a.shots+1
            a.span=p.TrackedController2Location.X-p.TrackedController1Location.X
        end
    end)
    p.slots[1]=g
    assert(api.plan(s,r,{r,z},10))
    for i=1,3 do api.service(s,w,10+.25*i,false) end
    assert(p.TrackedController2Location.X>42 and p.TrackedController1Location.X<39)
    for i=4,8 do api.service(s,w,10+.25*i,false) end
    assert(a.shots==1 and a.span==61 and not next(s.weaponJobs))
    print("Bow primary action, handed draw, release and native burst passed")
end
-- Reproduce rejected routes and point-blank melee in the v0.42 report.
do
    roster={}
    local s={active=0}
    local r,p=row("Vampire_PlayerCharacterBP_C",0,100,0)
    local foe,t=row("hidden43",1,100,900)
    t.hidden=true
    local nav=obj("nav43")
    function StaticFindObject()return nav end
    function nav:SimpleMoveToActor()end
    function nav:K2_GetRandomReachablePointInRadius(world,o,out,radius)
        out.X,out.Y,out.Z=800,0,-105 return true
    end
    function nav:K2_ProjectPointToNavigation(world,a,out)
        out.ProjectedLocation=a
        return not self.ledge
    end
    function nav:NavigationRaycast()return self.wall==true end
    function r.c:MoveToLocation()return 0 end
    local function sweep(self,d,sweep,hit,teleport)
        assert(sweep and not teleport and math.abs(d.X)<=12 and d.Z==0)
        local row=self.row
        row.pos={X=row.pos.X+d.X,Y=row.pos.Y+d.Y,Z=0}
    end
    p.row,p.K2_AddActorWorldOffset=r,sweep
    local players={}
    local function register(r)players[r.ps:GetFullName()]=r.ps end
    register(r);register(foe)
    api.plan(s,r,{r,foe},10)
    api.plan(s,r,{r,foe},12)
    assert(next(s.strides))
    nav.wall=true
    api.motion(s,w,12.4,players)
    nav.wall=false;nav.ledge=true
    api.motion(s,w,12.45,players)
    assert(r.pos.X==0)
    nav.ledge=false
    for i=10,30 do api.motion(s,w,12+.05*i,players) end
    assert(r.pos.X>190 and r.pos.X<250)
    local x=r.pos.X
    api.motion(s,w,14,players)
    assert(r.pos.X==x and not next(s.strides))
    local v,vp=row("Profession8_PlayerCharacterBP_C",0,100,0)
    local z,zp=row("opponent43",1,100,90)
    register(v);register(z)
    vp.row,vp.K2_AddActorWorldOffset=v,sweep
    vp.TrackedHeadLocation={X=0,Y=0,Z=160}
    vp.TrackedController1Location={X=0,Y=-10,Z=150}
    vp.TrackedController2Location={X=0,Y=10,Z=150}
    function v.c:StopMovement() self.stopped=true end
    assert(api.plan(s,v,{v,z},15) and v.c.stopped)
    local j=s.weaponJobs[v.ps:GetFullName()]
    j.stroke,j.strokeArm=15,"MeleeRHSkill"
    for i=1,20 do
        api.motion(s,w,15+.05*i,players)
        if i==4 then assert(vp.TrackedController2Location.X>85) end
    end
    assert(vp.TrackedController2Location.X<30 and v.pos.X<=-150 and v.pos.X>=-160)
    print("Rejected route, wall and ledge guards, punch extension, retraction and spacing passed")
end
do
    local old=FName
    function FName(n)return n end
    for _,case in ipairs({"stalled","native","interrupted","enemy","empty","limit"}) do
        roster={}
        local s={active=0}
        local r,p=row("Bones_PlayerCharacterBP_C",0,100,0)
        local a,ap=row("Patient43",0,case=="limit" and 89 or 45,300)
        local beam=weapon("HealingGun43",case=="empty" and 0 or 5)
        p.slots[1]=beam
        function r.c:IsFiring()return true end
        local calls=0
        ap.HealAmount=fn({{"HealthToAdd","FloatProperty"},{"HealingTag","NameProperty"},{"OverhealMaxPct","FloatProperty"},{"HealInstigator","ObjectProperty"}},function(self,n,tag,cap,owner)
            assert(owner==r.c and tag=="None" and cap==0 and self.hp+n<=100)
            calls=calls+1
            self.hp=self.hp+n
        end)
        assert(api.plan(s,r,{r,a},10))
        for i=1,8 do
            if i==6 then
                if case=="interrupted" then ap.hidden=true
                elseif case=="native" then ap.hp=62
                elseif case=="enemy" then a.team=1 end
            end
            api.service(s,w,10+i*.25,false)
        end
        assert(calls==((case=="stalled" or case=="limit") and 1 or 0),case.." "..calls)
        if case=="limit" then assert(ap.hp==100) end
        api.service(s,w,12.25,true)
    end
    FName=old
    print("Six Chi heal and suppression cases passed")
end
do
    roster={}
    local r,p=row("Vampire_PlayerCharacterBP_C",1,100,0)
    local z,t=row("bowTarget43",0,100,800)
    local s={active=0}
    local bow=weapon("Bow43",1)
    local a=obj("WeaponTrigger43")
    a.bonus,a.count=0,0
    function a:GetBonusChargePct()return self.bonus end
    function a:GetCurrentChargePct()return 0 end
    function a:GetBurstCounterValue()return self.count end
    a.AddBonusChargePct=fn({{"bonusPct","FloatProperty"}},function(self,n)self.bonus=self.bonus+n end)
    bow.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)
        if v==0 and a.bonus>0 then a.count=a.count+1 end
    end)
    bow.PrimaryAction=a
    p.slots[1]=bow
    assert(api.plan(s,r,{r,z},10))
    for i=1,10 do api.service(s,w,10+.25*i,false) end
    assert(a.count==1 and a.bonus==.85 and not next(s.weaponJobs))
    print("Zero-charge bow intervention and native burst passed")
end
do
    roster={}
    local s={active=0}
    local v,p=row("Profession8_PlayerCharacterBP_C",1,100,0)
    local foe,f=row("rival44",0,100,801)
    local ally,b=row("ally44",1,100,105)
    local players={}
    for _,r in ipairs({v,foe,ally}) do players[r.ps:GetFullName()]=r.ps end
    local hits=0
    for _,side in ipairs({"MeleeLHSkill","MeleeRHSkill"}) do
        local hand=obj(side.."44")
        p[side]=hand
        function hand:CanActivate()return 0 end
        function hand:IsSkillActive()return self.busy==true end
        hand.ActivateSkill=fn({},function(self)self.busy=true hits=hits+1 end)
        hand.DeactivateSkill=fn({},function(self)self.busy=false end)
    end
    api.plan(s,v,{v,foe,ally},10)
    api.react(s,players,10)
    foe.pos.X=800
    f.hidden=true
    api.react(s,players,10.15)
    assert(hits==0)
    f.hidden=false
    api.react(s,players,10.30)
    assert(hits==1 and v.c.focus==f)
    for i=1,7 do api.react(s,players,10.30+i*.05) end
    assert(hits==1)
    api.react(s,players,10.7)
    assert(hits==2)
    foe.team=1
    api.react(s,players,10.75)
    assert(not next(s.weaponJobs))
    api.react(s,players,10.95)
    assert(hits==2)
    print("VOD rapid acquisition, combo timing, blocked sight and team switch passed")
end
