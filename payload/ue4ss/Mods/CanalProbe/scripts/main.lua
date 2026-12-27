local thunderFirst=false -- set true to test Thunderhead on first Offline Mode start
local heistFirst=false -- true requests Heist on the first Offline Mode start per launch
local rotate=true
local podium=true
local maps={"MP_Canal_V2_P","MP_CrystalMines_P","MP_FungusCove_P","MP_Anderson9_P","MP_TheThirdGorge_P","MP_UrbanCity_P"}
local modes={"TeamCaptureBall_GameModeBP","TeamTerritories_GameModeBP","TeamDeathmatch_GameModeBP"}
local playlist={}
for _,map in ipairs(maps) do
    for _,mode in ipairs(modes) do
        playlist[#playlist+1]={map=map,mode=mode,label=map.." / "..mode}
    end
end
-- Both payload levels have their own route and are exclusive to Heist.
local payload="TeamPayload_GameModeBP"
local heists={
    {map="PL_Endeavor_P",mode=payload,label="Thunderhead / Heist"},
    {map="PL_ZeroKelvin_P",mode=payload,label="Zero Kelvin / Heist"}
}
for _,item in ipairs(heists) do playlist[#playlist+1]=item end
local function log(s) print("[Larcenauts Revival Mod] "..s.."\n") end
local function get(f)
    local ok,v=pcall(f)
    if ok then return v end
end
local function valid(o) return o and get(function() return o:IsValid() end) end
local function name(o)
    if not valid(o) then return "none/unknown" end
    return get(function() return o:GetFullName() end) or "?"
end
local function val(f)
    local v=get(f)
    if v==nil then return "?" end
    return tostring(v)
end
local function ref(f)
    local ok,o=pcall(f)
    if not ok then return nil,"error" end
    if o==nil then return nil,"nil" end
    local present=get(function() return o:IsValid() end)
    if present==true then return o,name(o) end
    if present==false then return nil,"invalid" end
    return nil,"unknown"
end
local function short(s) return s:match("^%S+") or "?" end
local function empty(s) return s=="invalid" or s=="nil" end
local function field(f)
    local o=get(f)
    if valid(o) then return short(name(o)) end
    if type(o)=="number" or type(o)=="boolean" then return tostring(o) end
    return get(function() return o:ToString() end) or "?"
end
local function position(w)
    local nav=get(function() return StaticFindObject("/Script/NavigationSystem.Default__NavigationSystemV1") end)
    if not valid(nav) then nav=get(function() return FindFirstOf("NavigationSystemV1") end) end
    if not valid(nav) then log("Navigation API unavailable"); return end
    local function check(v)
        if not v then return end
        local x,y,z=get(function() return v.X end),get(function() return v.Y end),get(function() return v.Z end)
        if type(x)=="number" and type(y)=="number" and type(z)=="number" and
           math.abs(x)<100000 and math.abs(y)<100000 and math.abs(z)<30000 and x*x+y*y+z*z>1 then
            return {X=x,Y=y,Z=z+105}
        end
    end
    local origin={X=0,Y=0,Z=0}
    local out={}
    local ok,result=pcall(function()
        return nav:K2_ProjectPointToNavigation(w,origin,out,nil,nil,{X=12000,Y=12000,Z=12000})
    end)
    log("Nav projection="..tostring(ok and result==true))
    if ok and result==true then
        local point=check(out.ProjectedLocation) or check(out)
        if point then return point end
    end
    local random={}
    local worked,found=pcall(function()
        return nav:K2_GetRandomLocationInNavigableRadius(w,origin,random,18000,nil,nil)
    end)
    log("Navigable point query="..tostring(worked and found==true))
    if worked and found==true then return check(random.RandomLocation) or check(random) end
end

-- Keep identifiers and coordinates, never cache live UE objects between ticks.
local function controller(starting)
    local found=FindFirstOf("PlayerController")
    -- Do not invoke player methods on controllers from a previous world.
    if starting then
        local function candidate(c)
            local id=name(c)
            return id:find("MP_SocialLobby_P",1,true) and not id:find("BotPlayerController",1,true)
                and not id:find("Default__",1,true)
        end
        if candidate(found) then return found end
        for _,c in ipairs(get(function() return FindAllOf("PlayerController") end) or {}) do
            if candidate(c) then return c end
        end
        if valid(found) and not name(found):find("BotPlayerController",1,true) then return found end
        return
    end
    if get(function() return found:IsLocalController() end)==true and not name(found):find("BotPlayerController",1,true) then return found end
    for _,c in ipairs(get(function() return FindAllOf("PlayerController") end) or {}) do
        if valid(c) and name(c):find("PlayerControllerBP_C",1,true) and get(function() return c:IsLocalController() end)==true then return c end
    end
    return found
end
local function dead(o)
    return get(function() return o:IsActorBeingDestroyed() end)==true or
        get(function() return o.bIsDead end)==true or get(function() return o:IsDead() end)==true or
        get(function() return o.bTearOff end)==true
end
local function at(o)
    return get(function()
        local loc=o:K2_GetActorLocation()
        return {X=loc.X,Y=loc.Y,Z=loc.Z}
    end)
end
local function dist2(a,b) return (a.X-b.X)^2+(a.Y-b.Y)^2 end
local function localMatch(w,gm,pc)
    local _,driver=ref(function() return w.NetDriver end)
    if valid(w) and empty(driver) and get(function() return pc:IsLocalController() end)==true then
        for i,v in ipairs(playlist) do
            if (name(pc):find(v.map,1,true) or name(w):find(v.map,1,true)) and name(gm):find(v.mode,1,true) then return i end
        end
    end
end
local session
local function same(o,w) return valid(o) and get(function() return name(o:GetWorld()) end)==name(w) end
local function list(class) return get(function() return FindAllOf(class) end) or {} end
local function randomPoint(w,p,r,allowOther)
    local nav=get(function() return StaticFindObject("/Script/NavigationSystem.Default__NavigationSystemV1") end)
    if not valid(nav) then nav=get(function() return FindFirstOf("NavigationSystemV1") end) end
    if not valid(nav) then return end
    local o={X=p.X,Y=p.Y,Z=p.Z-105}
    local out={}
    local ok=get(function() return nav:K2_GetRandomReachablePointInRadius(w,o,out,r,nil,nil) end)
    if ok~=true and allowOther then
        out={}
        ok=get(function() return nav:K2_GetRandomLocationInNavigableRadius(w,o,out,r,nil,nil) end)
    end
    if ok==true then
        local q=out.RandomLocation or out
        local pt=get(function() return {X=q.X+0,Y=q.Y+0,Z=q.Z+105} end)
        if pt and dist2(pt,p)<(r+100)^2 and math.abs(pt.Z-p.Z)<1800 then return pt end
    end
end
local function layout(s,w)
    local base=position(w)
    if not base then return end
    local a,b=base,base
    for pass=1,2 do
        for j=1,24 do
            local p=randomPoint(w,a,10000,j>16)
            if p and dist2(a,p)>dist2(a,b) then b=p end
        end
        a,b=b,a
    end
    if dist2(a,b)<3500^2 then
        for j=1,24 do
            local p=randomPoint(w,a,5500,true)
            if p and dist2(p,a)>dist2(a,b) then b=p end
        end
        if dist2(a,b)<2500^2 then log("Retrying team separation");return end
    end
    s.home={[0]=a,[1]=b}
    log("Team centers distance="..math.floor(math.sqrt(dist2(a,b))))
end
local function place(s,w,team)
    local home=s.home[team]
    if s.count<2 then return home end
    for j=1,14 do
        local p=randomPoint(w,home,j<=8 and 2100 or 3500,j>10)
        if p and dist2(p,home)<dist2(p,s.home[1-team])*0.45 then
            local clear=true
            for _,m in pairs(s.marks) do if dist2(p,m.pos)<440^2 then clear=false break end end
            if clear then return p end
        end
    end
end
local function poolFor(gs,k)
    local n=get(function() return gs:GetTeamSpawnPool(k) end)
    if type(n)=="number" and n>=0 and n<255 then return n end
end
-- Thunderhead streams its own spawn locations. Never add competing starts
-- during pool 0 or copy them to the active round's pool.
local function thunderSync(s,w,gs,gm,t,resume)
    local round=get(function() return gs:GetCurrentRound() end)
    local attack=get(function() return gs.AttackingTeam end)
    local defense=get(function() return gs.DefendingTeam end)
    if attack~=0 and attack~=1 then attack=get(function() return gm.AttackingTeam end) end
    if attack~=0 and attack~=1 then
        if defense==0 or defense==1 then attack=1-defense else attack=nil end
    end
    local change=s.thunderLive and round~=nil and s.round~=nil and s.round~=round
    if s.phase=="InProgress" and not s.switching then s.thunderLive=true end
    if attack~=nil then s.roleKnown=true end
    if round~=nil then s.round=round end
    if resume or change then
        s.death,s.sample,s.history,s.serial=nil,nil,{},0
        s.active=t
        if not attack and not s.roleKnown and not s.fallbackFlipped then
            attack=1-(s.attack or 0)
            s.fallbackFlipped=true
        end
    end
    attack=attack or s.attack or 0
    local swap=s.attack~=nil and attack~=s.attack
    local p={[0]=poolFor(gs,0),[1]=poolFor(gs,1)}
    local key=tostring(round).."/"..attack.."/"..tostring(p[0]).."/"..tostring(p[1])
    if swap then s.history,s.serial,s.sample,s.death={},0,nil,nil end
    s.attack=attack
    if key~=s.poolKey or resume then
        log("Thunderhead round/attack/pools="..key.." swap="..tostring(swap).." roleKnown="..tostring(s.roleKnown))
        s.poolKey=key
        local total=0
        for _,a in ipairs(list("FirestormPlayerStart")) do
            if same(a,w) then total=total+1 end
        end
        log("Thunderhead map starts="..total.." generated="..s.count)
    end
end

local function generate(s,w,gs)
    if s.thunder then
        if not s.skip then log("Thunderhead native starts only; generator disabled") end
        s.skip=true
        return
    end
    if s.skip or s.count>=24 then return end
    if s.count==0 then
        for _,a in ipairs(list("FirestormPlayerStart")) do
            if same(a,w) then s.skip=true log("Existing starts preserved") return end
        end
    end
    if not s.home then layout(s,w) end
    if not s.home then return end
    local cls=StaticFindObject("/Script/Firestorm.FirestormPlayerStart")
    if not valid(cls) then return end
    for j=1,4 do
        local k=s.count%2
        local p=place(s,w,k)
        if not p then return end
        local other=s.home[1-k]
        local yaw=math.deg(math.atan(other.Y-p.Y,other.X-p.X))
        local a,id=ref(function() return w:SpawnActor(cls,p,{Pitch=0,Yaw=yaw,Roll=0}) end)
        if not a then log("Marker creation failed "..id) return end
        s.count=s.count+1
        s.marks[id]={pos=at(a) or p,team=k,num=s.count}
        pcall(function() a.bSpecialCasePlayerStart=false end)
        pcall(function() a.bAllowAnyTeam=true end)
        pcall(function() if type(a.Team)=="number" then a.Team=k end end)
        local pool=poolFor(gs,k)
        pcall(function() if pool and type(a.Pool)=="number" then a.Pool=pool end end)
        pcall(function() if a.Team==k then a.bAllowAnyTeam=false end end)
        log("marker "..s.count.." team="..val(function() return a.Team end).." any="..val(function() return a.bAllowAnyTeam end).." pool="..val(function() return a.Pool end).." desired="..tostring(pool))
        if s.count>=24 then break end
    end
end
local function markers(s,w,gs)
    if s.thunder or s.count==0 then return {} end
    local result={}
    local pools={[0]=poolFor(gs,0),[1]=poolFor(gs,1)}
    for _,a in ipairs(list("FirestormPlayerStart")) do
        local m=s.marks[name(a)]
        if m and same(a,w) and not dead(a) then
            local pool=pools[m.team]
            if pool and get(function() return type(a.Pool)=="number" and a.Pool~=pool end) then
                log("pool change marker="..m.num.." to="..pool)
                pcall(function() a.Pool=pool end)
            end
            result[#result+1]={actor=a,m=m}
        end
    end
    return result
end
local function pick(points,live,team,t)
    local best,score
    for _,x in ipairs(points) do
        local m=x.m
        if m.team==team and (m.untilTime or 0)<=t then
            local nearest,enemy=1e9,1e9
            for _,v in ipairs(live) do
                local d=dist2(v.pos,m.pos)
                nearest=math.min(nearest,d)
                if v.team~=team then enemy=math.min(enemy,d) end
            end
            local rank=math.min(enemy,9000^2)+math.min(nearest,1800^2)
            if nearest>400^2 and (not score or rank>score) then best,score=x,rank end
        end
    end
    return best
end
local function spectator(n) return short(n):lower():find("spectator",1,true)~=nil end
local function advance(r,w,s,t)
    local p,h=r.pos,r.h
    local goal=s.center
    local best
    local radius=goal and math.min(6000,math.max(1300,math.sqrt(dist2(p,goal))*1.2)) or 1800
    for j=1,7 do
        local q=randomPoint(w,p,radius,false)
        if q and dist2(p,q)>350^2 and (not best or (goal and dist2(q,goal)<dist2(best,goal))) then best=q end
    end
    if not best then log(r.id.." no reachable sample") return end
    best.Z=best.Z-105
    local ok,err=pcall(function()
        StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToLocation(r.c,best)
    end)
    local result="SimpleMove"
    if not ok then
        result=tostring(err):sub(-90)
        local filter=get(function() return StaticFindObject("/Script/NavigationSystem.NavigationQueryFilter") end)
        if valid(filter) then
            result=result.." fallback="..val(function() return r.c:MoveToLocation(best,90,true,true,true,false,filter,true) end)
        end
    end
    h.order,h.origin=t,p
    log(r.id.." advance "..result)
end
-- Private RNG, independent of the game's random number stream.
local seed=((get(function() return os.time()+math.floor(os.clock()*1000000) end) or tonumber(tostring({}):match("0x(%x+)") or "1",16))%2147483646)+1
local function draw(n)
    seed=seed*16807%2147483647
    return seed%n+1
end
local function eligible(item)
    return not ((item.map=="MP_Anderson9_P" or item.map=="MP_Canal_V2_P") and item.mode=="TeamCaptureBall_GameModeBP")
end
local function choose(previous)
    local groups,available={},{}
    for _,item in ipairs(playlist) do
        if eligible(item) and (not previous or (item.map~=previous.map and item.mode~=previous.mode)) then
            if not groups[item.mode] then
                available[#available+1]=item.mode
                groups[item.mode]={}
            end
            local group=groups[item.mode]
            group[#group+1]=item
        end
    end
    if #available==0 then return playlist[6] end
    local group=groups[available[draw(#available)]]
    return group[draw(#group)]
end
local function chooseJoin(previous)
    if thunderFirst then thunderFirst=false return heists[1] end
    if not heistFirst then return choose(previous) end
    heistFirst=false
    if previous and previous.map==heists[1].map then return heists[2] end
    if previous and previous.map==heists[2].map then return heists[1] end
    return heists[draw(2)]
end
local memory="CanalProbe-v014-draw.txt"
local function recall()
    return get(function()
        local f=io.open(memory,"r")
        if not f then return end
        local label=f:read("*l")
        f:close()
        for _,v in ipairs(playlist) do if v.label==label then return v end end
    end)
end
local function remember(v)
    local ok=pcall(function()
        local f=assert(io.open(memory,"w"))
        assert(f:write(v.label,"\n"))
        f:close()
    end)
    log("draw "..v.label.." saved="..tostring(ok))
end
local function travel(s,w,pc,t,v)
    local map="/Game/Maps/IronTurtle/"..v.map
    local opt="game=/Game/Gameplay/Core/GameModes/"..v.mode.."."..v.mode.."_C?DisableBots=0"
    if not s.travel then
        remember(v)
        s.travel=t
        log("request "..v.label)
        local ok,err=pcall(function() StaticFindObject("/Script/Engine.Default__GameplayStatics"):OpenLevel(w,FName(map),true,opt) end)
        log("OpenLevel="..tostring(ok).." "..tostring(err))
        s.retry=t+(ok and 9 or 1)
    elseif s.retry and t>=s.retry then
        s.retry=nil
        log("travel fallback="..tostring(pcall(function() pc:ConsoleCommand(FString("open "..map.."?"..opt),true) end)))
    end
end
local function objectives(s,w,gs,gm,t)
    if t<(s.probe or 0) then return end
    s.probe=t+45
    local counts={}
    local classes={"CaptureBall","CaptureBallSpawnPoint","PostMatchCharacterGalleryPosition"}
    if playlist[s.index].mode==payload then
        classes={"PayloadActor","PayloadRouteActor"}
        counts[1]="round="..val(function() return gs:GetCurrentRound() end)
        counts[2]="attackers="..field(function() return gs.AttackingTeam end)
        counts[3]="payloadState="..field(function() return gs.PayloadState end)
    end
    for _,class in ipairs(classes) do
        local n=0
        for _,a in ipairs(list(class)) do if same(a,w) then n=n+1 end end
        counts[#counts+1]=class.."="..n
    end
    if not s.scanned and t-s.active>8 then
        s.scanned=true
        local found={}
        for _,a in ipairs(list("Actor")) do
            local n=short(name(a)):lower()
            if not found[n] and (n:find("territor") or n:find("capturezone") or n:find("captureball") or n:find("payload")) and same(a,w) then
                found[n]=true counts[#counts+1]=n
            end
        end
    end
    log("mode="..short(name(gm)).." state="..short(name(gs)).." "..table.concat(counts," "))
end
-- Keep paths and statistics only. Re-resolve assets in the live world at presentation.
local function asset(o)
    if valid(o) then return name(o):match("^%S+ (/Game/[^:]+)$") end
end
local function stats(entry,ps)
    local points=get(function() return ps.PlayerScore end)
    local base=get(function() return ps.Score end)
    if type(points)=="number" then entry.points=points end
    if type(base)=="number" then entry.base=base end
    local k=get(function() return ps.Kills end)
    if type(k)=="number" then entry.kills=k end
end
local function snapshot(s,r)
    s.roster=s.roster or {}
    local key=name(r.ps)
    local e=s.roster[key] or {id=r.id}
    s.roster[key]=e
    stats(e,r.ps)
    if not r.live or (e.mesh and e.body==r.h.body) then return end
    local pawn=r.c:K2_GetPawn()
    local comp=get(function() return pawn.Mesh end)
    local mesh=asset(get(function() return comp.SkeletalMesh end))
    if not mesh then mesh=asset(get(function() return pawn:GetMesh().SkeletalMesh end)) end
    if mesh then
        e.mesh,e.body=mesh,r.h.body
        log("gallery "..r.id.." mesh="..mesh)
        if not r.human then
            log("AI spawned "..r.id.." profession="..field(function()return r.ps:GetProfession()end)
                .." layout="..field(function()return r.ps:GetWeaponLayout()end)
                .." skin="..field(function()return r.ps:GetSkin()end)
                .." anim="..short(name(get(function()return comp:GetAnimInstance()end))))
        end
    end
end
local function rank(s,w)
    local a={}
    local field
    for _,ps in ipairs(list("PlayerState")) do
        local e=s.roster[name(ps)]
        if e and same(ps,w) then stats(e,ps) end
    end
    for _,e in pairs(s.roster) do a[#a+1]=e end
    for _,key in ipairs({"points","base","kills"}) do
        local complete,high=true,0
        for _,e in ipairs(a) do
            if e[key]==nil then complete=false else high=math.max(high,e[key]) end
        end
        if complete and high>0 then field=key break end
    end
    if not field or #a<3 then log("gallery no reliable standings count="..#a) return end
    table.sort(a,function(x,y)
        if x[field]~=y[field] then return x[field]>y[field] end
        if (x.kills or 0)~=(y.kills or 0) then return (x.kills or 0)>(y.kills or 0) end
        return x.id<y.id
    end)
    for i=1,3 do log("rank "..i.." "..a[i].id.." "..field.."="..a[i][field]) end
    return a
end
local function pose(mesh,clips,rankNo)
    local skeleton=asset(get(function() return mesh.Skeleton end))
    if not skeleton then return end
    local best,priority=nil,0
    for _,clip in ipairs(clips) do
        local n=clip.path
        local score=0
        if n:find("mvp") then score=rankNo==1 and 6 or 4
        elseif n:find("winning") or n:find("victory") or n:find("winner") then score=5
        elseif n:find("idle") and (n:find("lobby") or n:find("loadout") or n:find("menu")) then score=3
        elseif n:find("idle") and not n:find("crouch") and not n:find("death") then score=1 end
        if score>priority and asset(get(function() return clip.obj.Skeleton end))==skeleton then
            best,priority=clip.obj,score
        end
    end
    return best
end
local function display(w,e,clips,rankNo,point,yaw)
    if not e.mesh then log(e.id.." missing mesh") return end
    local mesh=StaticFindObject(e.mesh)
    if not valid(mesh) then log(e.id.." mesh unloaded") return end
    local anim=pose(mesh,clips,rankNo)
    if not anim then log(e.id.." no compatible loaded pose") return end
    local a=w:SpawnActor(StaticFindObject("/Script/Engine.SkeletalMeshActor"),point,{Pitch=0,Yaw=yaw,Roll=0})
    if not valid(a) then return end
    local ok,err=pcall(function()
        a:SetActorEnableCollision(false)
        a:SetLifeSpan(24)
        local m=a.SkeletalMeshComponent
        m:SetMobility(2)
        m:SetSkeletalMesh(mesh,true)
        m:PlayAnimation(anim,true)
    end)
    if not ok then pcall(function() a:K2_DestroyActor() end) error(err) end
    log("gallery placed "..e.id.." pose="..name(anim))
end
local function gallery(s,w,pc)
    if not s.roster then return end
    local top=rank(s,w)
    if not top then return end
    local cam=pc.PlayerCameraManager
    local loc=cam:GetCameraLocation()
    local rad=math.rad(cam:GetCameraRotation().Yaw)
    local dx,dy=math.cos(rad),math.sin(rad)
    local slots={}
    for _,a in ipairs(list("PostMatchCharacterGalleryPosition")) do
        local p=same(a,w) and at(a)
        if p then
            local x,y=p.X-loc.X,p.Y-loc.Y
            local depth=x*dx+y*dy
            if depth>120 and depth<1200 and math.abs(p.Z-loc.Z)<350 then
                slots[#slots+1]={pos=p,side=y*dx-x*dy}
            end
        end
    end
    log("gallery visible markers="..#slots)
    table.sort(slots,function(a,b) return a.side<b.side end)
    local clips={}
    for _,a in ipairs(list("AnimSequence")) do
        local path=asset(a)
        if path then clips[#clips+1]={obj=a,path=path:lower():match("[^/]+$")} end
    end
    log("gallery loaded sequences="..#clips)
    for i,offset in ipairs({0,-130,130}) do
        local depth=i==1 and 330 or 365
        local p={X=loc.X+dx*depth-dy*offset,Y=loc.Y+dy*depth+dx*offset,Z=loc.Z-(i==1 and 130 or 155)}
        if #slots==3 then p=slots[({2,1,3})[i]].pos end
        local yaw=math.deg(math.atan(loc.Y-p.Y,loc.X-p.X))-90
        local ok,err=pcall(display,w,top[i],clips,i,p,yaw)
        if not ok then log("gallery failed "..tostring(err):sub(-160)) end
    end
end
-- A round is eligible only after we saw a local single-player game in progress.
-- Keep no UObject references while the world is being replaced.
local pending
local function wall()
    return get(function() return os.time() end)
end
local function remaining(gs,t)
    local left=get(function() return gs:GetPostMatchCountdownSecondsRemaining() end)
    if type(left)=="number" and left>0 and left<=180 then return left end
    local ends=get(function() return gs.WaitingPostMatchEndTime end)
    if type(ends)=="number" and ends>t and ends-t<=180 then return ends-t end
    if left==0 then return 0 end
end
local function finish(s,w,gs,pc,t)
    s.post=s.post or t
    local dt=t-s.post
    if podium and dt>=5 and not s.shown then
        s.shown=true
        local ok,err=pcall(gallery,s,w,pc)
        if not ok then log("gallery error "..tostring(err):sub(-160)) end
    end
    if not rotate then return end
    if not pending then
        pending={dest=choose(playlist[s.index]),from=s.index,stamp=wall()}
        log("rotation queued "..pending.dest.label)
    end
    local p=pending
    local left=remaining(gs,t)
    if left and left>0 and (not p.last or left~=p.last) then
        p.last=left
        p.changed=t
    end
    p.ended=p.ended or get(function()return gs:HasMatchEnded()end)==true
    p.elapsed=dt
    p.stamp=wall()
    local usable=p.last and t-p.changed<4
    p.stalled=p.last and not usable
    if not p.nextLog or dt>=p.nextLog then
        p.nextLog=dt+5
        log("rotation elapsed="..math.floor(dt).." countdown="..tostring(left).." source="..(usable and "game" or "fallback"))
    end
    -- Request travel on the last visible second. If a timer disappears, use
    -- its last sample briefly. Fall back to the previous delay for stuck timers.
    local estimate=usable and (left or (p.last-(t-p.changed))) or nil
    if (estimate and estimate<=1.25) or (not usable and dt>=22) then
        if not p.due then log("rotation due "..p.dest.label) end
        p.due=true
    end
    if p.due then travel(s,w,pc,t,p.dest) end
end
local function continueFromLobby(state,w,pc,now)
    if not pending then return false end
    local p=pending
    local stamp=wall()
    local stale=stamp and p.stamp and stamp-p.stamp>120
    -- Early exits with time still on the clock remain in the lobby.
    if stale or not rotate or not (p.due or (p.last and p.last<=2.5)
        or (p.elapsed or 0)>=5 or p.ended) then
        log("rotation cancelled on early or stale lobby return")
        pending=nil
        return false
    end
    if not state.resume then
        state.resume=now
        log("rotation lobby handoff "..p.dest.label)
    end
    if now-state.resume<1.5 then return true end
    -- Consume before requesting travel so a failed load cannot form a loop.
    pending=nil
    state.dest=p.dest
    state.request=nil
    log("rotation resuming "..state.dest.label)
    travel(state,w,pc,now,state.dest)
    return true
end
-- Offline bot preferences. The game uses internal profession names.
local shuffleBots=true
local assistSkills=true
local classes={"Guardian","Infiltrator","Hunter","Bones","Salters","ARCL6","Bosun","VOD"}
local function shuffle(a)
    for i=#a,2,-1 do local j=draw(i); a[i],a[j]=a[j],a[i] end
    return a
end
local function nextPick(ps)
    return get(function() return ps:GetProfessionOnNextSpawn():ToString() end)
end
-- Only retain row names, never a reference to a live data table or its rows.
local randomBotSkins=true
local function asId(x)
    local v=type(x)=="string" and x or get(function()return x:ToString()end)
        or get(function()return x.RowName:ToString()end)
        or get(function()return x:get():ToString()end)
    if type(v)=="string" and v~="" and v~="None" then return v end
end
local function firstId(array)
    local v=get(function()return asId(array[1])end)
    if not v then pcall(function()array:ForEach(function(_,item) v=v or asId(item) end)end) end
    return v
end
local function catalog()
    local kits,skins,layouts={},{},{}
    for _,dt in ipairs(list("DataTable")) do
        local kind=get(function()return dt:GetRowStruct():GetFName():ToString()end)
            or get(function()return dt:GetRowStruct():GetFullName():match("([^%. ]+)$")end) or ""
        if type(kind)~="string" then kind="" end
        if not kind:find("TableRow",1,true) then
            local label=name(dt):lower()
            if label:find("profession",1,true) and get(function()return dt:FindRow("Guardian").StartingUnlockedSkin end) then
                kind="ProfessionTableRow"
            elseif label:find("skin",1,true) and not label:find("weapon",1,true) and not label:find("grenade",1,true) then
                kind="SkinSelectionTableRow"
            end
        end
        if kind=="ProfessionTableRow" or kind=="WeaponLayoutTableRow" or kind:find("SkinSelectionTableRow",1,true) then
            local rows=get(function()return dt:GetRowMap()end) or {}
            for key,row in pairs(rows) do
                local id=asId(key)
                if id and kind=="ProfessionTableRow" then
                    local layout=get(function()return firstId(row.StartingUnlockedWeaponLayouts)end)
                        or get(function()return asId(row.StartingLoadout.WeaponLayout)end)
                    local skin=get(function()return asId(row.StartingUnlockedSkin)end)
                        or get(function()return firstId(row.StartingUnlockedSkin)end)
                    if skin and layout then
                        local icon=get(function()return asset(row.SelectSmallIconTexture)end)
                            or get(function()return asset(row.SelectIconTexture)end)
                            or get(function()return asset(row.TileSmTexture)end)
                        local choices={}
                        local function add(item)
                            local key=asId(item) or get(function()return asId(item:get())end)
                            if key then choices[key]=true end
                        end
                        pcall(function()row.StartingUnlockedWeaponLayouts:ForEach(function(_,v)add(v)end)end)
                        pcall(function()add(row.StartingUnlockedWeaponLayouts[2])end)
                        pcall(function()add(row.StartingLoadout.WeaponLayout)end)
                        kits[id]={layout=layout,skin=skin,icon=icon,choices=choices}
                    end
                elseif id and kind=="WeaponLayoutTableRow" then
                    layouts[id]=get(function()return asId(row.CompatibleProfession)end)
                        or get(function()return asId(row.Profession)end) or true
                elseif id then
                    skins[id]={owner=get(function()return asId(row.CompatibleProfession)end)
                        or get(function()return asId(row.Profession)end),
                        premium=get(function()return row.bIsPremiumSkin end)==true}
                end
            end
        end
    end
    for _,id in ipairs(classes) do
        local kit=kits[id]
        if kit and ((next(layouts) and not layouts[kit.layout]) or (next(skins) and not skins[kit.skin])) then
            kit=nil kits[id]=nil
        end
        if kit then
            kit.layouts={kit.layout}
            local explicit,inferred={},{}
            for key,owner in pairs(layouts) do
                if key~=kit.layout and (owner==true or owner==id) then
                    if kit.choices[key] then table.insert(explicit,key)
                    elseif owner==id or (owner==true and key:sub(1,#id+1)==id.."-") then
                        table.insert(inferred,key)
                    end
                end
            end
            local candidates=#explicit>0 and explicit or inferred
            if #candidates==1 then kit.layouts[2]=candidates[1] end
            log("AI layouts "..id.." available="..table.concat(kit.layouts,",").." candidates="..#candidates)
            kit.options={kit.skin}
            for key,info in pairs(skins) do
                local matches=info.owner==id or (not info.owner and key:sub(1,#id+1)==id.."_" and kit.skin:sub(1,#id)==id)
                if matches and key~=kit.skin and not info.premium then table.insert(kit.options,key) end
            end
            log("AI kit "..id.." layout="..kit.layout.." default="..kit.skin.." skins="..#kit.options.." portrait="..tostring(kit.icon~=nil))
        else log("AI kit unavailable "..id.." retaining native loadout") end
    end
    return kits
end
local function assignBot(s,b,id)
    local ps,kit=b.ps,s.kits[id]
    if id=="Vampire" or not kit or nextPick(ps)~=b.pick then return false end
    local oldLayout=get(function()return ps:GetWeaponLayoutOnNextSpawn():ToString()end)
    local oldSkin=get(function()return ps:GetSkinOnNextSpawn():ToString()end)
    if not oldLayout or not oldSkin then
        log("AI unavailable next spawn fields "..id)
        return false
    end
    local changed=b.pick~=id
    local skin=b.pin and b.pin.skin or randomBotSkins and kit.options[draw(#kit.options)] or (changed and kit.skin or oldSkin)
    local layout=b.pin and b.pin.layout or (changed and kit.layout or oldLayout)
    if not b.pin and kit.layouts and #kit.layouts==2 then
        local previous=kit.lastDraft
        if previous then
            layout=kit.layouts[previous==kit.layouts[1] and 2 or 1]
        else
            layout=kit.layouts[draw(2)]
        end
    end
    if not changed and oldSkin==skin and oldLayout==layout then
        if not b.pin then kit.lastDraft=layout s.botPicks[b.key]=id end
        return true
    end
    local ok,why=pcall(function()
        if oldLayout~=layout then ps.WeaponLayoutOnNextSpawn=FName(layout) end
        ps.SkinOnNextSpawn=FName(skin)
        if changed then ps.ProfessionOnNextSpawn=FName(id) end
        assert(nextPick(ps)==id and ps:GetSkinOnNextSpawn():ToString()==skin
            and ps:GetWeaponLayoutOnNextSpawn():ToString()==layout,"selection readback")
    end)
    if not ok then
        pcall(function()ps.ProfessionOnNextSpawn=FName(b.pick)end)
        pcall(function()ps.SkinOnNextSpawn=FName(oldSkin)end)
        pcall(function()ps.WeaponLayoutOnNextSpawn=FName(oldLayout)end)
        log("AI kit rollback "..id.." "..tostring(why):sub(-100))
        return false
    end
    if not b.pin then kit.lastDraft=layout s.botPicks[b.key]=id end
    log("AI roster team="..b.team.." "..b.pick.." -> "..id.." layout="..layout.." skin="..skin)
    return true
end
local function randomRoster(s,w,pc,t)
    if not shuffleBots or s.botPicks or not s.countdown or s.paused then return end
    local elapsed=t-s.countdown
    if elapsed<14.5 or elapsed>=15.6 or t<(s.draftCheck or 0) then return end
    s.draftCheck=t+0.75
    local me=pc.PlayerState
    if not valid(me) then return end
    local teams={[0]={},[1]={}}
    local reserved={[0]={},[1]={}}
    local n,foundMe=0,false
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local team=get(function() return ps:GetTeamOnNextSpawn() end)
            if team~=0 and team~=1 then team=get(function() return ps:GetTeam() end) end
            if not teams[team] then return end
            local pick=nextPick(ps)
            if name(ps)==name(me) then
                foundMe=true
                if pick and pick~="None" then reserved[team][pick]=true end
            else
                local c,id=ref(function() return ps:GetOwner() end)
                local ai=c and id:find("BotAIController",1,true) and same(c,w) and name(c.PlayerState)==name(ps)
                -- Some builds assign bot controllers only when the pawn is created.
                if not ai and (c or get(function() return ps.bIsABot end)~=true) then return end
                if not pick or pick=="None" then return end
                n=n+1
                table.insert(teams[team],{ps=ps,key=name(ps),team=team,pick=pick})
            end
        end
    end
    if not foundMe or n~=11 or #teams[0]>6 or #teams[1]>6 then return end
    s.botPicks={}
    s.kits=catalog()
    local priority=shuffle({"VOD","Bones"})
    local first=draw(2)-1
    local required={[0]={},[1]={}}
    for i,id in ipairs(priority) do
        local k=(first+i-1)%2
        if reserved[k][id] then k=1-k end
        if s.kits[id] then required[k][id]=true end
    end
    for k=0,1 do
        local pool,bots={},{}
        for _,b in ipairs(teams[k]) do
            if b.pick=="Vampire" or s.kits[b.pick] then bots[#bots+1]=b else reserved[k][b.pick]=true end
        end
        for _,id in ipairs(shuffle({table.unpack(classes)})) do
            if s.kits[id] and not reserved[k][id] then
                if required[k][id] then table.insert(pool,1,id) else pool[#pool+1]=id end
            end
        end
        if #pool<#bots then log("AI kit pool too small team="..k) goto nextTeam end
        shuffle(bots)
        local wanted,unassigned={},{}
        for i=1,#bots do wanted[pool[i]]=true end
        -- Preserve native assignments already in this draw.
        for _,b in ipairs(bots) do
            if wanted[b.pick] then wanted[b.pick]=nil assignBot(s,b,b.pick) else unassigned[#unassigned+1]=b end
        end
        for _,id in ipairs(pool) do
            if wanted[id] then assignBot(s,table.remove(unassigned),id) end
        end
        log("AI draft team="..k.." targets="..table.concat(pool,",",1,#bots))
        ::nextTeam::
    end
end
local function botBody(c,body)
    local pawn=ref(function() return c:K2_GetPawn() end)
    if pawn and name(pawn)==body and not dead(pawn) and name(get(function() return pawn:GetController() end))==name(c) then return pawn end
end
-- Only numeric timers and identifiers survive a game-thread poll.
local function finishSkills(s,w,t,flush)
    if not s.held or not next(s.held) then return end
    for _,ps in ipairs(list("PlayerState")) do
        local key=name(ps)
        local task=s.held[key]
        if task and (flush or t>=task.due) and same(ps,w) then
            s.held[key]=nil
            local c=ref(function() return ps:GetOwner() end)
            if c and name(c)==task.controller and name(c.PlayerState)==key then
                local pawn=botBody(c,task.body)
                if pawn then
                    local ok=pcall(function()
                        if task.quick then pawn:QuickSkillReleased()
                        elseif flush then pawn:DeploySkillCancelPreview()
                        else pawn:DeploySkillReleased() end
                    end)
                    if not ok then log("AI skill release failed "..task.id)
                    else
                        local active,available
                        if task.quick then
                            active=get(function() return pawn:IsQuickSkillActive() end)
                            available=get(function() return pawn:IsQuickSkillAvailable() end)
                        else
                            active=get(function() return pawn:IsDeploySkillActive() end)
                            available=get(function() return pawn:IsDeploySkillAvailable() end)
                        end
                        log("AI skill follow-up "..task.id.." active="..tostring(active).." available="..tostring(available))
                    end
                end
            end
        end
    end
    for k,task in pairs(s.held) do if flush or t>task.due+1 then s.held[k]=nil end end
end
local function readySkill(p,quick)
    if quick then
        return get(function() return p:IsQuickSkillAvailable() end)==true
            and get(function() return p:CanUseQuickSkill() end)~=false
            and get(function() return p:IsQuickSkillActive() end)~=true
    end
    return get(function() return p:IsDeploySkillAvailable() end)==true
        and get(function() return p:CanUseDeploySkill() end)~=false
        and get(function() return p:IsDeploySkillActive() end)~=true
        and get(function() return p:IsPreviewingDeploySkillLocation() end)~=true
end
local function botTactics(s,r,live,t)
    local h=r.h
    if r.human or not r.live or not r.pos or not h.body or not name(r.c):find("BotAIController",1,true) then return end
    local key=name(r.ps)
    if s.botPicks and s.botPicks[key] then
        log("AI roster requested="..s.botPicks[key].." actual="..field(function() return r.ps:GetProfession() end).." pawn="..short(h.body))
        s.botPicks[key]=nil
    end
    if not assistSkills or h.stable<2 or t-s.active<3 or (r.team~=0 and r.team~=1) then return end
    if not h.skillAt then h.skillAt=t+draw(30)/10 return end
    if t<h.skillAt or t<((s.nextSkill and s.nextSkill[r.team]) or 0) or (s.held and s.held[key]) then return end
    h.skillAt=t+1+draw(10)/10
    if get(function() return r.ps.bDoingObjective end)==true then return end
    local p=botBody(r.c,h.body)
    if not p or get(function() return p:CanUseSkills() end)==false then return end
    local target,distance
    for _,v in ipairs(live) do
        if v.team==1-r.team and v.pos and v.h.body then
            local d=dist2(r.pos,v.pos)+(r.pos.Z-v.pos.Z)^2
            if d<4000^2 and (not distance or d<distance) then
                local foe=botBody(v.c,v.h.body)
                local canSee=foe and get(function()return r.c:LineOfSightTo(foe,{X=0,Y=0,Z=0},false)end)
                if foe and (canSee==true or (canSee==nil and name(get(function()return r.c:GetFocusActor()end))==v.h.body)) then
                    target,distance=v,d
                end
            end
        end
    end
    if not target then return end
    local enemy=botBody(target.c,target.h.body)
    if not enemy then return end
    local seen=get(function() return r.c:LineOfSightTo(enemy,{X=0,Y=0,Z=0},false) end)
    local focus=get(function() return r.c:GetFocusActor() end)
    local focused=valid(focus) and name(focus)==target.h.body
    if seen==false or (not seen and not focused) then return end
    local hp=get(function() return p:GetHealth() end)
    local max=get(function() return p:GetMaxHealth() end)
    local hurt=type(hp)=="number" and type(max)=="number" and max>0 and hp<max*.55
    local prof=field(function() return r.ps:GetProfession() end)
    local close=distance<1300^2
    local quick=readySkill(p,true)
    local deploy=readySkill(p,false)
    if not h.readiness then
        log("AI combat "..r.id.." "..prof.." quick="..tostring(quick).." deploy="..tostring(deploy))
        h.readiness=true
    end
    local useQuick=quick and (not deploy or (h.lastSkill==nil and (hurt or close or prof=="VOD" or draw(2)==1)) or h.lastSkill=="deploy")
    if not useQuick and not deploy then return end
    if not hurt and not close and draw(100)>88 then return end
    local ok,err=pcall(function()
        if useQuick then p:QuickSkillPressed() else p:DeploySkillPressed() end
    end)
    h.skillAt=t+2.4+draw(20)/10
    if not ok then
        if not h.skillError then log("AI skill input unavailable "..tostring(err):sub(1,140)) h.skillError=true end
        return
    end
    h.lastSkill=useQuick and "quick" or "deploy"
    s.nextSkill=s.nextSkill or {}
    s.nextSkill[r.team]=t+.2
    s.held=s.held or {}
    s.held[key]={id=r.id,body=h.body,controller=name(r.c),quick=useQuick,due=t+(useQuick and .65 or .45)}
    log("AI skill requested "..r.id.." "..prof.." "..(useQuick and "quick" or "deploy").." range="..math.floor(math.sqrt(distance)))
end

local function idle(r,w,t,s)
    if (r.h.chase or 0)>t then return end
    local h,c,p=r.h,r.c,r.pos
    if h.origin and p and t-h.order>=4 then
        log(r.id.." after order distance="..math.floor(math.sqrt(dist2(p,h.origin))))
        h.origin=nil
    end
    if not p or not h.loc or dist2(h.loc,p)>120^2 or math.abs(h.loc.Z-p.Z)>100 then
        h.loc,h.since=p,t
        if h.tried then return end
    end
    local early=t-s.active<45
    if not p or t<(h.cool or 0) or (h.tried and t-h.since<(early and 5 or 16)) then return end
    h.tried=true
    h.cool=t+(early and 6 or 24)
    local _,focus=ref(function() return c:GetFocusActor() end)
    local status=get(function() return c:GetMoveStatus() end)
    local brain=ref(function() return c.BrainComponent end)
    local running=get(function() return brain:IsRunning() end)
    log(r.id.." stationary status="..tostring(status).." focus="..short(focus).." running="..tostring(running))
    if not empty(focus) or status~=0 or get(function() return r.ps.bDoingObjective end)==true then return end
    if running==false and get(function() return brain:IsPaused() end)==false then
        local ok=pcall(function() brain:RestartLogic() end)
        log(r.id.." restart brain="..tostring(ok))
    elseif running==true then
        advance(r,w,s,t)
    end
end
local function selectionView(pc)
    return field(function() return pc:GetViewTarget() end):find("LobbyWhileDead",1,true)~=nil
end
local function selection(s,pc,gs,t)
    local waiting=get(function() return pc:IsWaitingForRespawn() end)==true
    if s.death and selectionView(pc) then
        if not s.death.opened then log("selector entered t="..math.floor(t)) end
        s.death.opened=true
        return
    end
    if not waiting then
        if s.death then log("selector end opened="..tostring(s.death.opened==true)) end
        s.death=nil
        return
    end
    if not s.death then
        s.death={}
        log("selector waiting allowed="..val(function() return gs:DoesAllowProfessionSwitchOnDeath() end))
    end
    local d=s.death
    local pawn,id=ref(function() return pc:K2_GetPawn() end)
    if not pawn or d.opened or not id:find("PlayerCharacterBP",1,true) then return end
    if get(function() return gs:DoesAllowProfessionSwitchOnDeath() end)==false then return end
    local remaining=get(function() return pc:GetRespawnTimeLeft() end)
    if not d.tuned then
        d.tuned=true
        local old=get(function() return pawn.HoldDurationForProfessionSelectButton end)
        if type(old)=="number" and old>0.45 then
            pcall(function() pawn.HoldDurationForProfessionSelectButton=0.45 end)
        end
        log("selector duration "..tostring(old).." -> "..val(function() return pawn.HoldDurationForProfessionSelectButton end))
    end
    local pressed=get(function() return pc:IsInputKeyDown({KeyName=FName("ValveIndex_Left_A_Click")}) end)
    local charge=get(function() return pawn:GetChargeForButtonToOpenProfessionSelect() end)
    if not d.sample or t-d.sample>=1 then
        d.sample=t
        log("selector leftA="..tostring(pressed).." charge="..tostring(charge).." left="..tostring(remaining))
    end
    if pressed~=true then
        d.down=nil
        if d.sent and d.sent==id and pressed==false then
            d.sent=nil
            pcall(function() pawn:ProfessionSelectReleased() end)
        end
        return
    end
    d.down=d.down or t
    if not d.sent and t-d.down>=0.5 and charge==0 and type(remaining)=="number" and remaining>1 then
        d.sent=id
        log("selector retry="..tostring(pcall(function() pawn:ProfessionSelectPressed() end)))
    end
end
local function inspect(s,c,ps,human,t)
    local key=name(c)
    local h=s.history[key]
    if not h then
        s.serial=s.serial+1
        h={id=human and "LOCAL" or "bot"..(s.serial-1),attempt=0}
        s.history[key]=h
    end
    local team=get(function() return ps:GetTeam() end)
    if team~=0 and team~=1 then team=get(function() return ps:GetTeamOnNextSpawn() end) end
    local pawn,n=ref(function() return c:K2_GetPawn() end)
    local r={ps=ps,c=c,id=h.id,h=h,human=human,team=team}
    if pawn and not spectator(n) and not dead(pawn) and get(function() return name(pawn:GetController()) end)==key then
        r.live,r.pos=true,at(pawn)
        if n~=h.body then
            log(h.id.." acquired "..short(n).." team="..tostring(team).." attempts="..h.attempt)
            h.recovered=h.lost and t-h.lost>=4
            h.body,h.loc,h.stable,h.view=n,nil,0,false
        end
        h.stable=h.stable+1
        if h.stable==2 then
            log(h.id.." confirmed control "..short(n))
            h.attempt,h.nextTry=0,nil
        end
        h.lost=nil
        if human and h.recovered and h.stable==3 then
            local camera=get(function() return c.PlayerCameraManager end)
            if valid(camera) and get(function() return camera.bEnableFading end)==true
                and get(function() return name(c:GetViewTarget()) end)==n
                and get(function() return c:IsWaitingForRespawn() end)==false then
                local ok=pcall(function() camera:StopCameraFade() end)
                log("LOCAL post-respawn StopCameraFade="..tostring(ok))
            end
        end
        if human and h.stable>=2 and not h.view and not s.death then
            local _,v=ref(function() return c:GetViewTarget() end)
            if v==key or spectator(v) or v==name(ps) then
                h.view=true
                local ok=pcall(function() c:SetViewTargetWithBlend(pawn,0,0,0,false) end)
                log("LOCAL view repair="..tostring(ok))
            end
        end
    else
        if not h.lost then
            log(h.id.." missing or dead pawn="..short(n).." team="..tostring(team))
            h.lost=t
        end
        h.body,h.checked=nil,nil
    end
    return r
end
-- Read positions without moving bodies or changing the game's spawn pool.
local function thunderCheck(s,r,points,live,t)
    r.thunder=true
    local h,c=r.h,r.c
    if not r.live or not r.pos then return end
    if h.stable==1 then
        local nearest=math.huge
        for _,v in ipairs(live) do
            if v.team~=r.team then nearest=math.min(nearest,dist2(r.pos,v.pos)) end
        end
        log(string.format("Thunderhead native %s team=%s xyz=%.0f,%.0f,%.0f nearestEnemy=%.0f",
            r.id,tostring(r.team),r.pos.X,r.pos.Y,r.pos.Z,nearest==math.huge and -1 or math.sqrt(nearest)))
    end
end
local function vacancy(o) return empty(o) or spectator(o) end
-- Offline Heist only. Keep identifiers and timers, never engine objects, across ticks.
local function heistHalf(s,gs,gm,pc,t,between)
    if s.travel or s.post or get(function()return gs:IsInPostMatchLinger()end)==true
        or get(function()return gs:HasMatchEnded()end)==true then
        s.half=nil
        return
    end
    local round=get(function()return gs:GetCurrentRound()end)
    local changed=s.heistRound~=nil and round~=nil and round~=s.heistRound
    if round~=nil then s.heistRound=round end
    local h=s.half
    if between then
        if not h or h.resume then
            h={start=t}
            s.half=h
            log("Heist halftime "..playlist[s.index].map.." round="..tostring(round))
        end
        local left=get(function()return gs:GetBetweenRoundsSecondsRemaining()end)
        if type(left)~="number" then left=get(function()return gs:GetTimeRemainingBetweenRounds()end) end
        if not h.report or t-h.report>=3 then
            h.report=t
            log("Heist intermission elapsed="..math.floor(t-h.start).." remaining="..tostring(left))
        end
        -- Re-acknowledge a missing local fade completion. Never advance the
        -- round, remove its countdown or restart anyone during intermission.
        if t-h.start>=1 and (type(left)~="number" or left<=0)
            and t>=(h.nextAck or 0) and (h.acks or 0)<3 and not selectionView(pc) then
            h.nextAck,h.acks=t+2,(h.acks or 0)+1
            local ok=pcall(function()pc:ServerClearWaitingForClientFade()end)
            log("Heist fade acknowledgement="..tostring(ok))
        end
        return
    end
    if not h and (s.switching or (changed and s.active and t-s.active>5)) then
        h={start=t}
        s.half=h
    end
    if not h then return end
    if not h.resume then
        h.resume=t
        s.death,s.sample=nil,nil
        log("Heist camera check "..playlist[s.index].map.." round="..tostring(round).." break="..tostring(t-h.start))
    end
    if t-h.resume>30 then log("Heist camera check timed out") s.half=nil return end
    local ps=pc.PlayerState
    if not valid(ps) or selectionView(pc) then h.since=nil return end
    local pawn,id=ref(function()return pc:K2_GetPawn()end)
    local waiting=get(function()return pc:IsWaitingForRespawn()end)
    local view,v=ref(function()return pc:GetViewTarget()end)
    if not h.info or t-h.info>=2 then
        h.info=t
        log("Heist local pawn="..short(id).." view="..short(v).." waiting="..tostring(waiting)
            .." fade="..val(function()return pc.PlayerCameraManager.FadeAmount end))
    end
    if not pawn or spectator(id) then
        h.since=nil
        if h.controlled then s.half=nil return end
        if t-h.resume<1.5 or t<(h.nextTry or 0) or (h.tries or 0)>=2 or not vacancy(id) then return end
        local _,direct=ref(function()return pc.Pawn end)
        local _,state=ref(function()return ps.PawnPrivate end)
        local left=get(function()return pc:GetRespawnTimeLeft()end)
        local team=get(function()return ps:GetTeam()end)
        if not vacancy(direct) or not vacancy(state) or (team~=0 and team~=1)
            or get(function()return ps.bOnlySpectator end)~=false or dead(pc)
            or (type(left)=="number" and left>0) or get(function()return gm:PlayerCanRestart(pc)end)~=true
            or not ref(function()return gm:GetDefaultPawnClassForController(pc)end) then return end
        h.nextTry,h.tries=t+4,(h.tries or 0)+1
        local ok=pcall(function()gm:RestartPlayer(pc)end)
        log("Heist local native restart="..tostring(ok))
        return
    end
    if dead(pawn) or not id:find("PlayerCharacter",1,true)
        or name(get(function()return pawn:GetController()end))~=name(pc) or waiting~=false then
        h.since=nil
        if h.controlled then s.half=nil end
        return
    end
    if id~=h.body or not h.since then h.since,h.body=t,id return end
    if t-h.since<.20 then return end
    h.controlled=true
    if v~=id then
        if t>=(h.nextView or 0) and (not view or spectator(v) or v==name(pc) or v==name(ps)
            or v:find("PlayerCharacter",1,true) or t-h.since>=1.25) then
            h.nextView=t+1
            local ok=pcall(function()pc:SetViewTargetWithBlend(pawn,0,0,0,false)end)
            log("Heist view restored="..tostring(ok).." from="..short(v))
        end
        return
    end
    local cam=get(function()return pc.PlayerCameraManager end)
    if not valid(cam) or t<(h.nextClear or 0) then return end
    local amount=get(function()return cam.FadeAmount end)
    local enabled=get(function()return cam.bEnableFading end)
    -- Some UE4SS builds expose the bitfield as TrivialObject. Make one
    -- explicit reset after possession, then a bounded follow-up if opaque.
    if h.clears and enabled~=true and (type(amount)~="number" or amount<.8) then
        if t-h.firstClear>=2 then s.half=nil end
        return
    end
    h.clears,h.nextClear,h.firstClear=(h.clears or 0)+1,t+.5,h.firstClear or t
    local tickets=pcall(function()cam:CameraClearFades()end)
    local ok=pcall(function()cam:StopCameraFade()end)
    log("Heist fade reset="..tostring(ok).." tickets="..tostring(tickets).." delay="..tostring(t-h.resume))
    if h.clears>=3 then s.half=nil end
end
local function restart(r,gm,points,live,t)
    local h,c,ps=r.h,r.c,r.ps
    if t-h.lost<11 or h.attempt>=3 or t<(h.nextTry or 0) then return false end
    h.nextTry=t+4
    if dead(c) or get(function() return ps.bOnlySpectator end)~=false then return false end
    local _,n=ref(function() return c:K2_GetPawn() end)
    local _,direct=ref(function() return c.Pawn end)
    local _,body=ref(function() return ps.PawnPrivate end)
    if not vacancy(n) or not vacancy(direct) or not vacancy(body) then return false end
    if r.human then
        if selectionView(c) then return false end
        local left=get(function() return c:GetRespawnTimeLeft() end)
        if type(left)=="number" and left>0 then return false end
        if get(function() return gm:PlayerCanRestart(c) end)==false then return false end
    end
    local cls=ref(function() return gm:GetDefaultPawnClassForController(c) end)
    if not cls then log(h.id.." no class") return false end
    local x=pick(points,live,r.team,t)
    if not x and not r.thunder then log(h.id.." no available team marker") return false end
    h.attempt=h.attempt+1
    h.nextTry=t+12
    if x then x.m.untilTime=t+14 end
    local normal=r.thunder or h.attempt==2
    local ok,err=pcall(function()
        if normal then gm:RestartPlayer(c) else gm:RestartPlayerAtPlayerStart(c,x.actor) end
    end)
    local _,now=ref(function() return c:K2_GetPawn() end)
    log(h.id.." attempt="..h.attempt.." start="..(normal and "automatic" or x.m.num).." result="..tostring(ok).." immediate="..short(now).." "..tostring(err or ""))
    return true
end
-- Only retain strings and numbers across the engine's initial spawn.
local skipPolls=0
local queued=false
local function rosterSnapshot(w,pc)
    local me=name(pc.PlayerState)
    local entries={}
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local role=name(ps)==me and "LOCAL" or "bot"
            local current=field(function() return ps:GetProfession() end)
            local nextClass=field(function() return ps:GetProfessionOnNextSpawn() end)
            local team=field(function() return ps:GetTeamOnNextSpawn() end)
            entries[#entries+1]=role.." team="..team.." profession="..current.." next="..nextClass
        end
    end
    table.sort(entries)
    log("pre-spawn roster count="..#entries)
    for _,v in ipairs(entries) do log(v) end
end
local function spawnWindow(s,w,pc,t)
    if s.paused or not s.countdown then return end
    local elapsed=t-s.countdown
    if elapsed<15.75 then return end
    s.paused=true
    local ok,err=pcall(rosterSnapshot,w,pc)
    if not ok then log("roster read unavailable "..tostring(err):sub(-100)) end
    -- Both working reports showed about 20 seconds from selection to spawn.
    -- Skip scheduling work completely through the transition, without sleeping the game thread.
    skipPolls=math.max(8,math.ceil((23-elapsed)*4))
    log("yielding initial spawn starts="..s.count.." elapsed="..elapsed.." polls="..skipPolls)
end
-- Terminal state contains no persistent UObject references.
local terminal=nil
local routes={}
local clickName="BndEvt__JoinButton_K2Node_ComponentBoundEvent_1_OnClicked__DelegateSignature"
local function displayText(widget)
    if widget==nil then return "" end
    if type(widget)=="string" then return widget end
    return get(function() return widget:GetText():ToString() end)
        or get(function() return widget.Text:ToString() end)
        or get(function() return widget:ToString() end) or ""
end
-- Capture the actual accepted spawn. A draft can be superseded by the game.
-- Keep only strings, never PlayerState, pawn or texture references.
local function retainSpecialist(s,r)
    if r.human or not name(r.c):find("BotAIController",1,true)
        or name(r.c.PlayerState)~=name(r.ps) or (r.team~=0 and r.team~=1) then return end
    local h,ps=r.h,r.ps
    local key=name(ps)
    if not s.kits and nextPick(ps)=="Vampire" then s.kits=catalog() end
    if not s.kits then return end
    if h.pin and (h.pin.id=="Vampire" or h.pin.key~=key or h.pin.team~=r.team) then h.pin=nil end
    if r.live and h.body and h.lastSpawn~=h.body then
        local id=field(function()return ps:GetProfession()end)
        local model=id=="VOD" and "Profession8" or id
        if h.body:find(model.."_PlayerCharacter",1,true) then
            if not h.pin and (id=="VOD" or id=="Bones") and s.kits[id] then
                local layout=field(function()return ps:GetWeaponLayout()end)
                local skin=field(function()return ps:GetSkin()end)
                if layout:sub(1,#id+1)~=id.."-" or skin:sub(1,#id+1)~=id.."-" then return end
                h.pin={id=id,key=key,layout=layout,skin=skin,team=r.team}
            end
            h.lastSpawn=h.body
            h.displayId=id
            if h.pin then log("AI respawn "..r.id.." expected="..h.pin.id.." active="..id) end
        end
    elseif not r.live then h.lastSpawn=nil end
    local pin=h.pin
    if not pin and nextPick(ps)=="Vampire" then
        local current=field(function()return ps:GetProfession()end)
        local id=current~="Vampire" and s.kits[current] and current or nil
        if not id then
            for _,choice in ipairs(shuffle({table.unpack(classes)})) do
                if s.kits[choice] then id=choice break end
            end
        end
        if id then
            s.botPicks=s.botPicks or {}
            assignBot(s,{ps=ps,pick="Vampire",key=key,team=r.team},id)
        end
        return
    end
    if not pin then return end
    local nextTeam=get(function()return ps:GetTeamOnNextSpawn()end)
    if nextTeam~=nil and nextTeam~=r.team then return end
    local pick=nextPick(ps)
    if not pick or pick=="None" then return end
    assignBot(s,{ps=ps,pick=pick,key=key,team=r.team,pin=pin},pin.id)
end
local function portraits(s,rows,w)
    if not s.kits then return end
    local targets,labels={},{}
    for _,r in ipairs(rows) do
        local k=name(r.ps)
        local label=get(function()return r.ps:GetPlayerName():ToString()end)
            or get(function()return r.ps.PlayerNamePrivate:ToString()end)
        if label and label~="" then labels[label]=labels[label] and "duplicate" or k end
        if not r.human and r.h.pin then
            local id=r.h.displayId
            local kit=s.kits[id]
            if kit and kit.icon then targets[k]={path=kit.icon,id=id} end
        end
    end
    if not next(targets) then return end
    for _,row in ipairs(list("UserWidget")) do
        local n=name(row):lower()
        if (n:find("scoreboard",1,true) or n:find("team_member",1,true) or n:find("teammember",1,true)
            or n:find("teamroster",1,true) or n:find("score_board",1,true) or n:find("playercard",1,true))
            and same(row,w) and get(function()return row:IsVisible()end)~=false then
            local entry=get(function()return row.ScoreboardEntry end)
            local owner=get(function()return entry.PlayerState end)
            if not valid(owner) then owner=get(function()return row.PlayerState end) end
            local k=valid(owner) and name(owner) or labels[displayText(get(function()return row.PlayerName end))]
            local target=targets[k]
            if target then
                local image=get(function()return row.ProfessionImage end)
                if not valid(image) then image=get(function()return row.ProfessionIcon end) end
                if not valid(image) then image=get(function()return row.SpecialistIcon end) end
                if valid(image) then
                    local tx=get(function()return StaticFindObject(target.path)end)
                    if valid(tx) and name(tx):find("Texture2D",1,true) then
                        local ok=pcall(function()image:SetBrushFromTexture(tx,false)end)
                        if ok then
                            s.corrected=s.corrected or {}
                            if s.corrected[k]~=target.id then log("AI portrait "..target.id.." "..short(n)) s.corrected[k]=target.id end
                        end
                    end
                end
            end
        end
    end
end

local function normalize(s)
    return tostring(s or ""):lower():gsub("<.->",""):gsub("[^a-z0-9]","")
end
-- The terminal owns five reusable card widgets. Give the extra position a
-- valid backing row for the native art, and distinguish it by index.
local OFFLINE="Offline Mode"
local DESCRIPTION="Larcenauts Revival Mod - Play offline against bots."
local START="Start Game"
local offsets={{0,"Selected"},{-1,"Left01"},{1,"Right01"},{-2,"Left02"},{2,"Right02"}}
local function cardAt(ui,suffix)
    return get(function() return ui["UI_PlaylistItem_"..suffix] end)
end
local function rowAt(arr,i)
    local s=get(function() return arr[i]:ToString() end)
    if type(s)=="string" and #s>0 and s~="None" then return s end
end
local function array(ui)
    local a=get(function() return ui.AvailablePlayListNames end)
    local n=get(function() return #a end)
    local idx=get(function() return ui.CurrentPlaylistIndex end)
    if not n or n<2 or n>100 or type(idx)~="number" or idx<0 or idx>=n then return end
    return a,n,idx
end
local function cardRow(item)
    return get(function() return item.PlaylistName:ToString() end)
end
local function identify(ui,a,n,idx)
    for _,pair in ipairs(offsets) do
        local item=cardAt(ui,pair[2])
        if valid(item) and normalize(displayText(item.Title))=="allmodes" then
            local id=cardRow(item) or rowAt(a,1+(idx+pair[1])%n)
            for i=1,n do
                if id and rowAt(a,i)==id then
                    return id,i-1,displayText(item.Title),displayText(item.Description)
                end
            end
        end
    end
    for i=1,n do
        local id=rowAt(a,i)
        if id and normalize(id)=="allmodes" then return id,i-1,"All Modes","All Maps & Modes" end
    end
end
local function note(rec,key,msg)
    if rec[key] then return end
    rec[key]=true
    log("terminal "..key.." "..tostring(msg):gsub("[\r\n]+"," "):sub(1,280))
end
local function writeText(rec,field,block,value)
    if displayText(block)==value then return true end
    local ok,err=pcall(function() block:SetText(FText(value)) end)
    if not ok then note(rec,field.." SetText",err) end
    if displayText(block)==value then return true end
    local converted,why=pcall(function()
        local lib=StaticFindObject("/Script/Engine.Default__KismetTextLibrary")
        block:SetText(lib:Conv_StringToText(FString(value)))
    end)
    if not converted then note(rec,field.." conversion",why) end
    if displayText(block)~=value then
        local written,reason=pcall(function()
            block.Text=FText(value)
            block:InvalidateLayoutAndVolatility()
        end)
        if not written then note(rec,field.." property",reason) end
    end
    return displayText(block)==value
end
local function buttonText(rec,button,value)
    local block=get(function() return button.ButtonText end)
    if displayText(block)==value then return true end
    local ok,err=pcall(function() button:SetDisplayText(FText(value)) end)
    if not ok then note(rec,"SetDisplayText",err) end
    return writeText(rec,"button",block,value)
end
local function setupCard(ui,rec,a,n,idx)
    local id,original,title,desc=identify(ui,a,n,idx)
    if not id then return end
    local oldButton=displayText(get(function() return ui.JoinButton.ButtonText end))
    if oldButton=="" or normalize(oldButton)=="startgame" then oldButton="Join Game" end
    rec.join,rec.id,rec.title,rec.description=oldButton,id,title,desc
    -- The shipping lobby opens at zero. Keep its index unchanged. Save the
    -- displaced playlist at the end before changing anything in slot zero.
    local first=rowAt(a,1)
    if not first then return end
    if first==id and rowAt(a,2)==id then
        rec.slot=0 -- a rebuilt widget can reuse the extended list
    elseif original<n-1 and rowAt(a,n)==id then
        rec.slot=n-1
    else
        local ok,err=pcall(function() a[n+1]=FName(first) end)
        local fresh,size=array(ui)
        if not fresh or size~=n+1 or rowAt(fresh,size)~=first then
            note(rec,"append failed",err or size)
            rec.blocked=true
            return
        end
        n=size
        local moved,why=pcall(function() fresh[1]=FName(id) end)
        if rowAt(fresh,1)==id then
            rec.slot=0
        else
            note(rec,"first row unchanged",why or moved)
            fresh[n]=FName(id)
            if rowAt(fresh,n)~=id then rec.blocked=true return end
            rec.slot=n-1
        end
    end
    rec.size=n
    rec.ready=false
    rec.open=true
    log("playlist offline slot="..rec.slot.." count="..n.." art="..id.." previous first="..first)
end
local function refreshCard(ui,rec)
    if rec.blocked or get(function() return ui.bSlideAnimPlaying end)==true then return end
    local a,n,idx=array(ui)
    if not a then return end
    if get(function() return ui:IsVisible() end)==false then
        rec.closed=true
        rec.ready=false
        return
    end
    if rec.closed then rec.closed=nil rec.open=true end
    if rec.slot and (n~=rec.size or rowAt(a,rec.slot+1)~=rec.id) then
        rec.slot,rec.ready=nil,false
    end
    if not rec.slot then
        setupCard(ui,rec,a,n,idx)
        if not rec.slot then return end
        a,n,idx=array(ui)
        if not a then return end
    end
    if rec.open and idx~=rec.slot then
        local ok,err=pcall(function() ui.CurrentPlaylistIndex=rec.slot end)
        if not ok then note(rec,"selection failed",err) end
        idx=ui.CurrentPlaylistIndex
    end
    -- Read artwork before reusing the five widgets. Only keep UObject
    -- references during this game-thread call.
    local images={}
    local cards={}
    for _,pair in ipairs(offsets) do
        local item=cardAt(ui,pair[2])
        if valid(item) then
            local row=cardRow(item)
            local expected=rowAt(a,1+(idx+pair[1])%n)
            if rec.open and row and row~="None" then
                images[row]={texture=get(function() return item.PlaylistImage.Brush.ResourceObject end),
                    title=displayText(item.Title),desc=displayText(item.Description)}
            end
            cards[#cards+1]={item=item,row=row,id=expected,delta=pair[1]}
        end
    end
    for _,c in ipairs(cards) do
        local item=c.item
        local offline=(idx+c.delta)%n==rec.slot
        if c.id and c.row~=c.id and (rec.open or offline) then
            local ok,err=pcall(function() item:SetPlaylist(FName(c.id)) end)
            if not ok then note(rec,"SetPlaylist",err) end
            if cardRow(item)~=c.id then
                local src=images[c.id]
                if src then
                    if valid(src.texture) then
                        pcall(function() item.PlaylistImage:SetBrushFromTexture(src.texture,false) end)
                    end
                    if not offline then
                        writeText(rec,"title",item.Title,src.title)
                        writeText(rec,"description",item.Description,src.desc)
                    end
                end
            end
        end
        if offline then
            local h=writeText(rec,"title",item.Title,OFFLINE)
            local d=writeText(rec,"description",item.Description,DESCRIPTION)
            if c.delta==0 then note(rec,"offline labels","title="..tostring(h).." description="..tostring(d)) end
        elseif c.id==rec.id then
            if displayText(item.Title)==OFFLINE then writeText(rec,"title",item.Title,rec.title) end
            if displayText(item.Description)==DESCRIPTION then writeText(rec,"description",item.Description,rec.description) end
        end
    end
    rec.open=false
    if idx==rec.slot then
        rec.changed=true
        local changed=buttonText(rec,ui.JoinButton,START)
        if rec.buttonOK~=changed then log("Start Game label="..tostring(changed)) rec.buttonOK=changed end
    elseif rec.changed then
        if normalize(displayText(get(function() return ui.JoinButton.ButtonText end)))=="startgame" then
            buttonText(rec,ui.JoinButton,rec.join)
        end
        rec.changed=nil
    end
end
local function selected(ui,rec)
    local item=cardAt(ui,"Selected")
    if not valid(item) then return false,"no selected card" end
    local a,n,idx=array(ui)
    local detail="index="..tostring(idx).." title="..normalize(displayText(item.Title))
    -- A translated or repainted label must never decide which action runs.
    return rec~=nil and not rec.closed and a~=nil and rec.slot==idx and n==rec.size
        and rowAt(a,idx+1)==rec.id and get(function() return ui.bSlideAnimPlaying end)~=true,detail
end
local function localLobby(w,gm,pc)
    if not valid(w) or not valid(pc) then return false end
    if not (name(w):find("MP_SocialLobby_P",1,true) or name(pc):find("MP_SocialLobby_P",1,true)
        or name(gm):find("SocialLobbyGameModeBP",1,true)) then return false end
    local _,driver=ref(function() return w.NetDriver end)
    return empty(driver) and get(function() return pc:IsLocalController() end)==true
end
local function armClick(ui,source)
    local state=terminal
    if not state or state.travel or not valid(ui) or state.busy then return end
    state.busy=true
    local ok,err=pcall(function()
        local key=name(ui)
        if not state.widgets[key] or not state.widgets[key].bound then return end
        local isOffline,detail=selected(ui,state.widgets[key])
        log("Join "..source.." "..detail.." offline="..tostring(isOffline))
        if isOffline then state.request=source end
    end)
    state.busy=false
    if not ok then log("terminal read error "..tostring(err):sub(-120)) end
end
local function bindJoin(ui)
    local cls=get(function() return ui:GetClass() end)
    local path=name(cls):match("^%S+ (/.+)$")
    if not path or routes[path] then return end
    routes[path]=true
    local fn=path..":"..clickName
    local ok,id=pcall(function()
        return RegisterHook(fn,function(ctx)
            local obj=get(function() return ctx:get() end)
            if obj then armClick(obj,"click") end
        end)
    end)
    log("terminal class="..path.." join hook="..tostring(ok).." "..tostring(id):sub(-90))
end
local function watchCard(state,ui,pc,w)
    local key=name(ui)
    if key:find("Default__",1,true) then return end
    local owner=get(function() return ui:GetOwningPlayer() end)
    if valid(owner) and name(owner)~=name(pc) then return end
    local world=get(function() return ui:GetWorld() end)
    if valid(world) and name(world)~=name(w) then return end
    local card=get(function() return ui.UI_PlaylistItem_Selected end)
    if not valid(card) then return end
    local rec=state.widgets[key]
    if not rec then
        rec={}
        state.widgets[key]=rec
    end
    if not rec.bound then
        local a,n,idx=array(ui)
        if not a or not valid(get(function() return ui.JoinButton end)) or
            get(function() return ui.bSlideAnimPlaying end)==true then
            rec.pending=nil
            return
        end
        local signature=tostring(n).."/"..tostring(idx).."/"..name(card)
        if rec.pending~=signature then rec.pending=signature return end
        rec.bound=true
        bindJoin(ui)
    end
    local ok,err=pcall(refreshCard,ui,rec)
    if not ok and not rec.error then log("offline card error "..tostring(err):sub(-120)) rec.error=true end
    local isOffline,detail=selected(ui,rec)
    local label=get(function() return ui.MatchStatus end)
    local status=normalize(displayText(label))
    local shown=get(function() return label:IsVisible() end)
    local join=get(function() return ui.JoinButton end)
    local enabled=get(function() return join:GetIsEnabled() end)
    local finding=(status=="findingmatch" or status=="searchingformatch") and shown~=false
    local signature=detail.." status="..status:sub(1,32).." visible="..tostring(shown).." enabled="..tostring(enabled)
    if rec.signature~=signature then rec.signature=signature log("terminal "..signature) end
    -- A fresh Finding Match transition also works if the cooked event cannot be hooked.
    if rec.ready and rec.wasOffline and isOffline and finding and (not rec.finding or (enabled==false and rec.enabled==true)) then
        armClick(ui,"finding")
    end
    rec.wasOffline=isOffline
    rec.finding,rec.enabled,rec.ready=finding,enabled,true
end
-- Use the game's bHaptics channel. Do not launch or stop external processes.
local vest={needsBeat=true}
local vestStates=setmetatable({},{__mode="k"})
local manualVest=false
local function vestRecovery(state,now)
    if state.travel or state.request or state.resume or pending then return end
    if not vestStates[state] then
        -- All timing here is world-relative. Never carry an old world's deadline.
        vestStates=setmetatable({[state]=true},{__mode="k"})
        vest.check=nil
        vest.first=nil
        vest.lastManual=nil
        vest.failedSince=nil
    end
    local manual=manualVest
    manualVest=false
    if manual and vest.lastManual and now-vest.lastManual<2 then manual=false end
    if manual then
        vest.lastManual=now
        vest.first=nil
        vest.needsBeat=true
        vest.enable=true
        vest.check=nil
        state.shotError=nil
        state.vestCheck=nil
        state.shots=nil
        log("bHaptics F9 retry requested")
    end
    if vest.check and now<vest.check then return end
    local lib=get(function() return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary") end)
    local okLib=valid(lib)
    local function enable()
        local ok=pcall(function() lib:EnableHapticFeedback() end)
        log("bHaptics enable feedback call="..tostring(ok))
        vest.enable=nil
    end
    if manual and okLib then enable() end
    local connected=okLib and get(function() return lib:IsDeviceConnected(201) end)==true or false
    if not connected then
        vest.failedSince=vest.failedSince or now
        vest.first=nil
        vest.check=now+1
        if vest.online~=false then log(okLib and "bHaptics vest offline; checking again" or "bHaptics library unavailable; checking again") end
        vest.online=false
        state.vestReady=false
        state.vestCheck=vest.check
        state.shots=nil
        if now-vest.failedSince>=2 then
            vest.needsBeat=true
            if okLib and not vest.tried then
                enable()
                vest.tried=true
            end
        end
        return
    end
    if vest.online==false then
        log("bHaptics vest detected again")
        if vest.needsBeat and not manual then vest.enable=true end
        state.shotError=nil
        state.shots=nil
    end
    vest.online=true
    vest.failedSince=nil
    vest.tried=nil
    if vest.enable then enable() end
    vest.check=now+2
    state.vestReady=true
    state.vestCheck=now+2.5
    if not vest.needsBeat then return end
    local second=vest.first~=nil
    if second and now-vest.first>.65 then
        vest.first=nil
        vest.needsBeat=false
        return
    end
    local power=second and 28 or 44
    local motors={0,0,0,0, 0,power,power,0, 0,0,0,0, 0,0,0,0, 0,0,0,0}
    local key=second and "RevivalHeartbeatDub" or "RevivalHeartbeatLub"
    local ok,err=pcall(function() lib:SubmitBytes(FString(key),201,motors,second and 85 or 125) end)
    if not ok then
        vest.first=nil
        vest.needsBeat=false
        log("bHaptics SubmitBytes failed; retry with F9: "..tostring(err):sub(1,150))
    elseif second then
        vest.first=nil
        vest.needsBeat=false
        log("bHaptics front vest connected, heartbeat submitted")
    else
        vest.first=now
        vest.check=now+.18
    end
end
local function serviceVest(state,now)
    local ok,err=pcall(vestRecovery,state,now)
    if not ok and not state.vestError then
        state.vestError=true
        log("bHaptics recovery error "..tostring(err):sub(1,150))
    end
end
local function lobbyTick(w,gm,pc,gs)
    if not localLobby(w,gm,pc) then return false end
    local now=get(function() return gs:GetServerWorldTimeSeconds() end) or get(function() return os.time() end)
    if not now then return true end
    if not terminal or terminal.key~=name(pc) or now<terminal.time then
        terminal={key=name(pc),time=now,widgets={},nextLog=now+6}
        log(pending and "Social Lobby loaded after match" or "Social Lobby ready. Waiting for Offline Mode / Start Game.")
    end
    local state=terminal
    state.time=now
    if state.shotError and now>=(state.retryShot or math.huge) then state.shots,state.shotError,state.vestCheck=nil,nil,nil end
    serviceVest(state,now)
    if continueFromLobby(state,w,pc,now) then return true end
    if state.travel then
        if now-state.travel>=15 then
            log("lobby travel timeout, allowing a new click")
            state.travel,state.retry,state.request,state.dest=nil,nil,nil,nil
        elseif state.retry and now>=state.retry then travel(state,w,pc,now,state.dest) end
        return true
    end
    for _,ui in ipairs(list("UI_Playlist_C")) do
        if valid(ui) then watchCard(state,ui,pc,w) end
    end
    if now>=state.nextLog and not next(state.widgets) then
        log("terminal waiting for UI_Playlist_C")
        state.nextLog=now+15
    end
    if state.request then
        local source=state.request
        state.request=nil
        state.dest=chooseJoin(recall())
        log("offline join via "..source.." -> "..state.dest.label)
        local stopped=pcall(function() pc:StopMatchmaking() end)
        log("StopMatchmaking call="..tostring(stopped))
        travel(state,w,pc,now,state.dest)
    end
    return true
end
-- Evander optic test. Only keep plain Lua values between polls.
local sightEnabled=true
local function sightLog(s,key,msg)
    s.optic=s.optic or {}
    if s.optic[key] then return end
    s.optic[key]=true
    log("Sight "..msg)
end
local function opticSlot(s,weapon,comp,i,dedicated,meshScaled)
    local mat=comp:GetMaterial(i)
    if not valid(mat) then return end
    local key=name(comp).."#"..i
    local label=name(mat)
    local ids=normalize(label)
    local vectors,scalars={},{}
    local cur=mat
    for depth=1,5 do
        if not valid(cur) then break end
        local path=name(cur)
        ids=ids..normalize(path)
        sightLog(s,key..path,"slot="..i.." component="..name(comp).." material="..path)
        for _,kind in ipairs({"Vector","Scalar","Texture"}) do
            local a=get(function() return cur[kind.."ParameterValues"] end)
            local count=get(function() return #a end) or 0
            for j=1,math.min(count,64) do
                local p=get(function() return a[j] end)
                local k=get(function() return p.ParameterInfo.Name:ToString() end)
                if k then
                    local value=get(function()
                        local v=p.ParameterValue
                        if kind=="Vector" then return string.format("%.3g %.3g %.3g %.3g",v.R,v.G,v.B,v.A) end
                        if kind=="Texture" then return name(v) end
                        return tostring(v)
                    end)
                    sightLog(s,key..path..kind..k,kind.." "..k.."="..(value or "?"))
                    if kind=="Vector" then vectors[normalize(k)]=k end
                    if kind=="Scalar" then scalars[normalize(k)]=k end
                end
            end
        end
        cur=get(function() return cur.Parent end)
    end
    local dotOnly=normalize(name(comp)):find("laserdot") or ids:find("laserdot") or ids:find("reddotmesh") or ids:find("aimdot")
    local marked=ids:find("reticle") or ids:find("reticule") or ids:find("crosshair") or ids:find("sight") or ids:find("scope")
    local dotParam=false
    for k in pairs(vectors) do if k:find("dot") then dotParam=true end end
    for k in pairs(scalars) do if k:find("dot") then dotParam=true end end
    if not dedicated and not marked and not dotParam and not dotOnly then return end
    local mid=mat
    local created=not label:find("MaterialInstanceDynamic",1,true)
    if created then
        mid=comp:CreateDynamicMaterialInstance(i,mat,FName("None"))
        if not valid(mid) then return end
    else
        local outer=get(function() return mid:GetOuter() end)
        local owner=get(function() return comp:GetOwner() end)
        if not valid(outer) or (name(outer)~=name(comp) and name(outer)~=name(weapon) and name(outer)~=name(owner)) then
            sightLog(s,key.."shared","unverified dynamic material unchanged, outer="..name(outer))
            return
        end
    end
    local changed=false
    local ok,why=pcall(function()
        local function scalar(keys,factor,limit)
            for _,candidate in ipairs(keys) do
                local k=scalars[normalize(candidate)] or candidate
                local param=FName(k)
                local v=mid:K2_GetScalarParameterValue(param)
                if type(v)=="number" and v>0 and v<limit then
                    mid:SetScalarParameterValue(param,math.min(v*factor,limit))
                    changed=true
                    sightLog(s,key..k,"dot "..k.." "..v.." -> "..tostring(mid:K2_GetScalarParameterValue(param)))
                    return
                end
            end
        end
        if not meshScaled then
            scalar({"DotSize","Dot Size","DotRadius","Dot Radius","DotScale","RedDotSize","CenterDotSize","ReticleDotSize","AimDotSize"},1.65,16)
        end
        scalar({"DotOpacity","Dot Opacity","RedDotOpacity","CenterDotOpacity"},1.6,1)
        scalar({"DotOutlineWidth","Dot Outline Width","DotBorderWidth"},1.6,8)
        local colors={"DotColor","Dot Color","RedDotColor","CenterDotColor","AimDotColor","ReticleDotColor","LaserDotColor"}
        if dotOnly then colors[#colors+1]="LaserColor" colors[#colors+1]="Color" colors[#colors+1]="EmissiveColor" end
        for _,candidate in ipairs(colors) do
            local k=vectors[normalize(candidate)] or candidate
            local param=FName(k)
            local v=mid:K2_GetVectorParameterValue(param)
            if v and v.R>0 and v.R>math.max(v.G,v.B)*1.5 then
                mid:SetVectorParameterValue(param,{R=math.max(v.R,1),G=0,B=0,A=v.A})
                changed=true
                local r=mid:K2_GetVectorParameterValue(param)
                sightLog(s,key.."color"..k,"saturated red "..k.." readback="..tostring(r and r.R))
                break
            end
        end
        for k,raw in pairs(vectors) do
            if k=="dotoutlinecolor" or k=="dotbordercolor" then
                mid:SetVectorParameterValue(FName(raw),{R=0.002,G=0.002,B=0.002,A=1})
                sightLog(s,key..raw,"dark edge "..raw)
                changed=true
            end
        end
    end)
    if created and not changed then comp:SetMaterial(i,mat) end
    if not ok then sightLog(s,key.."error","parameter error "..tostring(why):sub(1,220)) end
    if not changed then sightLog(s,key.."none","no supported control in slot "..i) end
end
local function checkRifle(s,gun,knownMesh)
    local mesh=get(function() return gun.WeaponMesh end)
    local sight=get(function() return gun:GetSightMeshComponent() end)
    local compClass=get(function() return StaticFindObject("/Script/Engine.MeshComponent") end)
    local parts=valid(compClass) and get(function() return gun:K2_GetComponentsByClass(compClass) end)
    local comps,seen={},{}
    local identity=name(gun)
    local function add(c)
        if not valid(c) or seen[name(c)] then return end
        seen[name(c)]=true
        comps[#comps+1]=c
        local asset=get(function() return c.SkeletalMesh end)
        if not valid(asset) then asset=get(function() return c.StaticMesh end) end
        identity=identity.." "..name(c).." "..name(asset)
    end
    add(sight) add(mesh) add(knownMesh)
    for j=1,math.min(get(function() return #parts end) or 0,32) do add(parts[j]) end
    sightLog(s,name(gun)..name(sight),"weapon="..name(gun).." sight="..name(sight).." meshes="..identity:sub(1,1500))
    if not identity:lower():find("sniper",1,true) then return end
    -- Only use the weapon's own pointer. The controller also owns a UI laser.
    local laser=get(function() return gun.LaserPointer end)
    local dot=get(function() return laser.LaserDotMesh end)
    if not valid(dot) then dot=get(function() return laser.LaserDot end) end
    local scaled=false
    sightLog(s,name(gun)..name(laser)..name(dot),"pointer="..name(laser).." dot="..name(dot).." targeting="..val(function() return gun.bTargetingLaserVisibleInGame end))
    if valid(dot) then
        sightLog(s,"dotInfo"..name(dot),"dot owner="..name(get(function() return dot:GetOwner() end)).." pointer owner="..name(get(function() return laser:GetOwner() end)).." attached="..name(get(function() return laser:GetAttachParentActor() end)).." visible="..val(function() return dot:IsVisible() end))
    end
    if valid(laser) and valid(dot) and name(get(function() return dot:GetOwner() end))==name(laser)
        and (name(get(function() return laser:GetAttachParentActor() end))==name(gun)
        or name(get(function() return laser:GetOwner() end))==name(gun))
        and get(function() return laser:IsHidden() end)~=true
        and get(function() return dot:IsVisible() end)==true then
        add(dot)
        local k="scale:"..name(dot)
        local scale=get(function() return dot.RelativeScale3D end)
        if scale and type(scale.X)=="number" and scale.X>0 and scale.Y>0 and scale.Z>0 then
            local base=s.optic[k]
            if not base then
                base={X=scale.X,Y=scale.Y,Z=scale.Z}
                s.optic[k]=base
            end
            if math.abs(scale.X-base.X)<0.00001 and math.abs(scale.Y-base.Y)<0.00001 and math.abs(scale.Z-base.Z)<0.00001 then
                local ok,err=pcall(function() dot:SetRelativeScale3D({X=base.X*1.65,Y=base.Y*1.65,Z=base.Z*1.65}) end)
                sightLog(s,k.."result","weapon laser dot scale "..base.X.." -> "..val(function() return dot.RelativeScale3D.X end).." "..tostring(err or ok))
            end
            scaled=get(function() return math.abs(dot.RelativeScale3D.X-base.X*1.65)<0.00001 end)==true
        end
    end
    for _,c in ipairs(comps) do
        local count=get(function() return c:GetNumMaterials() end) or 0
        for i=0,math.min(count,24)-1 do
            local key="checked:"..name(c)..i..name(get(function() return c:GetMaterial(i) end))
            if not s.optic[key] then
                s.optic[key]=true
                local dedicated=name(c)==name(sight) or name(c)==name(dot)
                local ok,err=pcall(opticSlot,s,gun,c,i,dedicated,scaled and name(c)==name(dot))
                if not ok then sightLog(s,key.."fail","slot error "..tostring(err):sub(1,220)) end
                s.optic["checked:"..name(c)..i..name(get(function() return c:GetMaterial(i) end))]=true
            end
        end
    end
    return true
end
-- Resolve from the local Hunter character first. A second Hunter may be a bot.
local function weaponObject(o)
    if not valid(o) then return false end
    local n=short(name(o)):lower()
    return n~="?" and not n:find("magazine",1,true) and not n:find("reload",1,true)
        and not n:find("cartridge",1,true) and not n:find("ammoclip",1,true)
end
local function inspectSight(s,pc,t)
    if not sightEnabled or t<(s.opticNext or 0) then return end
    s.opticNext=t+1
    local pawn=pc:K2_GetPawn()
    if not valid(pawn) or dead(pawn) or not name(pawn):find("Hunter_PlayerCharacterBP",1,true) then return end
    local seen={}
    local function attempt(source,gun,mesh)
        if not weaponObject(gun) then return false end
        local id=name(gun)
        if seen[id] and not mesh then return false end
        seen[id]=true
        if get(function() return gun:GetHolstered() end)==true then return false end
        sightLog(s,"source"..id,"source="..source.." actor="..id)
        local ok,found=pcall(checkRifle,s,gun,mesh)
        if not ok then sightLog(s,"err"..id,"rifle error "..tostring(found):sub(1,240)) end
        return ok and found==true
    end
    local function probe(k,fn)
        local ok,o=pcall(fn)
        if not ok then sightLog(s,"probe"..k,k.." unavailable "..tostring(o):sub(1,140)) return false end
        return attempt(k,o)
    end
    for _,slot in ipairs({1,4}) do
        if probe("weapon slot "..slot,function() return pawn:GetWeaponInAttachSlot(slot) end) then return end

    end
    if not s.noSightSlot then
        local ok,selected=pcall(function() return pawn:GetSelectedWeapon(0) end)
        if not ok then s.noSightSlot=true
        elseif attempt("selected slot",selected) then return end
    end
    local function localOwner(actor)
        local cur=actor
        for j=1,4 do
            if not valid(cur) then return false end
            if name(cur)==name(pawn) or name(cur)==name(pc) then return true end
            if name(cur):find("PlayerCharacterBP",1,true) then return false end
            local owner=get(function() return cur:GetOwner() end)
            if not valid(owner) then owner=get(function() return cur:GetAttachParentActor() end) end
            cur=owner
        end
        return false
    end
    -- Fallback scan is infrequent and never retains live component references.
    if t<(s.nextMeshScan or 0) then return end
    s.nextMeshScan=t+4
    local matches=0
    for _,mesh in ipairs(list("SkeletalMeshComponent")) do
        local asset=get(function() return mesh.SkeletalMesh end)
        if valid(asset) and name(asset):lower():find("sniper",1,true) then
            matches=matches+1
            local actor=get(function() return mesh:GetOwner() end)
            if valid(actor) and localOwner(actor) and attempt("owned sniper mesh",actor,mesh) then return end
        end
    end
    sightLog(s,"missing"..matches,"no local rifle resolved, sniper meshes="..matches)
end

-- Hold only names and numbers between polls. Reset on travel, missing state
-- or a change of controller. This gate is disarmed for later match travel.
local boot={quiet=80,stable=0}
local function resetBoot()
    if boot then boot.key=nil boot.stable=0 end
end
local function readyForLobby(w,gm,pc,gs)
    if not boot then return true end
    if not valid(w) or not valid(gm) or not valid(gs) or not valid(pc) then resetBoot() return false end
    local world,mode,player=name(w),name(gm),name(pc)
    if not (world:find("MP_SocialLobby_P",1,true) or player:find("MP_SocialLobby_P",1,true)
        or mode:find("SocialLobbyGameModeBP",1,true)) then resetBoot() return false end
    local key=world.."|"..mode.."|"..player.."|"..name(gs)
    if boot.key~=key then
        boot.key,boot.stable=key,0
        log("Startup lobby detected, waiting for stable game state")
    end
    boot.stable=boot.stable+1
    if boot.stable<9 then return false end
    if not localLobby(w,gm,pc) then resetBoot() return false end
    boot=nil
    log("Startup lobby stable, enabling terminal")
    return true
end
-- Recoil applies to held weapons of the current local pawn, independent of class.
-- Front and rear are separate legacy 4 x 5 panels. Angles are positive
-- clockwise, with zero at the local character's chest.
local impact=(function()
    local api={power=1.0,flipFront=false,flipBack=false}
    local test=false
    function api.bind()
        if Key.F7 then RegisterKeyBind(Key.F7,function()test=true end) end
        if Key.F8 then RegisterKeyBind(Key.F8,function()api.flipFront=not api.flipFront end) end
        if Key.F10 then RegisterKeyBind(Key.F10,function()api.flipBack=not api.flipBack end) end
    end
    local function num(n)return type(n)=="number" and n==n and math.abs(n)<1e10 end
    local function vec(v)
        return get(function()
            local x,y=v.X,v.Y
            if num(x) and num(y) then return {X=x,Y=y} end
        end)
    end
    local function direction(p,pc,data,fresh)
        if not fresh then return nil,"unknown" end
        local source=ref(function()return p.LastReceivedDamage_Weak.InstigatorPawn end)
        local origin=at(p)
        local yaw=get(function()return p:K2_GetActorRotation().Yaw end)
        if not num(yaw) then yaw=get(function()return pc.PlayerCameraManager:GetCameraRotation().Yaw end) end
        if not num(yaw) then return nil,"no yaw" end
        local function relative(x,y)
            return (math.deg(math.atan(y,x))-yaw)%360
        end
        if origin and source and name(source)~=name(p) then
            local pos=at(source)
            if pos and dist2(pos,origin)>25 then return relative(pos.X-origin.X,pos.Y-origin.Y),"attacker" end
        end
        local dir=vec(get(function()return data.HitDirection end))
        if dir and dir.X^2+dir.Y^2>.0025 then return relative(-dir.X,-dir.Y),"incoming vector" end
        local hit=vec(get(function()return data.HitLocation end))
        if origin and hit and hit.X^2+hit.Y^2>0 and dist2(hit,origin)>16 and dist2(hit,origin)<160^2 then
            return relative(hit.X-origin.X,hit.Y-origin.Y),"contact"
        end
        return nil,"unknown"
    end
    function api.panel(angle,back,power)
        local flip=(back and api.flipBack) or (not back and api.flipFront)
        local bytes,peak={},0
        local cols=back and {247.5,202.5,157.5,112.5} or {-67.5,-22.5,22.5,67.5}
        local rows={.32,.84,1,.69,.22}
        for i=0,19 do
            local col=i%4
            local weight=.64
            if angle then
                local delta=math.abs((angle-cols[flip and 4-col or col+1]+180)%360-180)
                weight=math.min(1,math.max(0,(70-delta)/47.5))
            end
            local n=math.min(100,math.floor(power*weight*rows[math.floor(i/4)+1]+.5))
            bytes[i+1]=n
            peak=math.max(peak,n)
        end
        return bytes,peak
    end
    local function play(rec,t,lib,angle,power,ms)
        lib=lib or get(function()return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary")end)
        if not valid(lib) then return end
        for _,key in ipairs({"RevivalShotL","RevivalShotR"}) do
            pcall(function()lib:TurnOffRegisteredFeedback(FString(key))end)
        end
        rec.blockUntil=t+ms/1000+.105
        for _,h in pairs(rec.hands)do h.decay=nil end
        local sent=false
        for _,pos in ipairs({201,202}) do
            local b,peak=api.panel(angle,pos==202,power*api.power)
            if peak>0 then
                local ok=pcall(function()lib:SubmitBytes(FString("RevivalImpact"..pos),pos,b,ms)end)
                if ok then sent=true end
            end
        end
        return sent
    end
    function api.poll(rec,p,pc,t,lib)
        if test then
            test=false
            rec.testIndex,rec.testNext=0,t
            log("bHaptics test front/right/back/left flips="..tostring(api.flipFront).."/"..tostring(api.flipBack))
        end
        if rec.testIndex and t>=rec.testNext then
            play(rec,t,lib,rec.testIndex*90,88,175)
            rec.testIndex=rec.testIndex+1
            rec.testNext=t+.75
            if rec.testIndex>=4 then rec.testIndex=nil end
        end
        if rec.lobby then return end
        local data=get(function()return p.LastReceivedDamage end)
        local stamp=get(function()return data.DamageTime end)
        local hp=get(function()return p:GetHealth()end)
        local armor=get(function()return p:GetCurrentArmor()end)
        local prev=rec.health
        rec.health={time=stamp,hp=hp,armor=armor,at=t}
        if not prev or t<=prev.at or t-prev.at>.65 then return end
        local loss=(num(hp) and num(prev.hp) and math.max(0,prev.hp-hp) or 0)
            +(num(armor) and num(prev.armor) and math.max(0,prev.armor-armor) or 0)
        local fresh=num(stamp) and stamp>0 and (not num(prev.time) or stamp>prev.time)
        local amount=get(function()return data.DamageAmount end)
        if not fresh and loss<=.01 then return end
        if fresh and num(amount) and amount>0 then loss=math.max(loss,amount) end
        if loss<=.01 then return end
        rec.testIndex=nil
        local angle,method=direction(p,pc,data,fresh or (not num(stamp) and data~=nil))
        local ms=math.floor(165+math.min(95,loss*2))
        local sent=play(rec,t,lib,angle,math.min(100,90+loss),ms)
        if t>=(rec.hitLog or 0) then
            log("bHaptics impact "..method.." degrees="..(angle and math.floor(angle+.5)%360 or "all")..
                " damage="..math.floor(loss+.5).." submitted="..tostring(sent))
            rec.hitLog=t+.4
        end
    end
    return api
end)()
local recoilScale=.68 -- 0 disables shooting feedback. Heartbeat is independent.
local mirrorRecoil=false
-- Primary impulse ms, minimum spacing seconds, outer-to-inner shoulder and chest,
-- optional decay ms and intensity ratio. The 20-byte vest packet is front only.
local profiles={
    pistol  ={53,.075,{32,13,0,0, 12,0,0,0}},
    cannon  ={72,.135,{56,32,0,0, 32,15,0,0},62,.38},
    smg     ={36,.045,{23,9,0,0, 6,0,0,0}},
    rifle   ={53,.065,{39,24,0,0, 22,10,0,0}},
    machine ={65,.075,{45,31,0,0, 34,15,0,0, 10,0,0,0}},
    shotgun ={82,.185,{65,54,29,10, 53,42,22,8, 25,16,0,0},95,.45},
    sniper  ={73,.22,{72,43,0,0, 49,28,0,0, 21,0,0,0},125,.40},
    launcher={105,.235,{48,35,18,0, 61,49,23,0, 44,30,12,0},130,.5},
    bow     ={42,.135,{12,28,6,0, 8,17,0,0},59,.31},
    crossbow={57,.15,{34,29,0,0, 17,16,0,0},65,.26},
    beam    ={96,.098,{10,19,6,0, 10,17,5,0}},
    energy  ={63,.082,{21,32,10,0, 14,24,7,0},48,.30},
    standard={52,.075,{28,17,0,0, 14,6,0,0}}
}
local families={
    {"launcher","grenadelaunch","rocketlaunch","launcher","worlad","grenadier","weapongl","glweapon"},
    {"machine","bravehammer","lightmachine","heavymachine","minigun","chaingun","gatling","lmg","hmg"},
    {"sniper","sniper","marksman","railgun","longrifle","precisionrifle"},
    {"shotgun","shotgun","scatter","buckshot","sawedoff"},
    {"crossbow","crossbow","arbalest"},
    {"bow","longbow","shortbow","bow","archery"},
    {"cannon","handcannon","revolver","magnum"},
    {"smg","submachine","machinepistol","smg"},
    {"beam","beam","flamethrower","spraygun"},
    {"pistol","pistol","sidearm","handgun"},
    {"energy","plasma","pulse","energy","blaster","laser"},
    {"rifle","assault","carbine","rifle","burstgun","weaponar","arweapon"}
}
local function family(id)
    local key=normalize(id)
    for _,f in ipairs(families) do
        for j=2,#f do if key:find(f[j],1,true) then return f[1] end end
    end
end
local types
local function classify(gun,id)
    local label=get(function() return gun.WeaponName:ToString() end) or ""
    local kind=family(short(id)) or family(label)
    if not kind then
        local token=("_"..short(id):lower().."_"):gsub("[^a-z0-9]+","_")
        local aliases={gl="launcher",ar="rifle",sr="sniper",sg="shotgun",hc="cannon",mg="machine",dmr="sniper"}
        for key,value in pairs(aliases) do if token:find("_"..key.."_",1,true) then kind=value break end end
    end
    if kind then return kind end
    local v=get(function() return gun.WeaponType end)
    if type(v)=="number" then
        if not types then
            types={}
            pcall(function()
                local enum=StaticFindObject("/Script/Firestorm.EWeaponType")
                enum:ForEachName(function(n,k) types[k]=n:ToString() end)
            end)
        end
        v=types[v]
    end
    kind=family(tostring(v or ""))
    if kind then return kind end
    local size=get(function() return gun:GetClipSize() end)
    local interval=get(function() return gun.PrimaryTrigger.FiringParameters.TimeBetweenShots end)
    if type(size)=="number" and size>=55 then return "machine" end
    if type(interval)=="number" and interval>0 and interval<=.085 then return "smg" end
    if type(size)=="number" and size>=20 then return "rifle" end
    return "standard"
end
local function sendKick(lib,side,power,ms,factor)
    local bytes={}
    local flip=(side=="R")~=mirrorRecoil
    for j=0,19 do
        local i=flip and (j-j%4+3-j%4) or j
        bytes[j+1]=math.min(85,math.floor((power[i+1] or 0)*factor*recoilScale+.5))
    end
    if not lib then lib=get(function() return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary") end) end
    if valid(lib) then lib:SubmitBytes(FString("RevivalShot"..side),201,bytes,ms) end
end
local function reading(gun,rec,id)
    local clip=get(function() return gun:GetAmmoInClip() end)
    if type(clip)~="number" then clip=get(function() return gun.WeaponAmmoComp:GetCurrentAmmoInClip() end) end
    if type(clip)~="number" then clip=get(function() return gun.WeaponAmmoComp.CurrentAmmoInClip end) end
    if type(clip)~="number" or clip<0 then clip=nil end
    local firingFlag=get(function() return gun.bSimulatingWeaponFire end)==true
        or get(function() return gun.bIsWeaponFiring end)==true
    -- The report shows valid ammo for the SMG and shotgun but no burst
    -- counter. Don't probe optional trigger APIs for normal clip-based guns.
    if clip~=nil and not rec.lobby and not id:lower():find("beam",1,true) then
        return clip,nil,firingFlag
    end
    local tr=get(function() return gun.PrimaryTrigger end)
    if not valid(tr) then tr=nil end
    local count=tr and get(function() return tr:GetBurstCounterValue() end)
    if type(count)~="number" and not rec.noCounter then
        count=get(function() return gun:GetBurstCounterValue() end)
        if type(count)~="number" then rec.noCounter=true end
    end
    if type(count)~="number" then count=nil end
    local firing=(tr and get(function() return tr.bSimulatingWeaponFire end)==true)
        or get(function() return gun.bSimulatingWeaponFire end)==true
        or get(function() return gun.bIsWeaponFiring end)==true
    return clip,count,firing
end
local function shotSample(rec,gun,side,t,lib)
    local id=name(gun)
    if id=="?" then id=get(function()return gun:GetFName():ToString()end) or id end
    local clip,count,firing=reading(gun,rec,id)
    local h=rec.hands[side]
    if not h or h.id~=id or t-h.time>.32 or t<h.time then
        h={id=id,kind=classify(gun,id),clip=clip,count=count,time=t,firing=firing}
        rec.hands[side]=h
        log("bHaptics equipped "..rec.specialist.." "..side.." "..short(id).." profile="..h.kind.." ammo="..tostring(clip).." burst="..tostring(count))
        return
    end
    local p=profiles[h.kind]
    -- A magazine being removed can drop a partial clip straight to zero.
    local spent=clip and h.clip and clip<h.clip and (clip>0 or h.clip==1 or firing)
    local reload=clip and h.clip and clip>h.clip
    local burst=count and h.count and count>h.count
    local active=firing and (h.kind=="beam" or (clip==nil and (not h.firing or count==nil)))
    -- Lobby weapons can simulate firing with a full, unchanging magazine.
    -- Use the weapon's firing state, never a raw trigger or a UI click.
    if firing and not reload and clip~=0 then
        local automatic=h.kind=="smg" or h.kind=="rifle" or h.kind=="machine" or h.kind=="beam"
        if not h.firing or (automatic and t>=(h.lastSignal or t)+math.max(.095,p[2])) then active=true end
    end
    local shot=spent or (not reload and (clip~=0 or h.kind=="beam") and (burst or active))
    if shot or (firing and not h.lastSignal) then h.lastSignal=t end
    h.clip,h.count,h.time,h.firing=clip,count,t,firing
    if t<(rec.blockUntil or 0) then h.decay=nil return end
    if shot and t>=(h.next or 0) then
        sendKick(lib,side,p[3],p[1],1)
        h.next=t+p[2]
        h.decay=p[4] and t+p[1]/1000 or nil
        if not h.confirmed then
            log("bHaptics recoil "..side.." "..h.kind.." signal="..(spent and "ammo" or burst and "burst" or "fire"))
            h.confirmed=true
        end
    elseif h.decay and t>=h.decay then
        if t-h.decay<.09 then sendKick(lib,side,p[3],p[4],p[5]) end
        h.decay=nil
    end
end
local function heldShots(rec,pawn,t,lib)
    local seen,found={},{}
    local function sample(g,side)
        if not weaponObject(g) then return false end
        local id=name(g)
        if id=="?" then id=get(function()return g:GetFName():ToString()end) or "?" end
        if seen[id] then return true end
        if get(function() return g:GetHolstered() end)==true then return false end
        if not side then
            local right=get(function() return g:IsInRightHand() end)
            if type(right)=="boolean" then side=right and "R" or "L"
            else side="R" end
        end
        if found[side] then return false end
        found[side],seen[id]=true,true
        shotSample(rec,g,side,t,lib)
        return true
    end
    for _,slot in ipairs({1,4}) do
        local side=slot==1 and "R" or "L"
        sample(get(function() return pawn:GetWeaponInAttachSlot(slot) end),side)
    end
    -- Firestorm GetSelectedWeapon takes WeaponSlot. Do not call it with
    -- zero parameters or repeatedly query an empty slot during spawn.
    if next(found) then rec.emptySince=nil else rec.emptySince=rec.emptySince or t end
    if rec.emptySince and t-rec.emptySince>=.25 and not rec.slotFailed and t>=(rec.slotRetry or 0) then
        local ok,gun=pcall(function() return pawn:GetSelectedWeapon(0) end)
        if not ok then
            rec.slotFailed=true
            log("Recoil slot unavailable "..tostring(gun):sub(1,130))
        elseif not sample(gun) then rec.slotRetry=t+.4 end
    end
    for _,side in ipairs({"L","R"}) do if not found[side] then rec.hands[side]=nil end end
    if not next(found) and not rec.warn then rec.warn=true log("bHaptics awaiting local weapon on "..rec.specialist) end
end
local shotSession
local function stableWeaponOwner(s,pc,t)
    local pawn=ref(function() return pc:K2_GetPawn() end)
    local id=name(pawn)
    if not pawn or spectator(id) or dead(pawn) or get(function() return pc:IsWaitingForRespawn() end)==true
        or name(get(function() return pawn:GetController() end))~=name(pc) then
        s.weaponOwner,s.shots=nil,nil
        return false
    end
    if s.weaponOwner~=id or not s.weaponPoll or t-s.weaponPoll>.85 or t<s.weaponPoll then
        s.weaponOwner,s.weaponSince,s.shots=id,t,nil
    end
    s.weaponPoll=t
    return t-s.weaponSince>=.70
end
local function recoilPoll(s)
    local pc=controller(false)
    if not valid(pc) or name(pc)~=s.shotPlayer or get(function() return pc:IsLocalController() end)~=true then s.shots=nil return end
    local w=get(function() return pc:GetWorld() end)
    local gs=get(function() return w.GameState end)
    if not valid(gs) then s.shots=nil return end
    if s.lobbyWorld then
        if s~=terminal or s.request or s.travel or s.resume or name(w)~=s.lobbyWorld or
            not localLobby(w,get(function() return w.AuthorityGameMode end),pc) then
            s.shots=nil return
        end
    elseif get(function() return gs.MatchState:ToString() end)~="InProgress" then
        s.shots=nil return
    end
    local t=get(function() return gs:GetServerWorldTimeSeconds() end)
    if type(t)~="number" or t<s.time or t-s.time>.65 then s.shots=nil return end
    if t<(s.vestCheck or 0) and not s.vestReady then return end
    local lib
    if t>=(s.vestCheck or 0) then
        lib=get(function() return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary") end)
        s.vestCheck=t+2
        local connected=valid(lib) and get(function() return lib:IsDeviceConnected(201) end)==true or false
        if connected~=s.vestReady then log("bHaptics "..(s.lobbyWorld and "lobby" or "match").." vest="..tostring(connected)) end
        s.vestReady=connected
    end
    if not s.vestReady then s.shots=nil return end
    if not s.lobbyWorld and not s.rearmed then
        lib=lib or get(function()return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary")end)
        local enabled=valid(lib) and pcall(function()lib:EnableHapticFeedback()end) or false
        log("bHaptics match enable="..tostring(enabled))
        s.rearmed=true
    end
    local pawn=get(function() return pc:K2_GetPawn() end)
    if not valid(pawn) or dead(pawn) or spectator(name(pawn)) or name(get(function() return pawn:GetController() end))~=s.shotPlayer then
        s.shots=nil return
    end
    if not s.lobbyWorld and s.weaponOwner~=name(pawn) then
        s.shots=nil return
    end
    if not s.shots or s.shots.body~=name(pawn) then
        s.shots={body=name(pawn),specialist=short(name(pawn)),hands={},lobby=s.lobbyWorld~=nil}
    end
    local ok,err=pcall(impact.poll,s.shots,pawn,pc,t,lib)
    if not ok and not s.impactError then log("bHaptics impact error "..tostring(err):sub(-120)) s.impactError=true end
    if recoilScale>0 then heldShots(s.shots,pawn,t,lib) end
end

-- All teams use the same policy. Keep engine objects local to one poll.
local useBotSecondaries=true
local chiSupport=true
local teamWeapons=(function()
    local api={}
    local signatures={}
    local function sig(o,method)
        local key=short(name(o)).."."..method
        if signatures[key]~=nil then return signatures[key] end
        local params={}
        local ok=pcall(function()
            local fn=o[method]
            fn:ForEachProperty(function(prop)
                local n=prop:GetFName():ToString()
                if n~="ReturnValue" then
                    local kind=get(function()return prop:GetClass():GetFName():ToString()end)
                        or get(function()return prop:GetFullName():match("^([%w_]+)")end) or "Unknown"
                    params[#params+1]={n,kind:gsub("^F(%u%w*Property)$","%1")}
                end
            end)
        end)
        if not ok then
            log("AI weapon API unavailable "..key)
            signatures[key]=false
            return false
        end
        local labels={}
        for _,v in ipairs(params) do labels[#labels+1]=v[1].."/"..v[2] end
        log("AI weapon API "..key.."("..table.concat(labels,",")..")")
        signatures[key]=params
        return params
    end
    local function slot(p,i)
        local gun
        if i==-1 then
            local args=sig(p,"GetSelectedAttachedWeapon")
            if args and #args==0 then gun=ref(function()return p:GetSelectedAttachedWeapon()end) end
        else gun=ref(function() return p:GetWeaponInAttachSlot(i) end) end
        if weaponObject(gun) then return gun end
    end
    local function swap(p,hand,store)
        local args=sig(p,"SwapAttachmentSlots_Common")
        if not args or #args~=2 then return false end
        for _,v in ipairs(args) do
            if v[2]~="EnumProperty" and v[2]~="ByteProperty" and v[2]~="IntProperty" then return false end
        end
        local ok,result=pcall(function() return p:SwapAttachmentSlots_Common(hand,store) end)
        return ok and result~=false
    end
    local function medic(g)
        local id=normalize(short(name(g)))
        return id:find("healgun",1,true) or id:find("healinggun",1,true) or id:find("healingbeam",1,true) or id:find("medigun",1,true)
    end
    local function health(p)
        local hp=get(function() return p:GetHealth() end)
        local cap=get(function() return p:GetMaxHealth() end)
        if type(hp)~="number" then hp=get(function()return p.Health end) end
        if type(cap)~="number" then cap=get(function()return p.CurrentMaxHealth end) end
        if type(hp)=="number" and hp>0 and type(cap)=="number" and cap>0 then return hp/cap,hp end
    end
    local function los(c,p)
        return get(function() return c:LineOfSightTo(p,{X=0,Y=0,Z=0},false) end)==true
    end
    local function distance(a,b)
        return math.sqrt(dist2(a,b)+(a.Z-b.Z)^2)
    end
    local function patient(r,live)
        local best,score,amount
        for _,v in ipairs(live) do
            if v.team==r.team and v.c~=r.c and v.h.body~=r.h.body then
                local d=distance(r.pos,v.pos)
                if d<1800 then
                    local other=botBody(v.c,v.h.body)
                    if other then
                        local ratio,hp=health(other)
                        if ratio and ratio<.90 then
                            local rank=1-ratio-d/9000+(ratio<.35 and .35 or 0)
                            if (not best or rank>score) and los(r.c,other) then
                                best,score,amount=v,rank,hp
                            end
                        end
                    end
                end
            end
        end
        return best,amount
    end
    local function enemy(r,live,limit)
        local best,distanceTo= nil,limit or 4500
        for _,v in ipairs(live) do
            if v.team==1-r.team then
                local d=distance(r.pos,v.pos)
                if d<distanceTo then
                    local other=botBody(v.c,v.h.body)
                    if other and los(r.c,other) then best,distanceTo=v,d end
                end
            end
        end
        return best,distanceTo
    end
    local function rating(g,d)
        if not g then return -10 end
        if medic(g) then return -6 end
        local ammo=get(function() return g:GetAmmoInClip() end)
        if ammo==0 then return -5 end
        local kind=family(short(name(g))) or classify(g,name(g))
        if kind=="shotgun" then return d<900 and 6 or d<1400 and 3 or 0 end
        if kind=="smg" then return d<1250 and 5 or d<2100 and 3 or 1 end
        if kind=="sniper" or kind=="bow" or kind=="crossbow" then return d>1900 and 6 or d<950 and 1 or 3 end
        if kind=="launcher" then return d<800 and 0 or 4 end
        if kind=="rifle" or kind=="machine" then return d>1100 and 5 or 3 end
        if kind=="pistol" or kind=="cannon" then return d<1100 and 3 or 2 end
        return 3
    end
    local function inventory(p,r)
        local guns,labels={},{}
        for _,i in ipairs({1,4,0,3,2,5}) do
            local g=slot(p,i)
            if g then
                guns[i]=g
                labels[#labels+1]=i.."="..short(name(g))
            end
        end
        if r.h.inventoryBody~=r.h.body then
            r.h.inventoryBody=r.h.body
            log("AI inventory "..r.id.." "..short(r.h.body).." "..table.concat(labels,","))
        end
        return guns
    end
    local function fireMode(g,hold)
        if hold then
            local tr=sig(g,"SetPrimaryTriggerValue")
            if tr and #tr==1 and tr[1][2]=="FloatProperty" then return "trigger" end
        end
        local a,b=sig(g,"AI_Fire"),sig(g,"AI_StopFire")
        if a and b and #b==0 then
            if #a==0 then return "ai" end
            if #a==1 and a[1][2]=="ObjectProperty" and a[1][1]:lower():find("target") then return "target" end
        end
        local tr=sig(g,"SetPrimaryTriggerValue")
        if tr and #tr==1 and tr[1][2]=="FloatProperty" then return "trigger" end
    end
    local function release(g,mode)
        if mode=="trigger" then return g:SetPrimaryTriggerValue(0.0) else g:AI_StopFire() end
    end
    -- Called only inside update after fresh world, pawn, team and sight checks.
    local function vitality(target)
        local _,hp=health(target)
        local armor=get(function()return target:GetCurrentArmor()end)
        if hp then return hp+(type(armor)=="number" and armor or 0) end
    end
    local enableContactFallback=true
    local function contact(c,p,target,j,amount)
        if not enableContactFallback then return "disabled" end
        local hp=vitality(target)
        local stamp=get(function()return target.LastReceivedDamage.DamageTime end)
        if (j.stamp and stamp~=j.stamp) or not hp or hp~=j.initial then return "health changed or unavailable" end
        local args=sig(target,"ApplyDamage")
        if not args or #args~=4 or args[1][1]~="DamageAmount" or args[1][2]~="FloatProperty"
            or args[2][1]~="DamageEvent" or args[2][2]~="StructProperty"
            or args[3][1]~="EventInstigator" or args[4][1]~="DamageCauser" then return "unsupported actor API" end
        local dt=ref(function()return StaticFindObject("/Script/Firestorm.FirestormDamageType")end)
            or ref(function()return StaticFindObject("/Script/Engine.DamageType")end)
        if not dt then return "damage class missing" end
        local event={DamageEventType=0,Damage=amount,DamageTypeClass=dt,WeakpointMultiplier=1.0,bIgnoreWeakPoint=true}
        local ok,result=pcall(function()return target:ApplyDamage(amount,event,c,p)end)
        if not ok then return "error="..tostring(result):sub(1,160) end
        return "result="..tostring(result).." vitality="..hp.."->"..tostring(vitality(target) or "unavailable")
    end
    local function hasFist(p,skill,left)
        return ref(function()return p:GetActiveMeleeActorInSlot(left and 4 or 1)end)
            or ref(function()return skill.MeleeActor end)
    end
    -- Only touch a boolean on the VOD animation instance we verified.
    local function pose(p,j,start)
        local anim=ref(function()return p.Mesh:GetAnimInstance()end)
        if not anim or not name(anim):find("MTPlayerVODAnimBP",1,true) then return end
        local key=j.arm=="MeleeLHSkill" and "LHPunch" or "RHPunch"
        pcall(function()
            if start and anim[key]==false then
                anim[key]=true
                j.pose=name(anim)
            elseif not start and j.pose==name(anim) and anim[key]==true then anim[key]=false end
        end)
    end
    -- VOD has two UPlayerMeleeSkill instances. Never use a gun as a proxy.
    local function fist(p,key)
        local skill=ref(function()return p[key]end)
        if not skill then
            local cls=ref(function()return p[key.."Class"]end)
            local lookup=cls and sig(p,"GetSkillByClassOrSubclass")
            if lookup and #lookup==1 and lookup[1][2]=="ClassProperty" then
                skill=ref(function()return p:GetSkillByClassOrSubclass(cls)end)
            end
        end
        if not skill then return end
        local owner=ref(function()return skill:GetPlayerCharacterOwner()end)
        if owner and name(owner)~=name(p) then return end
        local start,finish=sig(skill,"ActivateSkill"),sig(skill,"DeactivateSkill")
        if start and #start==0 and finish and #finish==0 then return skill end
    end
    local function punchRelease(p,j)
        if not j.arm then return end
        pose(p,j,false)
        j.pose,j.pending=nil,nil
        local skill=fist(p,j.arm)
        if skill and name(skill)==j.skill then
            local active=get(function()return skill:IsSkillActive(false)end)
            if active~=false then pcall(function()skill:DeactivateSkill()end) end
        end
        j.arm,j.skill=nil,nil
    end
    -- Use tracked-space coordinates. Keep hands below and to either side of
    -- the head, with only the active hand extending during a strike.
    local function guard(p,arm,running,swing)
        local head=get(function()return p.TrackedHeadLocation end)
        if not head or not get(function()return head.X+head.Y+head.Z end) then return false end
        local yaw=math.rad(get(function()return p.TrackedHeadOrientation.Yaw end) or 0)
        local x,y=math.cos(yaw),math.sin(yaw)
        local a,b=get(function()return p.TrackedController1Location end),get(function()return p.TrackedController2Location end)
        if not a or not b then return false end
        local leftFirst=get(function()return (a.Y-b.Y)*x-(a.X-b.X)*y<=0 end)
        if leftFirst==nil then return false end
        for i=1,2 do
            local left=(i==1)==leftFirst
            local hit=arm==(left and "MeleeLHSkill" or "MeleeRHSkill")
            local f=hit and (swing or 1) or 0
            local side=(left and -1 or 1)*(28-15*f)
            local reach=running and 18 or 27+62*f
            local v={X=head.X+x*reach-y*side,Y=head.Y+y*reach+x*side,Z=head.Z-(running and 52 or 35-22*f)}
            p["TrackedController"..i.."Location"]=v
            pcall(function()p["TargetTrackedController"..i.."Location"]=v end)
        end
        return true
    end
    local function sprint(p,m,want)
        if want and not m.run and get(function()return p.bSprinting end)==false and
            get(function()return p:CanSprint()end)==true then
            p.bSprinting=true
            m.run=true
            pcall(function()p:OnRep_Sprinting()end)
            log("AI sprint start "..m.id)
        elseif not want and m.run then
            if get(function()return p.bSprinting end)==true then
                p.bSprinting=false
                pcall(function()p:OnRep_Sprinting()end)
            end
            m.run=nil
            log("AI sprint stop "..m.id)
        end
    end
    -- AI VOD only. Distances are in Unreal centimeters.
    local vodReach=800
    local vodBrake=vodReach+100
    local vodSpace=240
    local function inPunchLine(a,b,j)
        if not j.origin or not j.aim then return false end
        local dx,dy=j.aim.X-j.origin.X,j.aim.Y-j.origin.Y
        local x,y=b.X-a.X,b.Y-a.Y
        local len=math.sqrt(dx*dx+dy*dy)
        if len<1 then return true end
        -- A target that sidesteps the original swing can still dodge it.
        return dx*x+dy*y>=0 and math.abs(dx*y-dy*x)<=120*len
    end
    local function bodyTick(s,k,m,ps,byName,t,flush)
        local c=ps and ref(function()return ps:GetOwner()end)
        local p=c and name(c)==m.controller and name(c.PlayerState)==k and botBody(c,m.body)
        if not p then s.brawlers[k]=nil return end
        local job=s.weaponJobs and s.weaponJobs[k]
        local off=flush or t>m.untilTime or get(function()return ps:GetTeam()end)~=m.team
            or get(function()return ps.bDoingObjective end)==true or (s.held and s.held[k])
        local foe=m.seek and byName[m.seek]
        local other=foe and get(function()return foe:GetTeam()end)==1-m.team and ref(function()return foe:GetOwner()end)
        local target=other and botBody(other,m.foe)
        local a,b=at(p),target and at(target)
        local run=not off and not job and a and b and distance(a,b)>vodBrake and
            get(function()return p:IsPreviewingDeploySkillLocation()end)~=true
        if a and b and not job and distance(a,b)<=vodReach and los(c,target) then
            pcall(function()c:StopMovement()end)
        end
        sprint(p,m,run)
        if off then s.brawlers[k]=nil return end
        local ok,res=pcall(guard,p,job and job.arm,m.run)
        if not m.report then
            log("AI VOD guard "..m.id.." tracked="..tostring(res):sub(1,120))
            m.report=true
        end
    end
    -- A rejected controller path must not be treated as movement. Only
    -- assist short, walkable segments, never a jump or an unswept move.
    local function walk(s,r,goal,t)
        s.strides=s.strides or {}
        s.strides[name(r.ps)]={body=r.h.body,controller=name(r.c),team=r.team,id=r.id,
            goal={X=goal.X,Y=goal.Y},origin=r.pos,expires=t+1.75,started=t}
    end
    local function stride(w,c,p,a,dx,dy,speed,dt,m,t)
        local length=math.sqrt(dx*dx+dy*dy)
        if length<1 then return end
        local x,y=dx/length,dy/length
        local nav=ref(function()return StaticFindObject("/Script/NavigationSystem.Default__NavigationSystemV1")end)
        if not nav then return end
        local h=get(function()return p.CapsuleComponent:GetScaledCapsuleHalfHeight()end) or 105
        local foot={X=a.X,Y=a.Y,Z=a.Z-h}
        local out={}
        local ahead={X=a.X+x*45,Y=a.Y+y*45,Z=foot.Z}
        if not nav:K2_ProjectPointToNavigation(w,ahead,out,nil,nil,{X=20,Y=20,Z=48}) then return end
        local q=out.ProjectedLocation or out
        if math.abs(q.Z-foot.Z)>32 or dist2(q,ahead)>18^2 then return end
        if nav:NavigationRaycast(w,foot,q,{},nil,c)~=false then return end
        pcall(function()p:AddMovementInput({X=x,Y=y,Z=0},1,false)end)
        -- Let game locomotion take over as soon as it works.
        local v=get(function()return p:GetVelocity()end)
        if v and (math.abs(v.Z)>55 or v.X*x+v.Y*y>80) then return end
        if m.started and t-m.started<.25 then return end
        local n=math.min(speed*dt,12,length)
        p:K2_AddActorWorldOffset({X=n*x,Y=n*y,Z=0},true,{},false)
    end
    -- Store identifiers only. Rebuild on the roster pass so deaths, possession
    -- and side changes invalidate old targets without retaining engine objects.
    function api.duels(s,live,t)
        local nextGroup={}
        for _,r in ipairs(live) do
            local body=r.h.body
            if not r.human and r.live and r.h.stable>=2 and (r.team==0 or r.team==1)
                and name(r.c):find("BotAIController",1,true) and body
                and not body:find("Profession8_PlayerCharacter",1,true) and not body:find("VOD_PlayerCharacter",1,true) then
                local foe=enemy(r,live,3200)
                if foe then
                    local k=name(r.ps)
                    local m=s.duels and s.duels[k]
                    if not m or m.body~=body or m.team~=r.team or m.target~=foe.h.body then
                        m={body=body,controller=name(r.c),team=r.team,id=r.id,duel=true,
                           target=foe.h.body,key=name(foe.ps),pause=t+draw(28)*.01}
                    end
                    m.expires=t+2.35
                    nextGroup[k]=m
                end
            end
        end
        s.duels=nextGroup
    end
    local function dodge(s,k,m,w,t,c,p,a,players,dt)
        local job=s.weaponJobs and s.weaponJobs[k]
        if (job and (job.heal or job.vod)) or (s.strides and s.strides[k]) or
            (s.brawlers and s.brawlers[k]) or t<m.pause then return end
        local other=players[m.key]
        if not other or other:GetTeam()~=1-m.team then return end
        local oc=ref(function()return other:GetOwner()end)
        local foe=oc and botBody(oc,m.target)
        local b=foe and at(foe)
        if not b then return end
        local d=math.sqrt(dist2(a,b))
        if d<250 or d>3200 or math.abs(b.Z-a.Z)>900 then return end
        if t>=(m.check or 0) then
            m.check=t+.14
            local focus=ref(function()return c:GetFocusActor()end)
            local attacking=get(function()return c:IsFiring()end)==true or
                (job and job.target==m.target) or (focus and name(focus)==m.target)
            m.engaged=(attacking or (not focus and d<1600)) and los(c,foe)
        end
        if not m.engaged then return end
        local v=get(function()return p:GetVelocity()end)
        if v and (math.abs(v.Z)>50 or v.X*v.X+v.Y*v.Y>460^2) then return end
        local ground=get(function()return p.CharacterMovement:IsMovingOnGround()end)
        if ground==false then return end
        if t>=(m.turn or 0) then
            if m.remaining==0 then
                m.pause=t+.26+draw(64)*.01
                m.remaining=nil
                return
            end
            if not m.remaining then
                m.remaining=1+draw(3)
                m.side=draw(2)==1 and -1 or 1
            else
                m.side=-m.side
            end
            m.remaining=m.remaining-1
            m.turn=t+.16+draw(22)*.01
            m.pace=145+draw(75)
        end
        local dx,dy=b.X-a.X,b.Y-a.Y
        stride(w,c,p,a,-dy*m.side,dx*m.side,m.pace,dt,m,t)
    end
    local function steer(s,k,m,w,t,ps,players,dt)
        local c=ps and ref(function()return ps:GetOwner()end)
        local p=c and name(c)==m.controller and name(c.PlayerState)==k and botBody(c,m.body)
        if not p or ps:GetTeam()~=m.team or get(function()return ps.bDoingObjective end)==true or (s.held and s.held[k]) then return end
        local a=at(p)
        if not a or get(function()return p:IsPreviewingDeploySkillLocation()end)==true then return end
        if m.duel then return dodge(s,k,m,w,t,c,p,a,players,dt) end
        if m.goal then
            local d=dist2(a,m.goal)
            if d>75^2 and t<m.expires then
                stride(w,c,p,a,m.goal.X-a.X,m.goal.Y-a.Y,210,dt,m,t)
            end
            if not m.logged and t-m.started>=1 then
                log("AI walk "..m.id.." movedCm="..math.floor(math.sqrt(dist2(m.origin,a))))
                m.logged=true
            end
            return
        end
        local job=s.weaponJobs and s.weaponJobs[k]
        if not job or not job.vod then return end
        local other=players[job.targetKey]
        if not other or other:GetTeam()~=1-m.team then return end
        local oc=ref(function()return other:GetOwner()end)
        local target=oc and botBody(oc,job.target)
        local b=target and at(target)
        if not b or distance(a,b)>vodReach or not los(c,target) then return end
        local d=math.sqrt(dist2(a,b))
        if d<vodSpace then
            stride(w,c,p,a,a.X-b.X,a.Y-b.Y,175,dt,m,t)
        end
        local progress=job.stroke and math.min(1,math.max(0,(t-job.stroke)/.36)) or 1
        local swing=math.sin(progress*math.pi)^2
        guard(p,job.strokeArm,false,swing)
    end
    function api.motion(s,w,t,players)
        local dt=math.min(.065,t-(s.motionTime or t-.05))
        s.motionTime=t
        if dt<=0 then return end
        for _,group in ipairs({s.strides or {},s.brawlers or {},s.duels or {}}) do
            for k,m in pairs(group) do
                if t>(m.expires or m.untilTime) then
                    if m.goal or m.duel then group[k]=nil end
                elseif m.goal or m.duel or (s.weaponJobs and s.weaponJobs[k]) then
                    local ok,err=pcall(steer,s,k,m,w,t,players[k],players,dt)
                    if not ok and not m.warned then
                        log("AI movement error "..m.id.." "..tostring(err):sub(1,140))
                        m.warned=true
                    end
                end
            end
        end
    end
    function api.frame(s)
        if not s or s.switching or s.travel or s.request or not s.motionEnabled then return end
        if not next(s.strides or {}) and not next(s.brawlers or {}) and not next(s.duels or {}) then return end
        local pc=controller(false)
        local w=valid(pc) and pc:GetWorld()
        if not valid(w) or name(w)~=s.motionWorld then return end
        local gs=w.GameState
        if not valid(gs) or gs.MatchState:ToString()~="InProgress" then return end
        local t=gs:GetServerWorldTimeSeconds()
        if t<s.time or t-s.time>.32 or get(function()return gs:IsMatchBetweenRounds()end) or get(function()return gs:IsInPostMatchLinger()end) then return end
        local players={}
        local ok=pcall(function()
            gs.PlayerArray:ForEach(function(_,item)
                local ps=item:get()
                if valid(ps) then players[name(ps)]=ps end
            end)
        end)
        if not ok or not next(players) then
            for _,ps in ipairs(list("PlayerState")) do if same(ps,w) then players[name(ps)]=ps end end
        end
        api.react(s,players,t)
        api.motion(s,w,t,players)
    end
    local function repath(r,w,goal,t,s)
        local filter=ref(function()return StaticFindObject("/Script/NavigationSystem.NavigationQueryFilter")end)
        local best
        if filter then
            for n=1,5 do
                local q=randomPoint(w,r.pos,1250,false)
                if q and dist2(q,r.pos)>320^2 and (not best or (goal and dist2(q,goal)<dist2(best,goal))) then best=q end
            end
        end
        if best then
            best.Z=best.Z-105
            local params=sig(r.c,"MoveToLocation")
            local status=get(function()
                if params and #params==15 and params[13][1]=="BeforeStartVelocity" then
                    return r.c:MoveToLocation(best,65,true,true,true,true,filter,true,false,0,true,false,{X=0,Y=0,Z=0},false,0)
                elseif params and #params==8 then
                    return r.c:MoveToLocation(best,65,true,true,true,true,filter,true)
                end
            end)
            log("AI route status "..r.id.." "..tostring(status))
            if status==2 or tostring(status):match("RequestSuccessful$") then
                r.h.order,r.h.origin=t,r.pos
                r.h.walkAssist=nil
                if s.strides then s.strides[name(r.ps)]=nil end
                return
            elseif r.h.body:find("Vampire_PlayerCharacter",1,true) then
                r.h.walkAssist=true
                walk(s,r,best,t)
                r.h.order,r.h.origin=t,r.pos
                return
            end
        end
        advance(r,w,{center=goal},t)
    end
    local function driveFist(actor,p,target)
        if not actor then return "missing" end
        local callback=sig(actor,"OnRep_NewPunch")
        if not callback or #callback~=0 then return "no callback" end
        local owner=ref(function()return actor:GetTrackedCharacterOwner()end)
        if owner and name(owner)~=name(p) then return "owner changed" end
        local n,limit=actor.PunchIndex,actor.MaxPowerLevel
        if type(n)~="number" or type(limit)~="number" or limit<=0 then return "missing punch fields" end
        local a,b=at(p),at(target)
        if not a or not b then return "missing location" end
        local dx,dy=b.X-a.X,b.Y-a.Y
        local yaw=math.deg(math.atan(dy,dx))
        local pitch=math.deg(math.atan(b.Z-a.Z,math.sqrt(dx*dx+dy*dy)))
        local min=get(function()return actor.PowerLevelDamageThreshold end) or 0
        actor.PunchDirection={Pitch=pitch,Yaw=yaw,Roll=0}
        actor.PunchPowerLevel=math.min(limit,math.max(limit*.90,min))
        actor.PunchIndex=(n+1)%256
        actor:OnRep_NewPunch()
        return "index="..tostring(actor.PunchIndex)
    end
    local function punch(c,p,target,j,t,done)
        if t>=j.deadline then return done("combo complete") end
        if j.arm and j.pending then
            local left=j.arm=="MeleeLHSkill"
            local skill=fist(p,j.arm)
            if not skill or name(skill)~=j.skill
                or get(function()return p:IsRetractingMelee(left)end)==true then
                j.pending=nil
            elseif t>=j.pending then
                j.pending=nil
                local a,b=at(p),at(target)
                if a and b and distance(a,b)<=vodReach and inPunchLine(a,b,j) and t<=j.releaseAt+.18 and
                    name(get(function()return c:GetFocusActor()end))==j.target and
                    get(function()return skill:IsSkillActive(false)end)==true then
                    punchRelease(p,j)
                    log("AI fist contact "..j.id.." cm="..math.floor(distance(a,b)).." "..contact(c,p,target,j,52))
                    return
                end
            end
        end
        if j.arm and t>=j.releaseAt then punchRelease(p,j) end
        if name(get(function()return c:GetFocusActor()end))~=j.target then
            j.focus=pcall(function() c:K2_SetFocus(target) end)
            if name(get(function()return c:GetFocusActor()end))~=j.target then return done("no focus") end
            j.aimed=true
        end
        if j.arm or t<j.nextHit then return end
        if get(function()return p:CanUseSkills()end)==false
            or get(function()return p:IsPreviewingDeploySkillLocation()end)==true then return done("melee restricted") end
        local why={}
        for _,left in ipairs({j.left,not j.left}) do
            local key=left and "MeleeLHSkill" or "MeleeRHSkill"
            local skill=fist(p,key)
            local reason="missing or unsupported"
            if skill then
                local ready=get(function()return skill:CanActivate()end)
                reason=tostring(ready)
                if get(function()return p:IsRetractingMelee(left)end)==true then reason="retracting"
                elseif get(function()return skill:IsSkillActive(false)end)==true then reason="busy"
                elseif ready==0 or ready==true or reason:match("ActivateOk$") then
                    j.initial=vitality(target)
                    j.stamp=get(function()return target.LastReceivedDamage.DamageTime end)
                    local ok,result=pcall(function()return skill:ActivateSkill()end)
                    if ok and result~=false then
                        j.arm,j.skill,j.left=key,name(skill),not left
                        j.releaseAt,j.nextHit=t+.20,t+.38
                        local active=get(function()return skill:IsSkillActive(false)end)
                        local actor=hasFist(p,skill,left)
                        if active==true then
                            j.pending=t+.15
                            j.stroke,j.strokeArm=t,key
                            j.origin,j.aim=at(p),at(target)
                            local ok,detail=pcall(driveFist,actor,p,target)
                            log("AI VOD swing "..j.id.." "..tostring(detail):sub(1,130))
                            pose(p,j,true)
                        end
                        log("AI punch "..j.id.." "..key.." active="..tostring(active).." actor="..short(name(actor)).." target="..j.foe)
                        return
                    end
                    reason="activation rejected"
                end
            end
            why[#why+1]=key.."="..reason
        end
        return done(table.concat(why," "))
    end
    -- Interpolate from nock to draw in tracked space, then relax the
    -- string hand. Preserve which controller was on the left at nock.
    local function drawHands(p,j,f,release)
        local head=p.TrackedHeadLocation
        if not head then return false end
        local yaw=math.rad(get(function()return p.TrackedHeadOrientation.Yaw end) or 0)
        local x,y=math.cos(yaw),math.sin(yaw)
        if not j.bowSide then
            local a,b=p.TrackedController1Location,p.TrackedController2Location
            if not a or not b then return false end
            j.bowSide=((a.Y-b.Y)*x-(a.X-b.X)*y<=0) and 1 or 2
        end
        local function place(i,reach,side,drop)
            local v={X=head.X+reach*x-side*y,Y=head.Y+reach*y+side*x,Z=head.Z-drop}
            p["TrackedController"..i.."Location"]=v
            pcall(function()p["TargetTrackedController"..i.."Location"]=v end)
        end
        place(j.bowSide,42+28*f,-14,25-13*f)
        if release then place(3-j.bowSide,16,26,30)
        else place(3-j.bowSide,39-30*f,-6+16*f,23-14*f) end
        return true
    end
    local function bowTick(c,p,target,gun,j,t,a,b,done)
        local tr=ref(function()return gun.PrimaryAction end) or ref(function()return gun.PrimaryTrigger end)
        local burst=tr and get(function()return tr:GetBurstCounterValue()end)
        if type(burst)~="number" then burst=get(function()return gun:GetBurstCounterValue()end) end
        local ammo=get(function()return gun:GetAmmoInClip()end)
        if j.released then
            if ammo==j.ammo and ammo==1 and burst==j.count and not j.fired then
                if t<j.impact then return end
                if distance(b,j.intercept)<=85 and distance(a,b)<=7500 then
                    log("AI arrow contact "..j.id.." "..contact(c,p,target,j,34))
                else log("AI arrow miss "..j.id) end
            end
            log("AI arrow "..j.id.." ammo="..tostring(j.ammo).."->"..tostring(ammo).." burst="..tostring(j.count).."->"..tostring(burst))
            return done("arrow follow-up")
        end
        local charge=tr and get(function()return tr:GetCurrentChargePct()end)
        if tr and get(function()return tr.bSimulatingWeaponFire end)==true then j.fired=true end
        if j.mode and ((type(ammo)=="number" and j.ammo and ammo<j.ammo) or
            (type(burst)=="number" and j.count and burst~=j.count)) then
            log("AI arrow "..j.id.." native shot during draw")
            return done("native shot")
        end
        if not j.mode then
            if name(get(function()return c:GetFocusActor()end))~=j.target then
                j.focus=pcall(function()c:K2_SetFocus(target)end)
                if not j.aimed then j.aimed=true return end
                if name(get(function()return c:GetFocusActor()end))~=j.target then return done("no aim") end
            end
            if ammo==0 or get(function()return p:CanFireWeapons()end)==false or get(function()return c:IsFiring()end)==true then return done("native or unavailable") end
            local mode=fireMode(gun,tr~=nil or ammo~=1)
            if not mode then return done("no bow input") end
            j.initial=vitality(target)
            j.stamp=get(function()return target.LastReceivedDamage.DamageTime end)
            j.ammo,j.count,j.draw,j.mode=ammo,burst,t,mode
            local max=tr and (get(function()return tr.MaximumChargeTime end) or get(function()return tr.FiringParameters.MaximumChargeTime end))
            local okHands,hands=pcall(drawHands,p,j,0,false)
            log("AI nock "..j.id.." action="..short(name(tr)).." hands="..tostring(okHands and hands))
            j.max=type(max)=="number" and max>=.25 and math.min(max,1.75) or 1.05
            local ok,res=pcall(function()
                if mode=="ai" then return gun:AI_Fire() end
                if mode=="target" then return gun:AI_Fire(target) end
                return gun:SetPrimaryTriggerValue(1.0)
            end)
            if not ok or res==false then return done("draw rejected") end
            log("AI bow draw "..j.id.." mode="..mode.." max="..j.max)
            return
        end
        -- Solve a short, bounded intercept using current pawn velocity. The game
        -- handles the native projectile. Check the burst counter before fallback.
        local speed=get(function()return gun.ProjectileSpeed end) or get(function()return gun.ProjectileEffect.InitialSpeed end)
        local gravity=get(function()return gun.ProjectileEffect.ProjectileGravityScale end)
        if type(speed)~="number" or speed<1000 or speed>100000 then speed=4500 end
        if type(gravity)~="number" or gravity<0 or gravity>2 then gravity=0 end
        local v=get(function()local x=target:GetVelocity() return {X=x.X,Y=x.Y,Z=x.Z} end)
        local point={X=b.X,Y=b.Y,Z=b.Z}
        if v and v.X^2+v.Y^2+v.Z^2<1400^2 then
            for i=1,2 do
                local flight=math.min(.55,distance(a,point)/speed)
                point={X=b.X+v.X*flight,Y=b.Y+v.Y*flight,Z=b.Z+v.Z*flight+490*gravity*flight^2}
            end
        end
        local aim=sig(c,"K2_SetFocalPoint")
        if aim and #aim==1 and aim[1][2]=="StructProperty" and distance(point,b)>5 then
            j.point=pcall(function()c:K2_SetFocalPoint(point)end)
        else j.point=false end
        if not j.point and (j.usedPoint or name(get(function()return c:GetFocusActor()end))~=j.target) then
            j.focus=pcall(function()c:K2_SetFocus(target)end)
        end
        j.usedPoint=j.point
        local elapsed=t-j.draw
        if tr and charge==0 and elapsed>=.45 and not j.assisted and burst==j.count then
            local add=sig(tr,"AddBonusChargePct")
            local bonus=get(function()return tr:GetBonusChargePct()end)
            if add and #add==1 and add[1][2]=="FloatProperty" and bonus==0 then
                j.assisted=pcall(function()tr:AddBonusChargePct(.85)end)
                log("AI draw assist "..j.id.." bonus="..val(function()return tr:GetBonusChargePct()end))
            end
        end
        local full=elapsed>=j.max or (elapsed>=.25 and type(charge)=="number" and charge>=.95)
        pcall(drawHands,p,j,full and 1 or math.min(1,elapsed/j.max),false)
        if j.mode=="trigger" and not full and tr and get(function()return tr:GetCurrentTriggerValue()end)==0 then
            pcall(function()gun:SetPrimaryTriggerValue(1.0)end)
        end
        if full then

            local flight=distance(a,point)/speed
            j.impact=t+math.max(.32,flight)
            j.intercept={X=point.X,Y=point.Y,Z=point.Z-490*gravity*math.min(.55,flight)^2}
            local ok,result=pcall(release,gun,j.mode)
            if not ok or result==false then return done("release rejected") end
            j.mode,j.released=nil,true
            pcall(drawHands,p,j,1,true)
            log("AI bow release "..j.id.." charge="..tostring(charge).." lead="..math.floor(distance(point,b)))
        end
    end
    local function stop(s,key,job,c,p,why)
        s.weaponJobs[key]=nil
        if p then
            local gun=not job.vod and slot(p,job.hand)
            if job.bow and job.bowSide and name(gun)==job.gun then pcall(drawHands,p,job,0,true) end
            if job.vod then
                punchRelease(p,job)
            elseif job.mode then
                for _,i in ipairs({job.hand,0,3,2,5,1,4}) do
                    local check=slot(p,i)
                    if check and name(check)==job.gun then pcall(release,check,job.mode) break end
                end
            end
            if (job.point and not valid(get(function()return c:GetFocusActor()end))) or (job.focus and name(get(function() return c:GetFocusActor() end))==job.target) then
                pcall(function() c:K2_ClearFocus() end)
            end
            if job.store and name(gun)==job.gun and name(slot(p,job.store))==job.original then
                swap(p,job.hand,job.store)
            end
        end
        if job.vod then log("AI melee end "..job.id.." "..why)
        elseif job.heal or job.bow or why=="swap failed" then
            log("AI weapon end "..job.id.." "..why.." hp="..tostring(job.before).."->"..tostring(job.after))
        end
    end
    -- Match the equipped item, never infer a grenade solely from the bot's profession.
    local grenadeKinds={
        handgrenadesoul="attack",handgrenadehec="attack",handgrenadechain="attack",handgrenademarking="attack",
        halemar="heal",healing="heal",teamboost="buff",allybuff="buff",
        leech="leech",smoke="smoke",animax="attack",fungal="attack",
        plasma="attack",vulnerability="attack",phonon="attack",targetgrenade="attack",
        grenadehunter="attack",grenadeinfiltrator="smoke",grenadebones="leech",
        grenadevampire="attack",grenadebosun="attack",grenadesalters="attack",
        grenadethal="heal",grenadearcl6="attack",grenadevod="attack",
        huntergrenade="attack",infiltratorgrenade="smoke",bonesgrenade="leech",
        vampiregrenade="attack",bosungrenade="attack",saltersgrenade="attack",
        thalgrenade="heal",arcl6grenade="attack",vodgrenade="attack"
    }
    local function grenadeKind(g)
        local id=normalize(short(name(g)))
        if id:find("launcher",1,true) then return end
        local title=get(function()return g.GrenadeTitle:ToString()end)
        local label=normalize(title or "")
        for _,str in ipairs({label,id}) do
            local matched
            for tag,kind in pairs(grenadeKinds) do
                if str:find(tag,1,true) then
                    if matched and matched~=kind then return end
                    matched=kind
                end
            end
            if matched then return matched end
        end
    end
    local function grenadeAim(r,p,live,kind)
        local best,score=nil,-1
        local support=kind=="heal" or kind=="buff"
        if kind=="leech" and (health(p) or 1)>.85 then return end
        for _,v in ipairs(live) do
            if v.pos and v.team==(support and r.team or 1-r.team) then
                local d=distance(r.pos,v.pos)
                if d<1900 and (support or d>700) and math.abs(r.pos.Z-v.pos.Z)<350 then
                    local body=v==r and p or botBody(v.c,v.h.body)
                    if body and (v==r or los(r.c,body)) then
                        local ratio=health(body)
                        local safe,near=true,0
                        for _,a in ipairs(live) do
                            if a.pos and distance(a.pos,v.pos)<550 then
                                if a.team==r.team and not support and kind~="smoke" then safe=false end
                                if a.team~=r.team then near=near+1 end
                            end
                        end
                        if kind=="heal" and (not ratio or ratio>=.85) then safe=false end
                        if kind=="buff" and near==0 then safe=false end
                        local rank=(support and (1-(ratio or 1))*10 or near)-d/4000
                        if safe and rank>score then best,score=v,rank end
                    end
                end
            end
        end
        if not best then return end
        local a,b=r.pos,best.pos
        local scale=kind=="smoke" and .7 or 1
        local dt=math.max(.42,distance(a,b)*scale/1550)
        local start={X=a.X,Y=a.Y,Z=a.Z+45}
        local velocity={X=(b.X-a.X)*scale/dt,Y=(b.Y-a.Y)*scale/dt,Z=(b.Z-start.Z-55)/dt+490*dt}
        return best,start,velocity
    end
    local function grenadeLog(r,msg)
        if r.h.grenadeNote~=msg then
            r.h.grenadeNote=msg
            log("AI grenade "..r.id.." "..msg)
        end
    end
    local function toss(s,r,p,live,t)
        if t<(r.h.throwAt or 0) or t-s.active<6 or t<((s.throwTeam or {})[r.team] or 0) then return end
        r.h.throwAt=t+2.5
        local count=sig(p,"GetCurrentGrenadeCount")
        if not count or #count~=0 then return end
        local n=get(function()return p:GetCurrentGrenadeCount()end)
        if type(n)~="number" or n<=0 then grenadeLog(r,"empty count="..tostring(n)) return end
        if get(function() return p.bForceGrenadesDisabled end)==true or get(function()return r.c:IsFiring()end)==true then return end
        local args=sig(p,"ServerThrowAbsorbable")
        local slots=sig(p,"GetActorInAttachSlot")
        if not slots or #slots~=1 or not (slots[1][2]=="EnumProperty" or slots[1][2]=="ByteProperty") then return end
        local pouch=ref(function()return p:GetActorInAttachSlot(6)end)
        if not pouch then grenadeLog(r,"no pouch count="..n) return end
        local nextG=sig(pouch,"GetNextAvailableGrenade")
        if not nextG or #nextG~=0 then grenadeLog(r,"no getter "..short(name(pouch))) return end
        local g=ref(function()return pouch:GetNextAvailableGrenade()end)
        if not g then return end
        local kind=grenadeKind(g)
        local desc=short(name(g)).." "..tostring(kind or "unknown")
        grenadeLog(r,desc.." count="..n)
        if not kind or not args or #args<3 or #args>4 then return end
        local target,start,velocity=grenadeAim(r,p,live,kind)
        if not target then return end
        local values,seen={},{}
        for i,v in ipairs(args) do
            local k,ty=v[1]:lower(),v[2]
            if ty=="ObjectProperty" and (k=="absorbabletothrow" or k=="thrownactor") then values[i]=g seen.item=true
            elseif ty=="StructProperty" and (k=="initiallocation" or k=="initialthrowposition" or k=="throwposition") then values[i]=start seen.pos=true
            elseif ty=="StructProperty" and (k=="initialvelocity" or k=="initialthrowvelocity" or k=="throwvelocity") then values[i]=velocity seen.vel=true
            elseif ty=="FloatProperty" and k=="servertimewhenthrown" then values[i]=t
            else return end
        end
        if not (seen.item and seen.pos and seen.vel) then return end
        local ok,result=pcall(function()return p:ServerThrowAbsorbable(table.unpack(values))end)
        r.h.throwAt=t+16
        s.throwTeam=s.throwTeam or {}
        s.throwTeam[r.team]=t+3
        local after=get(function()return p:GetCurrentGrenadeCount()end)
        grenadeLog(r,desc.." target="..target.id.." requested="..tostring(ok and result~=false).." count="..n.."->"..tostring(after))
        return ok and result~=false
    end

    function api.plan(s,r,live,t)
        if r.human or not r.live or not r.pos or r.h.stable<2 or t-s.active<3 or (r.team~=0 and r.team~=1)
            or not name(r.c):find("BotAIController",1,true) then return false end
        local key=name(r.ps)
        if s.weaponJobs and s.weaponJobs[key] then return true end
        if (s.held and s.held[key]) or t<(r.h.weaponNext or 0) or get(function() return r.ps.bDoingObjective end)==true then return false end
        local p=botBody(r.c,r.h.body)
        if not p or get(function() return p:IsPreviewingDeploySkillLocation() end)==true then return false end
        local chi=chiSupport and (r.h.body:find("Bones_PlayerCharacter",1,true) or field(function()return r.ps:GetProfession()end)=="Bones")
        local bow=r.h.body:find("Vampire_PlayerCharacter",1,true)
        local vod=r.h.body:find("Profession8_PlayerCharacter",1,true) or r.h.body:find("VOD_PlayerCharacter",1,true)
        local target,before,d
        if chi then
            if not r.h.supportLogged then
                log("AI Chi support scan "..r.id.." team="..r.team.." health="..tostring(health(p) or "unknown"))
                r.h.supportLogged=true
            end
            target,before=patient(r,live)

        end
        local heal=before~=nil
        if not target and (chi or vod or bow or (useBotSecondaries and t>=(r.h.switchAfter or 0))) then target,d=enemy(r,live,bow and 7500 or nil) end
        if vod then
            s.brawlers=s.brawlers or {}
            local m=s.brawlers[key]
            if not m or m.body~=r.h.body then
                m={body=r.h.body,controller=name(r.c),id=r.id,team=r.team}
                s.brawlers[key]=m
            end
            m.untilTime=t+4.5
            m.seek,m.foe=target and name(target.ps),target and target.h.body
            if target and d<=vodBrake then sprint(p,m,false) end
        end
        if vod and target and d<=vodReach then
            pcall(function()r.c:StopMovement()end)
            s.weaponJobs=s.weaponJobs or {}
            s.weaponJobs[key]={id=r.id,team=r.team,body=r.h.body,controller=name(r.c),
                target=target.h.body,targetKey=name(target.ps),foe=target.id,vod=true,
                left=r.h.leftFirst==true,since=t,nextHit=math.max(t,s.brawlers[key].cooldown or 0),deadline=t+3.1}
            r.h.leftFirst=not r.h.leftFirst
            return true
        end
        if not heal then
            local ok,thrown=pcall(toss,s,r,p,live,t)
            if not ok then grenadeLog(r,"error "..tostring(thrown):sub(1,110)) elseif thrown then return true end
        end
        if (bow or vod) and t>=(r.h.chase or 0) then
            local prev=r.h.routeStart
            r.h.routeStart={X=r.pos.X,Y=r.pos.Y,Z=r.pos.Z}
            local stuck=prev and distance(prev,r.pos)<90
            if (stuck or (bow and r.h.walkAssist and not target)) and (bow or not target) then
                local w=get(function()return r.ps:GetWorld()end)
                if valid(w) then
                    local ok=pcall(repath,r,w,target and target.pos or s.center,t,s)
                    if ok and r.h.order==t then
                        r.h.chase=t+1.6
                        log("AI reroute "..r.id)
                        if not target then return true end
                    end
                end
            end
            if not target and t>=(r.h.chase or 0) then
                local lead,best
                for _,v in ipairs(live) do
                    if v.team==1-r.team and v.pos then
                        local d=distance(v.pos,r.pos)
                        if not best or d<best then lead,best=v,d end
                    end
                end
                -- Navigation only. Attacks always require sight.
                local foe=lead and botBody(lead.c,lead.h.body)
                if foe and pcall(function()
                    StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(r.c,foe)
                end) then
                    r.h.chase=t+1.6
                    if vod then
                        local m=s.brawlers[key]
                        m.seek,m.foe=name(lead.ps),lead.h.body
                    end
                    log("AI seek "..r.id.." toward "..lead.id)
                    return true
                end
            end
        end
        if not target and (bow or vod) and t>=(r.h.chase or 0) and get(function()return r.c:GetMoveStatus()end)==0 then
            if s.center and (not r.h.lastAdvance or t-r.h.lastAdvance>=10) then
                r.h.lastAdvance=t
                local w=get(function()return r.ps:GetWorld()end)
                if valid(w) then
                    advance(r,w,s,t)
                    if r.h.order==t then r.h.chase=t+4 return true end
                end
            end
            local lead,best=nil,800
            for _,v in ipairs(live) do
                if v.team==r.team and v.pos and distance(r.pos,v.pos)>best then
                    lead,best=v,distance(r.pos,v.pos)
                end
            end
            local ally=lead and botBody(lead.c,lead.h.body)
            if ally then
                r.h.chase=t+5
                local ok=pcall(function()
                    StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(r.c,ally)
                end)
                log("AI "..(bow and "bow" or "VOD").." regroup "..r.id.." ally="..lead.id.." requested="..tostring(ok))
                if ok then return true end
            end
        end
        if not target then return false end
        if vod then
            if d<4500 and t>=(r.h.chase or 0) then
                r.h.chase=t+.55
                local foe=botBody(target.c,target.h.body)
                if foe then pcall(function()
                    StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(r.c,foe)
                end) end
            end
            return false
        end
        local guns=inventory(p,r)
        local hand=guns[1] and 1 or (guns[4] and 4)
        if bow and not hand then
            guns[-1]=slot(p,-1)
            if guns[-1] then hand=-1 end
        end
        if not hand then
            if (bow or chi) and r.h.noHand~=r.h.body then
                r.h.noHand=r.h.body
                log("AI no attack weapon "..r.id.." "..short(r.h.body))
            end
            return false
        end
        local store,gun
        if heal then
            for _,i in ipairs({1,4,0,3,2,5}) do
                if guns[i] and medic(guns[i]) then
                    gun=guns[i]
                    if i==1 or i==4 then hand=i else store=i end
                    break
                end
            end
            if not gun then
                if not r.h.noBeam then log("AI Chi healing gun not identified "..r.id) r.h.noBeam=true end
                return false
            end
            if not fireMode(gun,true) then
                if not r.h.noFire then log("AI Chi beam input unsupported "..short(name(gun))) r.h.noFire=true end
                return false
            end
        elseif bow then
            gun=guns[hand]
            if not short(name(gun)):lower():find("bow",1,true) then return false end
        else
            local score=rating(guns[hand],d)
            for _,i in ipairs({0,3,2,5}) do
                if guns[i] and name(guns[i])~=name(guns[hand]) and not medic(guns[i]) then
                    local rank=rating(guns[i],d)
                    local closeShotgun=d<750 and family(short(name(guns[i])))=="shotgun" and rank>score
                    if rank>=0 and (score==-5 or closeShotgun) then store,gun,score=i,guns[i],rank end
                end
            end
            if chi and not gun and not medic(guns[hand]) and score>=0 then gun=guns[hand] end
            if not gun then return false end
        end
        local original=name(guns[hand])
        if store then
            if get(function()return p:CanUnholsterWeapons()end)==false then return false end
            if get(function()return r.c:IsFiring()end)==true then
                local stopFire=sig(r.c,"StopFireEquippedWeapon")
                if not stopFire or #stopFire~=0 then return false end
                if not pcall(function() r.c:StopFireEquippedWeapon() end) then return false end
            end
            if not swap(p,hand,store) then
                if not r.h.noSwap then log("AI weapon swap unavailable "..r.id) r.h.noSwap=true end
                r.h.weaponNext=t+6
                return false
            end
        end
        s.weaponJobs=s.weaponJobs or {}
        s.weaponJobs[key]={id=r.id,team=r.team,body=r.h.body,controller=name(r.c),hand=hand,store=store,
            gun=name(gun),original=original,target=target.h.body,targetKey=name(target.ps),heal=heal,before=before,
            bow=bow,since=t,deadline=t+(heal and 4 or bow and 4.75 or 1.8)}

        r.h.weaponNext=t+(chi and 1 or 2)
        if not heal then r.h.switchAfter=t+7 end
        log("AI weapon "..r.id.." team="..r.team.." "..(heal and "support " or "combat ")..short(name(gun)).." target="..target.id)
        return true
    end
    local function sustain(c,p,target,gun,j,t)
        local hp=j.after
        if not hp or get(function()return p:CanFireWeapons()end)==false then return end
        local tr=ref(function()return gun.PrimaryAction end)
        if j.mode=="trigger" and tr and get(function()return tr:GetCurrentTriggerValue()end)==0 then
            pcall(function()gun:SetPrimaryTriggerValue(1.0)end)
        end
        if not j.lastHP or hp>j.lastHP+.25 then j.healCheck=t+.65 end
        j.lastHP=hp
        if t<j.healCheck or get(function()return gun:GetAmmoInClip()end)==0 then return end
        j.healCheck=t+.5
        local cap=get(function()return target:GetMaxHealth()end)
        if type(cap)~="number" or hp>=cap then return end
        local args=sig(target,"HealAmount")
        if not args or #args~=4 or args[1][1]~="HealthToAdd" or args[2][1]~="HealingTag"
            or args[3][1]~="OverhealMaxPct" or args[4][1]~="HealInstigator" then return end
        local amount=math.min(cap-hp,12)
        local ok,err=pcall(function()target:HealAmount(amount,FName("None"),0,c)end)
        local _,after=health(target)
        log("AI Chi assist "..j.id.." hp="..hp.."->"..tostring(after)..(ok and "" or " "..tostring(err):sub(1,100)))
        j.lastHP,j.after=after,after
    end
    local function update(s,key,j,ps,other,t,flush)
        local c=ps and get(function()return ps:GetOwner()end)
        local p=c and name(c)==j.controller and name(c.PlayerState)==key and botBody(c,j.body) or nil
        local function done(reason) stop(s,key,j,c,p,reason) end
        if not p or flush or not other or t<j.since then return done("transition") end
        if get(function()return ps:GetTeam()end)~=j.team or get(function()return other:GetTeam()end)~=(j.heal and j.team or 1-j.team)
            or get(function()return ps.bDoingObjective end)==true then return done("role changed") end
        local oc=get(function()return other:GetOwner()end)
        local target=valid(oc) and botBody(oc,j.target)
        if not target then return done("target gone") end
        local a,b=at(p),at(target)
        if not a or not b or distance(a,b)>(j.vod and vodReach or j.heal and 2000 or j.bow and 7800 or 4800) or not los(c,target) then return done("lost target") end
        if j.vod then
            if distance(a,b)<=vodReach then pcall(function()c:StopMovement()end) end
            return punch(c,p,target,j,t,done)
        end
        if j.heal then
            local fraction,hp=health(target)
            j.after=hp
            if not fraction or fraction>=.99 then return done("health limit") end
        end
        if t>=j.deadline or (j.untilTime and t>=j.untilTime) then return done("burst finished") end
        local gun=slot(p,j.hand)
        if not gun or name(gun)~=j.gun or (get(function()return gun:GetHolstered()end)==true) then
            if j.mode or t-j.since>=.8 then return done("swap failed") end
            return
        end
        if j.bow then return bowTick(c,p,target,gun,j,t,a,b,done) end
        if j.heal and not medic(gun) then return done("not a beam") end
        local focus=name(get(function() return c:GetFocusActor() end))
        if focus~=j.target and j.heal then
            j.focus=pcall(function() c:K2_SetFocus(target) end)
            if not j.mode and not j.aimed then j.aimed=true return end
            focus=name(get(function()return c:GetFocusActor()end))
        end
        if focus~=j.target then
            if j.mode then return done("focus changed") end
            if not j.heal and focus~="none/unknown" then return done("native combat") end
            j.focus=pcall(function() c:K2_SetFocus(target) end)
            return
        end
        if j.mode then
            if j.heal then sustain(c,p,target,gun,j,t) end
            return
        end
        if j.heal and get(function()return c:IsFiring()end)==true then
            if not j.waitBeam then
                j.waitBeam=t
                local args=sig(c,"StopFireEquippedWeapon")
                if args and #args==0 then pcall(function()c:StopFireEquippedWeapon()end) end
                return
            end
            if t-j.waitBeam<.45 then return end
        end
        if not j.heal and get(function()return c:IsFiring()end)==true then return done("native fire") end
        if get(function()return p:CanFireWeapons()end)==false then return end
        local mode=fireMode(gun,j.heal)
        if not mode then return done("native fire only") end
        j.mode=mode
        local ok,result=pcall(function()
            if mode=="trigger" then return gun:SetPrimaryTriggerValue(1.0)
            elseif mode=="target" then return gun:AI_Fire(target)
            else return gun:AI_Fire() end
        end)
        if not ok or result==false then return done("fire rejected") end
        if j.heal then j.lastHP,j.healCheck=j.after,t+.65 end
        j.untilTime=t+(j.heal and 2.5 or .5)
        log("AI weapon fire "..j.id.." "..mode.." "..short(j.gun))
    end
    -- Between tactics passes, reacquire actors by identity and react to nearby threats.
    function api.react(s,players,t)
        for key,m in pairs(s.brawlers or {}) do
            local ps=players[key]
            local c=ps and ref(function()return ps:GetOwner()end)
            local p=c and name(c)==m.controller and name(c.PlayerState)==key and botBody(c,m.body)
            local j=s.weaponJobs and s.weaponJobs[key]
            if p and t<=m.untilTime and get(function()return ps:GetTeam()end)==m.team
                and not (s.held and s.held[key]) and get(function()return ps.bDoingObjective end)~=true
                and get(function()return p:IsPreviewingDeploySkillLocation()end)~=true then
                if not j and t>=(m.scan or 0) then
                    m.scan=t+.12
                    local a=at(p)
                    local nearest,foe,best=nil,nil,1500
                    for id,op in pairs(players) do
                        if a and get(function()return op:GetTeam()end)==1-m.team then
                            local oc=ref(function()return op:GetOwner()end)
                            local actor=oc and ref(function()return oc:K2_GetPawn()end)
                            local b=actor and not dead(actor) and not spectator(name(actor)) and at(actor)
                            local d=b and distance(a,b)
                            if d and d<best and name(oc.PlayerState)==id and botBody(oc,name(actor)) and los(c,actor) then
                                nearest,foe,best=id,actor,d
                            end
                        end
                    end
                    if nearest then
                        local switched=m.seek~=nearest
                        m.seek,m.foe=nearest,name(foe)
                        if best<=vodReach then
                            sprint(p,m,false)
                            pcall(function()c:StopMovement()end)
                            s.weaponJobs=s.weaponJobs or {}
                            j={id=m.id,team=m.team,body=m.body,controller=m.controller,target=m.foe,
                                targetKey=nearest,foe=short(m.foe),vod=true,left=m.left==true,since=t,
                                nextHit=math.max(t,m.cooldown or 0),deadline=t+3.1}
                            m.left=not m.left
                            s.weaponJobs[key]=j
                            log("AI VOD intercept "..m.id.." cm="..math.floor(best))
                        elseif switched or t>=(m.moveAfter or 0) then
                            m.moveAfter=t+.55
                            sprint(p,m,best>vodBrake)
                            pcall(function()
                                StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(c,foe)
                            end)
                        end
                    end
                end
                if j and j.vod then
                    local old=j.stroke
                    local ok,err=pcall(update,s,key,j,ps,players[j.targetKey],t,false)
                    if not ok then
                        log("AI intercept error "..tostring(err):sub(1,120))
                        pcall(update,s,key,j,ps,nil,t,true)
                        s.weaponJobs[key]=nil
                    elseif j.stroke~=old or j.stroke then m.cooldown=j.nextHit end
                end
            end
        end
    end
    function api.service(s,w,t,flush)
        if not next(s.weaponJobs or {}) and not next(s.brawlers or {}) and not next(s.duels or {}) then return end
        local byName={}
        for _,ps in ipairs(list("PlayerState")) do if same(ps,w) then byName[name(ps)]=ps end end
        for key,j in pairs(s.weaponJobs or {}) do
            local ok,err=pcall(update,s,key,j,byName[key],byName[j.targetKey],t,flush)
            if not ok then
                log("AI weapon error "..tostring(err):sub(1,120))
                pcall(update,s,key,j,byName[key],nil,t,true)
                s.weaponJobs[key]=nil
            end
        end
        for key,m in pairs(s.brawlers or {}) do
            local ok,err=pcall(bodyTick,s,key,m,byName[key],byName,t,flush)
            if not ok and not m.err then m.err=true log("AI guard error "..tostring(err):sub(1,120)) end
        end
    end
    return api
end)()

-- Only the locally possessed human pawn. No SteamVR binding edits.
local function tuneAir(m,tune)
        local accel=get(function()return m.MaxAcceleration end) or 2048
        tune(m,"AirControl",math.min(.75,1450/math.max(1,accel)))
        tune(m,"AirControlBoostMultiplier",1)
        tune(m,"FallingLateralFriction",.2)
        tune(m,"BrakingDecelerationFalling",80)
        tune(m,"bUseSeparateBrakingFriction",false)
end
local stickJump=(function()
    local rise
    local probe,body,armed,readyAt,previous,reported=nil,nil,false,0,nil,false
    local flight
    local function movement(p)
        return ref(function()return p.CharacterMovement end) or ref(function()return p:GetMovementComponent()end)
    end
    local function grounded(m)
        local g=get(function()return m:IsMovingOnGround()end)
        if g==nil then g=m.MovementMode==1 or m.MovementMode==2 end
        return g and get(function()return m:IsFalling()end)~=true
    end
    local function resolve(id)
        local path=id and id:match("^%S+ (/.+)$")
        local obj=path and ref(function()return StaticFindObject(path)end)
        if obj and name(obj)==id then return obj end
    end
    -- Per-possession cache holds paths only. Never borrow the first cue in memory.
    local bank={}
    local function identify(p)
        local id=name(p)
        if bank.owner~=id then
            local model=id:match("([%w]+)_PlayerCharacter") or ""
            if model=="Profession8" then model="VOD" end
            bank={owner=id,model=model:lower(),nextWatch=0,retry=0}
        end
    end
    local function belongs(id)
        local m=bank.model
        if #m<3 then return false end
        local n="_"..id:lower():gsub("[^%w]","_").."_"
        return n:find("_"..m.."_",1,true) or n:find("_"..m:sub(1,3).."_",1,true)
            or (m=="vod" and n:find("_profession8_",1,true))
    end
    local function kindOf(id)
        local n=id:lower()
        if n:find("loop") or n:find("takedown") or n:find("weapon") or n:find("bot/") or n:find("land") or n:find("jump") or n:find("sprint") or n:find("slide") or n:find("run") then return end
        if n:find("crouch") or n:find("duck_down") then
            if not (n:find("uncrouch") or n:find("exit") or n:find("stand") or n:find("end") or n:find("step") or n:find("walk") or n:find("_up")) then return "Takeoff" end
        elseif n:find("footstep") or n:find("foot_step") or n:find("walk") or n:find("_step") or n:find("_fs_") then return "Landing" end
    end
    local function remember(kind,obj,rank)
        if not valid(obj) then return end
        local id=name(obj)
        if not (id:match("^SoundCue /") or id:match("^SoundWave /")) then return end
        if rank>(bank[kind.."Rank"] or 0) then
            bank[kind],bank[kind.."Rank"]=id,rank
            log("Jump audio "..bank.model.." "..kind.." "..id.." rank="..rank)
        end
    end
    local function observe(p,now)
        identify(p)
        local down=(get(function()return p.CrouchAlpha end) or 0)>.1 or get(function()return p.bManualCrouch end)==true
        local onset=down and not bank.low
        bank.low=down
        if onset then
            bank.window=now+.28
            bank.retry=0
            log("Jump audio observing crouch "..bank.model)
        end
        local crouching=down and now<=(bank.window or -1)
        if not onset and now<bank.nextWatch then return end
        bank.nextWatch=now+(crouching and .07 or .35)
        local kind=crouching and "Takeoff" or "Landing"
        if bank[kind.."Rank"]==10 or (down and not crouching) then return end
        if not crouching then
            local v=get(function()return p:GetVelocity()end)
            if not v or math.abs(v.Z)>30 or v.X*v.X+v.Y*v.Y<80^2 or v.X*v.X+v.Y*v.Y>445^2 then return end
        end
        -- Local 2D cues can have a controller or no actor as owner. Only
        -- accept an unowned crouch cue in the local stance-change window.
        local controllerId=name(get(function()return p:GetController()end))
        for _,ac in ipairs(list("AudioComponent")) do
            if get(function()return ac:IsPlaying()end) then
                local obj=get(function()return ac.Sound end)
                local id=name(obj)
                if kindOf(id)==kind then
                    local owner=get(function()return ac:GetOwner()end)
                    if name(owner)==bank.owner or name(owner)==controllerId then
                        remember(kind,obj,10)
                    elseif crouching and not valid(owner) and
                        (belongs(id) or get(function()return ac.bAllowSpatialization end)==false) then
                        remember(kind,obj,9)
                    end
                end
            end
        end
    end
    local function selectCue(p,kind,now)
        identify(p)
        if kind=="Landing" then
            local cue=ref(function()return p.LandingSoundCue end)
            if cue and (name(cue):match("^SoundCue /") or name(cue):match("^SoundWave /")) then
                remember(kind,cue,12)
                return cue
            end
        end
        local obj=resolve(bank[kind])
        if obj then return obj end
        if now<bank.retry then return end
        bank.retry=now+6
        bank[kind.."Rank"]=nil
        -- A specialist's crouch animation can reference a shared sound whose
        -- filename contains no specialist suffix.
        for _,notify in ipairs(list("AnimNotify_PlaySound")) do
            local id=name(notify)
            if belongs(id) and kindOf(id)=="Takeoff" then
                local cue=get(function()return notify.Sound end)
                if kindOf(name(cue))=="Takeoff" then remember("Takeoff",cue,8) end
            end
        end
        for _,notify in ipairs(list("AnimNotify_Footstep")) do
            local id=name(notify)
            if belongs(id) and id:lower():find("walk") and not id:lower():find("crouch") then
                remember("Landing",get(function()return notify.FootStepCue end),8)
            end
        end
        local shared,ambiguous
        for _,class in ipairs({"SoundCue","SoundWave"}) do
            for _,asset in ipairs(list(class)) do
                local id=name(asset)
                if class=="SoundCue" and kindOf(id)=="Takeoff" then
                    local base=id:lower():match("%.([^%.]+)$") or ""
                    if not bank.catalogued then log("Jump audio crouch candidate "..id) end
                    if base=="snd_foley_crouch" or base=="snd_foley_crouch_start" or base=="crouch_down" then
                        if shared then ambiguous=true end
                        shared=asset
                    end
                end
                if belongs(id) then
                    local k=kindOf(id)
                    if k then
                        local rank=class=="SoundCue" and 4 or 1
                        if id:lower():find("walk") or id:lower():find("start") then rank=rank+2 end
                        remember(k,asset,rank)
                    end
                end
            end
        end
        bank.catalogued=true
        if shared and not ambiguous then remember("Takeoff",shared,1) end
        return resolve(bank[kind])
    end
    local function sound(p,kind,now)
        local ok,err=pcall(function()
            local pc=p:GetController()
            if not valid(pc) or pc:IsLocalController()~=true then return end
            local obj=selectCue(p,kind,now)
            if not obj then
                if not bank[kind.."Missing"] then log("Jump audio missing "..bank.model.." "..kind) bank[kind.."Missing"]=true end
                return
            end
            if bank.safe==nil then
                local params={}
                pc.ClientPlaySound:ForEachProperty(function(prop)
                    params[#params+1]=prop:GetFName():ToString()
                end)
                local signature=table.concat(params,",")
                bank.safe=signature=="Sound,VolumeMultiplier,PitchMultiplier" or signature=="SoundToPlay,VolumeMultiplier,PitchMultiplier"
                log("Jump audio ClientPlaySound "..signature.." compatible="..tostring(bank.safe))
            end
            if bank.safe then
                pc:ClientPlaySound(obj,1,1)
                log("Jump audio played "..kind.." "..name(obj))
            end
        end)
        if not ok then bank.safe=false log("Jump audio error "..tostring(err):sub(-200)) end
    end
    local function finish(p,why)
        local j=flight
        if not j then return end
        flight=nil
        if name(p)~=j.id then p=resolve(j.id) end
        local m=p and movement(p)
        for k,v in pairs(j.saved) do
            local object=k=="bEnableCrouchTracking" and p or m
            if object and (object==p or name(object)==j.component) then
                pcall(function()
                    if object[k]==v.applied then object[k]=v.old end
                end)
            end
        end
        if why=="ground" and j.airborne and valid(p) and not dead(p) then
            local pos=at(p)
            -- Leave larger drops to the game's existing impact audio.
            if pos and j.origin and j.origin.Z-pos.Z>65 then
                log("Jump audio native drop")
            else
                sound(p,"Landing",previous or j.start)
            end
        end
        log("Jump end "..why.." riseCm="..math.floor(j.peak).." airborne="..tostring(j.airborne))
    end
    local function reset(p)
        finish(p,"reset")
        bank={}
        body,armed,readyAt,previous,rise=nil,false,0,nil,nil
    end
    local function launch(pc,p,m,now)
        local j={id=name(p),component=name(m),saved={},start=now,origin=at(p),peak=0,airborne=false}
        flight=j
        local function tune(o,k,value)
            local old=get(function()return o[k]end)
            if type(old)==type(value) and old~=value then
                pcall(function()
                    o[k]=value
                    j.saved[k]={old=old,applied=o[k]}
                end)
            end
        end
        -- Let the engine integrate steering every physics frame. Do not override
        -- collision responses, tracked poses, camera rotation or horizontal speed.
        tuneAir(m,tune)
        tune(p,"bEnableCrouchTracking",false)
        local z=360*math.sqrt(1.5)
        p:LaunchCharacter({X=0,Y=0,Z=z},false,true)
        sound(p,"Takeoff",now)
        log("Jump right stick launch Z="..math.floor(z+.5).." airControl="..val(function()return m.AirControl end).." pitch="..val(function()return pc.PlayerCameraManager:GetCameraRotation().Pitch end).." trackingGuard="..tostring(j.saved.bEnableCrouchTracking~=nil))
    end

    local function read()
        if probe==nil then
            probe=false
            local path="ue4ss/Mods/CanalProbe/scripts/RevivalStick.dll"
            local paths={path,"Mods/CanalProbe/scripts/RevivalStick.dll"}
            local base=get(function()return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetProjectDirectory()end)
            if type(base)=="string" and #base>0 then table.insert(paths,1,base.."/Binaries/Win64/"..path) end
            local dir=get(function()return debug.getinfo(1,"S").source:match("^@(.+[/\\\\])main%.lua$")end)
            if dir and (dir:match("^%a:") or dir:sub(1,1)=="/") then table.insert(paths,1,dir.."RevivalStick.dll") end
            for _,file in ipairs(paths) do
                local fn=get(function()return package.loadlib(file,"RevivalJump")end)
                if type(fn)=="function" then
                    probe=fn
                    break
                end
            end
            log("Jump bridge loaded="..tostring(probe~=false))
        end
        if not probe then return "offline" end
        return (probe("rising","up","neutral","other","offline"))
    end
    local lastState,usingKeys,keys
    local function direction(pc)
        local state=read()
        if not keys then
            keys={}
            for _,axis in ipairs({"X","Y","Up"}) do
                keys[axis]=get(function()return {KeyName=FName("ValveIndex_Right_Thumbstick_"..axis)}end)
            end
            pcall(function()
                StaticFindObject("/Script/Engine.Default__InputSettings").AxisMappings:ForEach(function(_,e)
                    local m=e:get()
                    local id=m.Key.KeyName:ToString()
                    if id:find("ValveIndex_Right_Thumbstick",1,true) then
                        log("Jump binding "..id.." axis="..m.AxisName:ToString())
                    end
                end)
            end)
        end
        local source="SteamVR"
        if state=="offline" or state=="neutral" then
            local x=get(function()return pc:GetInputAnalogKeyState(keys.X)end)
            local y=get(function()return pc:GetInputAnalogKeyState(keys.Y)end)
            local up=get(function()return pc:IsInputKeyDown(keys.Up)end)
            if type(y)=="number" and type(x)=="number" and x*x+y*y>=.09 then
                usingKeys=true
                source="UE-axis"
                state=(math.abs(x)<.48 and y>0) and (y>=.74 and "up" or "rising") or "other"
            elseif up==true and math.abs(x or 0)<.48 then
                usingKeys=true source="UE-up" state="up"
            elseif (usingKeys and (up==false or y==0)) or (state=="offline" and y==0 and x==0 and up==false) then
                state="neutral" source="UE"
            end
        end
        local tag=source.." "..state
        if tag~=lastState then log("Jump input "..tag) lastState=tag end
        return state
    end
    local function sample(pc)
        if pc:IsLocalController()~=true or name(pc):find("BotPlayerController",1,true) then reset() return end
        local p=pc:K2_GetPawn()
        if not valid(p) or dead(p) or spectator(name(p)) or name(p:GetController())~=name(pc) then reset(p) return end
        local now=pc:GetWorld().GameState:GetServerWorldTimeSeconds()
        if name(p)~=body or (previous and (now<previous or now-previous>.3)) then reset(p) body=name(p) end
        previous=now
        if not flight then pcall(observe,p,now) end
        if flight then
            local m=movement(p)
            local pos=at(p)
            if pos and flight.origin then flight.peak=math.max(flight.peak,pos.Z-flight.origin.Z) end
            if not m or now-flight.start>4 then finish(p,"timeout")
            elseif not grounded(m) then flight.airborne=true
            elseif flight.airborne or now-flight.start>.18 then finish(p,"ground") end
        end
        local state=direction(pc)
        if state=="neutral" then armed=true rise=nil return end
        if state=="rising" then rise=rise or now return end
        if rise and now-rise>.25 then armed=false end
        if state~="up" then armed=false return end
        if not armed then return end
        armed=false
        local m=movement(p)
        if not m then log("Jump missing movement") return end
        if flight or not grounded(m) then log("Jump ignored airborne") return end
        local manual=get(function()return p.bManualCrouch end)==true or get(function()return p:IsManualCrouching()end)==true
        if manual or get(function()return p.bIsCrouched end)==true or get(function()return m.bWantsToCrouch end)==true
            or get(function()return m:IsCrouching()end)==true or (get(function()return p.CrouchAlpha end) or 0)>=.52 then
            pcall(function()p:SetManualCrouching(false)end)
            pcall(function()p:UnCrouch(false)end)
            log("Jump stand only")
            return
        end
        if now<readyAt then return end
        readyAt=now+.45
        launch(pc,p,m,now)
    end
    return {reset=reset,sample=function(pc)
        local ok,err=pcall(sample,pc)
        if not ok then reset(get(function()return pc:K2_GetPawn()end)) if not reported then reported=true log("Jump error "..tostring(err):sub(1,140)) end end
    end}
end)()
local crouchSlide=(function()
    local body,last,armed,run,slide,cooldown
    -- Copy the slope immediately. Hit vectors can be owned by temporary UE structs.
    local function grade(m,hit)
        if not hit then return end
        local n=hit.ImpactNormal or hit.Normal
        if not n or n.Z<=.05 then return end
        local limit=get(function()return m:GetWalkableFloorZ()end)
            or get(function()return m.WalkableFloorZ end)
        if type(limit)~="number" or limit<=0 or limit>1 then limit=math.cos(math.rad(44)) end
        if n.Z+1e-5<math.min(limit,.939) then return end
        return -(slide.x*n.X+slide.y*n.Y)/n.Z
    end
    -- Store only the component path and the flags changed by this slide.
    local ledge
    local function restore(m)
        if not ledge then return end
        local saved=ledge
        ledge=nil
        if name(m)~=saved.id then
            local path=saved.id:match("^%S+ (/.+)$")
            m=path and get(function()return StaticFindObject(path)end)
        end
        if not valid(m) or name(m)~=saved.id then return end
        for _,key in ipairs(saved.keys) do
            pcall(function()if m[key]==true then m[key]=false end end)
        end
    end
    local function permitDrop(m)
        ledge={id=name(m),keys={}}
        for _,key in ipairs({"bCanWalkOffLedges","bCanWalkOffLedgesWhenCrouching"}) do
            pcall(function()
                if m[key]==false then
                    table.insert(ledge.keys,key)
                    m[key]=true
                end
            end)
        end
    end
    local air
    local function endAir(m)
        if not air then return end
        local old=air
        air=nil
        if name(m)~=old.id then
            local path=old.id:match("^%S+ (/.+)$")
            m=path and get(function()return StaticFindObject(path)end)
        end
        if not valid(m) or name(m)~=old.id then return end
        for key,item in pairs(old.saved) do
            pcall(function()if m[key]==item.applied then m[key]=item.value end end)
        end
        log("Slide air settings restored")
    end
    local function beginAir(m,age)
        air={id=name(m),saved={}}
        tuneAir(m,function(o,key,value)
            pcall(function()
                local original=o[key]
                if type(original)==type(value) and original~=value then
                    o[key]=value
                    air.saved[key]={value=original,applied=o[key]}
                end
            end)
        end)
        log(("Slide ledge remaining=%.3f airControl=%s"):format(.72-age,val(function()return m.AirControl end)))
    end
    local function reset()
        endAir()
        restore()
        body,last,armed,run,slide,cooldown=nil,nil,false,nil,nil,0
    end
    reset()
    local function sample(pc)
        if pc:IsLocalController()~=true or name(pc):find("BotPlayerController",1,true) then reset() return end
        local p=pc:K2_GetPawn()
        if not valid(p) or dead(p) or spectator(name(p)) or name(p:GetController())~=name(pc) then reset() return end
        local now=pc:GetWorld().GameState:GetServerWorldTimeSeconds()
        local id=name(p)
        if body~=id or (last and (now<last or now-last>.25)) then reset() body=id end
        if now==last then return end
        last=now
        local m=ref(function()return p.CharacterMovement end) or ref(function()return p:GetMovementComponent()end)
        if not m then error("movement component unavailable") end
        local grounded=get(function()return m:IsMovingOnGround()end)
        if grounded==nil then
            local mode=get(function()return m.MovementMode end)
            if mode==nil then error("ground state unavailable") end
            grounded=mode==1 or mode==2
        end
        if air and (grounded or name(m)~=air.id) then endAir(m) end
        if not grounded then
            armed,run=false,nil
            restore(m)
            local falling=get(function()return m:IsFalling()end)==true or m.MovementMode==3
            if not falling then endAir(m) slide=nil return end
            if not slide then return end
            if not air then
                if now-slide.prev>.12 or now-slide.start>=.72 or p:GetVelocity().Z>30 then slide=nil return end
                beginAir(m,now-slide.start)
            end
        end
        local a=get(function()return p.CrouchAlpha end) or 0
        local low=a>=.52 or get(function()return p.bIsCrouched end)==true or
            get(function()return p.bManualCrouch end)==true or get(function()return p:IsManualCrouching()end)==true
        local v=p:GetVelocity()
        local x,y=v.X,v.Y
        local speed=math.sqrt(x*x+y*y)
        if grounded and not low and a<.23 then
            armed,slide=true,nil
            if speed>=250 and (get(function()return p.bSprinting end)==true or get(function()return p:IsSprinting()end)==true) then
                run={t=now,x=x/speed,y=y/speed,speed=speed}
            end
            return
        end
        if grounded and low and armed then
            armed=false
            log("Slide crouch speed="..math.floor(speed).." recentSprint="..tostring(run and now-run.t or "none"))
            -- Native sprint can end just before the tracked crouch crosses threshold.
            if run and now-run.t<=.40 and now>=cooldown and speed>100 and (x*run.x+y*run.y)>.65*speed then
                permitDrop(m)
                slide=run
                slide.start=now
                slide.prev=now
                slide.pos=assert(at(p),"missing slide position")
                slide.extra,slide.steps,slide.peak=0,0,0
                cooldown=now+1.2
                log("Slide start speed="..math.floor(run.speed).." alpha="..tostring(a))
            end
            run=nil
        end
        if not slide then return end
        local age=now-slide.start
        local along=x*slide.x+y*slide.y
        local dt=now-slide.prev
        if age>=0.72 or dt>.12 or along < -50 or (speed>200 and along<speed*.3) then
            log(("Slide stop addedCm=%.1f steps=%d peakCm=%.2f"):format(slide.extra,slide.steps,slide.peak))
            slide=nil return
        end
        -- Account for actual native travel since the previous sweep. No catch-up
        -- after stalls, and no stored displacement when blocked.
        local pos=assert(at(p),"missing current position")
        local function forward(a,b)
            return (b.X-a.X)*slide.x+(b.Y-a.Y)*slide.y
        end
        local moved=forward(slide.pos,pos)
        if moved < -5 or moved>95 then slide=nil return end
        -- Use the midpoint of the elapsed interval. Carry sprint speed into a
        -- brief dash, then let it fall to crouch speed without a sudden cutoff.
        local sec=math.max(0,age-dt*.5)
        local function ease(u)
            u=math.max(0,math.min(1,u))
            return u*u*(3-2*u)
        end
        local burst=ease(sec/.035)*(1-ease((sec-.115)/.105))
        local coast=ease((sec-.16)/.56)
        local target=math.min(900+1200*burst,slide.speed*(1+2.00*burst)*(1-.76*coast))
        local cap=8+34*burst
        local extra=math.min(cap,target*math.min(dt,.02)-math.max(0,moved))
        slide.prev,slide.pos=now,pos
        if extra<.08 then return end
        -- Follow downhill ground. Probe level going uphill so a stale floor
        -- normal cannot push the player into the air at the crest.
        local downhill=grounded and get(function()
            local floor=m.CurrentFloor
            if floor.bWalkableFloor then return grade(m,floor.HitResult) end
        end)
        local function sweep(distance,slope)
            local hit={}
            p:K2_AddActorWorldOffset({X=slide.x*distance,Y=slide.y*distance,Z=slope*distance},true,hit,false)
            local after=assert(at(p),"missing sweep result")
            return hit,after,forward(pos,after)
        end
        local hit,after,actual=sweep(extra,math.min(0,downhill or 0))
        -- UE4SS can return a shortened sweep without a usable blocking bit.
        local function contact(h)
            return h.bBlockingHit==true or h.bBlockingHit==1
        end
        local blocked=false
        if not grounded then
            blocked=contact(hit) or actual<extra-.03
        elseif contact(hit) or actual<extra-.03 then
            local nz=get(function()return hit.ImpactNormal.Z end)
            local slope=get(function()return grade(m,hit)end)
            local remaining=math.max(0,extra-math.max(0,actual))
            if not slide.rampReported then
                log("Slide contact nz="..tostring(nz).." grade="..tostring(slope).." flag="..tostring(hit.bBlockingHit))
                slide.rampReported=true
            end
            if slope and remaining>.01 then
                -- Redirect only the distance left after first contact.
                hit,after,actual=sweep(remaining,slope)
                blocked=contact(hit) and not get(function()return grade(m,hit)end)
            elseif not slope then
                blocked=true
            end
            local vertical=nz and math.abs(nz)<.05 and get(function()
                local n=hit.ImpactNormal
                return n.X*n.X+n.Y*n.Y>.8
            end)
            if (vertical or (slope and actual<extra*.75)) and actual>=-.01 then
                -- A short rim and a wall can both give a horizontal normal.
                -- Test clearance with the actual capsule, never teleport past it.
                local height=math.min(15,get(function()return m.MaxStepHeight end) or 15)
                local base=after
                local left=math.max(0,extra-actual)
                if height>0 and left>.03 then
                    local function verticalSweep(z)
                        p:K2_AddActorWorldOffset({X=0,Y=0,Z=z},true,{},false)
                        return assert(at(p))
                    end
                    local raised=verticalSweep(height)
                    local lift=raised.Z-base.Z
                    local advanced=0
                    if lift>.1 then
                        hit,after,actual=sweep(left,0)
                        advanced=forward(base,after)
                        after=verticalSweep(-lift)
                        actual=forward(pos,after)
                    end
                    blocked=advanced<left*.75
                    log(("Slide step lift=%.2f forward=%.2f blocked=%s"):format(lift,advanced,tostring(blocked)))
                end
            end
        end
        slide.pos=after
        slide.steps=slide.steps+1
        slide.peak=math.max(slide.peak,actual)
        slide.extra=slide.extra+math.max(0,actual)
        if not slide.reported or hit.bBlockingHit or actual<extra*.75 then
            log(("Slide sweep requested=%.1f moved=%.1f addedCm=%.1f"):format(extra,actual,slide.extra))
            slide.reported=true
        end
        if blocked or actual<extra*.75 then
            log(("Slide blocked normalZ=%s moved=%.2f"):format(val(function()return hit.ImpactNormal.Z end),actual))
            slide=nil
        end
    end
    local warned,zone=false,nil
    local api={reset=reset}
    function api.active() return slide~=nil end
    function api.sample(pc,match,lobby)
        local nextZone
        if match and match.motionEnabled and not match.switching and not match.travel and not match.request then
            nextZone="match"
        elseif not match and lobby and not lobby.travel and not lobby.request then
            nextZone="lobby"
        end
        if nextZone~=zone then
            reset()
            zone=nextZone
            if zone then log("Slide ready "..zone) end
        end
        if not zone then reset() return end
        local ok,err=pcall(sample,pc)
        if ledge and (not ok or not slide) then
            restore(get(function()return pc:K2_GetPawn().CharacterMovement end))
        end
        if not ok then
            reset()
            if not warned then log("Slide error "..tostring(err):sub(1,150)) warned=true end
        end
    end
    return api
end)()
local holdSprint=(function()
    local enabled=true
    local side="Left"
    local body,holding,activeKey,known,rearm=nil,false,nil,nil,0
    local keys,seen={},{}
    local prepared,announced,attempts=false,false,0
    local probe,bridgeStatus,physical,usedVR
    local function direct()
        if probe==nil then
            probe=false
            if not package or type(package.loadlib)~="function" then
                log("Hold sprint bridge loader unavailable")
                return
            end
            local rel="ue4ss/Mods/CanalProbe/scripts/RevivalStick.dll"
            local paths={rel,"Mods/CanalProbe/scripts/RevivalStick.dll"}
            local source=get(function()return debug.getinfo(1,"S").source end)
            local dir=source and source:match("^@(.+[/\\])main%.lua$")
            if dir and (dir:match("^%a:") or dir:sub(1,1)=="/") then
                table.insert(paths,1,dir.."RevivalStick.dll")
            end
            local base=get(function()return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetProjectDirectory()end)
            if type(base)=="string" and #base>0 then table.insert(paths,1,base.."/Binaries/Win64/"..rel) end
            for _,path in ipairs(paths) do
                local ok,fn=pcall(package.loadlib,path,"Revival"..side)
                if ok and type(fn)=="function" then probe=fn break end
            end
            log("Hold sprint bridge loaded="..tostring(probe~=false))
        end
        if not probe then return end
        -- Each result is the first of the last N arguments. Always provide all five.
        local ok,state=pcall(probe,"stick","action","stick-up","action-up","offline")
        if not ok then probe=false log("Hold sprint bridge read failed") return end
        if state~=bridgeStatus then
            if not bridgeStatus or state=="offline" or bridgeStatus=="offline" then
                log("Hold sprint bridge state="..tostring(state))
            end
            bridgeStatus=state
        end
        return state
    end
    local gaps,eligible,stable,assisted=0,0,0,false
    local function reset()
        gaps,eligible,stable,assisted=0,0,0,false
        holding,body,activeKey,known,rearm=false,nil,nil,nil,0
        physical,usedVR=false,false
    end
    local function watch(id)
        if seen[id] or not id or id=="" or id=="None" then return end
        local key={KeyName=FName(id)}
        keys[#keys+1]={name=id,key=key}
        seen[id]=true
    end
    local function textOf(v)
        if type(v)=="string" then return v end
        return get(function()return v:ToString()end) or ""
    end
    local function mappings(settings,visit)
        settings.ActionMappings:ForEach(function(_,item)
            local m=item:get()
            local act,id=textOf(m.ActionName),textOf(m.Key.KeyName)
            if act~="" and id~="" and id~="None" then visit(act,id,m) end
        end)
    end
    local restoreIndex,frames=nil,0
    local function prepare(bridge)
        attempts=attempts+1
        local settings=ref(function()return StaticFindObject("/Script/Engine.Default__InputSettings")end)
        local current,wanted,replace={},{},{}
        local function isStick(id)
            local low=id:lower()
            return low:find("stick",1,true) and not low:find("touch",1,true) and
                (low:find("click",1,true) or low:match("thumbstick$") or low:find("press",1,true))
        end
        if settings then
            local ok,err=pcall(mappings,settings,function(act,id,m)
                local action=act:lower()
                local hold=action=="sprinthold"
                local sprint=action=="sprint" or action=="sprinttoggle" or action=="togglesprint"
                local stick=action==side:lower().."stickclick"
                if hold or sprint or stick then
                    if attempts==1 then log("Hold sprint binding "..act.." key="..id) end
                    if hold then current[id]=true end
                    if m.bShift or m.bCtrl or m.bAlt or m.bCmd then return end
                    if (sprint or hold or stick) and isStick(id) then
                        watch(id)
                        wanted[id]=true
                        if sprint then replace[id]=act end
                    elseif (stick or sprint or hold) and (id:lower():find("steamvr",1,true)
                        or id:lower():find("stickclick",1,true) or id:lower():find("sprint",1,true)) then
                        watch(id)
                        wanted[id]=true
                    end
                end
            end)
            if not ok and attempts==1 then log("Hold sprint binding read "..tostring(err):sub(1,140)) end
        end
        for _,prefix in ipairs({"ValveIndex","OculusTouch","MixedReality","Cosmos"}) do
            watch(prefix.."_"..side.."_Thumbstick_Click")
        end
        watch("Gamepad_"..side.."Thumbstick")
        watch(side.."StickClick")
        watch("SprintHold")
        watch("SteamVR_"..side.."StickClick")
        if not settings then
            if attempts==1 then log("Hold sprint InputSettings unavailable") end
            return
        end
        local valve="ValveIndex_"..side.."_Thumbstick_Click"
        if not wanted.ValveIndex_Right_Thumbstick_Click and not wanted.ValveIndex_Left_Thumbstick_Click then wanted[valve]=true end
        -- Runtime mappings only. Re-read after array changes and never hold
        -- references to the game's mapping elements across a rebuild.
        local function binding(act,id)
            return {ActionName=FName(act),Key={KeyName=FName(id)},bShift=false,bCtrl=false,bAlt=false,bCmd=false}
        end
        if bridge then
            -- Replace only the Index movement click. Verify each change before
            -- removing an existing binding. Never write the user's Input.ini.
            local click=side.."StickClick"
            local function has(action)
                local found=false
                mappings(settings,function(a,k,m)
                    if k==valve and a==action and not (m.bShift or m.bCtrl or m.bAlt or m.bCmd) then found=true end
                end)
                return found
            end
            if has(click) then
                local added=not has("SprintHold")
                if added then settings:AddActionMapping(binding("SprintHold",valve),true) end
                if has("SprintHold") then
                    restoreIndex=function()
                        if not has(click) then settings:AddActionMapping(binding(click,valve),true) end
                        if not has(click) then error("click restore failed") end
                        if added and has("SprintHold") then settings:RemoveActionMapping(binding("SprintHold",valve),true) end
                    end
                    settings:RemoveActionMapping(binding(click,valve),true)
                    if has(click) then restoreIndex() restoreIndex=nil end
                end
            end
            log("Hold sprint Index native hold="..tostring(has("SprintHold")).." click="..tostring(has(click)))
            prepared=true
            return
        end
        for id in pairs(wanted) do
            if not current[id] then
                local ok,err=pcall(function()settings:AddActionMapping(binding("SprintHold",id),true)end)
                if not ok then log("Hold sprint add failed "..tostring(err):sub(1,130)) end
            end
        end
        local confirmed={}
        mappings(settings,function(act,id)
            if act:lower()=="sprinthold" then confirmed[id]=true end
        end)
        for id in pairs(wanted) do
            if confirmed[id] and replace[id] then
                pcall(function()settings:RemoveActionMapping(binding(replace[id],id),true)end)
            end
            log("Hold sprint native "..id.." mapped="..tostring(confirmed[id]==true))
        end
        prepared=true
    end
    local function sample(pc)
        if not enabled or not valid(pc) or get(function()return pc:IsLocalController()end)~=true
            or short(name(pc)):find("BotPlayerController",1,true) then reset() return end
        local p=ref(function()return pc:K2_GetPawn()end)
        if not p or dead(p) or name(get(function()return p:GetController()end))~=name(pc)
            or spectator(name(p)) then reset() return end
        if get(function()return p:IsUsingImmersiveSprint()end)==true or
            get(function()return p.bImmersiveSprinting end)==true then
            if restoreIndex then
                if pcall(restoreIndex) then restoreIndex=nil prepared=false attempts=0
                else log("Hold sprint click restore failed") end
            end
            if body~=name(p) then log("Hold sprint immersive skipped") end
            reset() body=name(p) return
        end
        if name(p)~=body then reset() body=name(p) end
        local vr=direct()
        if not prepared and attempts<3 then
            local ok,err=pcall(prepare,probe and true or false)
            if not ok then log("Hold sprint setup "..tostring(err):sub(1,120)) end
        end
        local down,readable
        local function read(key,id)
            local v=get(function()return pc:IsInputKeyDown(key)end)
            if type(v)=="boolean" then readable=true end
            if v==true then down=id return end
            local held=get(function()return pc:GetInputKeyTimeDown(key)end)
            if type(held)=="number" and held>0 then down=id readable=true return end
            if v==nil then
                local keyDown=get(function()return pc.InputComponent:IsControllerKeyDown(key)end)
                if keyDown==true then down=id readable=true end
            end
        end
        if vr=="stick" then physical=true end
        if vr=="stick" or (vr=="action" and not physical) then
            down="SteamVR-"..side.."-"..vr
            usedVR=true
            readable=true
        elseif not usedVR then
            for _,entry in ipairs(keys) do
                read(entry.key,entry.name)
                if down then break end
            end
        elseif vr=="offline" or not vr then
            -- Drop a held sprint on loss of the controller before falling back.
            physical,usedVR=false,false
        end
        -- Some UE4SS builds cannot marshal a constructed FKey. In that
        -- case pass an engine-owned FKey directly, inside the array visit.
        if not usedVR and not down and not (holding and activeKey and activeKey:find("^SteamVR%-")) and (not readable or holding or get(function()return p.bSprinting end)==true) then
            pcall(function()
                local settings=StaticFindObject("/Script/Engine.Default__InputSettings")
                mappings(settings,function(_,id,m)
                    if not down and seen[id] then read(m.Key,id) end
                end)
            end)
        end
        if not announced then
            announced=true
            log("Hold sprint ready "..short(body).." keys="..#keys.." readable="..tostring(readable==true))
        end
        local active=get(function()return p.bSprinting end)
        -- Ignore transient up samples only on a connected SteamVR hold.
        if holding and usedVR and not down then
            gaps=gaps+1
            if gaps<4 then return end
        end
        if gaps>0 and down then
            log("Hold sprint filtered up samples="..gaps)
            if usedVR then eligible=0 end
        end
        gaps=0
        if down then
            if not holding then frames=0 log("Hold sprint down "..down) end
            frames=frames+1
            if frames==1 or frames==6 or frames==16 or frames%40==0 then
                local speed=get(function()
                    local v=p:GetVelocity()
                    return math.floor(math.sqrt(v.X*v.X+v.Y*v.Y))
                end)
                log("Hold sprint sample="..frames.." flag="..tostring(active).." standard="..val(function()return p:IsStandardSprinting()end).." allowed="..val(function()return p:CanSprint()end).." cm/s="..tostring(speed))
            end
            if probe then
                -- Start exclusively through native input. Only guard release.
                holding,activeKey,rearm,known=true,down,0,active
                return
            end
            holding,activeKey,rearm=true,down,0
            if active==true then
                eligible=0
                stable=math.min(6,stable+1)
                if stable>=6 then assisted=false end
            else
                stable=0
                if active==false and get(function()return p:CanSprint()end)==true then
                    eligible=math.max(0,eligible)+1
                    -- Let native input start first. Never pulse OnRep on every poll.
                    if not assisted and (not usedVR or eligible>=3) then
                        assisted=true
                        p.bSprinting=true
                        pcall(function()p:OnRep_Sprinting()end)
                        log("Hold sprint assisted "..down)
                    end
                else
                    eligible=math.min(0,eligible)-1
                    if eligible<=-6 then assisted=false eligible=-6 end
                end
            end
        elseif holding or (rearm>0 and active==true) then
            eligible,stable,assisted=0,0,false
            if holding then rearm=4 else rearm=0 end
            holding=false
            if not probe or active==true then pcall(function()p:EndSprint()end) end
            if get(function()return p.bSprinting end)==true then
                p.bSprinting=false
                pcall(function()p:OnRep_Sprinting()end)
            end
            log("Hold sprint up "..tostring(activeKey).." active="..val(function()return p.bSprinting end))
        else
            if rearm>0 then rearm=rearm-1 end
            if active==true and known~=true then log("Hold sprint native start without sampled click") end
        end
        known=active
    end
    return {sample=sample,reset=reset,active=function()return holding end}
end)()
local sprintWorld
-- TrackedCharacter caches BaseCrouchHeight - BaseCrouchExtensionHeight
-- as the divisor for SubCrouchAlpha. Leave the actual crouch range alone.
local floorFade=(function()
    local registered,disabled,reported=false,false,false
    local function apply(pc)
        if not pc:IsLocalController() then return end
        local p=pc:K2_GetPawn()
        if not valid(p) then return end
        local h,e=p.BaseCrouchHeight,p.BaseCrouchExtensionHeight
        if type(h)~="number" or type(e)~="number" or h<=e then return end
        if not registered then
            local class="/Script/Firestorm.TrackedCharacter"
            if not p:IsA(StaticFindObject(class)) then return end
            RegisterCustomProperty({Name="RevivalLowFadeRange",Type=PropertyTypes.FloatProperty,
                BelongsToClass=class,OffsetInternal=0x161c})
            registered=true
        end
        local range=p.RevivalLowFadeRange
        if range==1e9 or range==0 then return end
        -- Reject other layouts and uninitialized or differently calibrated pawns.
        if type(range)~="number" or not (range>0 and math.abs(range-(h-e))<.001) then
            if not reported then log("Deep crouch fade skipped, unexpected range "..tostring(range)) reported=true end
            return
        end
        p.RevivalLowFadeRange=1e9
        if p.RevivalLowFadeRange==1e9 then log("Deep crouch fade suppressed") end
    end
    return function(pc)
        if disabled then return end
        local ok,err=pcall(apply,pc)
        if not ok then disabled=true log("Deep crouch fade unavailable "..tostring(err):sub(1,180)) end
    end
end)()

local function tick(i)
    sprintWorld=nil
    if session then session.motionEnabled=false end
    shotSession=nil
    if i%120==0 then log("Game poll "..i.." phase="..tostring(session and session.phase or "lobby")) end
    local pc=controller(boot~=nil)
    if not valid(pc) then if not boot and i%40==0 then log("Waiting for player controller") end resetBoot() return end
    local w=get(function() return pc:GetWorld() end)
    if not valid(w) then resetBoot() return end
    local gs=get(function() return w.GameState end)
    local gm=get(function() return w.AuthorityGameMode end)
    if not valid(gm) then gm=get(function() return gs.AuthorityGameMode end) end
    if not readyForLobby(w,gm,pc,gs) then return end
    if lobbyTick(w,gm,pc,gs) then
        if terminal and not terminal.travel and not terminal.request then sprintWorld=name(w) end
        session=nil
        if terminal and recoilScale>0 and not terminal.request and not terminal.travel and
            not terminal.resume and not terminal.shotError and not pending then
            terminal.shotPlayer=name(pc)
            terminal.lobbyWorld=name(w)
            shotSession=terminal
        elseif terminal then terminal.shots=nil end
        return
    end
    local index=valid(gs) and valid(gm) and localMatch(w,gm,pc)
    if not index then
        if session and i%40==0 then log("waiting for offline world "..short(name(gm))) end
        if terminal and not terminal.travel then terminal=nil end
        return
    end
    local phase=val(function() return gs.MatchState:ToString() end)
    local t=get(function() return gs:GetServerWorldTimeSeconds() end)
    if type(t)~="number" then return end
    if not session or session.key~=name(gm) or t<session.time then
        session={index=index,key=name(gm),marks={},count=0,history={},serial=0}
    end
    local s=session
    s.thunder=playlist[index].map=="PL_Endeavor_P"
    s.time=t
    s.motionEnabled=false
    if (s.held and next(s.held)) or (s.weaponJobs and next(s.weaponJobs)) or (s.brawlers and next(s.brawlers)) then
        local flush=phase~="InProgress" or s.travel~=nil or s.switching==true
            or get(function() return gs:IsMatchBetweenRounds() end)==true
            or get(function() return gs:IsInPostMatchLinger() end)==true
        finishSkills(s,w,t,flush)
        teamWeapons.service(s,w,t,flush)
    end
    if pending and (index~=pending.from or phase=="PreMatchCountdown" or phase=="WaitingToStart") then
        log("rotation arrived "..playlist[index].label)
        pending=nil
    end
    if terminal then log("entered match "..playlist[index].label) terminal=nil end
    if phase=="WaitingToStart" or phase=="PreMatchCountdown" then
        local clock=get(function() return os.time() end) or t
        s.began=s.began or clock
        local elapsed=math.max(clock-s.began,t-(s.firstTime or t))
        s.firstTime=s.firstTime or t
        if elapsed>=(s.nextReport or 0) then
            s.nextReport=elapsed+5
            log("loading "..playlist[index].label.." phase="..phase.." elapsed="..math.floor(elapsed)..
                " players="..tostring(gm.NumPlayers).." bots="..tostring(gm.NumBots))
        end
        if phase=="PreMatchCountdown" and gm.NumPlayers==1 and gm.NumBots==11 then s.ready=true end
        if not s.ready and elapsed>=20 and index~=6 and not s.recovery then
            s.recovery=true
            log("roster timeout, requesting Crystal Mines TDM")
            s.travel,s.retry=nil,nil
            travel(s,w,pc,t,playlist[6])
            return
        end
    end
    if phase~=s.phase then
        s.phase=phase
        log("phase="..phase.." t="..math.floor(t))
        if phase=="PreMatchCountdown" then s.history={} s.serial=0 s.countdown=t end
    end
    if phase=="InProgress" and gm.NumPlayers==1 then
        s.played=true
    else
        s.weaponOwner,s.shots=nil,nil
    end
    if s.thunder and phase=="PreMatchCountdown" then thunderSync(s,w,gs,gm,t,false) end
    if playlist[index].mode==payload and phase=="InProgress" then
        local between=get(function() return gs:IsMatchBetweenRounds() end)==true
        local ok,err=pcall(heistHalf,s,gs,gm,pc,t,between)
        if not ok and not s.halfError then log("Heist recovery error "..tostring(err):sub(-160)) s.halfError=true end
        if between then
            if not s.switching then log("Heist between rounds, holding rotation") end
            s.switching=true
            s.weaponOwner,s.shots=nil,nil
            if s.thunder then thunderSync(s,w,gs,gm,t,false) end
            return
        end
        if s.thunder then
            thunderSync(s,w,gs,gm,t,s.switching)
            if s.switching then s.thunderLive=true end
        end
        if s.switching then
            s.switching=nil
            s.history,s.serial,s.roster,s.sample,s.probe={},0,nil,nil,nil
            s.active=t
            log("Heist round resumed")
        end
    end
    if s.played and (phase=="WaitingPostMatch" or phase=="PostMatch" or (phase=="InProgress" and get(function()return gs:HasMatchEnded()end)==true) or
        (phase=="InProgress" and get(function() return gs:IsInPostMatchLinger() end)==true)) then
        finish(s,w,gs,pc,t)
        return
    end
    local ready=phase=="InProgress" and gm.NumPlayers==1 and not s.travel and stableWeaponOwner(s,pc,t)
    if ready then
        serviceVest(s,t)
        local ok,err=pcall(inspectSight,s,pc,t)
        if not ok then sightLog(s,"inspectError","inspection failed "..tostring(err):sub(1,200)) end
    end
    if s.shotError and t>=(s.retryShot or math.huge) then
        s.shotError,s.shots,s.vestCheck=nil,nil,nil
        log("bHaptics retrying local weapon")
    end
    if ready and (recoilScale>0 or impact.power>0) and not s.shotError then
        s.shotPlayer=name(pc)
        shotSession=s
    else
        s.shots=nil
    end
    if gm.NumPlayers~=1 or gm.NumBots~=11 then
        if phase=="InProgress" and not s.warn then
            s.warn=true log("waiting for roster players="..tostring(gm.NumPlayers).." bots="..tostring(gm.NumBots))
        end
        return
    end
    if phase=="PreMatchCountdown" then
        if not s.drawSaved then
            s.drawSaved=true
            remember(playlist[index])
        end
        if shuffleBots and not s.botPicks then
            local ok,err=pcall(randomRoster,s,w,pc,t)
            if not ok then s.botPicks={} log("AI draft unavailable "..tostring(err):sub(1,180)) end
            if not s.botPicks and t-s.countdown>=15.6 then
                s.botPicks={}
                log("AI draft skipped: incomplete bot roster before spawn")
            end
        end
        if not s.gen or t>=s.gen then s.gen=t+1.95 generate(s,w,gs) end
        spawnWindow(s,w,pc,t)
        return
    end
    if phase~="InProgress" then return end
    -- Spawn markers are optional. Native pawns still need combat and movement
    -- when the generator cannot separate the teams during the countdown.
    local heist=playlist[index].mode==payload
    if not s.combatLogged then
        log("AI update enabled "..playlist[index].label.." generated="..s.count)
        s.combatLogged=true
    end
    if not s.active then
        s.active=t
        s.travel,s.retry=nil,nil
        log("active "..playlist[index].label)
    end
    if t-s.active>10 then
        local ok,err=pcall(objectives,s,w,gs,gm,t)
        if not ok then s.probe=t+60 log("objective probe "..tostring(err)) end
    end
    if t-s.active>=3 then selection(s,pc,gs,t) end
    s.motionEnabled,s.motionWorld=true,name(w)
    sprintWorld=s.motionWorld
    if s.sample and t-s.sample<(heist and 0.48 or 1.9) then return end
    s.sample=t
    s.samples=(s.samples or 0)+1
    i=s.samples
    local ps=pc.PlayerState
    if not valid(ps) then return end
    local points=markers(s,w,gs)
    local rows={inspect(s,pc,ps,true,t)}
    for _,b in ipairs(list("PlayerState")) do
        if same(b,w) and name(b)~=name(ps) then
            local c,id=ref(function() return b:GetOwner() end)
            if c and id:find("BotAIController",1,true) and same(c,w) and name(c.PlayerState)==name(b) then
                rows[#rows+1]=inspect(s,c,b,false,t)
            end
        end
    end
    local live={}
    for _,r in ipairs(rows) do
        if not r.human and shuffleBots then
            local ok,why=pcall(retainSpecialist,s,r)
            if not ok and not s.pinError then log("AI respawn check "..tostring(why):sub(-110)) s.pinError=true end
        end
        if podium and t-s.active>=5 then
            local ok,err=pcall(snapshot,s,r)
            if not ok and not s.snapError then s.snapError=true log("snapshot "..tostring(err)) end
        end
        if r.live and r.pos then live[#live+1]=r end
    end
    if s.kits and t>=(s.portraitAt or 0) then
        s.portraitAt=t+1.8
        local ok,why=pcall(portraits,s,rows,w)
        if not ok and not s.iconError then log("AI portrait check "..tostring(why):sub(-110)) s.iconError=true end
    end
    if s.thunder then
        for _,r in ipairs(rows) do thunderCheck(s,r,points,live,t) end
    end
    if not s.center and #live>=2 then
        local a,b=live[1].pos,live[1].pos
        for _,r in ipairs(live) do if dist2(a,r.pos)>dist2(a,b) then b=r.pos end end
        if s.home then a,b=s.home[0],s.home[1] end
        if dist2(a,b)>2000^2 then s.center={X=(a.X+b.X)/2,Y=(a.Y+b.Y)/2} end
    end
    local _,v=ref(function() return pc:GetViewTarget() end)
    if i%5==0 or not rows[1].live or rows[1].h.stable<=3 then
        log("t="..math.floor(t).." controlled="..#live.."/"..#rows.." starts="..#points.." view="..short(v)
            .." pawn="..field(function() return pc:K2_GetPawn() end).." ack="..field(function() return pc.AcknowledgedPawn end)
            .." state="..field(function() return ps.PawnPrivate end).." wait="..val(function() return pc:IsWaitingForRespawn() end)
            .." left="..val(function() return pc:GetRespawnTimeLeft() end).." allowed="..val(function() return gm:PlayerCanRestart(pc) end)
            .." fade="..val(function() return pc.PlayerCameraManager.bEnableFading end).." pool="..val(function() return ps.NextSpawnPool end))
    end
    if t-s.active>=3 then
        local ok,err=pcall(teamWeapons.duels,s,live,t)
        if not ok and not s.duelError then s.duelError=true log("AI strafe scan "..tostring(err):sub(-120)) end
    end
    -- Randomize only the tactical pass, retaining native restart priority.
    local candidates={}
    for _,r in ipairs(live) do
        if not r.human and t>=(r.h.nextTactics or 0) then
            r.h.nextTactics=t+1.25
            candidates[#candidates+1]=r
        end
    end
    for _,r in ipairs(shuffle(candidates)) do
        local ok,err=pcall(function()
            local key=name(r.ps)
            if not (s.weaponJobs and s.weaponJobs[key]) then
                if not r.h.body:find("Bones_PlayerCharacter",1,true) and not r.h.body:find("Profession8_PlayerCharacter",1,true)
                    and not r.h.body:find("VOD_PlayerCharacter",1,true) and not r.h.body:find("Vampire_PlayerCharacter",1,true) and draw(2)==1 then
                    botTactics(s,r,live,t)
                    if not (s.held and s.held[key]) then teamWeapons.plan(s,r,live,t) end
                elseif not teamWeapons.plan(s,r,live,t) then botTactics(s,r,live,t) end
            end
        end)
        if not ok and not s.tacticsError then log("AI tactics error "..tostring(err):sub(1,160)) s.tacticsError=true end
    end
    local calls=0
    for _,r in ipairs(rows) do
        if r.live then
            if not r.human and (not heist or t>=(r.h.nextIdle or 0)) then
                r.h.nextIdle=t+1.9
                if not (s.held and s.held[name(r.ps)]) and not (s.weaponJobs and s.weaponJobs[name(r.ps)]) then idle(r,w,t,s) end
            end
        elseif calls<2 and (r.thunder or #points>0) and not (r.human and s.half) and restart(r,gm,points,live,t) then calls=calls+1 end
    end
end
log("Loaded v0.72. Startup hold: 20 seconds before first game poll.")
pcall(impact.bind)
local retryKeyOk=pcall(function()
    RegisterKeyBind(Key.F9,function() manualVest=true end)
end)
log("bHaptics F9 retry binding="..tostring(retryKeyOk))
-- One queue for game and recoil callbacks. Never enqueue behind a delayed
-- sample. Superseded callbacks return before accessing game objects.
local generation,waiting,i,step=0,0,0,0
local function dispatch(main,slideOnly)
    if slideOnly then
        if not sprintWorld or not crouchSlide.active() then return end
        local pc=controller(false)
        if valid(pc) and name(pc:GetWorld())==sprintWorld then
            crouchSlide.sample(pc,session,terminal)
        else crouchSlide.reset() end
        return
    end
    if main then
        i=i+1
        tick(i)
    end
    if sprintWorld then
        local ok,err=pcall(function()
            local pc=controller(false)
            if valid(pc) and name(pc:GetWorld())==sprintWorld then
                crouchSlide.sample(pc,session,terminal)
                holdSprint.sample(pc)
                if (session and session.motionEnabled and not session.switching and not session.travel and not session.request)
                    or (not session and terminal and not terminal.travel and not terminal.request) then
                    floorFade(pc)
                    stickJump.sample(pc)
                else stickJump.reset() end
            else stickJump.reset() holdSprint.reset() crouchSlide.reset() end
        end)
        if not ok then crouchSlide.reset() stickJump.reset() holdSprint.reset() sprintWorld=nil log("Hold sprint error "..tostring(err):sub(1,120)) end
    else crouchSlide.reset() stickJump.reset() holdSprint.reset() end
    if session and session.motionEnabled then
        local ok,err=pcall(teamWeapons.frame,session)
        if not ok and not session.motionErr then
            session.motionErr=true log("AI frame error "..tostring(err):sub(1,140))
        end
    end
    local s=shotSession
    if s and (s==session or s==terminal) and not s.shotError and not s.switching and
        not s.request and not s.travel and skipPolls==0 then
        local ok,err=pcall(recoilPoll,s)
        if not ok then
            s.shotError=true
            s.retryShot=s.time+2
            log("bHaptics recoil paused "..tostring(err):sub(1,180))
        end
    end
end
-- Single lifetime timer and one shared game-thread queue. Regular polls
-- take priority. Coalesce late ticks instead of replaying missed movement.
local interval=crouchSlide.active and 10 or 50
local elapsed=0
LoopAsync(interval,function()
    elapsed=math.min(50,elapsed+interval)
    if queued then
        waiting=waiting+interval
        if waiting<3000 then return false end
        log("Recovering delayed game poll")
        step=0
    end
    local slideOnly=elapsed<50
    if slideOnly and (not sprintWorld or not crouchSlide.active() or skipPolls>0) then return false end
    if not slideOnly then elapsed=0 end
    local main=not slideOnly and step==0
    if not slideOnly then step=(step+1)%5 end
    if boot and boot.quiet>0 then
        if main then
            boot.quiet=boot.quiet-1
            if boot.quiet==0 then log("Startup hold complete, waiting for Social Lobby") end
        end
        return false
    end
    if skipPolls>0 then
        if main then skipPolls=skipPolls-1 end
        return false
    end
    if not main and not sprintWorld and not shotSession and not (session and session.motionEnabled and (session.strides or session.brawlers)) then return false end
    waiting=0
    generation=generation+1
    local ticket=generation
    queued=true
    local scheduled,why=pcall(function()
        ExecuteInGameThread(function()
            if ticket~=generation then return end
            local ok,err=pcall(dispatch,main,slideOnly)
            queued=false
            if not ok then crouchSlide.reset() shotSession=nil log("tick failed "..tostring(err):sub(-150)) end
        end)
    end)
    if not scheduled then queued=false log("schedule failed "..tostring(why):sub(-120)) end
    return false
end)
