local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v0%.72%.'));f:close()
local sample=assert(load(code.."\nreturn floorFade"))()
PropertyTypes={FloatProperty=1}
function StaticFindObject(k)return k end
function RegisterCustomProperty(t)assert(t.OffsetInternal==0x161c) end
local pc,p={}, {BaseCrouchHeight=103,BaseCrouchExtensionHeight=95,RevivalLowFadeRange=8}
function pc:IsLocalController()return self.active end
function pc:K2_GetPawn()return p end
function p:IsValid()return true end
function p:IsA(c)return c=="/Script/Firestorm.TrackedCharacter" end
sample(pc) assert(p.RevivalLowFadeRange==8)
pc.active=true
sample(pc) assert(p.RevivalLowFadeRange==1e9 and p.BaseCrouchHeight==103)
p.RevivalLowFadeRange=7
sample(pc) assert(p.RevivalLowFadeRange==7)
p.RevivalLowFadeRange=8
sample(pc) assert(p.RevivalLowFadeRange==1e9)
