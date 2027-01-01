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
local function weapon(n,ammo)
 local g=obj(n.."_WeaponBP_C")
 function g:GetAmmoInClip()return ammo end
 g.AI_Fire=fn({},function(self)self.firing=true end)
 g.AI_StopFire=fn({},function(self)self.firing=false end)
 return g
end
local function pouch89(bag,peek)
    bag.GetNextAvailableGrenade=fn({},function()
        local g=peek()
        if g~=bag.removed then return g end
    end)
    bag.RemoveGrenade=fn({{"Grenade","ObjectProperty"}},function(_,g)
        if g~=peek() or bag.reject then return false end
        bag.removed=g
        if not g.GetAttachParentActor then function g:GetAttachParentActor()return nil end end
    end)
    bag.AddGrenade=fn({{"GrenadeToAdd","ObjectProperty"}},function(_,g)
        assert(g==bag.removed)
        bag.removed=nil
    end)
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
for team=0,3 do for rival=0,3 do if rival~=team then
 roster={}
 local s={active=0,trial=true}
 local r,p=row("Profession8_PlayerCharacterBP_C",team,100,0)
 local z,zp=row("opponent",rival,100,601)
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
 z.team=rival
 p.MeleeLHSkill,p.MeleeRHSkill=nil,nil
 assert(api.plan(s,r,{r,z},13))
 api.service(s,w,13.25,false);api.service(s,w,13.5,false)
 assert(#hands==3 and gunCalls==0)
end end end
for team=0,1 do
 roster={}
 local s={active=0}
 local r,p=row("Profession8_PlayerCharacterBP_C",team,100,0)
 local z,zp=row("opponent",1-team,100,601)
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
    api.service(s,w,20.84,false)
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
 pouch89(bag,function()return item end)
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
 for _,reason in ipairs(kind=="fist" and {"hit","native","lost","team","dodge","transition","signal","withdraw","short","missing","close","pair","edge","outside","small","unreadable"} or {"hit","native","lost","team","dodge","transition","signal","withdraw"}) do
    roster={}
    local s={active=0}
    local r,p=row((kind=="fist" and "Profession8" or "Vampire").."_PlayerCharacterBP_C",1,100,0)
    local z,t=row("opponent41",0,100,kind=="fist" and (reason=="close" and 100 or reason=="dodge" and 550 or 600) or 2100)
    local ranges={pair=140,edge=155,outside=156,small=140,unreadable=140}
    if ranges[reason] then
        if reason~="small" and reason~="unreadable" then
            table.remove(roster)
            z,t=row("Profession8_PlayerCharacterBP_C_2",0,100,ranges[reason])
        else z.pos.X=ranges[reason] end
        if reason~="unreadable" then
            p.CapsuleComponent={GetScaledCapsuleRadius=function()return 70 end}
            t.CapsuleComponent={GetScaledCapsuleRadius=function()return reason=="small" and 40 or 70 end}
        end
    end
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
    anim.MaximumArmReach=80
    anim.MaximumArmStretch=1.1
    anim.RightHandMeleeLength=20
    anim.RightWristToMeshTransform={Translation={X=35,Y=5,Z=8}}
    anim.RHPunch=false
    p.Mesh={GetAnimInstance=function()return anim end}
    function p.Mesh:K2_GetComponentLocation()return {X=0,Y=0,Z=0} end
    function p.Mesh:K2_GetComponentRotation()return {Yaw=0} end
    if kind=="fist" then
        FName=function(x)return x end
        function p.Mesh:DoesSocketExist(key)return not ranges[reason] and reason~="missing" and reason~="close" and key=="hand_r" end
        function p.Mesh:GetSocketLocation()return {X=reason=="short" and 80 or 600,Y=0,Z=32} end
    end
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
        assert(p.TrackedController2Location.X==p.TrackedController1Location.X,"both hands start in guard")
        if reason=="hit" then
            api.motion(s,w,10.41,{[r.ps:GetFullName()]=r.ps,[z.ps:GetFullName()]=z.ps})
            assert(math.abs(p.TrackedController2Location.X-600)<.01)
            assert(anim.MaximumArmReach>=600 and anim.RightHandMeleeLength==600)
            assert(anim.RightWristToMeshTransform.Translation.X==600)
            assert(math.abs(p.TrackedController2Location.Y)<.01 and p.TrackedController1Location.X<30)
        end
    end
    assert(calls==0)
    if reason=="native" then t.hp=75
    elseif reason=="lost" then t.hidden=true
    elseif reason=="team" then z.team=1
    elseif reason=="dodge" then z.pos.Y=160
    elseif reason=="withdraw" then z.pos.X=kind=="fist" and 601 or 2500
    elseif reason=="signal" then
        arm.MeleeActor=obj("native fist")
        function g:GetAmmoInClip()return 0 end
    end
    for i=kind=="fist" and 2 or 8,kind=="fist" and 3 or 11 do
        api.service(s,w,10+i*.25,reason=="transition")
    end
    api.service(s,w,13,true)
    assert(calls==((reason=="hit" or reason=="short" or reason=="missing" or reason=="outside" or reason=="small" or reason=="close" or reason=="pair" or reason=="edge" or reason=="unreadable" or (kind=="fist" and reason=="signal")) and 1 or 0),kind.." "..reason.." "..calls)
    assert(not anim.RHPunch and not arm.busy and not g.firing)
    assert(anim.MaximumArmReach==80 and anim.RightHandMeleeLength==20 and anim.RightWristToMeshTransform.Translation.X==35)
 end
end
print("24 specialist fallback scenarios passed including 6 m contact and 6.01 m withdrawal")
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
    local z,t=row("target42",1,100,850)
    p.CharacterMovement={MaxWalkSpeed=420}
    p.bSprinting=false
    function p:CanSprint()return true end
    local toggles=0
    function p:OnRep_Sprinting()toggles=toggles+1 end
    api.plan(s,r,{r,z},10)
    api.service(s,w,10.25,false)
    assert(p.bSprinting and toggles==1 and p.CharacterMovement.MaxWalkSpeed==650)
    p.bSprinting=false
    api.service(s,w,10.35,false)
    assert(p.bSprinting and toggles==2)
    z.pos.X=100
    api.service(s,w,10.50,false)
    assert(not p.bSprinting and toggles==3 and p.CharacterMovement.MaxWalkSpeed==420)
    z.pos.X=1300
    api.service(s,w,10.84,false)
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
    assert(vp.TrackedController2Location.X<30 and v.pos.X==0)
    zp.row=z
    z.pos.X=700
    function vp:GetVelocity()return {X=250,Y=0,Z=0} end
    function vp:K2_AddActorWorldOffset(d,swept,hit,teleport)
        assert(swept and not teleport and math.abs(d.X-20)<.01)
        v.pos={X=v.pos.X+d.X,Y=0,Z=0}
    end
    nav.wall=true
    api.motion(s,w,16.05,players)
    assert(v.pos.X==0)
    nav.wall=false
    api.motion(s,w,16.10,players)
    assert(math.abs(v.pos.X-20)<.01)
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
    local foe,f=row("rival44",0,100,601)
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
    foe.pos.X=600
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
    api.react(s,players,10.84)
    assert(not next(s.weaponJobs))
    api.react(s,players,10.95)
    assert(hits==2)
    print("VOD rapid acquisition, combo timing, blocked sight and team switch passed")
end

for _,case in ipairs({"low","noGrip","lost","full","partial","dropped"}) do
    roster={}
    local r,p=row("Combat87",0,100,0)
    local e,target=row("Opponent87",1,100,1300)
    local g=weapon("Rifle87",10)
    local s={active=0}
    p.slots[1]=g
    r.ps.SkillEnergy=case=="low" and 9 or 10
    g.GetEnergyToFire=fn({},function()return 10 end)
    g.HasEnoughEnergyToFire=fn({},function()return r.ps.SkillEnergy>=10 end)
    p.LeftGrabAxisValue,p.LeftTriggerAxisValue=0,0
    p.IsStabilizingWeapon=fn({},function()return case~="noGrip" and p.LeftGrabAxisValue==1 end)
    g.GetCurrentChargePct=fn({},function()return g.pct or 0 end)
    local seq=""
    g.SetSecondaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)
        assert(p.LeftGrabAxisValue==1)
        seq=seq..(v==1 and "L" or "l")
    end)
    g.SetPrimaryTriggerValue=fn({{"Value","FloatProperty"}},function(_,v)
        if v==1 then assert(g.pct==1 and p.LeftTriggerAxisValue==1) end
        seq=seq..(v==1 and "R" or "r")
    end)
    api.plan(s,r,{r,e},10)
    for i=1,22 do
        if i==5 then
            g.pct=case=="partial" and .8 or 1
            if case=="lost" then target.hidden=true end
            if case=="dropped" then r.ps.SkillEnergy=0 end
        end
        api.service(s,w,10+i*.25,false)
    end
    assert(seq==((case=="low" or case=="noGrip") and "" or case=="full" and "LRrl" or "Ll"),case..seq)
    assert(p.LeftGrabAxisValue==0 and p.LeftTriggerAxisValue==0)
