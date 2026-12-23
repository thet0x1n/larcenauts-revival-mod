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
local function controller()
    local found=FindFirstOf("PlayerController")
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
            if name(pc):find(v.map,1,true) and name(gm):find(v.mode,1,true) then return i end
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
        s.fadeUntil,s.fadeFixed=t+14,nil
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
    if s.thunder then return {} end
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
    local stale=stamp and p.stamp and stamp-p.stamp>60
    -- Early exits with time still on the clock remain in the lobby.
    if stale or not rotate or not (p.due or (p.last and p.last<=2.5)
        or (not p.last and p.elapsed>=5) or (p.stalled and p.elapsed>=5)) then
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
local function idle(r,w,t,s)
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
    if r.human and s.fadeUntil and t<=s.fadeUntil and not s.fadeFixed and h.stable>=2
        and not selectionView(c) and get(function() return c:IsWaitingForRespawn() end)==false
        and get(function() return name(c:GetViewTarget()) end)==h.body then
        local cam=get(function() return c.PlayerCameraManager end)
        if valid(cam) and get(function() return cam.bEnableFading end)==true then
            s.fadeFixed=pcall(function() cam:StopCameraFade() end)
            log("Thunderhead round fade cleared="..tostring(s.fadeFixed))
        end
    end
end
local function vacancy(o) return empty(o) or spectator(o) end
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
    if elapsed<15 then return end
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
        if not state.widgets[key] then return end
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
local function inspectSight(s,pc,t)
    if not sightEnabled or t<(s.opticNext or 0) then return end
    s.opticNext=t+1
    local pawn=pc:K2_GetPawn()
    if not valid(pawn) or dead(pawn) or not name(pawn):find("Hunter_PlayerCharacterBP",1,true) then return end
    local seen={}
    local function attempt(source,gun,mesh)
        if not valid(gun) then return false end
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
    if probe("selected",function() return pawn:GetSelectedWeapon() end) then return end
    for _,slot in ipairs({1,4}) do
        if probe("weapon slot "..slot,function() return pawn:GetWeaponInAttachSlot(slot) end) then return end
        if probe("actor slot "..slot,function() return pawn:GetActorInAttachSlot(slot) end) then return end
    end
    if probe("selected slot",function() return pawn:GetSelectedWeapon(0) end) then return end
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

local function tick(i)
    local pc=controller()
    if not valid(pc) then return end
    local w=get(function() return pc:GetWorld() end)
    local gs=get(function() return w.GameState end)
    local gm=get(function() return w.AuthorityGameMode end)
    if not valid(gm) then gm=get(function() return gs.AuthorityGameMode end) end
    if lobbyTick(w,gm,pc,gs) then
        session=nil
        return
    end
    local index=valid(gs) and valid(gm) and localMatch(w,gm,pc)
    if not index then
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
        local ok,err=pcall(inspectSight,s,pc,t)
        if not ok then sightLog(s,"inspectError","inspection failed "..tostring(err):sub(1,200)) end
    end
    if s.thunder and phase=="PreMatchCountdown" then thunderSync(s,w,gs,gm,t,false) end
    if playlist[index].mode==payload and phase=="InProgress" then
        if get(function() return gs:IsMatchBetweenRounds() end)==true then
            if not s.switching then log("Heist between rounds, holding rotation") end
            s.switching=true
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
    if s.played and (phase=="WaitingPostMatch" or phase=="PostMatch" or
        (phase=="InProgress" and get(function() return gs:IsInPostMatchLinger() end)==true)) then
        finish(s,w,gs,pc,t)
        return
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
        if not s.gen or t>=s.gen then s.gen=t+1.95 generate(s,w,gs) end
        spawnWindow(s,w,pc,t)
        return
    end
    if phase~="InProgress" or (not s.thunder and s.count==0 and not s.skip) then return end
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
    if s.sample and t-s.sample<(s.thunder and 0.48 or 1.9) then return end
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
        if podium and t-s.active>=5 then
            local ok,err=pcall(snapshot,s,r)
            if not ok and not s.snapError then s.snapError=true log("snapshot "..tostring(err)) end
        end
        if r.live and r.pos then live[#live+1]=r end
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
    local calls=0
    for _,r in ipairs(rows) do
        if r.live then
            if not r.human and (not s.thunder or t>=(r.h.nextIdle or 0)) then
                r.h.nextIdle=t+1.9
                idle(r,w,t,s)
            end
        elseif calls<2 and restart(r,gm,points,live,t) then calls=calls+1 end
    end
end
log("Loaded v0.25. Offline Mode / continuous play / Heist.")
local i=0
LoopAsync(250,function()
    if queued then return false end
    if skipPolls>0 then
        skipPolls=skipPolls-1
        return false
    end
    queued=true
    local scheduled,why=pcall(function()
        ExecuteInGameThread(function()
            i=i+1
            local ok,err=pcall(tick,i)
            queued=false
            if not ok then log("tick failed "..tostring(err):sub(-150)) end
        end)
    end)
    if not scheduled then
        queued=false
        log("schedule failed "..tostring(why):sub(-120))
    end
    return false
end)
