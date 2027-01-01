local file=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=file:read("*a") file:close()
local requests=0
function StaticFindObject()return {OpenLevel=function()requests=requests+1 end}end
function FName(x)return x end
local finish,resume,peek=assert(load(src:match('^(.-)log%("Loaded v1%.54%.')..[[
podium=false
remember=function()end
return finish,continueFromLobby,function()return pending end
]]))()
local gs={GetPostMatchCountdownSecondsRemaining=function()return 8 end,HasMatchEnded=function()return true end}
local s={index=2}
finish(s,{},gs,{},60)
assert(peek() and requests==0)
local lobby={}
assert(resume(lobby,{}, {},1))
assert(resume(lobby,{}, {},3))
assert(not resume(lobby,{}, {},4) and requests==1)
gs.HasMatchEnded=function()return false end
finish({index=3},{},gs,{},70)
assert(not resume({}, {}, {},10) and requests==1)
gs.GetPostMatchCountdownSecondsRemaining=function()return 1 end
finish({index=4},{},gs,{},80)
assert(requests==2)
local timers,queue={},{}
function LoopAsync(ms,f) timers[ms]=f end
function ExecuteInGameThread(f)queue[#queue+1]=f end
function RegisterKeyBind()end
Key={F9=1}
local calls=0
function FindFirstOf()calls=calls+1 end
function FindAllOf()return {} end
assert(load(src))()
for i=1,461 do for sub=1,5 do timers[10]() end end
assert(#queue==2)
queue[1]() assert(calls==0)
queue[2]() assert(calls==1)
print("Rotation, lobby recovery, early return and dropped callback passed")
assert(not src:find("advanceDeathmatch",1,true))
for _,index in ipairs({1,2,3,19,20}) do
 local advance=assert(load(src:match('^(.-)log%("Loaded v1%.54%.')..[[
 remember=function()end
 gallery=function()end
 return finish
 ]]))()
 local game={index=index,played=true}
 local before=requests
 for left=38,1,-1 do
  gs.GetPostMatchCountdownSecondsRemaining=function()return left end
  advance(game,{},gs,{},100-left)
  assert(requests==before+(left==1 and 1 or 0))
 end
 assert(game.shown)
end