end
do
    roster={}
    local r,p=row("Infiltrator_PlayerCharacterBP_C_87",0,100,0)
    local foe=row("Target87",1,100,850)
    local s={active=0}
    local bag,g=obj("GrenadePouch87"),obj("HandGrenade_Smoke_C")
    local events=""
    p.GetCurrentGrenadeCount=fn({},function()return events=="" and 1 or 0 end)
    p.GetActorInAttachSlot=fn({{"Slot","EnumProperty"}},function(_,i)if i==6 then return bag end end)
    pouch89(bag,function()return g end)
    p.ServerTriggerGrenade=fn({{"Grenade","ObjectProperty"}},function(_,item)assert(item==g) events="trigger" end)
    g.SetPrimedForThrow=fn({{"Prime","BoolProperty"}},function(_,v)if v then events=events.." prime" end end)
    p.ServerThrowAbsorbable=fn({{"AbsorbableToThrow","ObjectProperty"},{"InitialLocation","StructProperty"},{"InitialVelocity","StructProperty"}},function(_,item,a,v)assert(item==g and v.X>0) events=events.." toss" end)
    p.CharacterMovement={MovementMode=1}
    p.QuickSkill=obj("PlayerDash87")
    p.QuickSkill.CanActivate=fn({},function()return 0 end)
    p.ActivateQuickSkill=fn({},function()events=events.." dash" end)
    local saved={} for k,v in pairs(r.h) do saved[k]=v end
    api.harderBots=false
    api.plan({active=0},r,{r,foe},9)
    assert(not events:find("toss") and not events:find("trigger"),events)
    events=""
    r.h=saved
    api.harderBots=true
    for _,t in ipairs({10,11,12}) do api.plan(s,r,{r,foe},t) end
    assert(events==" toss dash",events)
