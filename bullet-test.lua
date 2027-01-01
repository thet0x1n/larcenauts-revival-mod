local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local update=assert(load(code.."\nreturn bulletMarks"))()
local function obj(n)
 return {IsValid=function()return true end,GetFullName=function()return n end}
end
local function array(...)
 local a={...}
 function a:ForEach(fn)for i,x in ipairs(self)do fn(i,{get=function()return x end})end end
 return a
end
local function row(n)
 return {DecalMaterials=array(obj("Material /Game/"..n)),LifeTime=3,OpacityFadeTime=1,DecalQuota=20,DecalOverlapNormalDot=.8,DecalOverlapPercentage=.3,Decals={}}
end
local w=obj("Lobby")
local m=obj("EffectsManager local")
function m:GetWorld()return w end
local a,b,c=row("MI_BulletHole"),row("BloodImpactDecal"),row("MI_HumanFootSteps")
m.DecalTypes=array(a,b,c)
local s={}
local gs={EffectsManager=m}
update(s,w,gs,{},0)
assert(s.markCount==3 and a.LifeTime>1e7 and a.OpacityFadeTime==0 and a.DecalQuota>=1024 and a.DecalOverlapNormalDot>1)
assert(b.DecalQuota>=1024 and b.LifeTime==1e8 and c.LifeTime==1e8)
for i=1,25000 do
 if i%500==0 then update(s,w,gs,{},i) end
 assert(i<a.DecalQuota)
 a.Decals[i]=i
end
local old=a.DecalQuota
update({},obj("Next map"),gs,{},0)
assert(a.DecalQuota==old)
local fx=assert(load(code.."\nreturn cameraFX"))()
local scorch=row("MI_Scorch")
m.DecalTypes=array(a,b,c,scorch)
update(s,w,gs,{},26000)
assert(s.markCount==4 and scorch.LifeTime==1e8 and s.scorchPath=="/Game/MI_Scorch")
local api=obj("gameplay")
local count=0
function api:SpawnDecalAtLocation(world,mat,size,pos,rot,life)
 assert(world==w and mat:GetFullName()==s.scorchPath and life==0 and rot.Pitch==-90)
 count=count+1 return obj("mark")
