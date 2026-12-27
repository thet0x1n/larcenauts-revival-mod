-- Run with Lua 5.4 from the project root.
local clock=0
local callback,queued,reads,binds=nil,0,0,0
function LoopAsync(ms,f) assert(ms==10) callback=function() for n=1,25 do clock=clock+.01 assert(f()==false) end return false end end
function ExecuteInGameThread(f) queued=queued+1 f() end
local function obj(id)
 return {IsValid=function() return true end,GetFullName=function()return id end}
end
local w=obj("World MP_SocialLobby_P")
local gs=obj("GameState")
w.AuthorityGameMode=obj("SocialLobbyGameModeBP")
w.GameState=gs
gs.GetServerWorldTimeSeconds=function()return clock end
local pc=obj("PlayerControllerBP_C MP_SocialLobby_P")
pc.GetWorld=function() return w end
pc.IsLocalController=function() return true end
local ui=obj("UI_Playlist_C selected")
ui.GetWorld=pc.GetWorld
ui.GetOwningPlayer=function()return pc end
ui.UI_PlaylistItem_Selected=obj("card")
ui.JoinButton=obj("join")
ui.AvailablePlayListNames={1,2}
ui.CurrentPlaylistIndex=0
ui.GetClass=function()return obj("Class /Game/Playlist")end
function RegisterHook() binds=binds+1 return 1 end
function FindFirstOf()return pc end
function FindAllOf(id)
 if id=="UI_Playlist_C" then reads=reads+1 return {ui} end
 return {}
end
local mode=heartbeatTestMode or "ready"
local lib=obj("BhapticsRequestLibrary")
local pulses,checks={},0
function StaticFindObject(path)
 if path=="/Script/HapticsManager.Default__BhapticsRequestLibrary" and mode~="missing" then return lib end
end
function FString(x) return x end
function lib:IsDeviceConnected(pos)
 assert(pos==201)
 checks=checks+1
 return mode~="offline" and (mode~="late" or checks>=4)
end
function lib:SubmitBytes(key,pos,motors,duration)
 if mode=="failed" then error("mock failed call") end
 assert(pos==201 and #motors==20 and motors[6]==motors[7])
 pulses[#pulses+1]={clock,motors[6],duration}
end
dofile("payload/ue4ss/Mods/CanalProbe/scripts/main.lua")
local function step(n) for i=1,n do assert(callback()==false) end end
step(80)
assert(queued==0)
step(7)
w.GameState=nil
step(3)
w.GameState=gs
step(8)
assert(reads==0)
step(1)
assert(reads==1 and binds==0)
ui.CurrentPlaylistIndex=1
step(1)
assert(binds==0)
step(2)
assert(binds==1)
step(80)
assert(binds==1)
if mode=="ready" or mode=="late" then
 assert(#pulses==2 and math.abs(pulses[2][1]-pulses[1][1]-.25)<.001)
 assert(pulses[1][2]==44 and pulses[2][2]==28)
 assert(pulses[1][3]==125 and pulses[2][3]==85)
 assert(checks>=(mode=="late" and 5 or 2))
else
 assert(#pulses==0)
 assert((mode=="offline" and checks>10) or (mode=="missing" and checks==0) or (mode=="failed" and checks>1))
end
print("Startup test passed: "..mode)