end
for _,scenario in ipairs({"stored","attached","near","wrong","released","flush","failed","backwards","stillSelected","detached","rejected","arc","wall"}) do
    roster={}
    local r,p=row("Throw88",0,100,0)
    local e=row("Enemy88",1,100,1200)
    local bag,g=obj("Bag88"),obj("HandGrenade_HE_C test88")
    local s={active=0}
    local sent,armed,triggered=false,0,false
    local old=FindAllOf
    function FindAllOf(k)
        if k=="HandGrenadeBase" then return scenario=="wrong" and {obj("Another")} or {g} end
        return old(k)
    end
    function g:GetWorld()return w end
    function g:GetAttachParentActor()if scenario=="attached" then return bag end end
    function g:K2_GetActorLocation()return {X=scenario=="near" and 100 or scenario=="backwards" and -800 or 800,Y=0,Z=0} end
    if scenario=="arc" or scenario=="wall" then
        g.RootComponent=obj("root")
        function g.RootComponent:IsSimulatingPhysics()return false end
        function g:GetActorEnableCollision()return true end
        g.x=0
        function g:K2_GetActorLocation()return {X=self.x,Y=0,Z=45} end
        function g:K2_AddActorWorldOffset(v,sweep,hit)
            assert(sweep)
            if scenario=="wall" then hit.bBlockingHit=true else self.x=self.x+v.X end
        end
    end
    p.GetCurrentGrenadeCount=fn({},function()return sent and scenario~="stored" and 0 or 1 end)
    p.GetActorInAttachSlot=fn({{"Slot","EnumProperty"}},function(_,i)if i==6 then return bag end end)
    pouch89(bag,function()return g end)
    if scenario=="stillSelected" then bag.GetNextAvailableGrenade=fn({},function()return g end) end
    if scenario=="rejected" then bag.reject=true end
    if scenario=="detached" then
        function g:GetAttachParentActor()if not self.free then return bag end end
        function g:K2_DetachFromActor()self.free=true end
    end
    p.ServerTriggerGrenade=fn({},function()triggered=true end)
    g.SetPrimedForThrow=fn({{"Prime","BoolProperty"}},function()armed=armed+1 end)
    p.ServerThrowAbsorbable=fn({{"AbsorbableToThrow","ObjectProperty"},{"InitialLocation","StructProperty"},{"InitialVelocity","StructProperty"}},function()sent=true return scenario~="failed" end)
    api.plan(s,r,{r,e},10)
    local blocked=scenario=="attached" or scenario=="stillSelected" or scenario=="rejected"
    assert(sent==not blocked and not triggered and armed==0,scenario)
    if scenario=="failed" or scenario=="attached" then assert(not bag.removed) end
    api.service(s,w,10.5,scenario=="flush")
    for i=1,15 do api.service(s,w,10.5+i*.05,false) end
    api.service(s,w,12,false)
    assert(armed==((scenario=="released" or scenario=="detached" or scenario=="arc") and 1 or 0) and not next(s.flights or {}),scenario)
    FindAllOf=old
