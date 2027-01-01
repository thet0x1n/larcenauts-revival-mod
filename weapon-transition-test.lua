-- Test against the observed Firestorm signature, including a missing offhand.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=f:read("*a");f:close()
assert(not src:find("GetSelectedWeapon%s*%(%s*%)"))
local code=assert(src:match('^(.-)log%("Loaded v1%.54%.'))
local held,stable,sight=assert(load(code.."\nreturn heldShots,stableWeaponOwner,inspectSight"))()
local function obj(n)
 return {GetFullName=function() return n end,IsValid=function()return true end}
end
local pc=obj("player")
local pawn=obj("Hunter_PlayerCharacterBP_C local")
function pc:K2_GetPawn()return pawn end
function pawn:GetController()return pc end
function pc:IsWaitingForRespawn()return self.wait end
local function gun(n,ammo)
 local g=obj(n.."_WeaponBP_C local")
 g.ammo=ammo
 function g:GetAmmoInClip() return self.ammo end
 return g
end
local sg=gun("Shotgun",5)
local smg=gun("SMG",45)
local heldGun=sg
local calls,bad,bursts,hits=0,0,0,0
function pawn:GetWeaponInAttachSlot(slot) if slot==1 then return heldGun end end
function pawn:GetActorInAttachSlot()return nil end
function pawn:GetSelectedWeapon(...)
 calls=calls+1
 if select("#",...)~=1 or (...)~=0 then bad=bad+1 error("expected 1 parameter") end
 return nil
end
function sg:GetBurstCounterValue()bursts=bursts+1 end
smg.GetBurstCounterValue=sg.GetBurstCounterValue
local lib=obj("lib")
function FString(s)return s end
function lib:SubmitBytes()hits=hits+1 end
function FindAllOf()return {} end
local s={}
for i=0,2 do assert(not stable(s,pc,i*.25)) end
assert(stable(s,pc,.75))
local rec={hands={},specialist="Infiltrator"}
for i=1,750 do
 if i==135 then heldGun=smg end
 if i==610 then heldGun=sg end
 if i==150 or i==625 then heldGun.ammo=heldGun.ammo-1 end
 held(rec,pawn,i*.04,lib)
end
assert(calls==0 and bursts==0 and hits==3)
heldGun=nil
held(rec,pawn,31,lib)
assert(calls==0)
held(rec,pawn,31.3,lib)
assert(calls==1)
sight({},pc,32)
assert(calls==2 and bad==0)
pc.wait=true
assert(not stable(s,pc,32))
pc.wait=false
assert(not stable(s,pc,32.25))
print("Weapon swap, single-hand, empty slots, sight, respawn and arity checks passed")
local magazine=obj("ShotgunWeaponReloadMagazineBP_C test")
local probes=0
function magazine:GetAmmoInClip()probes=probes+1 end
function magazine:GetHolstered()probes=probes+1 end
function pawn:GetWeaponInAttachSlot(slot)if slot==1 then return sg else return magazine end end
function pawn:GetActorInAttachSlot()probes=probes+1 return magazine end
for i=1,500 do held(rec,pawn,40+i*.05,lib)end
assert(probes==0 and not rec.hands.L)
print("Magazine exclusion passed")