end
function StaticFindObject(path)if path:find("GameplayStatics") then return api end return obj(path) end
local ac=obj("audio")
ac.Sound=obj("SoundCue /Game/Bomb.Grenade_Explosion")
ac.bAllowSpatialization=true
function ac:GetWorld()return w end
function ac:IsPlaying()return true end
function ac:K2_GetComponentLocation()return {X=3500,Y=0,Z=80} end
function FindAllOf()return {ac}end
fx.blast({},nil,1,s,w)
fx.blast({},nil,1.1,s,w)
assert(count==1 and not fx.enabled)
fx.blast({},nil,2,s,w)
assert(count==2)
local mine=obj("BP_ARCL6_Mine_C Lobby.Mine_1")
local player=obj("local")
function player:K2_GetActorLocation()return {X=0,Y=0,Z=0}end
function mine:K2_GetActorLocation()return {X=400,Y=0,Z=0}end
mine.GetWorld=m.GetWorld
w.GameState={AllPlayerDeployables=array(mine)}
function FindAllOf()return {}end
local r={}
fx.enabled=true
fx.blast(r,player,3,s,w)
fx.blast(r,player,3.2,s,w)
w.GameState.AllPlayerDeployables=array()
fx.blast(r,player,3.3,s,w)
assert(count==2 and not r.kick)
fx.blast(r,player,3.42,s,w)
assert(count==3 and r.kick==1.875)
r.kick=nil
function FindAllOf()return {ac}end
ac.Sound=obj("SoundCue /Game/Arc.Mine_Blast")
ac.K2_GetComponentLocation=mine.K2_GetActorLocation
fx.blast(r,player,3.66,s,w)
assert(count==3 and not r.kick)
function FindAllOf()return {}end
w.GameState.AllPlayerDeployables=array(mine)
fx.blast(r,player,4,s,w)
fx.blast(r,player,4.3,s,w)
w.GameState.AllPlayerDeployables=array()
function w.GameState:IsMatchBetweenRounds()return true end
fx.blast(r,player,4.5,s,w)
function w.GameState:IsMatchBetweenRounds()return false end
fx.blast(r,player,4.7,s,w)
fx.blast(r,player,4.9,s,w)
assert(count==3 and not r.kick)
fx.enabled=false
w.GameState.AllPlayerDeployables=array(mine)
fx.blast(r,nil,5.2,s,w)
w.GameState.AllPlayerDeployables=array()
fx.blast(r,nil,5.5,s,w)
fx.blast(r,nil,5.7,s,w)
assert(count==4 and not r.kick)
function FName(x)return x end
function FString(x)return x end
local title="Relay"
function StaticFindObject(path)return {GetTableEntrySourceString=function()return title end}end
update({index=1},w,gs,{},10)
assert(c.LifeTime==1e8)
title="Hazard Pay"
local hazardState={index=1}
update(hazardState,w,gs,{},10)
assert(c.LifeTime==1e8 and c.DecalQuota>=1024 and c.OpacityFadeTime==0)
for i=1,950 do c.Decals[i]=true end
update(hazardState,w,gs,{},14)
assert(c.DecalQuota>1900)
local imports,reused=0,0
local dynamic=obj("MaterialInstanceDynamic /Game/Test.Private")
local texture=obj("Texture2D /Game/Test.Crater")
local original=obj("Texture2D /Game/Test.Scorch")
function dynamic:K2_GetTextureParameterValue(k)if k=="DecalTexture" then return self.bound or original end end
function dynamic:SetTextureParameterValue(k,v)assert(k=="DecalTexture") self.bound=v end
function api:ImportFileAsTexture2D(world,file)assert(world==w and file:find("Crater.png")) imports=imports+1 return texture end
function api:SpawnDecalAtLocation()
 local o=obj("DecalComponent /Game/Test.Blast")
 function o:CreateDynamicMaterialInstance()return dynamic end
 function o:SetDecalMaterial(mat)assert(mat==dynamic) reused=reused+1 end
 return o
end
function StaticFindObject(path)
 if path:find("GameplayStatics") or path:find("KismetRenderingLibrary") then return api end
 if path=="/Game/Test.Private" then return dynamic end
 return obj("Material "..path)