end
do
    roster={}
    local r,p=row("Throw90",0,100,0)
    local e=row("Enemy90",1,100,1250)
    local bag,stored,clone=obj("Unsupported90"),obj("HandGrenade_HE_C stored"),obj("HandGrenade_HE_C copy")
    local s={active=0}
    local old=FindAllOf
    function FindAllOf(k)if k=="HandGrenade_HE_C" then return {stored,clone} end return old(k) end
    function stored:GetClass()return obj("HEClass")end
    function w:SpawnActor(cls,loc)clone.pos=loc return clone end
    function clone:GetWorld()return w end
    function clone:GetAttachParentActor()return nil end
    function clone:K2_GetActorLocation()return self.pos end
    function clone:GetActorEnableCollision()return true end
    function clone:K2_AddActorWorldOffset(v,sweep)
        assert(sweep)
        self.pos={X=self.pos.X+v.X,Y=0,Z=self.pos.Z+v.Z}
    end
    p.GetActorInAttachSlot=fn({{"Slot","EnumProperty"}},function(_,i)if i==6 then return bag end end)
    p.GetCurrentGrenadeCount=fn({},function()return 1 end)
    bag.GetNextAvailableGrenade=fn({},function()return stored end)
    local launched,primed,triggered
    p.ServerThrowAbsorbable=fn({{"AbsorbableToThrow","ObjectProperty"},{"InitialLocation","StructProperty"},{"InitialVelocity","StructProperty"}},function(_,g)launched=g return false end)
    p.ServerTriggerGrenade=fn({{"Grenade","ObjectProperty"}},function(_,g)triggered=g end)
    clone.SetPrimedForThrow=fn({{"Prime","BoolProperty"}},function(g)primed=g end)
    api.plan(s,r,{r,e},10)
    assert(launched==clone and not primed)
    for i=1,18 do
        api.service(s,w,10+i*.05,false)
        if clone.pos.X<645 then assert(not primed and not triggered) end
    end
    assert(primed==clone and triggered==clone and clone.pos.X>900)
    FindAllOf=old
end
do
    roster={}
    local a,p=row("Profession8_PlayerCharacterBP_C_A",0,100,0)
    local b,q=row("Profession8_PlayerCharacterBP_C_B",1,100,140)
    local s={active=0}
    local old=StaticFindObject
    local nav=obj("Nav90")
    function StaticFindObject()return nav end
    function nav:K2_ProjectPointToNavigation(_,point,out)out.ProjectedLocation=point return true end
    function nav:NavigationRaycast()return false end
    function p:K2_AddActorWorldOffset(v,swept)self.step=v end
    q.K2_AddActorWorldOffset=p.K2_AddActorWorldOffset
    api.plan(s,a,{a,b},10)
    api.plan(s,b,{a,b},10)
    api.motion(s,w,10.05,{[a.ps:GetFullName()]=a.ps,[b.ps:GetFullName()]=b.ps})
    assert(p.step and q.step and p.step.Y*q.step.Y<0)
    StaticFindObject=old
