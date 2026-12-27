-- Run with Lua 5.4 in the source directory.
local file=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=file:read("*a") file:close()
local check=assert(load(src:match('^(.-)log%("Loaded v0%.72%.').."\nreturn heistHalf"))()
local function obj(n)
 return {IsValid=function()return true end, GetFullName=function()return n end}
end
for _,i in ipairs({19,20}) do
 local pc,ps,cam=obj("local"),obj("state"),obj("cam")
 local pawn,stale=obj("Infiltrator_PlayerCharacterBP_C new"),obj("SpectatorPawn old")
 local gm={NumPlayers=1,NumBots=7}
 local gs={round=1,left=4}
 function gs:GetCurrentRound()return self.round end
 function gs:GetBetweenRoundsSecondsRemaining()return self.left end
 function gs:HasMatchEnded()return self.ended end
 function pawn:GetController()return pc end
 pc.PlayerState,pc.PlayerCameraManager=ps,cam
 local acks,stops,clears,starts=0,0,0,0
 function pc:ServerClearWaitingForClientFade()acks=acks+1 end
 function cam:StopCameraFade()stops=stops+1 end
 function cam:CameraClearFades()clears=clears+1 end
 function pc:GetViewTarget()return self.view end
 function pc:K2_GetPawn()return self.Pawn end
 function pc:IsWaitingForRespawn()return self.waiting end
 function pc:GetRespawnTimeLeft()return self.left end
 function pc:SetViewTargetWithBlend(o)self.view=o end
 function gm:RestartPlayer(c)assert(c==pc)starts=starts+1 end
 function gm:GetDefaultPawnClassForController()return obj("class") end
 function gm:PlayerCanRestart()return self.allowed end
 function ps:GetTeam()return 1 end
 ps.bOnlySpectator=false
 cam.bEnableFading=obj("TrivialObject")
 pc.Pawn,pc.view,pc.waiting=pawn,pawn,false
 local s={index=i,active=1}
 local function run(t,b)check(s,gs,gm,pc,t,b)end
 run(10,false);run(30,false)
 assert(not s.half and stops==0)
 run(50,true);run(52,true)
 assert(acks==0 and stops==0)
 gs.left=0
 run(54,true);run(54.25,true)
 assert(acks==1 and starts==0 and stops==0)
 gs.round=2
 pc.waiting=true
 run(55,false);run(56,false)
 assert(stops==0)
 pc.waiting=false
 pc.view=obj("LobbyWhileDead")
 run(57,false);run(59,false)
 assert(stops==0 and pc.view~=pawn)
 pc.view=stale
 run(60,false);run(60.25,false)
 assert(pc.view==pawn and stops==0)
 run(60.5,false)
 assert(stops==1 and clears==1)
 cam.bEnableFading=true
 run(61,false)
 assert(stops==2)
 pawn.bIsDead=true
 run(61.5,false)
 assert(not s.half and stops==2)
 pawn.bIsDead=false
 pc.Pawn,pc.view=nil,nil
 run(100,true);run(101,false)
 pc.left=3;gm.allowed=true
 run(103,false)
 pc.left=0;gm.allowed=false
 run(104,false)
 gm.allowed=true;ps.PawnPrivate=pawn
 run(105,false)
 assert(starts==0)
 ps.PawnPrivate=nil
 run(105.25,false);run(106,false)
 assert(starts==1)
 pc.Pawn,pc.view=pawn,pawn
 run(106.25,false);run(106.5,false)
 assert(stops==3 and starts==1)
 gs.ended=true
 run(107,false);run(110,true)
 assert(not s.half and stops==3)
 gs.ended=false;gs.round=3
 run(120,false);run(120.25,false)
 assert(stops==4)
 s.travel=true
 run(121,false)
 assert(not s.half and stops==4)
end
print("Heist halftime tests passed for both maps")