end
function FindAllOf()return {ac}end
local worldState={scorchPath="/Game/Test.Scorch"}
fx.blast({},nil,20,worldState,w)
fx.blast({},nil,21,worldState,w)
assert(imports==1 and reused==1 and dynamic.bound==texture)
assert(not worldState.craters and not fx.depth and not fx.rimGeometry)
local sal=obj("Salters_PlayerCharacterBP_C local")
sal.GetCurrentGrenadeCount=function(self)return self.count end
sal.count=2
local grenade=obj("SaltersGrenadeBP_C Lobby.grenade")
grenade.GetWorld=m.GetWorld
function grenade:GetVelocity()return {X=350,Y=0,Z=0}end
function grenade:K2_GetActorLocation()return {X=111,Y=234,Z=6}end
local flying=true
function FindAllOf(c)if c=="HandGrenadeBase" and flying then return {grenade} end return {} end
local sample={}
fx.blast(sample,sal,24,worldState,w)
sal.count=1
fx.blast(sample,sal,24.1,worldState,w)
flying=false
fx.blast(sample,sal,24.31,worldState,w)
assert(reused==1)
fx.blast(sample,sal,24.52,worldState,w)
assert(reused==2)
function FindAllOf(c)if c=="AudioComponent" then return {ac}end return {}end
ac.Sound=obj("SoundCue /Game/Salters.Prof5_Gren_Blast_Cue")
ac.K2_GetComponentLocation=grenade.K2_GetActorLocation
fx.blast(sample,sal,24.85,worldState,w)
assert(reused==2)
function ac:K2_GetComponentLocation()return {X=550,Y=30,Z=0}end
fx.sliding=true
fx.blast(sample,sal,25.15,worldState,w)
assert(reused==3)
local rockImports,neutral=0,0
local originalImport=api.ImportFileAsTexture2D
function api:ImportFileAsTexture2D(world,file)if file:find("Rock.png") then rockImports=rockImports+1 return texture end return originalImport(self,world,file) end
local actor=obj("Actor /Blast")
local launched,rocks=0,{}
function actor:SetLifeSpan(n)assert(n==10) self.life=n end
function actor:AddComponentByClass(cls)
 local part=obj("Component /Rock"..(#rocks+1))
 function part:CreateDynamicMaterialInstance()
  local mid=obj("rockMID")
  function mid:K2_GetVectorParameterValue(k)if k=="Tint" then return {R=0,G=0,B=0} end end
  function mid:SetVectorParameterValue(k,c)assert(k=="Tint" and c.R>=1 and c.R==c.B) neutral=neutral+1 end
  function mid:K2_GetTextureParameterValue(k)if k=="Diffuse" then return self.tex or original end end
  function mid:SetTextureParameterValue(k,v)assert(k=="Diffuse") self.tex=v end
  return mid
 end
 part.GetWorld=m.GetWorld
 if cls:GetFullName():find("ProceduralMeshComponent") then rocks[#rocks+1]=part end
 function part:SetRelativeScale3D(v)self.scale=v.X end
 function part:SetSphereRadius(r)assert(r>=3.4 and r<=7.61) end
 function part:SetCollisionResponseToChannel(c,v)assert(c==0 and v==2)end
 function part:SetPhysicsLinearVelocity(v)assert(v.Z>=285 and v.X^2+v.Y^2>10000) launched=launched+1 end
 function part:CreateMeshSection(k,v,i)assert(#v==120 and #i==120 and i[2]==2)end
 function part:GetNumSections()return 1 end
 return setmetatable(part,{__index=function()return function()end end})
end
function w:SpawnActor()return actor end
function api:MakeTransform(center)return center end
function api:LineTraceSingle(world,a,b,ch,complex,ignore,draw,hit)
 hit.ImpactNormal={Z=1}
 hit.ImpactPoint=b
 return true
end
local saved=StaticFindObject
local rockTexturePath="/Game/Test.Crater"
function StaticFindObject(path)
 if path:find("Kismet")then return api end
 if path==rockTexturePath then return texture end
 local i=path:match("^/Rock(%d+)$")
 if i then return rocks[tonumber(i)] end
 return saved(path)
end
function FindAllOf(cls)
 if cls=="AudioComponent" then return {ac} end
 if cls=="MaterialInstanceConstant" then return {obj("MaterialInstanceConstant /Game/M.MI_Rock_Dark")} end
 return {}
end
fx.sliding=false
local test={scorchPath="/Game/Test.Scorch"}
for j=1,9 do fx.blast({},nil,30+j,test,w) end
assert(actor.life==10 and #test.chipGroups==9 and launched==126 and #rocks==126)
fx.fadeChips(test,w,40)
assert(rocks[1].scale==.5)
fx.fadeChips(test,w,49)
assert(#test.chipGroups==0)
assert(test.rockBound and rockImports==1)
assert(neutral==126)
local apply,opts,fog=assert(load(code.."\nreturn bulletMarks,cameraFX,smoke"))()
for mask=0,15 do
 local rows={row("MI_BulletHole"),row("BloodImpactDecal"),row("MI_HumanFootSteps"),row("MI_Scorch")}
 for i,key in ipairs({"bullets","blood","footprints","blasts"})do
  opts[key]=mask & (1<<(i-1))~=0
 end
 m.DecalTypes=array(table.unpack(rows))
 apply({},w,gs,{},1)
 for i,v in ipairs(rows)do
  assert((v.LifeTime==1e8)==(mask & (1<<(i-1))~=0))
 end
end
fog.fog=false
local state={}
fog.record(state,w,20,{X=0,Y=0,Z=0},30)
assert(not state.fireZones and not state.clouds)
opts.blasts=false opts.enabled=true
function FindAllOf(k)if k=="AudioComponent" then return {ac}end return {}end
ac.Sound=obj("SoundCue /Game/Bomb.Grenade_Explosion")
function ac:K2_GetComponentLocation()return {X=400,Y=0,Z=0}end
local shakeOnly={}
opts.blast(shakeOnly,player,35,state,w)
assert(shakeOnly.kick and not state.lastMarks and not state.chipGroups)