end
for _,entry in ipairs({{"Infiltrator","SMG"},{"Hunter","HandCannonEvander"},{"ARCL6","Sidearm"},{"Bosun","MachinePistol"},{"Guardian","Pistol"},{"Bones","SMG"}}) do
    roster={}
    local r,p=row(entry[1].."_PlayerCharacterBP_C_92",0,100,0)
    local e,ep=row("Enemy92",1,100,950)
    local g=weapon(entry[2],20)
    local left=weapon(entry[2],20)
    local rifle=weapon("BattleRifle",20)
    function left:GetFullName()return g:GetFullName().." left" end
    function left:K2_DestroyActor()self.destroyed=true end
    function p:GetWorld()return w end
    function p:K2_GetActorRotation()return {Yaw=0} end
    function g:GetClass()return obj(entry[2].."Class")end
    function w:SpawnActor(cls)return left end
    p.slots[1],p.slots[3]=rifle,g
    p.SetActorInAttachmentSlot_Common=fn({{"Slot","EnumProperty"},{"Actor","ObjectProperty"}},function(self,i,a)
        assert(i==4)
        self.slots[i]=a
    end)
    local s={active=0}
    api.plan(s,r,{r,e},10)
    for i=1,3 do api.service(s,w,10+i*.2,false) end
    if entry[1]=="Bones" then
        assert(not p.slots[4] and p.slots[1]==rifle and not left.firing)
    else
        assert(p.slots[1]==g and p.slots[4]==left and g.firing and left.firing,entry[1])
        ep.hidden=true
        api.service(s,w,10.8,false)
        assert(not left.firing and not g.firing and left.destroyed and not p.slots[4] and p.slots[1]==rifle)
    end
end
for _,case in ipairs({"ARCL6","Infiltrator","wall","native","ledge","air","close"}) do
    roster={}
    local r,p=row((case=="Infiltrator" and case or "ARCL6").."_PlayerCharacterBP_C_93",0,100,0)
    local e=row("Enemy93",1,100,case=="close" and 900 or 1900)
    local s={active=0}
    p.CharacterMovement={MovementMode=case=="air" and 3 or 1}
    local nav=obj("Navigation")
    local old=StaticFindObject
    function StaticFindObject()return nav end
    function nav:K2_ProjectPointToNavigation(world,q,out)
        out.ProjectedLocation=q
        return case~="ledge"
    end
    function nav:NavigationRaycast()return false end
    function p:K2_AddActorWorldOffset(v,sweep,hit)
        assert(sweep and v.X<=40 and v.X>0)
        if case=="wall" then hit.bBlockingHit=true else r.pos.X=r.pos.X+v.X end
    end
    local key=r.ps:GetFullName()
    api.plan(s,r,{r,e},10)
    if case=="native" then r.pos.X=350 end
    for i=1,20 do api.motion(s,w,10+i*.04,{[key]=r.ps}) end
    local expected=({ARCL6=1200,Infiltrator=800,native=350,close=700})[case] or 0
    assert(math.abs(r.pos.X-expected)<1,case..r.pos.X)
    assert(not next(s.dashes or {}))
    if case~="air" then
        api.plan(s,r,{r,e},11)
        assert(not next(s.dashes))
    end
    StaticFindObject=old
end
do
    local old=FindAllOf
    local b,col=obj("CaptureBall"),obj("GrabCollider")
    b.GrabCollider=col
    function b:GetWorld()return w end
    function b:K2_GetActorLocation()return {X=0,Y=0,Z=0}end
    function b:GetAttachParentActor()return self.parent end
    local count=0
    function col:GetCollisionEnabled()return 1 end
    function col:GetGenerateOverlapEvents()return true end
    function col:SetGenerateOverlapEvents(on)if on then count=count+1 end end
    local balls={b}
    function FindAllOf(id)assert(id=="CaptureBall")return balls end
    local r=row("Nearby",0,100,90)
    local s={}
    local function check(t)api.watchDrone(s,w,{r},t)end
    b.parent=r.ps
    for i=0,15 do check(i)end
    b.parent=nil
    balls[2]=b
    for i=16,31 do check(i)end
    balls[2]=nil
    for i=32,41 do check(i)end
    assert(count==0)
    check(42) check(43)
    assert(count==1)
    FindAllOf=old
end
do
    local r,p=row("ARCL6_PlayerCharacterBP_C_busy",0,100,0)
    local e=row("Enemy",1,100,1700)
    p.CharacterMovement={MovementMode=1}
    p.CanUseQuickSkill=fn({},function()return false end)
    local key=r.ps:GetFullName()
    local s={active=0,weaponJobs={[key]={dual=true}}}
    assert(api.tryDash(s,r,{r,e},12) and s.dashes[key].length==1200)
