-- Synthetic local-match tests. Run from the project root with Lua 5.4.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local draft,tactics,finish=assert(load(code.."\nseed=32007 return randomRoster,botTactics,finishSkills"))()
local function obj(id) return {IsValid=function()return true end,GetFullName=function()return id end} end
function FName(n)return {ToString=function()return n end}end
local world=obj("world")
local roster={}
local prof,skins,weapons={},{},{}
local tables={}
for kind,data in pairs({ProfessionTableRow=prof,SkinSelectionTableRow=skins,WeaponLayoutTableRow=weapons}) do
 tables[#tables+1]={GetRowStruct=function()return {GetFName=function()return FName(kind)end}end,GetRowMap=function()return data end}
end
local function weapon(id)return id=="Vampire" and "Bow" or id.."Kit" end
for _,id in ipairs({"Hunter","Guardian","ARCL6","Salters","Infiltrator","Bosun","VOD","Vampire","Bones"})do
 prof[id]={StartingUnlockedSkin=FName(id),StartingUnlockedWeaponLayouts={FName(weapon(id))}}
 weapons[weapon(id)]={}
 skins[id]={}
 skins[id.."_02"]={CompatibleProfession=FName(id)}
 skins[id.."_03"]={bIsPremiumSkin=true}
end
function FindAllOf(k)if k=="DataTable" then return tables end if k=="PlayerState" then return roster end return {} end
local original={"Hunter","Guardian","ARCL6","Salters","Infiltrator","Bosun"}
for i=1,12 do
 local ps=obj("player"..i)
 local c=obj((i==1 and "Local" or "BotAIController")..i)
 c.PlayerState=ps
 ps.GetOwner=function() return c end
 ps.GetTeamOnNextSpawn=function()return i<=6 and 0 or 1 end
 ps.GetWorld=function()return world end
 c.GetWorld=ps.GetWorld
 ps.GetProfessionOnNextSpawn=function(o)return o.ProfessionOnNextSpawn end
 ps.GetProfession=ps.GetProfessionOnNextSpawn
 ps.ProfessionOnNextSpawn=FName(original[(i-1)%6+1])
 ps.GetWeaponLayoutOnNextSpawn=function(x)return x.WeaponLayoutOnNextSpawn end
 ps.GetSkinOnNextSpawn=function(x)return x.SkinOnNextSpawn end
 roster[i]=ps
end
local pc=roster[1]:GetOwner()
local player=roster[1].ProfessionOnNextSpawn
local counts={} local variants=0
local output=print
print=function() end
local function reset()
 for i=2,12 do
 local id=original[(i-1)%6+1]
 roster[i].ProfessionOnNextSpawn=FName(id)
 roster[i].WeaponLayoutOnNextSpawn=FName(weapon(id))
 roster[i].SkinOnNextSpawn=FName(id)
 end
end
local seen={}
for j=1,500 do
 if j==101 then
    for id,row in pairs(prof) do
        weapons[id.."-Alt"]={}
        if id=="Bones" then row.StartingUnlockedWeaponLayouts[2]=FName(id.."-Alt") end
    end
    weapons["Bones-Wrong"]={CompatibleProfession=FName("Vampire")}
 end
 local picks={}
 reset()
 local s={countdown=0}
 draft(s,world,pc,3)
 assert(not s.botPicks)
 draft(s,world,pc,15)
 local requested=s.botPicks
 assert(requested and roster[1].ProfessionOnNextSpawn==player)
 local used={}
 for i,ps in ipairs(roster) do
    local id=ps:GetProfession():ToString()
    local key=ps:GetTeamOnNextSpawn()..id
    assert(not used[key])
    used[key]=true
    if i>1 then
      local layout=ps:GetWeaponLayoutOnNextSpawn():ToString()
      assert(layout==weapon(id) or (j>100 and layout==id.."-Alt"))
      if j>100 then
        assert(picks[id]~=layout)
        picks[id]=layout seen[layout]=true
      end
      local skin=ps:GetSkinOnNextSpawn():ToString()
      assert(skin==id or skin==id.."_02")
      if skin~=id then variants=variants+1 end
      counts[id]=(counts[id] or 0)+1 end
 end
 draft(s,world,pc,15.2)
 assert(s.botPicks==requested)
 for _,id in ipairs({"VOD","Bones"}) do assert(used["0"..id] or used["1"..id]) end
end
for id in pairs(counts) do assert(seen[weapon(id)] and seen[id.."-Alt"]) end
assert(variants>0 and roster[1].SkinOnNextSpawn==nil)
reset()
roster[1].ProfessionOnNextSpawn=FName("Vampire")
roster[2].ProfessionOnNextSpawn=FName("Vampire")
roster[8].ProfessionOnNextSpawn=FName("Vampire")
draft({countdown=0},world,pc,15)
assert(roster[1]:GetProfession():ToString()=="Vampire")
for i=2,12 do assert(roster[i]:GetProfession():ToString()~="Vampire") end
roster[1].ProfessionOnNextSpawn=player
reset()
prof.Vampire.StartingUnlockedWeaponLayouts={}
draft({countdown=0},world,pc,15)
for _,ps in ipairs(roster) do assert(ps:GetProfession():ToString()~="Vampire") end
assert(counts.VOD and not counts.Vampire and counts.Bones)
local n=0 for _ in pairs(counts) do n=n+1 end assert(n==8)
reset()
local s={countdown=0,active=0}
local last=table.remove(roster)
draft(s,world,pc,15.2)
assert(not s.botPicks)
table.insert(roster,last)
local function row(i)
 local ps=roster[i]
 local c=ps:GetOwner()
 local p=obj("body"..i)
 c.K2_GetPawn=function()return p end
 p.GetController=function()return c end
 return {id="b"..i,human=i==1,live=true,pos={X=i*100,Y=0,Z=0},h={stable=3,body=p:GetFullName(),id="b"..i,skillAt=1},c=c,ps=ps,team=ps:GetTeamOnNextSpawn()},p
end
local r,p=row(2)
local enemy=row(7)
local human=row(1)
local live={r,enemy,human}
local pressed,released=0,0
p.QuickSkillPressed=function()pressed=pressed+1 end
p.QuickSkillReleased=function()released=released+1 end
p.IsQuickSkillAvailable=function()return p.can end
p.IsDeploySkillAvailable=function()return false end
r.c.LineOfSightTo=function()return p.sees end
p.sees=false;p.can=true
tactics(s,r,live,5);assert(pressed==0)
p.sees=true;p.can=false
tactics(s,r,live,9);assert(pressed==0)
p.can=true
tactics(s,r,live,13);assert(pressed==1)
finish(s,world,13.2,false);assert(released==0)
finish(s,world,14,false);assert(released==1)
tactics(s,r,live,14);assert(pressed==1)
p.can=true
p.IsDeploySkillAvailable=function()return true end
p.DeploySkillPressed=function()pressed=pressed+1 end
p.DeploySkillReleased=function()released=released+1 end
tactics(s,r,live,27);assert(pressed==2)
finish(s,world,28,false);assert(released==2)
r.human=true
tactics(s,r,live,50);assert(pressed==2)
print=output
print("500 drafts passed; picks for VOD, excluded Vampire, Bones:",counts.VOD,counts.Vampire,counts.Bones)
print("LOS, cooldown, quick, deploy, player protection passed")
