local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=f:read("*a") f:close()
local smoke=assert(load(src:match('^(.-)log%("Loaded v1%.54%.').."\nreturn smoke"))()
local lookup,spawned={},{}
local function obj(kind,path)
 local o={IsValid=function()return true end,GetFullName=function()return kind.." "..path end}
 lookup[path]=o return o
end
function FName(s)return s end
function StaticFindObject(path)return lookup[path]end
local w=obj("World","/Map")
local dark=obj("ParticleSystem","/Dark.P_Black_Smoke_Loop")
local gun=obj("ParticleSystem","/Gun.P_Gun_Smoke")
local fire=obj("ParticleSystem","/Fire.P_Fire_Smoke")
function FindAllOf(c)assert(c=="ParticleSystem") return {fire,gun,dark}end
obj("Class","/Script/Engine.Emitter")
function w:SpawnActor(cls,pos,rot)
 local a=obj("Emitter","/Actor"..(#spawned+1))
 local comp=obj("Component","/Part"..(#spawned+1))
 a.ParticleSystemComponent=comp
 a.origin=pos
 function a:K2_SetActorLocation(v)self.loc=v end
 function a:K2_DestroyActor()self.dead=true end
 function a:GetWorld()return w end
 function a:SetLifeSpan(t)self.life=t end
 function a:SetActorEnableCollision(on)assert(not on)end
 function a:SetActorScale3D(v)self.size=v end
 function comp:SetTemplate(ps)self.ps=ps end
 function comp:SetColorParameter(k,c)self.color=c end
 function comp:SetFloatParameter(k,v)self.opacity=v end
 function comp:IsActive()return self.active end
 function comp:Deactivate()self.active=false end
 function comp:Activate()self.active=true end
 spawned[#spawned+1]=a
 return a
end
local p={X=0,Y=0,Z=0}
FString=FName
obj("Material","/Game/VFX/MaterialInstances/MI_FB_DirtHit1_2x4.MI_FB_DirtHit1_2x4")
obj("Class","/Script/Engine.StaticMeshActor")
obj("Class","/Script/ProceduralMeshComponent.ProceduralMeshComponent")
local render=obj("Lib","/Script/Engine.Default__KismetRenderingLibrary")
function render:ImportFileAsTexture2D(w,path)assert(path:find("Haze.png")) return obj("Texture","/fog") end
local mathlib=obj("Lib","/Script/Engine.Default__KismetMathLibrary")
function mathlib:MakeTransform(p)return p end
local original=w.SpawnActor
function w:SpawnActor(cls,p,r)
 local actor=original(self,cls,p,r)
 function actor:AddComponentByClass(c,manual,tr)
  local mesh=obj("ProceduralMeshComponent","/Mesh"..#spawned)
  function mesh:SetMobility(m)assert(m==2)end
  function actor:GetComponentByClass()return mesh end
  function mesh:GetWorld()return w end
  function mesh:UpdateMeshSection(k,v,n,u)actor.frame={v=v,u=u}end
  function mesh:SetCollisionEnabled()end
  function mesh:SetCastShadow()end
  function mesh:SetMaterial()end
  function mesh:CreateDynamicMaterialInstance()return self end
  function mesh:SetTextureParameterValue(k,t)self.tex=t end
  function mesh:K2_GetTextureParameterValue()return self.tex end
  function mesh:CreateMeshSection(k,v,i,n,u)
    assert(#v==364 and #i==2016 and #u==364 and #n==364)
    actor.fog=tr
  end
  return mesh
 end
 return actor
end
local s={}
smoke.blast(s,w,1,p)
local c=spawned[1].ParticleSystemComponent
assert(c.ps==dark and spawned[1].life==12 and c.color.R<.1)
c.active=false smoke.tick(s,w,2) assert(c.active)
smoke.tick(s,w,12)
assert(not c.active and c.opacity>.3 and c.opacity<.33)
smoke.tick(s,w,13) assert(#s.clouds==0)
smoke.record(s,w,14,p,4)
smoke.record(s,w,14,{X=900,Y=0,Z=0},2)
smoke.record(s,w,14,{X=0,Y=0,Z=500},2)
assert(#spawned==1)
smoke.record(s,w,18,p,2) assert(#spawned==1)
local rows={}
for i=1,2 do
 local g=obj("Rifle","/Gun"..i)
 g.ammo=30
 function g:GetAmmoInClip()return self.ammo end
 local pawn=obj("Pawn","/Pawn"..i)
 function pawn:GetWeaponInAttachSlot(slot)return g end
 rows[i]={pos={X=i*100,Y=0,Z=0},c={K2_GetPawn=function()return pawn end},gun=g,human=i==1}
end
smoke.combat(s,w,24,rows)
for _,row in ipairs(rows)do row.gun.ammo=28 end
smoke.combat(s,w,24.5,rows) assert(#spawned==1)
rows[2].gun.ammo=27
smoke.combat(s,w,25,rows)
assert(#s.clouds==1)
s.eye={X=5000,Y=0,Z=0}
local cloud=s.clouds[1]
assert(cloud.target==20)
smoke.tick(s,w,26.2)
local z=spawned[2].frame.v[1].Z
local v=spawned[2].frame.v
for i=1,364,13 do
 local width=math.sqrt((v[i+12].X-v[i+6].X)^2+(v[i+12].Y-v[i+6].Y)^2)
 assert(math.abs(width-(v[i+3].Z-v[i+9].Z))<.001)
end
smoke.record(s,w,26.3,p,3)
assert(cloud.target==24)
smoke.record(s,w,27.4,p,12)
smoke.tick(s,w,28)
assert(spawned[2].frame.v[1].Z>z and cloud.target==28 and not s.fogError)
for i=29,36 do smoke.record(s,w,i,p,1) smoke.tick(s,w,i) end
assert(cloud.parts[1].born>25 and #s.clouds==1)
smoke.tick(s,w,47.2)
assert(#s.clouds==0 and spawned[2].dead)
for i=1,12 do smoke.blast(s,w,48,{X=i*60,Y=0,Z=0})end
assert(#s.clouds==12)
smoke.tick(s,w,60.1)
assert(#s.clouds==0)
-- Standard match sample spacing, including the final rounds in a clip.
local match={}
rows[1].gun.ammo=12
smoke.combat(match,w,40,rows)
rows[1].gun.ammo=0
smoke.combat(match,w,42.1,rows)
assert(match.clouds and #match.clouds==1 and match.clouds[1].kind=="gun")
local stale={}
rows[1].gun.ammo=25
smoke.combat(stale,w,45,rows)
rows[1].gun.ammo=4
smoke.combat(stale,w,49,rows)
assert(not stale.clouds)
-- Drive the real intermediate movement check with a local player.
local team=assert(load(src:match('^(.-)log%("Loaded v1%.54%.').."\nreturn teamWeapons"))()
local ps=obj("PlayerState","/PS")
local c=obj("PlayerController","/PC")
local pawn=rows[1].c:K2_GetPawn()
c.PlayerState=ps
function c:K2_GetPawn()return pawn end
function c:GetWorld()return w end
function ps:GetOwner()return c end
function ps:GetWorld()return w end
function ps:GetTeam()return 0 end
function pawn:GetController()return c end
function pawn:K2_GetActorLocation()return rows[1].pos end
function FindAllOf(k)if k=="PlayerState" then return {ps} elseif k=="ParticleSystem" then return {gun} end return {} end
local fast={history={[c:GetFullName()]={body=pawn:GetFullName()}}}
for i=0,4 do
 rows[1].gun.ammo=30-i*3
 team.travelCheck(fast,w,50+.3*i)
end
assert(fast.clouds and #fast.clouds==1 and not fast.smokePollError)
local single={eye={X=4000,Y=0,Z=0}}
for i=1,4 do smoke.record(single,w,100+i*.1,p,1) end
assert(not single.clouds)
smoke.record(single,w,100.5,p,1)
assert(#single.clouds==1 and single.clouds[1].target==20)
local fog=single.clouds[1]
smoke.record(single,w,100.51,{X=3500,Y=0,Z=0},4)
for seq,test in ipairs({{5,7},{7,7},{8,8},{10,8},{11,9},{14,10},{17,11},{20,12},{23,13},{26,14},{29,15},{40,15}}) do
 local t=100.5+seq*.15
 if test[1]>5 then smoke.record(single,w,t,p,test[1]-fog.rounds) end
 smoke.tick(single,w,t)
 assert(fog.rounds==test[1] and fog.densityTarget==test[2]/15)
end
local dense=fog.density
smoke.tick(single,w,107)
assert(fog.rounds==0 and fog.density<dense and fog.density>7/15)