end
for _,case in ipairs({"arc","calima","dead","cooldown","flush","respawn"}) do
    roster={}
    local arc=case=="arc"
    local r,p=row((arc and "ARCL6" or "Infiltrator").."_PlayerCharacterSkill95"..case,0,100,0)
    local e=row("Enemy95",1,100,1800)
    local key=r.ps:GetFullName()
    local s={active=0}
    p.CharacterMovement={MovementMode=1}
    p.QuickSkill=obj(arc and "PowerSlideSkillBP_C_InputOnly" or "PlayerDashSkillBP_C_InputOnly")
    local down,up,push=0,0,0
    p.IsQuickSkillAvailable=fn({},function()return case~="cooldown" end)
    p.QuickSkillPressed=fn({},function()down=down+1 end)
    p.QuickSkillReleased=fn({},function()up=up+1 end)
    function p:IsQuickSkillActive()return down>up end
    function p:K2_AddActorWorldOffset()push=push+1 end
    local started=api.tryDash(s,r,{r,e},10)
    if case=="cooldown" then assert(not started and down==0)
    else
        assert(started and down==1 and up==0 and (not arc or r.c.focus==e.c:K2_GetPawn()),case)
        local j=s.dashes[key]
        if case=="dead" then p.hp=0
        elseif case=="flush" then api.cancelDash(j,r.ps) api.cancelDash(j,r.ps)
        elseif case=="respawn" then function r.c:K2_GetPawn()return obj("replacement")end
        else p.CharacterMovement.MovementMode=3 end
        for i=1,40 do
            api.motion(s,w,10+i*.05,{[key]=r.ps})
            if i==4 and (arc or case=="calima") then assert(up==(arc and 0 or 1)) end
        end
        assert(push==0 and up==(case=="respawn" and 0 or 1) and not s.dashes[key],case)
    end
end
for _,arc in ipairs({true,false}) do
    roster={}
    local r,p=row((arc and "ARCL6" or "Infiltrator").."_PlayerCharacterBP_C_96",1,100,0)
    local e=row("Enemy96",0,100,1700)
    local key=r.ps:GetFullName()
    local s={active=0,weaponJobs={[key]={dual=true}}}
    p.CharacterMovement={MovementMode=1}
    local skill=obj(arc and "PowerSlideSkillBP_C" or "PlayerDashSkillBP_C")
    p.QuickSkill=skill
    local count,stop,wrong,checked=0,0,0,false
    p.IsQuickSkillActive=fn({{"bForUI","BoolProperty"}},function(_,ui)checked=ui==false return count>stop end)
    p.IsQuickSkillAvailable=fn({},function()return true end)
    skill.CanActivate=fn({},function()return 0 end)
    skill.ActivateSkill=fn({},function(self)assert(self==skill) count=count+1 end)
    skill.DeactivateSkill=fn({},function(self)assert(self==skill) stop=stop+1 end)
    if not arc then skill.ButtonReleased=skill.DeactivateSkill end
    assert(api.tryDash(s,r,{r,e},10))
    local j=s.dashes[key]
    assert(j.input=="ActivateSkill" and count==1 and checked)
    assert(j.release==(arc and "DeactivateSkill" or "ButtonReleased"))
    for i=1,40 do api.motion(s,w,10+i*.04,{[key]=r.ps}) end
    assert(j.active and not j.assist and stop==1 and wrong==0 and not next(s.dashes))
end
for _,case in ipairs({"sprint","blocked","silent","normal"}) do
    roster={}
    local arc=case=="sprint" or case=="blocked"
    local r,p=row((arc and "ARCL6" or "Infiltrator").."_PlayerCharacter97"..case,1,100,0)
    local e=row("Enemy97",0,100,1900)
    local key=r.ps:GetFullName()
    local s={active=0}
    p.CharacterMovement={MovementMode=1,MaxWalkSpeed=420}
    p.bSprinting=false
    function p:CanSprint()return true end
    local nav=obj("Navigation97")
    local old=StaticFindObject
    function StaticFindObject()return nav end
    function nav:K2_ProjectPointToNavigation(world,q,out)out.ProjectedLocation=q return true end
    function nav:NavigationRaycast()return false end
    function p:K2_AddActorWorldOffset(v,sweep)assert(sweep) r.pos.X=r.pos.X+v.X end
    local function invalid()return case=="blocked" or arc and not p.bSprinting end
    p.QuickSkill=obj("Skill97"..case)
    p.QuickSkill.CanActivate=fn({},function()return invalid() and 8 or 0 end)
    local now,down,up=0
    p.IsQuickSkillAvailable=fn({},function()return not invalid()end)
    p.QuickSkillPressed=fn({},function()down=now end)
    p.QuickSkillReleased=fn({},function()up=now end)
    function p:IsQuickSkillActive()return case~="silent" and down~=nil and not up end
    assert(api.tryDash(s,r,{r,e},10))
    local j=s.dashes[key]
    for i=1,55 do now=i*.04 api.motion(s,w,10+now,{[key]=r.ps}) end
    assert(not p.bSprinting and p.CharacterMovement.MaxWalkSpeed==420 and not next(s.dashes),case)
    if case~="blocked" then assert((arc and up-down>=.65 and up-down<.70) or (not arc and up-down<=.08),case) end
    if case=="blocked" or case=="silent" then assert(j.assist and math.abs(r.pos.X-(arc and 1200 or 800))<1,case)
    else assert(j.active and not j.assist,case) end
    StaticFindObject=old
