-- Simulated full polling loop with no match state in the Social Lobby.
local timers,clock,press={},0,nil
function LoopAsync(ms,f) timers[ms]=f end
function ExecuteInGameThread(f) f() end
function FString(s)return s end
Key={F9=9}
function RegisterKeyBind(k,cb) assert(k==9); press=cb end
local function obj(n) return {GetFullName=function()return n end,IsValid=function()return true end} end
local pc=obj("PlayerControllerBP_C MP_SocialLobby_P")
local world=obj("World MP_SocialLobby_P")
local gs=obj("GameState")
local p=obj("Local body")
local g=obj("SMG_BP_C local")
local lib=obj("request")
world.GameState=gs
world.AuthorityGameMode=obj("SocialLobbyGameModeBP")
function gs:GetServerWorldTimeSeconds()return clock end
function pc:GetWorld()return world end
function pc:IsLocalController()return true end
function pc:K2_GetPawn()return p end
function p:GetController()return pc end
function p:GetWeaponInAttachSlot(i) if i==1 then return g end end
g.ammo=20
function g:GetAmmoInClip()return self.ammo end
function FindFirstOf()return pc end
function FindAllOf()return {} end
function StaticFindObject(k) if k:find("BhapticsRequest") then return lib end end
local beats,kicks,enabled=0,0,0
function lib:IsDeviceConnected()return self.online end
function lib:EnableHapticFeedback()enabled=enabled+1 end
function lib:SubmitBytes(key,pos,m,d)
 assert(pos==201 and #m==20)
 if key:find("Heartbeat") then beats=beats+1 else kicks=kicks+1 end
end
dofile("payload/ue4ss/Mods/CanalProbe/scripts/main.lua")
local function step(n)
 for i=1,n do
   for j=1,5 do for sub=1,5 do timers[10]() end;clock=clock+.05 end
 end
end
step(150)
assert(beats==0 and kicks==0 and enabled==1)
lib.online=true
step(7)
assert(beats==2 and kicks==0)
g.ammo=19
step(1)
assert(kicks==1)
g.bSimulatingWeaponFire=true
step(2)
assert(kicks>=4)
g.bSimulatingWeaponFire=false
lib.online=false
step(24)
local prev=kicks
g.ammo=12
step(2)
assert(kicks==prev)
lib.online=true
step(8)
assert(beats==4 and kicks==prev)
g.ammo=11
step(1)
assert(kicks==prev+1)
press()
step(3)
assert(beats==6 and enabled>=3)
world.NetDriver=obj("remote")
g.ammo=10
step(2)
assert(kicks==prev+1)
print("Lobby recoil, delayed connection, reconnect, F9 and exit passed")