end
do
    local r,p=row("ARCL6_PlayerCharacter98",0,100,0)
    local e=row("Enemy98",1,100,1800)
    local s={active=0,motionEnabled=true}
    local k=r.ps:GetFullName()
    p.CharacterMovement={MovementMode=1}
    local released,active,samples=false,true,0
    function p:AddMovementInput(v,amount,force)
        assert(v.X==1 and v.Y==0 and amount==1 and force)
        if released then samples=samples+1 end
    end
    p.QuickSkillPressed=fn({},function()end)
    p.QuickSkillReleased=fn({},function()released=true end)
    p.IsQuickSkillAvailable=fn({},function()return true end)
    assert(api.tryDash(s,r,{r,e},10))
    function p:IsQuickSkillActive()return active end
    for i=1,20 do api.motion(s,w,10+i*.05,{[k]=r.ps}) end
    assert(released and samples>=6 and api.arcPending(s))
    active=false
    api.motion(s,w,11.05,{[k]=r.ps})
    assert(not api.arcPending(s))
    local last=samples
    api.motion(s,w,11.1,{[k]=r.ps})
    assert(last==samples)
end
for _,moving in ipairs({true,false}) do
    local r,p=row("Infiltrator_PlayerCharacter98",0,100,0)
    local e=row("Enemy98",1,100,1800)
    local s={active=0}
    local key=r.ps:GetFullName()
    p.CharacterMovement={MovementMode=1}
    function p:GetVelocity()return {X=0,Y=moving and -450 or 0,Z=0}end
    function r.c:GetControlRotation()return {Yaw=90}end
    local added,up=0,0
    function p:AddMovementInput()added=added+1 end
    p.QuickSkillPressed=fn({},function()end)
    p.QuickSkillReleased=fn({},function()up=up+1 end)
    p.IsQuickSkillAvailable=fn({},function()return true end)
    assert(api.tryDash(s,r,{r,e},10))
    local j=s.dashes[key]
    assert(math.abs(j.dx)<.001 and j.dy==(moving and -1 or 1))
    api.motion(s,w,10.05,{[key]=r.ps})
    assert(up==1 and added==0 and not r.c.focus)
end
for _,arc in ipairs({true,false}) do
    local r,p=row((arc and "ARCL6" or "Infiltrator").."_PlayerCharacter99",0,100,0)
    local s={active=0}
    local key=r.ps:GetFullName()
    p.CharacterMovement={MovementMode=1}
    function p:GetVelocity()return {X=0,Y=525,Z=0}end
    p.QuickSkillPressed=fn({},function()end)
    p.QuickSkillReleased=fn({},function()end)
    p.IsQuickSkillAvailable=fn({},function()return true end)
    assert(not api.tryDash(s,r,{r},.5))
    assert(api.tryDash(s,r,{r},1.25))
    local j=s.dashes[key]
    assert(j.direction=="route" and j.dx==0 and j.dy==1 and not r.c.focus)
    api.cancelDash(j,r.ps)
    s.dashes={}
    local e=row("Enemy99",1,100,850)
    assert(api.tryDash(s,r,{r,e},10))
    j=s.dashes[key]
    if arc then assert(math.abs(j.dy)>.8 and j.direction=="combat diagonal")
    else assert(j.dx==0 and j.dy==1 and j.direction=="velocity") end
end
do
 local run=assert(load(code.."\nreturn trackedRun"))()
 local p=obj("PlayerGuard105")
 local changes={}
 p.SetSprintEnabled=fn({{"bEnable","BoolProperty"},{"Key","NameProperty"}},function(_,v,key)
    assert(key=="RevivalTrackedRun")
    changes[#changes+1]=tostring(v)
 end)
 local old=FName
 function FName(n)return n end
 run.native(p,true) run.native(p,true) run.native(p,false)
 FName=old
 assert(table.concat(changes,",")=="false,true")
end

for _,case in ipairs({{"Infiltrator","Shotgun","SMG",true},{"Salters","Launcher","Pistol",true},{"Infiltrator","Rifle","SMG",false},{"Guardian","Shotgun","SMG",false}}) do
 for _,ammo in ipairs({0,12}) do
    roster={}
    local r,p=row(case[1].."_PlayerCharacterBP_C",0,100,0)
    local foe=row("FarTarget",1,100,2000)
    local s={active=0}
    local primary,secondary=weapon(case[2],8),weapon(case[3],ammo)
    p.slots[1],p.slots[3]=primary,secondary
    local live={r,foe}
    api.plan(s,r,live,10)
    assert(p.slots[1]==primary)
    foe.pos.X=2001
    api.plan(s,r,live,11)
    if case[4] and ammo>0 then
        assert(p.slots[1]==secondary,case[1])
        for i=1,3 do api.service(s,w,11+i*.15,false) end
        assert(secondary.firing and not primary.firing,case[1])
        foe.pos.X=2000
        api.service(s,w,11.6,false)
        assert(p.slots[1]==primary and p.slots[3]==secondary)
    else assert(p.slots[1]==primary) end
 end
end

for _,case in ipairs({{"Infiltrator","MachinePistol"},{"Hunter","HandCannonEvander"},{"ARCL6","Sidearm"}}) do
 roster={}
 local r,p=row(case[1].."_PlayerCharacterBP_C_Dual",0,100,0)
 local foe=row("TargetDual",1,100,2350)
 local a,b=weapon(case[2],12),weapon(case[2],12)
 function b:GetFullName()return a:GetFullName().." offhand" end
 local ammo,calls=12,0
 function b:GetAmmoInClip()return ammo end
 b.Reload=fn({},function()calls=calls+1 end)
 p.slots[1],p.slots[3]=a,b
 local s={active=0}
 assert(api.plan(s,r,{r,foe},10))
 for i=1,3 do api.service(s,w,10+i*.2,false) end
 assert(p.slots[4]==b and a.firing and b.firing)
 ammo=0
 api.service(s,w,11,false)
 api.service(s,w,11.2,false)
 assert(calls==1 and a.firing and not b.firing and p.slots[4]==b)
 api.service(s,w,11.6,false)
 p.slots[3],p.slots[4]=b,nil
 api.service(s,w,11.8,false)
 assert(calls==1 and p.slots[4]==b and not b.firing)
 ammo=12
 api.service(s,w,12.2,false)
 api.service(s,w,12.4,false)
 assert(b.firing and a.firing and calls==1)
 api.service(s,w,12.6,true)
 assert(not a.firing and not b.firing and p.slots[3]==b)
end

for _,both in ipairs({false,true}) do
 roster={}
 local r,p=row("ARCL6_PlayerCharacterBP_C_Dual",0,100,0)
 local foe=row("TargetARC",1,100,1500)
 local a,b=weapon("Pistol",12),weapon("Pistol",12)
 function b:GetFullName()return a:GetFullName().." offhand" end
 for _,g in ipairs({a,b}) do
    g.clip,g.calls=12,0
    function g:GetAmmoInClip()return self.clip end
    g.Reload=fn({},function(self)self.calls=self.calls+1 end)
 end
 p.slots[1],p.slots[4]=a,b
 local s={active=0}
 assert(api.plan(s,r,{r,foe},10))
 for i=1,3 do api.service(s,w,10+i*.2,false) end
 assert(a.firing and b.firing)
 a.clip=0
 if both then b.clip=0 end
 api.service(s,w,11,false)
 api.service(s,w,11.2,false)
 assert(a.calls==1 and not a.firing and b.calls==(both and 1 or 0) and b.firing==not both)
 api.service(s,w,11.6,false)
 a.clip,b.clip=12,12
 api.service(s,w,11.8,false)
 assert(a.firing and b.firing and a.calls==1 and p.slots[4]==b)
 api.service(s,w,12,true)
end
