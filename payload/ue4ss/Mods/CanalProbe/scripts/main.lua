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
local frameCache
local function findController(starting)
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
local function controller(starting)
    if not starting and frameCache and valid(frameCache.pc) then return frameCache.pc end
    local pc=findController(starting)
    if not starting and frameCache then frameCache.pc=pc end
    return pc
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
local function list(class)
    if class=="PlayerState" and frameCache and frameCache.players then return frameCache.players end
    local rows=get(function()return FindAllOf(class)end) or {}
    if frameCache and class=="PlayerState" then frameCache.players=rows end
    return rows
end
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
-- Separate trial. Request capacities at level creation, never resize live
-- team arrays or pass an unverified team index into native functions.
local tri={}
-- Build a single score snapshot for the full board and weapon display.
tri.palette={
    [0]={"BLUE",.025,.18,.85},[1]={"RED",.76,.025,.045},
    [2]={"YELLOW",1,.78,.015},[3]={"GREEN",.02,.51,.13}}
for k=4,11 do tri.palette[k]={"SOLO "..(k+1),.05,.1,.18} end
function tri.snapshot(w,gs,pc,solo,session)
    local function number(v)
        if type(v)=="number" then return v end
        local n=get(function()return v:get()end)
        if type(n)=="number" then return n end
    end
    local function numeric(f) return number(get(f)) end
    local teams={solo=solo}
    for k=0,(solo and 11 or 3) do
        local v=numeric(function()return gs.MatchTeamScoreList[k+1]end)
        if not solo and not v then return end
        teams[k+1]={id=k,score=v,players={}}
    end
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local k=ps:GetTeam()
            if type(k)~="number" or not teams[k+1] then return end
            local label=get(function()return ps:GetPlayerName():ToString()end)
                or get(function()return ps.PlayerNamePrivate:ToString()end) or "Player"
            if not solo and name(ps)==name(pc.PlayerState) then label="YOU  "..label end
            local pts=get(function()return ps.PlayerScore end)
            if type(pts)~="number" then pts=get(function()return ps.Score end) end
            if solo then
                local row=teams[k+1]
                row.mine=name(ps)==name(pc.PlayerState)
                row.prof=field(function()return ps:GetProfession()end)
                local kits=session and session.kits or {}
                if not kits[row.prof] then
                    local body=name(get(function()return ps:GetOwner():K2_GetPawn()end))
                    row.prof=body:match("([%w]+)_PlayerCharacter") or field(function()return ps:GetProfessionOnNextSpawn()end)
                end
                row.icon=kits[row.prof] and kits[row.prof].icon
                row.deaths=numeric(function()return ps.Deaths end)
                row.assists=numeric(function()return ps.Assists end) or numeric(function()return gs.TeamAssistList[k+1]end)
                row.kills=numeric(function()return ps.Kills end)
                row.slotKills=numeric(function()return gs.TeamKillList[k+1]end)
                row.round=numeric(function()return gs.RoundTeamScoreList[k+1]end)
                row.points=numeric(function()return ps.PlayerScore end)
                row.base=numeric(function()return ps.Score end)
            end
            table.insert(teams[k+1].players,{label=label,pts=tonumber(pts) or 0})
        end
    end
    for _,team in ipairs(teams) do
        if #team.players~=(solo and 1 or 3) then return end
        table.sort(team.players,function(a,b)
            if a.pts==b.pts then return a.label<b.label end
            return a.pts>b.pts
        end)
    end
    if solo then
        -- Use a single unit for the entire board, including players with zero kills.
        local first,chosen
        local report={}
        for _,key in ipairs({"kills","slotKills","round","score","points","base"}) do
            local total,complete=0,true
            for _,row in ipairs(teams) do
                if type(row[key])~="number" then complete=false break end
                total=total+math.abs(row[key])
            end
            report[#report+1]=key.."="..(complete and tostring(total) or "?")
            if complete then
                first=first or key
                if total>0 then chosen=chosen or key end
            end
        end
        chosen=chosen or first
        if not chosen then return end
        teams.source=chosen
        teams.points=chosen=="points" or chosen=="base"
        for _,row in ipairs(teams) do row.score=row[chosen] end
        if session then
            local msg="FFA scores source="..chosen.." "..table.concat(report," ")
            if session.scoreReport~=msg then log(msg) session.scoreReport=msg end
        end
    end
    table.sort(teams,function(a,b)
        if a.score==b.score then return a.id<b.id end
        return a.score>b.score
    end)
    return teams
end
function tri.foe(a,b) return tri.palette[a]~=nil and tri.palette[b]~=nil and a~=b end
function tri.kind(id)
    id=id:lower():gsub("_","")
    if id:find("entry") or id:find("row") or id:find("member") or id:find("playercard") then return end
    if id:find("scoreboardmatchprogress") then return "gun" end
    if id:find("score") and (id:find("gun") or id:find("weapon") or id:find("wrist")) then return "gun" end
    if id:find("scoreboard") and not id:find("team") and not id:find("player") then return "board" end
    if id:find("matchscore") or id:find("teamscores") or id:find("scoredisplay") then return "gun" end
end
-- FFA only. Preserve the original map/status header above a single standings panel.
function tri.standings(panel,teams,fresh,make,pin)
    local index=0
    local function cell(class,x,y,r,b)
        local item
        if fresh then
            item=make(class)
            pin(panel,item,x,y,r,b)
        else item=panel:GetChildAt(index) end
        index=index+1
        return item
    end
    local function fill(x,y,r,b,color)
        cell("Border",x,y,r,b):SetBrushColor(color)
    end
    local function text(x,y,r,b,value,left)
        local scale=cell("ScaleBox",x,y,r,b)
        local block
        if fresh then
            block=make("TextBlock")
            scale:SetStretch(2)
            block:SetJustification(left and 0 or 2)
            block:SetColorAndOpacity({SpecifiedColor={R=1,G=.97,B=.93,A=1},ColorUseRule=0})
            scale:SetContent(block)
        else block=scale:GetContent() end
        block:SetText(FText(tostring(value or "-")))
    end
    local gold={R=.94,G=.59,B=.18,A=1}
    local dark={R=.022,G=.014,B=.018,A=1}
    local odd={R=.034,G=.024,B=.029,A=1}
    local highlight={R=.42,G=.225,B=.066,A=1}
    fill(0,0,1,1,dark)
    fill(.004,.006,.996,.012,gold)
    fill(.004,.077,.996,.081,gold)
    fill(.004,.987,.996,.993,gold)
    text(.032,.018,.48,.07,"FREE-FOR-ALL",true)
    local left={.543,.659,.764,.881, .992}
    for i,title in ipairs({"Score","Kills","Deaths","Assists"}) do
        text(left[i],.024,left[i+1]-.006,.069,title)
    end
    for i,t in ipairs(teams) do
        local y=.083+(i-1)*.075
        local a,b=y+.009,y+.066
        fill(.005,y,.995,y+.075,t.mine and highlight or (i%2==1 and odd or dark))
        text(.012,a,.068,b,i)
        local img=cell("Image",.078,y+.002,.126,y+.073)
        local loaded=t.icon and get(function()
            local tex=StaticFindObject(t.icon)
            if not valid(tex) then return false end
            img:SetBrushFromTexture(tex,false)
            return true
        end)
        img:SetVisibility(loaded and 3 or 2)
        text(.078,a,.126,b,loaded and "" or (t.prof or "?"):sub(1,2):upper())
        text(.142,a,.532,b,t.players[1].label,true)
        text(left[1],a,left[2],b,t.points or t.base or t.score)
        text(left[2],a,left[3],b,t.kills or t.slotKills)
        text(left[3],a,left[4],b,t.deaths)
        text(left[4],a,left[5],b,t.assists)
    end
end

function tri.paint(widget,kind,teams,cache)
    local tree=widget.WidgetTree
    local root=tree.RootWidget
    local id=name(widget)
    local function make(c)
        local x=StaticConstructObject(StaticFindObject("/Script/UMG."..c),tree)
        assert(valid(x),c)
        return x
    end
    local function pin(canvas,item,x,y,r,b)
        local slot=canvas:AddChildToCanvas(item)
        slot:SetAnchors({Minimum={X=x,Y=y},Maximum={X=r,Y=b}})
        slot:SetOffsets({Left=0,Top=0,Right=0,Bottom=0})
        return slot
    end
    local gun=kind=="gun"
    local standings=teams.solo and not gun
    local count=gun and 2 or 4
    local key=cache[id]
    local panel=key and get(function()return root:GetChildAt(key.index)end)
    local fresh=not valid(panel) or name(panel)~=key.path
    if fresh then
        panel=make("CanvasPanel")
        panel:SetVisibility(3)
    end
    if standings then tri.standings(panel,teams,fresh,make,pin) end
    for i=1,(standings and 0 or count) do
        local t=teams[i]
        local color=teams.solo and {"",.02,.09,.15} or tri.palette[t.id]
        local label=tostring(t.score)
        if not gun then
            label=color[1].."     "..label
            for _,p in ipairs(t.players) do label=label.."\n"..p.label.."   "..math.floor(p.pts) end
        end
        local border,text
        if fresh then
            border=make("Border")
            local x=((i-1)%2)*.5
            local height=teams.solo and 1/6 or .5
            local y=math.floor((i-1)/2)*height
            pin(panel,border,x+.003,y+.003,x+.497,gun and .997 or y+height-.003)
            local scale=make("ScaleBox")
            text=make("TextBlock")
            scale:SetStretch(2)
            text:SetJustification(gun and 2 or 0)
            scale:SetContent(text)
            border:SetContent(scale)
        else
            border=panel:GetChildAt(i-1)
            text=border:GetContent():GetContent()
        end
        border:SetBrushColor({R=color[2],G=color[3],B=color[4],A=1})
        local ink=(not teams.solo and t.id>=2) and .005 or 1
        text:SetColorAndOpacity({SpecifiedColor={R=ink,G=ink,B=ink,A=1},ColorUseRule=0})
        text:SetText(FText(label))
    end
    if fresh then
        local index=root:GetChildrenCount()
        local class=short(name(root))
        if class=="CanvasPanel" then pin(root,panel,0,standings and .155 or 0,1,1):SetZOrder(999)
        elseif class=="Overlay" then
            local slot=root:AddChildToOverlay(panel)
            slot:SetHorizontalAlignment(0)
            slot:SetVerticalAlignment(0)
        else error("unsupported root "..class) end
        cache[id]={index=index,path=name(panel)}
        log("FFA "..kind.." installed "..id)
    end
    panel:SetVisibility(3)
end
function tri.ui(s,w,gs,pc,t)
    if t<(s.uiTime or 0) then return end
    s.uiTime=t+.5
    s.views=s.views or {}
    s.seen=s.seen or {}
    local teams=s.balanced and tri.snapshot(w,gs,pc,s.ffa,s)
    for _,widget in ipairs(list("UserWidget")) do
        local id=name(widget)
        local cls=short(id)
        if not id:find("Default__",1,true) and same(widget,w) and get(function()return widget:IsVisible()end) then
            local kind=tri.kind(cls)
            if not s.seen[cls] then
                s.seen[cls]=true
                log("FFA widget "..cls.." root="..val(function()return short(name(widget.WidgetTree.RootWidget))end))
            end
            if kind and teams then
                local ok,err=pcall(tri.paint,widget,kind,teams,s.views)
                if not ok and not s.seen[cls.."!"] then
                    s.seen[cls.."!"]=true log("FFA UI "..cls.." "..tostring(err))
                end
            elseif s.views[id] then
                local k=s.views[id]
                pcall(function()
                    local panel=widget.WidgetTree.RootWidget:GetChildAt(k.index)
                    if name(panel)==k.path then panel:SetVisibility(1) end
                end)
            end
        end
    end
end
function tri.pick(previous)
    local pool={}
    for _,v in ipairs(playlist) do
        if eligible(v) and v.mode==modes[3] and (not previous or previous.map~=v.map) then
            pool[#pool+1]={map=v.map,mode=v.mode,ffa=true,label=tri.ffaTitle.." "..v.map,trial=true}
        end
    end
    return assert(pool[draw(#pool)])
end
-- Configure the local match instance only, before native team allocation.
function tri.configure(s,gm,gs,phase)
    if s.configured or not s.ffa or phase~="WaitingToStart" then return end
    if gm.NumBots~=0 or gm.NumPlayers~=1 or gm.MaxTeams~=2 or gm.BotBackfillSize~=6 then return end
    if get(function()return #gs.MatchTeamScoreList end)~=0 or get(function()return #gs.TeamSpawnPoolList end)~=0 then return end
    s.configured=true
    local ok,err=pcall(function()
        local size,n=1,12
        gm.BotBackfillSize=size
        gm.MaxTeams=n
        assert(gm.MaxTeams==n and gm.BotBackfillSize==size,"capacity readback failed")
    end)
    if not ok then
        pcall(function()gm.MaxTeams=2 end)
        pcall(function()gm.BotBackfillSize=6 end)
    end
    log("FFA pre-spawn settings applied="..tostring(ok).." "..tostring(err or ""))
end
function tri.poll(s,w,gm,gs,pc,t,phase)
    tri.configure(s,gm,gs,phase)
    if s.poll and t<s.poll and phase==s.lastPhase then return end
    s.poll=t+1
    s.lastPhase=phase
    local counts={[0]=0,0,0,0}
    if s.ffa then for k=4,11 do counts[k]=0 end end
    local unknown,me=0,false
    for _,p in ipairs(list("PlayerState")) do
        if same(p,w) then
            local k=get(function()return p:GetTeam()end)
            if phase=="PreMatchCountdown" then k=get(function()return p:GetTeamOnNextSpawn()end) or k end
            if counts[k] then counts[k]=counts[k]+1 else unknown=unknown+1 end
            if name(p)==name(pc.PlayerState) then me=true end
        end
    end
    local function length(key)return val(function()return #gs[key]end) end
    local ok=false
    if s.ffa then
        ok=me and unknown==0 and gm.NumPlayers==1 and gm.NumBots==11 and gm.MaxTeams==12 and length("MatchTeamScoreList")=="12" and length("TeamSpawnPoolList")=="12"
        for k=0,11 do ok=ok and counts[k]==1 end
    end
    local report=phase.." MaxTeams="..val(function()return gm.MaxTeams end).." backfill="..val(function()return gm.BotBackfillSize end)
        .." bots="..tostring(gm.NumBots).." roster="..table.concat(counts,"/",0,s.ffa and 11 or 3).." unknown="..unknown
        .." teams="..length("TeamList").." scores="..length("MatchTeamScoreList").." pools="..length("TeamSpawnPoolList")
        .." balanced="..tostring(ok)
    if report~=s.report then log((s.ffa and "FFA " or "FFA ")..report) s.report=report end
    s.balanced=ok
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
        tri.solo=v.ffa
        tri.target=v.trial and v.map or nil
        if not v.trial then remember(v) end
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
    if not s.trial and podium and dt>=5 and not s.shown then
        s.shown=true
        local ok,err=pcall(gallery,s,w,pc)
        if not ok then log("gallery error "..tostring(err):sub(-160)) end
    end
    if not rotate then return end
    if not pending then
        pending={dest=s.trial and tri.pick(playlist[s.index]) or choose(playlist[s.index]),from=s.index,stamp=wall()}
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
    if s.trial then teams[2]={} reserved[2]={} teams[3]={} reserved[3]={} end
    local n,foundMe=0,false
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local team=get(function() return ps:GetTeamOnNextSpawn() end)
            if not teams[team] then team=get(function() return ps:GetTeam() end) end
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
    local required={[0]={},[1]={},[2]={},[3]={}}
    for i,id in ipairs(priority) do
        local k=(first+i-1)%2
        if reserved[k][id] then k=1-k end
        if s.kits[id] then required[k][id]=true end
    end
    for k=0,(s.trial and 3 or 1) do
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
                            active=get(function() return pawn:IsQuickSkillActive(false) end)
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
            and get(function() return p:IsQuickSkillActive(false) end)~=true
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
        if tri.foe(r.team,v.team) and v.pos and v.h.body then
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
    local quick=not h.body:find("ARCL6_PlayerCharacter",1,true) and not h.body:find("Infiltrator_PlayerCharacter",1,true) and readySkill(p,true)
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
    if team~=0 and team~=1 and not (s.trial and tri.palette[team]) then team=get(function() return ps:GetTeamOnNextSpawn() end) end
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
        or name(r.c.PlayerState)~=name(r.ps) or not tri.palette[r.team] then return end
    local h,ps=r.h,r.ps
    local key=name(ps)
    if not s.kits and nextPick(ps)=="Vampire" then s.kits=catalog() end
    if not s.kits then return end
    s.spawnKits=s.spawnKits or {}
    h.pin=s.spawnKits[key] or h.pin
    if s.ffa and h.pin and tri.blocked(h.pin.id) then h.pin=nil s.spawnKits[key]=nil end
    if h.pin and (h.pin.id=="Vampire" or h.pin.key~=key or h.pin.team~=r.team) then h.pin=nil s.spawnKits[key]=nil end
    if r.live and h.body and h.lastSpawn~=h.body then
        local id=field(function()return ps:GetProfession()end)
        local model=id=="VOD" and "Profession8" or id
        if h.body:find(model.."_PlayerCharacter",1,true) then
            if not h.pin and id~="Vampire" and not (s.ffa and tri.blocked(id)) and s.kits[id] then
                local layout=field(function()return ps:GetWeaponLayout()end)
                local skin=field(function()return ps:GetSkin()end)
                if layout:sub(1,#id+1)~=id.."-" or skin:sub(1,#id+1)~=id.."-" then return end
                h.pin={id=id,key=key,layout=layout,skin=skin,team=r.team}
                s.spawnKits[key]=h.pin
            end
            h.lastSpawn=h.body
            h.displayId=id
            if h.pin then log("AI respawn "..r.id.." expected="..h.pin.id.." active="..id.." expectedSkin="..h.pin.skin.." actualSkin="..field(function()return ps:GetSkin()end)) end
        end
    elseif not r.live then h.lastSpawn=nil end
    local pin=h.pin
    if not s.ffa and not pin and nextPick(ps)=="Vampire" then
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
-- Check pending loadouts between tactical scans, including the death window.
function tri.keepSkins(s,w,pc)
    if not s.kits then return end
    s.skinHistory=s.skinHistory or {}
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) and name(ps)~=name(pc.PlayerState) then
            local c=ref(function()return ps:GetOwner()end)
            if c and name(c):find("BotAIController",1,true) and same(c,w) and name(c.PlayerState)==name(ps) then
                local key=name(ps)
                local h=s.skinHistory[key] or {}
                s.skinHistory[key]=h
                local pawn=ref(function()return c:K2_GetPawn()end)
                h.body=pawn and not dead(pawn) and name(pawn) or nil
                local team=get(function()return ps:GetTeam()end)
                if not tri.palette[team] then team=get(function()return ps:GetTeamOnNextSpawn()end) end
                local ok,err=pcall(retainSpecialist,s,{ps=ps,c=c,team=team,id=short(key),h=h,live=h.body~=nil})
                if not ok and not h.warn then log("AI skin restore error "..tostring(err)) h.warn=true end
            end
        end
    end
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
    a,n=array(ui)
    -- Put the extra card immediately left of slot zero. On widget reuse
    -- the first two rows and the last row already carry the same art.
    if rec.slot==0 and n>=3 then
        if rowAt(a,n)~=id or first~=id then
            pcall(function() a[n+1]=FName(id) end)
            a,n=array(ui)
        end
        if a and rowAt(a,n)==id then
            rec.ffa=n-1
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
        local solo=(idx+c.delta)%n==rec.ffa
        local offline=solo or (idx+c.delta)%n==rec.slot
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
            local h=writeText(rec,"title",item.Title,solo and tri.ffaTitle or OFFLINE)
            local d=writeText(rec,"description",item.Description,solo and tri.ffaDesc or DESCRIPTION)
            if c.delta==0 then note(rec,"offline labels","title="..tostring(h).." description="..tostring(d)) end
        elseif c.id==rec.id then
            if displayText(item.Title)==tri.ffaTitle then writeText(rec,"title",item.Title,rec.title) end
            if displayText(item.Description)==tri.ffaDesc then writeText(rec,"description",item.Description,rec.description) end
            if displayText(item.Title)==OFFLINE then writeText(rec,"title",item.Title,rec.title) end
            if displayText(item.Description)==DESCRIPTION then writeText(rec,"description",item.Description,rec.description) end
        end
    end
    rec.open=false
    if idx==rec.slot or idx==rec.ffa then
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
    return rec~=nil and not rec.closed and a~=nil and (rec.slot==idx or rec.ffa==idx) and n==rec.size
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
        if isOffline then state.ffa=ui.CurrentPlaylistIndex==state.widgets[key].ffa state.request=source end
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
        if not (state.shots and state.shots.cameraActive) then state.shots=nil end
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
        tri.solo=nil
        tri.target=nil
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
        state.dest=state.ffa and tri.pick() or chooseJoin(recall())
        state.ffa=nil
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
-- Cosmetic only. No gameplay smoke grenades, damage or sight blockers.
local smoke=(function()
    local api={fog=true}
    local function near(a,b,r)
        return math.abs(a.Z-b.Z)<300 and dist2(a,b)<=r*r
    end
    local function asset(s,t,kind)
        local path=s.smokePaths and s.smokePaths[kind]
        local ps=path and ref(function()return StaticFindObject(path)end)
        if ps then return ps end
        if t<(s.smokeRetry or 0) then return end
        s.smokeRetry=t+20
        local best={blast=0,gun=0}
        s.smokePaths={}
        for _,v in ipairs(list("ParticleSystem")) do
            local id=name(v)
            local n=id:lower():match("%.([^%.]+)$") or ""
            if (n:find("smoke") or n:find("smokey") or n:find("haze")) and not
                (n:find("fire") or n:find("flash") or n:find("spark") or n:find("flame") or n:find("debris")
                or n:find("trail") or n:find("heal") or n:find("poison") or n:find("toxic") or n:find("menu")) then
                local p=id:match("^ParticleSystem (/.+)$")
                local dark=n:find("dark") or n:find("black") or n:find("soot")
                local light=n:find("gun") or n:find("muzzle") or n:find("haze") or n:find("wispy")
                for _,k in ipairs({"blast","gun"}) do
                    local score=2+((n:find("loop") or n:find("ambient")) and 2 or 0)
                    if k=="blast" then score=score+(dark and 6 or light and -1 or 0)
                    else
                        score=score+(light and 6 or dark and -1 or 0)
                        if n:find("soft") or n:find("cloud") or n:find("billow") or n:find("haze") then score=score+10 end
                        if n:find("attached") or n:find("muzzle") then score=score-1 end
                    end
                    if p and score>best[k] then best[k]=score s.smokePaths[k]=p end
                end
            end
        end
        log("Smoke templates blast="..tostring(s.smokePaths.blast).." gun="..tostring(s.smokePaths.gun))
        path=s.smokePaths[kind]
        return path and ref(function()return StaticFindObject(path)end)
    end
    local function resolve(path,w)
        local a=ref(function()return StaticFindObject(path)end)
        if a and same(a,w) then return a end
    end
    local function smooth(x)
        x=math.max(0,math.min(1,x))
        return x*x*(3-2*x)
    end
    -- One batch of curved, soft-edged puffs. UV tiles encode the opacity
    -- envelope so particle parameters need not be exposed by the game.
    local function seed(c,w,t,j)
        local phase=j*2.39996+c.born*.3+t*.07
        local radius=2350*math.sqrt(((j*13)%29)/29)
        local x,y=radius*math.cos(phase),radius*math.sin(phase)
        local hit,clear={},{R=0,G=0,B=0,A=0}
        local ok=get(function()
            return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(w,
                {X=c.X+x,Y=c.Y+y,Z=c.Z+130},{X=c.X+x,Y=c.Y+y,Z=c.Z-450},0,false,{},0,hit,true,clear,clear,0)
        end)
        local floor=ok and hit.ImpactPoint and hit.ImpactPoint.Z-c.Z or -90
        if ok==false then x,y=x*.25,y*.25 end
        c.parts[j]={x=x,y=y,z=floor,born=t,life=7+(j%5)*.55,phase=phase}
    end
    local function animate(c,t,mesh,eye,init)
        local v,idx,uv,n={},{},{},{}
        for j=1,28 do
            local p=c.parts[j]
            local age=t-p.born
            local a=math.max(0,math.min(1,age/p.life))
            local x,y=p.x+95*a,p.y+45*math.sin(p.phase+2*a)
            local dx,dy=eye.X-c.X-x,eye.Y-c.Y-y
            local d=math.max(1,math.sqrt(dx*dx+dy*dy))
            dx,dy=dx/d,dy/d
            local alpha=smooth(age/1.9)*smooth((p.life-age)/3)*smooth((d-155)/390)
            local k=math.floor(15*alpha*(c.density or (7/15))+.5)
            local r=(620+85*math.sin(p.phase))*(1+.25*a)
            local h=r
            local base=#v
            for b=0,12 do
                local angle=b*math.pi/6
                local u=b==0 and 0 or math.cos(angle)
                local z=b==0 and 0 or math.sin(angle)
                local bend=b==0 and r*.23 or 0
                v[#v+1]={X=x-dy*r*u+dx*bend,Y=y+dx*r*u+dy*bend,Z=p.z+h+145*a+h*z}
                n[#n+1]={X=dx,Y=dy,Z=0}
                uv[#uv+1]={X=(k%4+.5+.49*u)/4,Y=(math.floor(k/4)+.5-.49*z)/4}
                if init and b>0 then
                    local next=base+b%12+1
                    for _,i in ipairs({base,base+b,next,base,next,base+b}) do idx[#idx+1]=i end
                end
            end
        end
        if init then mesh:CreateMeshSection(0,v,idx,n,uv,{},{},false)
        else mesh:UpdateMeshSection(0,v,n,uv,{},{}) end
    end
    local function drift(s,w,c,t,eye)
        local mesh=resolve(c.mesh,w)
        if not mesh then
            local actor=assert(resolve(c.path,w),"cloud actor missing")
            mesh=assert(ref(function()return actor:GetComponentByClass(StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent"))end))
        end
        for j,p in ipairs(c.parts) do
            if j<=c.target and t-p.born>=p.life and t-c.last<1.6 then seed(c,w,t,j) end
        end
        -- Count every recent round, independently of the cloud refresh cooldown.
        local rounds=0
        for _,zone in ipairs(s.fireZones or {}) do
            for _,shot in ipairs(zone.shots) do
                if t>=shot.time and t-shot.time<=3 and near(c,shot,2500) then
                    rounds=rounds+shot.n
                end
            end
        end
        local target=math.min(15,7+math.floor(math.max(0,rounds-5)/3))/15
        c.densityTarget=target
        local prev=c.density or (7/15)
        local dt=math.max(0,t-(c.densityAt or c.born))
        local tau=target>prev and .55 or 1.65
        c.density=prev+(target-prev)*(1-math.exp(-dt/tau))
        c.densityAt=t
        c.rounds=rounds
        animate(c,t,mesh,eye or c,false)
    end
    local function expire(c,w)
        if c.kind=="gun" then
            local actor=resolve(c.path,w)
            if actor then pcall(function()actor:K2_DestroyActor()end) end
        end
    end
    local function haze(s,w,t,z)
        local clouds=s.clouds or {}
        s.clouds=clouds
        local count=0
        for _,c in ipairs(clouds) do
            if c.kind=="gun" and c.ends>t then
                count=count+1
                if near(c,z,2500) then
                    local actor=resolve(c.path,w)
                    if actor then
                        c.last=t
                        local target=math.min(28,c.target+4)
                        for j=c.target+1,target do seed(c,w,t+(j-c.target)*.09,j) end
                        c.target=target
                        c.ends=t+11
                        actor:SetLifeSpan(11)
                        return
                    end
                end
            end
        end
        if count>=2 or t<(s.fogRetry or 0) then return end
        local base=StaticFindObject("/Game/VFX/MaterialInstances/MI_FB_DirtHit1_2x4.MI_FB_DirtHit1_2x4")
        assert(valid(base),"haze material unavailable")
        local tex=s.hazeTex and StaticFindObject(s.hazeTex)
        if not valid(tex) then
            local lib=StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
            local dir=get(function()return debug.getinfo(1,"S").source:match("^@(.+[/\\])main%.lua$")end)
            for _,folder in ipairs({dir or "","ue4ss/Mods/CanalProbe/scripts/","Mods/CanalProbe/scripts/"}) do
                tex=ref(function()return lib:ImportFileAsTexture2D(w,FString(folder.."Haze.png"))end)
                if tex then break end
            end
            assert(valid(tex),"Haze.png missing")
            s.hazeTex=name(tex):match("^%S+ (/.+)$")
        end
        local p={X=z.X,Y=z.Y,Z=z.Z}
        local zero={Pitch=0,Yaw=0,Roll=0}
        local actor=w:SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"),p,zero)
        actor:SetLifeSpan(11)
        actor:SetActorEnableCollision(false)
        local tr=StaticFindObject("/Script/Engine.Default__KismetMathLibrary"):MakeTransform(p,zero,{X=1,Y=1,Z=1})
        local mesh=actor:AddComponentByClass(StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent"),true,tr,false)
        mesh:SetMobility(2)
        mesh:SetCollisionEnabled(0)
        mesh:SetCastShadow(false)
        mesh:SetMaterial(0,base)
        local mid=mesh:CreateDynamicMaterialInstance(0,base,FName("None"))
        mid:SetTextureParameterValue(FName("BaseColorAlpha"),tex)
        assert(name(mid:K2_GetTextureParameterValue(FName("BaseColorAlpha")))==name(tex),"haze texture rejected")
        local c={path=assert(name(actor):match("^%S+ (/.+)$")),mesh=assert(name(mesh):match("^%S+ (/.+)$")),
            parts={},target=20,kind="gun",X=p.X,Y=p.Y,Z=p.Z,born=t,last=t,ends=t+11}
        for j=1,28 do
            if j<=20 then seed(c,w,t+(j-1)*.075,j)
            else c.parts[j]={x=0,y=0,z=0,phase=0,life=8,born=math.huge} end
        end
        animate(c,t,mesh,s.eye or c,true)
        clouds[#clouds+1]=c
        if not s.fogLogged then log("Firefight smoke active rounds="..z.total.." threshold=5") s.fogLogged=true end
    end
    local function emit(s,w,t,pos,kind)
        if s.travel or s.switching or s.post or t<(s.smokeFailed or 0) then return end
        local clouds=s.clouds or {}
        s.clouds=clouds
        local blast=kind=="blast"
        local duration=12
        local ps=asset(s,t,kind)
        if not ps then return end
        local cls=ref(function()return StaticFindObject("/Script/Engine.Emitter")end)
        if not cls then return end
        local origin={X=pos.X,Y=pos.Y,Z=pos.Z+(blast and 6 or 32)}
        local actor=ref(function()return w:SpawnActor(cls,origin,{Pitch=0,Yaw=0,Roll=0})end)
        if not actor then return end
        local ok,err=pcall(function()
            actor:SetLifeSpan(duration)
            actor:SetActorEnableCollision(false)
            local comp=assert(ref(function()return actor.ParticleSystemComponent end),"missing particle component")
            local path=assert(name(actor):match("^%S+ (/.+)$"),"invalid emitter")
            local width=blast and .85 or 1.35
            actor:SetActorScale3D({X=width,Y=width,Z=blast and 1.15 or .52})
            pcall(function()actor.bDestroyOnSystemFinish=false end)
            pcall(function()comp.bAutoDestroy=false end)
            comp:SetTemplate(ps)
            local shade=blast and .065 or .39
            local color={R=shade,G=shade,B=shade*(blast and .96 or 1.04),A=blast and .63 or .23}
            for _,k in ipairs({"Color","SmokeColor","Smoke Color","ParticleColor","Tint"}) do
                pcall(function()comp:SetColorParameter(FName(k),color)end)
            end
            pcall(function()comp:SetFloatParameter(FName("Opacity"),color.A)end)
            pcall(function()comp:Activate(true)end)
            clouds[#clouds+1]={path=path,kind=kind,X=pos.X,Y=pos.Y,Z=pos.Z,ends=t+duration,check=t+.65}
            if not s["smoke_"..kind] then log("Smoke active "..kind.." seconds="..duration) s["smoke_"..kind]=true end
        end)
        if not ok then
            pcall(function()actor:K2_DestroyActor()end)
            s.smokeFailed=t+20
            log("Smoke unavailable "..tostring(err):sub(-130))
        end
    end
    function api.blast(s,w,t,p) emit(s,w,t,p,"blast") end
    function api.tick(s,w,t)
        local clouds=s.clouds
        if not clouds or t<(s.nextSmoke or 0) then return end
        s.nextSmoke=t+.12
        local eye=get(function()return controller(false).PlayerCameraManager:GetCameraLocation()end) or s.eye
        for i=#clouds,1,-1 do
            local c=clouds[i]
            if t>=c.ends then expire(c,w) table.remove(clouds,i)
            elseif c.kind=="gun" then
                local ok,err=pcall(drift,s,w,c,t,eye)
                if not ok and not s.fogError then s.fogError=true log("Firefight emitter error "..tostring(err):sub(-150)) end
            elseif c.ends-t<=2 then
                local actor=resolve(c.path,w)
                if actor then
                    local comp=actor.ParticleSystemComponent
                    local level=smooth((c.ends-t)/2)
                    if not c.fading then
                        c.fading=true
                        pcall(function()comp:Deactivate()end)
                    end
                    pcall(function()comp:SetFloatParameter(FName("Opacity"),.63*level)end)
                    local k=math.max(.001,math.sqrt(level))
                    pcall(function()actor:SetActorScale3D({X=.85*k,Y=.85*k,Z=1.15*k})end)
                end
            elseif t>=c.check then
                c.check=t+.65
                local actor=resolve(c.path,w)
                if not actor then table.remove(clouds,i)
                elseif c.ends-t>.25 then
                    local comp=actor.ParticleSystemComponent
                    if valid(comp) and comp:IsActive()==false then comp:Activate(true) end
                end
            end
        end
    end
    function api.record(s,w,t,pos,count)
        if not api.fog then return end
        local zones=s.fireZones or {}
        s.fireZones=zones
        local zone
        for i=#zones,1,-1 do
            local z=zones[i]
            if t-z.last>3 or t<z.last then table.remove(zones,i)
            elseif near(z,pos,800) then zone=z end
        end
        if not zone then
            zone={X=pos.X,Y=pos.Y,Z=pos.Z,shots={},total=0}
            zones[#zones+1]=zone
        end
        local q=zone.shots
        while q[1] and t-q[1].time>3 do zone.total=zone.total-table.remove(q,1).n end
        zone.last=t
        q[#q+1]={time=t,n=count,X=pos.X,Y=pos.Y,Z=pos.Z}
        zone.total=zone.total+count
        for _,k in ipairs({"X","Y","Z"}) do
            local sum=0
            for _,shot in ipairs(q) do sum=sum+shot[k]*shot.n end
            zone[k]=sum/zone.total
        end
        local active=false
        for _,c in ipairs(s.clouds or {}) do
            if c.kind=="gun" and t<c.ends and near(c,zone,2500) then active=true break end
        end
        if (active or zone.total>=5) and t>=(zone.next or 0) then
            zone.next=t+1
            if not (s.travel or s.switching or s.post) then
                local ok,err=pcall(haze,s,w,t,zone)
                if not ok then s.fogRetry=t+10 log("Firefight haze error "..tostring(err):sub(-155)) end
            end
        end
    end
    function api.combat(s,w,t,rows)
        if not api.fog then return end
        for _,r in ipairs(rows) do if r.human then s.eye=r.pos break end end
        api.tick(s,w,t)
        if t<(s.smokeSample or 0) then return end
        s.smokeSample=t+.24
        local last=s.smokeAmmo or {}
        local now={}
        s.smokeAmmo=now
        for _,r in ipairs(rows) do
            local p=ref(function()return r.c:K2_GetPawn()end)
            if p and r.pos then
                local seen={}
                for _,slot in ipairs({1,4,3}) do
                    local gun=ref(function()return p:GetWeaponInAttachSlot(slot)end)
                    local id=gun and name(gun)
                    if id and not seen[id] and not id:lower():find("heal") and get(function()return gun:GetHolstered()end)~=true then
                        seen[id]=true
                        local ammo=get(function()return gun:GetAmmoInClip()end)
                        if type(ammo)~="number" then ammo=get(function()return gun.WeaponAmmoComp:GetCurrentAmmoInClip()end) end
                        if type(ammo)=="number" and ammo>=0 then
                            local old=last[id]
                            now[id]={n=ammo,t=t,pawn=name(p)}
                            if old and t>old.t and t-old.t<=2.75 and old.pawn==name(p) and old.n>ammo and old.n-ammo<=60 then
                                api.record(s,w,t,r.pos,old.n-ammo)
                            end
                        end
                    end
                end
            end
        end
    end
    return api
end)()
local cameraFX=(function()
    local fx={enabled=false}
    fx.bullets=true
    fx.blood=true
    fx.footprints=true
    fx.blasts=true

    fx.impactScale=15/6
    local power={smg=.15,pistol=.24,rifle=.32,machine=.39,cannon=.56,shotgun=.72,
        sniper=.78,launcher=.86,beam=.12,energy=.30,crossbow=.22,bow=0}
    function fx.queue(rec,level)
        if fx.enabled and level>0 then rec.kick=math.max(rec.kick or 0,level) end
    end
    function fx.shot(rec,kind) fx.queue(rec,power[kind] or .26) end
    -- Only alter a private material on a mod-created decal.
    local function craterSkin(state,w,decal,base)
        if state.craterMID then
            local mid=ref(function()return StaticFindObject(state.craterMID)end)
            if mid then decal:SetDecalMaterial(mid) return end
            state.craterMID=nil
        end
        if state.craterTried==name(base) then return end
        state.craterTried=name(base)
        local mid=decal:CreateDynamicMaterialInstance()
        if not valid(mid) then return end
        local keys,seen={},{}
        local function add(key)
            if not key or seen[key] then return end
            seen[key]=true
            local n=key:lower():gsub("[^%w]","")
            if n:find("norm") or n:find("rough") or n:find("metal") or n:find("noise") or n:find("detail") then return end
            local param=FName(key)
            local old=ref(function()return mid:K2_GetTextureParameterValue(param)end)
            if old and not name(old):lower():find("normal") then keys[#keys+1]={param,key} end
        end
        pcall(function()
            base.TextureParameterValues:ForEach(function(_,v)
                local key=v:get().ParameterInfo.Name:ToString()
                if key:lower():find("decal") or key:lower():find("color") or key:lower():find("diffuse")
                    or key:lower():find("albedo") or key:lower():find("opacity") or key:lower():find("texture") then add(key) end
            end)
        end)
        for _,key in ipairs({"DecalTexture","Decal Texture","Decal","BaseColor","Base Color","Diffuse","DiffuseTexture","Albedo","ColorTexture","Texture","Texture2D","OpacityMask","Opacity Texture","ImpactTexture","ScorchTexture","T_Decal","DecalMask"}) do add(key) end
        if #keys==0 then log("Crater fallback: no exposed texture on "..name(base)) return end
        local file="ue4ss/Mods/CanalProbe/scripts/Crater.png"
        local dir=get(function()return debug.getinfo(1,"S").source:match("^@(.+[/\\])main%.lua$")end)
        if dir then file=dir.."Crater.png" end
        local lib=StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
        local tex=lib:ImportFileAsTexture2D(w,FString(file))
        if not valid(tex) then log("Crater fallback: PNG import failed") return end
        local changed=0
        for _,pair in ipairs(keys) do
            mid:SetTextureParameterValue(pair[1],tex)
            if name(mid:K2_GetTextureParameterValue(pair[1]))==name(tex) then changed=changed+1 end
        end
        if changed>0 then
            state.craterMID=name(mid):match("^%S+ (/.+)$")
            log("Crater texture applied slots="..changed.." material="..name(base))
        else log("Crater fallback: texture rejected") end
    end
    -- Each group owns independent physics spheres with lightweight visual children.
    -- Only paths and timestamps survive a game-thread callback.
    local function chipMaterial(s)
        if s.chipMat then
            local m=ref(function()return StaticFindObject(s.chipMat)end)
            if m then return m end
        end
        local best,score,slot=nil,-1,nil
        for _,mat in ipairs(list("MaterialInstanceConstant")) do
            local id=name(mat)
            local n=id:lower():match("%.([^%.]+)$") or ""
            local stone=n:find("rock") or n:find("stone") or n:find("asphalt") or n:find("concrete")
            if (stone or n:find("sand") or n:find("gravel") or n:find("dirt") or n:find("brick") or n:find("cliff"))
                and not (n:find("rocket") or n:find("glass") or n:find("emiss") or id:lower():find("decal")) then
                local key
                pcall(function()
                    mat.TextureParameterValues:ForEach(function(_,v)
                        local k=v:get().ParameterInfo.Name:ToString()
                        local a=k:lower():gsub("[^%w]","")
                        if not key and (a:find("basecolor") or a:find("albedo") or a:find("diffuse") or a=="color" or a=="colormap" or a=="texture")
                            and not (a:find("detail") or a:find("mask") or a:find("normal")) then key=k end
                    end)
                end)
                local dark=n:find("black") or n:find("charcoal") or n:find("dark")
                local rank=(key and 8 or 0)+(stone and 1 or 0)+(dark and 0 or 3)
                if rank>score then score,best,slot=rank,id:match("^%S+ (/.+)$"),key end
                if rank==12 then break end
            end
        end
        s.chipMat,s.chipSlot,s.noRockSlot,s.rockSlot=best,slot,nil,nil
        return best and ref(function()return StaticFindObject(best)end)
    end
    local function chipShape(mesh,r,j)
        local v,i,n,u={},{},{},{}
        local function face(a,b,c)
            local x,y,z=b.X-a.X,b.Y-a.Y,b.Z-a.Z
            local d,e,f=c.X-a.X,c.Y-a.Y,c.Z-a.Z
            local h,k,l=y*f-z*e,z*d-x*f,x*e-y*d
            local len=math.sqrt(h*h+k*k+l*l)
            local first=#v
            for _,p in ipairs({a,b,c}) do
                v[#v+1]=p
                n[#n+1]={X=h/len,Y=k/len,Z=l/len}
                u[#u+1]={X=.5+.13*math.cos(j)+p.X/(4*r),Y=.5+.19*math.sin(j)+p.Y/(4*r)}
            end
            for _,off in ipairs({0,2,1}) do i[#i+1]=first+off end
        end
        local top={X=.23*r,Y=-.17*r,Z=r}
        local low={X=-.1*r,Y=.08*r,Z=-.92*r}
        local upper,lower={},{}
        for b=1,10 do
            local a=b*math.pi*.2
            local radius=r*(1+.17*math.sin(j*3+b*7)+.09*math.cos(b*4+j))
            upper[b]={X=radius*1.2*math.cos(a),Y=radius*.91*math.sin(a),Z=r*(.39+.14*math.sin(b*3+j))}
            lower[b]={X=radius*1.12*math.cos(a+.22),Y=radius*.87*math.sin(a+.22),Z=r*(-.38+.13*math.cos(b*2+j))}
        end
        for b=1,10 do
            local k=b%10+1
            face(top,upper[b],upper[k])
            face(upper[b],lower[b],upper[k])
            face(upper[k],lower[b],lower[k])
            face(low,lower[k],lower[b])
        end
        mesh:CreateMeshSection(0,v,i,n,u,{},{},false)
        assert(mesh:GetNumSections()>0,"empty rock")
    end
    local function textureRock(s,w,mid,shared)
        if s.noRockSlot then return end
        if not s.rockSlot then
            for _,key in ipairs({s.chipSlot or "Base_Color","BaseColor","Base Color","BaseColorTexture","Base Color Texture","Albedo","AlbedoTexture","Diffuse","Diffuse Texture","DiffuseTexture","ColorTexture","Texture","Texture2D"}) do
                local old=ref(function()return mid:K2_GetTextureParameterValue(FName(key))end)
                if old and not name(old):lower():find("normal") then s.rockSlot=key break end
            end
            if not s.rockSlot then s.noRockSlot=true log("Rock texture using mineral tint fallback") return end
        end
        local tex=shared or (s.rockTexture and ref(function()return StaticFindObject(s.rockTexture)end))
        if not tex then
            local dir=get(function()return debug.getinfo(1,"S").source:match("^@(.+[/\\])main%.lua$")end)
            local lib=StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
            local rel="ue4ss/Mods/CanalProbe/scripts/Rock.png"
            local paths={rel,"Mods/CanalProbe/scripts/Rock.png"}
            local root=get(function()return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetProjectDirectory()end)
            if type(root)=="string" then table.insert(paths,1,root.."/Binaries/Win64/"..rel) end
            if dir then table.insert(paths,1,dir.."Rock.png") end
            for _,path in ipairs(paths) do
                tex=ref(function()return lib:ImportFileAsTexture2D(w,FString(path))end)
                if tex then break end
            end
            if not valid(tex) then s.noRockSlot=true log("Rock texture import unavailable") return end
            s.rockTexture=name(tex):match("^%S+ (/.+)$")
        end
        local k=FName(s.rockSlot)
        mid:SetTextureParameterValue(k,tex)
        if name(mid:K2_GetTextureParameterValue(k))==name(tex) then
            if not s.rockBound then log("Rock texture applied "..s.rockSlot) s.rockBound=true end
            return tex
        end
    end
    local function launchChips(s,w,pos,t)
        local groups=s.chipGroups or {}
        s.chipGroups=groups
        local sys=StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local mathlib=StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
        local sphere=StaticFindObject("/Script/Engine.SphereComponent")
        local proc=StaticFindObject("/Script/ProceduralMeshComponent.ProceduralMeshComponent")
        assert(valid(proc) and valid(sphere),"physics components unavailable")
        local hit={}
        local clear={R=0,G=0,B=0,A=0}
        if not sys:LineTraceSingle(w,{X=pos.X,Y=pos.Y,Z=pos.Z+15},{X=pos.X,Y=pos.Y,Z=pos.Z-145},0,false,{},0,hit,true,clear,clear,0) then return end
        if not hit.ImpactNormal or hit.ImpactNormal.Z<.55 then return end
        local p=hit.ImpactPoint
        local mat=assert(chipMaterial(s),"rock material unavailable")
        local zero={Pitch=0,Yaw=0,Roll=0}
        local actor=w:SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"),p,zero)
        assert(valid(actor),"debris actor unavailable")
        local ok,err=pcall(function()
            actor:SetLifeSpan(10)
            local group={born=t,parts={}}
            local none=FName("None")
            local shared
            for j=1,14 do
                local a=j*2.39996+t*3
                local x,y=math.cos(a),math.sin(a)
                local r=4*(.85+1.05*((j*17)%11)/10)
                local location={X=p.X+x*12,Y=p.Y+y*12,Z=p.Z+10+r}
                local tr=mathlib:MakeTransform(location,zero,{X=1,Y=1,Z=1})
                local body=actor:AddComponentByClass(sphere,true,tr,false)
                assert(valid(body),"physics sphere unavailable")
                body:SetMobility(2)
                body:SetSphereRadius(r,false)
                body:SetCollisionObjectType(5)
                body:SetCollisionResponseToAllChannels(0)
                body:SetCollisionResponseToChannel(0,2)
                body:SetCollisionEnabled(2)
                local mesh=actor:AddComponentByClass(proc,true,tr,false)
                assert(valid(mesh),"rock mesh unavailable")
                mesh:SetMobility(2)
                mesh:SetCollisionEnabled(0)
                mesh:SetCastShadow(false)
                assert(mesh:K2_AttachToComponent(body,none,2,2,1,false)~=false,"rock attach")
                chipShape(mesh,r,j)
                mesh:SetMaterial(0,mat)
                local mid=ref(function()return mesh:CreateDynamicMaterialInstance(0,mat,none)end)
                local tinted=false
                if mid then
                    local ok,texture=pcall(textureRock,s,w,mid,shared)
                    if ok and texture then shared=texture tinted=true end
                    local mapped=tinted
                    for _,key in ipairs({"BaseColor","Base Color","Tint","Color","TintColor","Albedo Tint","Color Tint","DiffuseColor","BaseColorTint"}) do
                        local param=FName(key)
                        local color=get(function()return mid:K2_GetVectorParameterValue(param)end)
                        if color and type(color.R)=="number" then
                            local colors={{.33,.30,.27},{.45,.35,.25},{.61,.48,.35}}
                            local c=colors[1+(j%3)]
                            local gain=1.12+.08*(j%3)
                            mid:SetVectorParameterValue(param,mapped and {R=gain,G=gain,B=gain,A=1} or {R=c[1],G=c[2],B=c[3],A=1})
                            tinted=true
                        end
                    end
                    mesh:SetMaterial(0,mid)
                end
                group.parts[j]=assert(name(mesh):match("^%S+ (/.+)$"),"rock path")
                body:SetLinearDamping(.42)
                body:SetAngularDamping(1.8)
                body:SetSimulatePhysics(true)
                body:SetEnableGravity(true)
                local spread=1.5*(68+(j*47)%119)
                body:SetPhysicsLinearVelocity({X=x*spread,Y=y*spread,Z=1.5*(190+(j*67)%235)},false,none)
                body:SetPhysicsAngularVelocityInDegrees({X=y*720,Y=-x*720,Z=350},false,none)
            end
            groups[#groups+1]=group
            if not s.chipLogged then s.chipLogged=true log("Rock fountain active "..s.chipMat) end
        end)
        if not ok then pcall(function()actor:K2_DestroyActor()end) error(err) end
    end
    function fx.fadeChips(s,w,t)
        local groups=s.chipGroups
        if not groups or #groups==0 or t<(s.chipTick or 0) then return end
        s.chipTick=t+.12
        for j=#groups,1,-1 do
            local g=groups[j]
            local age=t-g.born
            if age>=10 or age<0 then table.remove(groups,j)
            elseif age>=8 then
                local k=math.max(.001,(10-age)/2)
                for _,path in ipairs(g.parts) do
                    local mesh=ref(function()return StaticFindObject(path)end)
                    if mesh and same(mesh,w) then
                        mesh:SetRelativeScale3D({X=k,Y=k,Z=k})
                        pcall(function()mesh:SetScalarParameterValueOnMaterials(FName("Opacity"),k)end)
                    end
                end
            end
        end
    end
    local function mark(state,w,pos,t)
        local prev=state.lastMarks or {}
        state.lastMarks=prev
        for i=#prev,1,-1 do
            local h=prev[i]
            if t-h.t>.35 or t<h.t then table.remove(prev,i)
            elseif dist2(h.pos,pos)<45^2 and math.abs(h.pos.Z-pos.Z)<45 then return end
        end
        pcall(smoke.blast,state,w,t,pos)
        local ok,why=pcall(launchChips,state,w,pos,t)
        if not ok and not state.chipsFailed then state.chipsFailed=true log("Rock fountain unavailable "..tostring(why):sub(-150)) end
        local path=state.scorchPath or state.impactPath
        if not path then
            if not state.noScorch then log("Blast decal waiting for impact material") state.noScorch=true end
            return
        end
        local mat=ref(function()return StaticFindObject(path)end)
        if not mat then return end
        local api=StaticFindObject("/Script/Engine.Default__GameplayStatics")
        -- World-owned projection, zero lifespan. No saved actor references.
        local decal=api:SpawnDecalAtLocation(w,mat,{X=85,Y=70,Z=70},
            {X=pos.X,Y=pos.Y,Z=pos.Z-55},{Pitch=-90,Yaw=0,Roll=math.floor(t*137)%360},0)
        if valid(decal) then
            local ok,err=pcall(craterSkin,state,w,decal,mat)
            if not ok then log("Crater fallback "..tostring(err):sub(-140)) end
            prev[#prev+1]={pos=pos,t=t}
            if not state.markSpawned then log("Blast decal placed "..path) state.markSpawned=true end
        elseif not state.markFailed then log("Blast decal spawn returned no component") state.markFailed=true end
    end
    local function mines(state,w,t,pulse)
        if not state or not w or state.travel or state.switching or state.post then return end
        local gs=get(function()return w.GameState end)
        if not gs or get(function()return gs:IsMatchBetweenRounds()end)==true
            or get(function()return gs:IsInPostMatchLinger()end)==true then
            state.mineWatch=nil
            return
        end
        local watch=state.mineWatch
        if not watch or t<watch.time or t-watch.time>.65 then
            watch={time=t,items={},seen={}}
            state.mineWatch=watch
        end
        if t-watch.time<.09 and watch.ready then return end
        watch.time,watch.ready=t,true
        local current={}
        local function visit(actor)
            if not valid(actor) or not same(actor,w) then return end
            local id=name(actor)
            local class=short(id):lower():gsub("[^%w]","")
            local mine=class:find("mine",1,true) or class:find("arcl6",1,true)
                or class:find("proximitybomb",1,true) or class:find("proximitytrap",1,true)
            if not watch.seen[class] then
                log("Deployable "..short(id).." mine="..tostring(mine~=nil))
                watch.seen[class]=true
            end
            if not mine then return end
            local pos=at(actor)
            if not pos then return end
            local prev=watch.items[id]
            current[id]={pos=pos,since=prev and prev.since or t}
        end
        local ok=pcall(function()
            gs.AllPlayerDeployables:ForEach(function(_,item)visit(item:get())end)
        end)
        if not ok then
            if t<(watch.retry or 0) then return end
            watch.retry=t+.3
            current={}
            local success,actors=pcall(function()return FindAllOf("PlayerDeployable")end)
            if not success then return end
            actors=actors or {}
            if type(actors)~="table" then return end
            for _,actor in ipairs(actors) do visit(actor) end
        end
        -- Infer a spent mine only after two consecutive missing samples.
        for id,item in pairs(watch.items) do
            if not current[id] then
                if not item.missing then
                    item.missing=t
                    current[id]=item
                elseif item.missing-item.since>=.16 then
                    log("Mine removed "..short(id))
                    pulse(item.pos,"mine removal")
                end
            end
        end
        watch.items=current
    end
    -- Watch only during a local Salters throw or launcher burst. Do not hook
    -- detonation callbacks or hold live actor references between samples.
    local function salters(state,w,p,t,pulse)
        if not p or state.travel or state.switching or state.post then return end
        local id=name(p)
        if not id:lower():find("salters",1,true) then state.sal=nil return end
        local a=state.sal
        if not a or a.id~=id or t<a.t or t-a.t>.6 then
            a={id=id,items={},next=0}
            state.sal=a
        end
        a.t=t
        local count=get(function()return p:GetCurrentGrenadeCount()end)
        local gun=get(function()return p:GetWeaponInAttachSlot(1)end)
        local clip=name(gun):lower():find("grenadelaunch") and get(function()return gun:GetAmmoInClip()end)
        if (type(count)=="number" and type(a.count)=="number" and count<a.count)
            or (type(clip)=="number" and type(a.clip)=="number" and clip<a.clip and a.clip-clip==1) then
            a.untilTime=t+4
        end
        a.count,a.clip=count,clip
        if not a.untilTime or t>a.untilTime then a.items={} return end
        if t<a.next then return end
        a.next=t+.19
        local current={}
        for _,cls in ipairs({"Grenade","HandGrenadeBase"}) do
            for _,g in ipairs(list(cls)) do
                if same(g,w) and not valid(get(function()return g:GetAttachParentActor()end)) then
                    local key=name(g)
                    local label=short(key):lower()
                    if label:find("gren") and (label:find("salter") or label:find("prof5") or label:find("launcher")
                        or name(get(function()return g:GetInstigator()end))==id) then
                        local pos=at(g)
                        local prev=a.items[key]
                        if pos then
                            local v=get(function()return g:GetVelocity()end)
                            local moving=v and v.X*v.X+v.Y*v.Y+v.Z*v.Z>120^2
                            current[key]={pos=pos,moving=moving or (prev and (prev.moving or dist2(pos,prev.pos)>30^2))}
                        end
                    end
                end
            end
        end
        for key,item in pairs(a.items) do
            if item.moving and not current[key] then
                if item.missing then pulse(item.pos,"Salters grenade fallback")
                else item.missing=true current[key]=item end
            end
        end
        a.items=current
    end
    function fx.blast(rec,p,t,state,w)
        if not fx.blasts and not fx.enabled then return end
        if fx.blasts and state then pcall(fx.fadeChips,state,w,t) end
        local origin=p and at(p)
        local function pulse(pos,source)
            if state and w then
                local last=state.recentBlasts or {}
                state.recentBlasts=last
                for i=#last,1,-1 do
                    local b=last[i]
                    if t<b.time or t-b.time>.72 then table.remove(last,i)
                    elseif (source=="mine removal" or b.source=="mine removal" or source=="Salters grenade fallback" or b.source=="Salters grenade fallback") and source~=b.source
                        and dist2(b.pos,pos)<85^2 and math.abs(b.pos.Z-pos.Z)<100 then return end
                end
                last[#last+1]={time=t,pos=pos,source=source}
                local ok,err=true,nil
                if fx.blasts then ok,err=pcall(mark,state,w,pos,t) end
                if not ok and not state.markFailed then log("Blast decal error "..tostring(err):sub(-160)) state.markFailed=true end
            end
            if not fx.enabled or not origin then return end
            local d=math.sqrt(dist2(pos,origin)+(pos.Z-origin.Z)^2)
            if d>=1600 then return end
            local prev=rec.blast
            if prev and t-prev.t<.23 and dist2(pos,prev.pos)<100^2 and math.abs(pos.Z-prev.pos.Z)<100 then return end
            rec.blast={t=t,pos=pos}
            local level=fx.impactScale*(1-d/1600)
            if t<(rec.nextKick or 0) then
                rec.pendingBlast=math.max(rec.pendingBlast or 0,level)
                rec.blastExpiry=t+.22
            else fx.queue(rec,level) end
            log(("Camera Shake blast %s distance=%.0fcm"):format(source,d))
        end
        if rec.pendingBlast and t>=(rec.nextKick or 0) then
            if t<=rec.blastExpiry then fx.queue(rec,rec.pendingBlast) end
            rec.pendingBlast=nil
        end
        if state and w then pcall(mines,state,w,t,pulse) end
        if state and w then pcall(salters,state,w,p,t,pulse) end
        if (fx.sliding and not (state and state.sal)) or t<(rec.scan or 0) then return end
        rec.scan=t+.25
        local live={}
        for _,ac in ipairs(list("AudioComponent")) do
            if get(function()return ac.bAllowSpatialization==true and ac:IsPlaying()end) then
                local sound=name(get(function()return ac.Sound end)):lower()
                local base=sound:match("%.([^%.]+)$") or sound
                if (((base:find("salter") or base:find("prof5") or base:find("gren_")) and
                    (base:find("blast") or base:find("boom") or base:find("burst") or base:find("rupture")))
                    or base:find("explo") or base:find("detonat") or base:find("grenade.*blast")
                    or ((base:find("mine") or base:find("arcl6") or base:find("prox"))
                        and (base:find("blast") or base:find("boom") or base:find("burst") or base:find("rupture")))
                    or base:find("grenade.*boom") or base:find("_gl_impact"))
                    and not base:find("loop") and not base:find("roll") and (not w or same(ac,w)) then
                    local key=name(ac)..sound
                    local pos=get(function()
                        local v=ac:K2_GetComponentLocation()
                        return {X=v.X,Y=v.Y,Z=v.Z}
                    end)
                    local old=rec.live and rec.live[key]
                    live[key]=pos
                    if pos and (not old or dist2(old,pos)>80^2 or math.abs(old.Z-pos.Z)>80) then
                        pulse(pos,base)
                    end
                end
            end
        end
        rec.live=live
    end
    local function start(manager,scale)
        -- Legacy UE4 oscillators are initialized from the class at StartShake.
        -- Scope the template edits to one synchronous game-thread call.
        local cls,template
        for _,entry in ipairs({{"/Script/GameplayCameras.","MatineeCameraShake"},{"/Script/Engine.","CameraShake"}}) do
            cls=ref(function()return StaticFindObject(entry[1]..entry[2])end)
            template=cls and ref(function()return StaticFindObject(entry[1].."Default__"..entry[2])end)
            if template and type(get(function()return template.OscillationDuration end))=="number" then break end
            template=nil
        end
        assert(template,"No legacy shake template")
        local undo={}
        local function field(o,k,v)
            local old=o[k]
            assert(type(old)=="number",k)
            undo[#undo+1]=function()o[k]=old end
            o[k]=v
        end
        local function configure(o,set)
            set(o,"OscillationDuration",.145)
            set(o,"OscillationBlendInTime",.008)
            set(o,"OscillationBlendOutTime",.115)
            for _,axis in ipairs({"X","Z"}) do
                local osc=o.LocOscillation[axis]
                set(osc,"Amplitude",axis=="X" and -10.8 or 5.7)
                set(osc,"Frequency",axis=="X" and 49 or 65)
                set(osc,"InitialOffset",1)
            end
        end
        local ok,result=pcall(function()
            configure(template,field)
            return manager:StartCameraShake(cls,scale,0,{Pitch=0,Yaw=0,Roll=0})
        end)
        for i=#undo,1,-1 do undo[i]() end
        assert(ok and valid(result) and name(result)~=name(template),tostring(result))
        -- Pooled instances can retain their previous settings.
        configure(result,function(o,k,v)o[k]=v end)
        if type(get(function()return result.OscillatorTimeRemaining end))=="number" then
            result.OscillatorTimeRemaining=.145
        end
        return ("position X=%.2f Z=%.2f scale=%.2f remaining=%s"):format(
            result.LocOscillation.X.Amplitude,result.LocOscillation.Z.Amplitude,scale,
            tostring(get(function()return result.OscillatorTimeRemaining end) or "unknown"))
    end
    function fx.flush(rec,pc,t)
        local level=rec.kick
        rec.kick=nil
        if not fx.enabled or not level or t<(rec.nextKick or 0) then return end
        rec.nextKick=t+.15
        local ok,err=pcall(start,pc.PlayerCameraManager,math.min(fx.impactScale,level))
        if not ok then rec.nextKick=t+5 end
        if rec.shakeOK~=ok then
            log("Camera Shake Effects "..(ok and ("live "..err) or tostring(err):sub(-140)))
            rec.shakeOK=ok
        end
    end
    return fx
end)()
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
        for _,key in ipairs({"RevivalShotL","RevivalShotR","RevivalHeal1","RevivalHeal2"}) do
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
    -- Each cycle visits every motor once, four per panel per 50 ms pulse.
    local function tingle(rec,t,lib)
        if rec.noVest or rec.testIndex or t<(rec.blockUntil or 0) then return end
        local phase=rec.healPhase or 0
        if phase==0 then
            rec.order={}
            for side=1,2 do
                local a={}
                for i=1,20 do
                    local j=math.random(i)
                    if j~=i then a[i]=a[j] end
                    a[j]=i
                end
                rec.order[side]=a
            end
        end
        lib=lib or ref(function()return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary")end)
        if not valid(lib) then return end
        for side=1,2 do
            local bytes={}
            for i=1,20 do bytes[i]=0 end
            for i=1,4 do bytes[rec.order[side][phase*4+i]]=math.random(18,34) end
            lib:SubmitBytes(FString("RevivalHeal"..side),200+side,bytes,50)
        end
        rec.healPhase=(phase+1)%5
        rec.healNext=t+.045
        if not rec.healLogged then log("bHaptics healing tingle active") rec.healLogged=true end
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
        if not prev or t<=prev.at or t-prev.at>.65 then
            rec.healUntil,rec.healPhase=nil,0
            return
        end
        local delta=num(hp) and num(prev.hp) and hp-prev.hp or 0
        local armorLoss=num(armor) and num(prev.armor) and math.max(0,prev.armor-armor) or 0
        local fresh=num(stamp) and stamp>0 and (not num(prev.time) or stamp>prev.time)
        local amount=get(function()return data.DamageAmount end)
        local hpLoss=math.max(0,-delta)
        if hpLoss>0 and not fresh then
            local cap=get(function()return p:GetMaxHealth()end)
            if not num(cap) then cap=get(function()return p.MaxHealth end) end
            -- Discard the bonus portion, including the final tick back to base.
            if num(cap) and cap>0 then
                hpLoss=math.max(0,math.min(prev.hp,cap)-hp)
            elseif num(stamp) then hpLoss=0 end
        end
        local loss=hpLoss+armorLoss
        if fresh and num(amount) and amount>0 then loss=math.max(loss,amount) end
        if loss<=.01 then
            if rec.noVest or delta<0 then
                rec.healUntil,rec.healPhase=nil,0
                return
            end
            if delta>.01 then rec.healUntil=t+.28 end
            if rec.healUntil and t<=rec.healUntil and t>=(rec.healNext or 0) then
                if delta>.01 or (rec.healPhase or 0)>0 then tingle(rec,t,lib) end
            end
            return
        end
        rec.healUntil,rec.healPhase=nil,0
        cameraFX.queue(rec,cameraFX.impactScale*math.min(.92,.22+loss*.009))
        if rec.noVest then return end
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
    if shot and cameraFX.enabled and t>=(h.visualNext or 0) then
        cameraFX.shot(rec,h.kind)
        h.visualNext=t+p[2]
    end
    if rec.noVest or recoilScale<=0 then return end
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
    pcall(smoke.tick,s,w,t)
    if smoke.fog and s.lobbyWorld and t>=(s.smokeSample or 0) then
        local pos=at(get(function()return pc:K2_GetPawn()end))
        if pos then pcall(smoke.combat,s,w,t,{{c=pc,pos=pos}}) end
    end
    if cameraFX.blasts and not cameraFX.enabled then
        s.decalScan=s.decalScan or {}
        pcall(cameraFX.blast,s.decalScan,ref(function()return pc:K2_GetPawn()end),t,s,w)
    end
    if t<(s.vestCheck or 0) and not s.vestReady and not cameraFX.enabled then return end
    local lib
    if t>=(s.vestCheck or 0) then
        lib=get(function() return StaticFindObject("/Script/HapticsManager.Default__BhapticsRequestLibrary") end)
        s.vestCheck=t+2
        local connected=valid(lib) and get(function() return lib:IsDeviceConnected(201) end)==true or false
        if connected~=s.vestReady then log("bHaptics "..(s.lobbyWorld and "lobby" or "match").." vest="..tostring(connected)) end
        s.vestReady=connected
    end
    if not s.vestReady and not cameraFX.enabled then s.shots=nil return end
    if s.vestReady and not s.lobbyWorld and not s.rearmed then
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
    s.shots.cameraActive=cameraFX.enabled
    s.shots.noVest=not s.vestReady
    local ok,err=pcall(impact.poll,s.shots,pawn,pc,t,lib)
    if not ok and not s.impactError then log("bHaptics impact error "..tostring(err):sub(-120)) s.impactError=true end
    if recoilScale>0 or cameraFX.enabled then heldShots(s.shots,pawn,t,lib) end
    if cameraFX.enabled then
        pcall(cameraFX.blast,s.shots,pawn,t,s,w)
        cameraFX.flush(s.shots,pc,t)
    end
end

-- All teams use the same policy. Keep engine objects local to one poll.
local useBotSecondaries=true
local chiSupport=true
local teamWeapons=(function()
    local api={harderBots=true}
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
                    local class
                    if method=="ServerThrowAbsorbable" and kind:find("ObjectProperty") then
                        class=get(function()return prop:GetPropertyClass():GetFName():ToString()end)
                    end
                    params[#params+1]={n,(kind:gsub("^F(%u%w*Property)$","%1")),class}
                end
            end)
        end)
        if not ok then
            log("AI weapon API unavailable "..key)
            signatures[key]=false
            return false
        end
        local labels={}
        for _,v in ipairs(params) do labels[#labels+1]=v[1].."/"..v[2]..(v[3] and "/"..v[3] or "") end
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
            if tri.foe(r.team,v.team) then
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
    -- Target the active wrist in mesh space, independent of controller reach limits.
    local function extendArm(p,j,f)
        local mesh=p.Mesh
        local anim=ref(function()return mesh:GetAnimInstance()end)
        if not anim or not name(anim):find("VOD",1,true) then return end
        if j.rig and j.rig~=name(anim) then j.savedArm=nil end
        j.rig=name(anim)
        if f<=0 then
            for k,v in pairs(j.savedArm or {}) do
                pcall(function()
                    if type(v)=="table" then
                        local t=anim[k].Translation
                        t.X,t.Y,t.Z=v.X,v.Y,v.Z
                    else anim[k]=v end
                end)
            end
            j.savedArm=nil
            return
        end
        if not j.point then return end
        local side=j.strokeArm=="MeleeLHSkill" and "Left" or "Right"
        local saved=j.savedArm or {}
        j.savedArm=saved
        local function drive(k,value)
            local old=get(function()return anim[k]end)
            if type(old)~="number" then return end
            saved[k]=saved[k] or old
            pcall(function()anim[k]=value(saved[k])end)
        end
        local reach=math.min(600,distance(at(p),j.point))
        drive("MaximumArmReach",function(v)return math.max(v,650)end)
        drive("MaximumArmStretch",function(v)return math.max(v,v<=10 and 10 or 600)end)
        drive(side.."HandMeleeLength",function(v)return v+(reach-v)*f end)
        drive(side.."UpperArmStretch",function(v)
            local extra=math.max(0,reach-75)
            return v+f*(math.abs(v)<=2 and extra/75 or extra*.5)
        end)
        local function localPoint(origin,rotation)
            local x,y,z=j.point.X-origin.X,j.point.Y-origin.Y,j.point.Z-origin.Z
            local yaw=math.rad(rotation.Yaw)
            local pitch=math.rad(rotation.Pitch or 0)
            local roll=math.rad(rotation.Roll or 0)
            x,y=x*math.cos(yaw)+y*math.sin(yaw),y*math.cos(yaw)-x*math.sin(yaw)
            x,z=x*math.cos(pitch)+z*math.sin(pitch),z*math.cos(pitch)-x*math.sin(pitch)
            return x,y*math.cos(roll)-z*math.sin(roll),z*math.cos(roll)+y*math.sin(roll)
        end
        for _,suffix in ipairs({"WristToMeshTransform","ControllerToMeshTransform","MeleeToMeshTransform","ControllerToActorTransform","MeleeToActorTransform"}) do
            local key=side..suffix
            pcall(function()
                local t=anim[key].Translation
                local x,y,z
                if suffix:find("ToMesh",1,true) then
                    x,y,z=localPoint(mesh:K2_GetComponentLocation(),mesh:K2_GetComponentRotation())
                else x,y,z=localPoint(at(p),p:K2_GetActorRotation()) end
                saved[key]=saved[key] or {X=t.X,Y=t.Y,Z=t.Z}
                local a=saved[key]
                t.X,t.Y,t.Z=a.X+(x-a.X)*f,a.Y+(y-a.Y)*f,a.Z+(z-a.Z)*f
            end)
        end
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
    local function guard(p,arm,running,swing,job,point)
        local head=get(function()return p.TrackedHeadLocation end)
        if not head or not get(function()return head.X+head.Y+head.Z end) then return false end
        local yaw=math.rad(get(function()return p.TrackedHeadOrientation.Yaw end) or 0)
        local x,y=math.cos(yaw),math.sin(yaw)
        local a,b=get(function()return p.TrackedController1Location end),get(function()return p.TrackedController2Location end)
        if not a or not b then return false end
        local leftFirst=get(function()return (a.Y-b.Y)*x-(a.X-b.X)*y<=0 end)
        if leftFirst==nil then return false end
        if job then
            if job.leftController==nil then job.leftController=leftFirst end
            leftFirst=job.leftController
        end
        for i=1,2 do
            local left=(i==1)==leftFirst
            local hit=arm==(left and "MeleeLHSkill" or "MeleeRHSkill")
            local f=hit and (swing or 1) or 0
            local side=(left and -1 or 1)*(28-15*f)
            local reach=running and 18 or 27+62*f
            local v={X=head.X+x*reach-y*side,Y=head.Y+y*reach+x*side,Z=head.Z-(running and 52 or 35-22*f)}
            if hit and point and f>0 then
                local a=at(p)
                local eye=get(function()return p:GetHeadLocation()end)
                if not get(function()return dist2(eye,a)<150^2 and math.abs(eye.Z-a.Z)<170 end) then
                    eye={X=a.X,Y=a.Y,Z=a.Z+55}
                end
                local heading=get(function()return p:K2_GetActorRotation().Yaw end)
                local angle=heading and yaw-math.rad(heading) or 0
                local dx,dy=point.X-eye.X,point.Y-eye.Y
                local tx=head.X+dx*math.cos(angle)-dy*math.sin(angle)
                local ty=head.Y+dx*math.sin(angle)+dy*math.cos(angle)
                local tz=head.Z+point.Z-eye.Z
                local sign=left and -28 or 28
                local ox,oy=head.X+x*27-y*sign,head.Y+y*27+x*sign
                v={X=ox+(tx-ox)*f,Y=oy+(ty-oy)*f,Z=head.Z-35+(tz-head.Z+35)*f}
            end
            p["TrackedController"..i.."Location"]=v
            pcall(function()p["TargetTrackedController"..i.."Location"]=v end)
        end
        return true
    end
    local function sprint(p,m,want)
        local moving=get(function()return p.CharacterMovement end)
        local limit=get(function()return moving.MaxWalkSpeed end)
        local active=get(function()return p.bSprinting end)
        if want and active==false and get(function()return p:CanSprint()end)==true then
            p.bSprinting=true
            pcall(function()p:OnRep_Sprinting()end)
            if not m.run then log("AI sprint start "..m.id) end
            m.run=true
        end
        if want and get(function()return p.bSprinting end)==true then
            -- Keep native pathfinding and collision. Lift only a walking-speed cap.
            limit=get(function()return moving.MaxWalkSpeed end)
            if type(limit)=="number" and limit>=250 and limit<650 and
                get(function()return p.bIsCrouched end)~=true then
                local boosted=math.min(650,limit*1.55)
                if not m.speedCap or limit~=m.speedCap then
                    if pcall(function()moving.MaxWalkSpeed=boosted end) then
                        m.walkLimit,m.speedCap=limit,moving.MaxWalkSpeed
                    end
                end
            end
            return
        end
        if m.speedCap and limit==m.speedCap then
            pcall(function()moving.MaxWalkSpeed=m.walkLimit end)
        end
        m.walkLimit,m.speedCap=nil,nil
        if not want and m.run then
            if active==true then
                p.bSprinting=false
                pcall(function()p:OnRep_Sprinting()end)
            end
            m.run=nil
            log("AI sprint stop "..m.id)
        end
    end
    -- AI VOD only. Distances are in Unreal centimeters.
    local vodReach=600
    local vodSpace=85
    local function inPunchLine(a,b,j)
        if not j.origin or not j.aim then return false end
        local dx,dy=j.aim.X-j.origin.X,j.aim.Y-j.origin.Y
        local x,y=b.X-a.X,b.Y-a.Y
        local len=math.sqrt(dx*dx+dy*dy)
        if len<1 then return true end
        -- A target that sidesteps the original swing can still dodge it.
        return dx*x+dy*y>=0 and math.abs(dx*y-dy*x)<=120*len
    end
    -- Target the torso, then retract from the world position reached at contact.
    local function strikePose(p,target,j,t)
        if not j.stroke or not j.strokeArm then return end
        local age=math.max(0,t-j.stroke)
        local u=math.max(0,math.min(1,age<.15 and age/.15 or (.36-age)/.11))
        local f=u*u*(3-2*u)
        local b=at(target)
        if b and not j.impact then
            local half=get(function()return target.CapsuleComponent:GetScaledCapsuleHalfHeight()end) or 95
            j.point={X=b.X,Y=b.Y,Z=b.Z+math.min(40,half*.34)}
            if age>=.15 then j.impact=true end
        end
        pcall(extendArm,p,j,f)
        if f==1 and not j.armReport then
            local fields={}
            for key in pairs(j.savedArm or {}) do fields[#fields+1]=key end
            log("AI VOD arm "..tostring(j.id).." rig="..tostring(j.rig).." fields="..table.concat(fields,","))
            j.armReport=true
        end
        guard(p,j.strokeArm,false,f,j,j.point)
    end
    local function bodyTick(s,k,m,ps,byName,t,flush)
        local c=ps and ref(function()return ps:GetOwner()end)
        local p=c and name(c)==m.controller and name(c.PlayerState)==k and botBody(c,m.body)
        if not p then s.brawlers[k]=nil return end
        local job=s.weaponJobs and s.weaponJobs[k]
        local off=flush or t>m.untilTime or get(function()return ps:GetTeam()end)~=m.team
            or get(function()return ps.bDoingObjective end)==true or (s.held and s.held[k])
        local foe=m.seek and byName[m.seek]
        local other=foe and tri.foe(m.team,get(function()return foe:GetTeam()end)) and ref(function()return foe:GetOwner()end)
        local target=other and botBody(other,m.foe)
        local a,b=at(p),target and at(target)
        local run=not off and (not job or job.vod) and a and b and (distance(a,b)>vodReach or not los(c,target)) and
            get(function()return p:IsPreviewingDeploySkillLocation()end)~=true
        if a and b and not job and distance(a,b)<=vodReach and los(c,target) then
            pcall(function()c:StopMovement()end)
        end
        sprint(p,m,run)
        if off then s.brawlers[k]=nil return end
        local ok,res
        if job and job.stroke and target and b and a and distance(a,b)<=vodReach and not off then
            ok,res=pcall(strikePose,p,target,job,t)
        else
            if job and job.savedArm then pcall(extendArm,p,job,0) end
            ok,res=pcall(guard,p,nil,m.run,0)
        end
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
        if m.step then
            local origin={}
            if not nav:K2_ProjectPointToNavigation(w,foot,origin,nil,nil,{X=35,Y=35,Z=85}) then return end
            foot=origin.ProjectedLocation or origin
            ahead.Z=foot.Z
        end
        if not nav:K2_ProjectPointToNavigation(w,ahead,out,nil,nil,{X=20,Y=20,Z=48}) then return end
        local q=out.ProjectedLocation or out
        if math.abs(q.Z-foot.Z)>32 or dist2(q,ahead)>18^2 then return end
        if nav:NavigationRaycast(w,foot,q,{},nil,c)~=false then return end
        if m.step then
            local hit={}
            p:K2_AddActorWorldOffset({X=x*m.step,Y=y*m.step,Z=math.max(0,q.Z-foot.Z)*m.step/45},true,hit,false)
            return not hit.bBlockingHit
        end
        if m.botSlide then
            local v=get(function()return p:GetVelocity()end)
            local normal=v and math.max(0,v.X*x+v.Y*y) or 0
            local left=math.max(0,speed-normal)*dt
            if not m.origin then left=math.min(22,left) end
            while left>0.01 do
                local n=math.min(22,left)
                local hit={}
                p:K2_AddActorWorldOffset({X=n*x,Y=n*y,Z=math.max(0,q.Z-foot.Z)*n/45},true,hit,false)
                if hit.bBlockingHit then return false end
                left=left-n
                if not m.origin then break end
                if left>0.01 then
                    local pos=at(p)
                    if not pos or dist2(a,pos)<1 then break end
                    a=pos
                    ahead={X=a.X+x*45,Y=a.Y+y*45,Z=q.Z}
                    local nextOut={}
                    if not nav:K2_ProjectPointToNavigation(w,ahead,nextOut,nil,nil,{X=20,Y=20,Z=48}) then return false end
                    foot,q=q,nextOut.ProjectedLocation or nextOut
                    if math.abs(q.Z-foot.Z)>32 or dist2(q,ahead)>18^2 or nav:NavigationRaycast(w,foot,q,{},nil,c)~=false then return false end
                end
            end
            return true
        end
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
    function api.jumpSpeed(m)
        -- Add 75 cm to the v0.78 ballistic apex without altering gravity.
        local g=get(function()return m:GetGravityZ()end)
        if type(g)~="number" or not (g<0) then
            local scale=get(function()return m.GravityScale end)
            g=-980*(type(scale)=="number" and scale>0 and scale or 1)
        end
        return math.sqrt(360^2*1.5+2*math.abs(g)*75)
    end
    function api.grounded(p)
        local m=p.CharacterMovement
        local on=get(function()return m:IsMovingOnGround()end)
        if on~=nil then return on==true end
        return m and (m.MovementMode==1 or m.MovementMode==2)
    end
    function api.busy(s,k,ps)
        local job=s.weaponJobs and s.weaponJobs[k]
        return (s.dashes and s.dashes[k]) or ps.bDoingObjective==true or (job and (job.vod or job.heal)) or (s.held and s.held[k])
    end
    function api.evade(s,r,live,t)
        if not api.harderBots then return end
        if r.human or not r.live or r.h.stable<1 or not r.pos or not s.active or t-s.active<.25
            or not name(r.c):find("BotAIController",1,true) then return end
        local k=name(r.ps)
        if api.busy(s,k,r.ps) or (s.evasion and s.evasion[k]) then return end
        local p=botBody(r.c,r.h.body)
        if not p or not api.grounded(p) or p.bManualCrouch==true or p.bIsCrouched==true then return end
        local v=get(function()return p:GetVelocity()end)
        local speed=v and math.sqrt(v.X*v.X+v.Y*v.Y) or 0
        local h=r.h
        if h.slideBody~=h.body then
            h.slideBody,h.routeSlideAt=h.body,t+.15+draw(100)/100
        end
        local running=speed>=300
        local due=t>=h.routeSlideAt
        if not due and (running or t<(h.dodgeAt or 0)) then return end
        local best=3000^2
        local threat
        local closing=false
        for _,other in ipairs(live) do
            if other.pos and tri.foe(r.team,other.team) then
                local d=dist2(other.pos,r.pos)
                if d<best then
                    local target=botBody(other.c,other.h.body)
                    if target and los(r.c,target) then
                        best,threat=d,other.pos
                        closing=running and (v.X*(other.pos.X-r.pos.X)+v.Y*(other.pos.Y-r.pos.Y))>.55*speed*math.sqrt(d)
                    end
                end
            end
        end
        local route=due and running and (best>=1800^2 or (best>=700^2 and closing))
        local vod=h.body:find("Profession8_PlayerCharacter",1,true) or h.body:find("VOD_PlayerCharacter",1,true)
        if not route and (not due or t-s.active<3 or t<(h.dodgeAt or 0) or vod or not threat or best<250^2) then return end
        local choice=route and 5 or draw(8)
        if not route then h.dodgeAt=t+1.55+draw(65)/100 end
        if choice==1 then
            p:LaunchCharacter({X=0,Y=0,Z=api.jumpSpeed(p.CharacterMovement)},false,true)
            log("AI jump "..r.id)
            return
        end
        local slide=due and choice>=3 and (route or threat~=nil)
        if slide then h.routeSlideAt=t+(route and 2.4+draw(90)/100 or 1.65+draw(60)/100) end
        local j={body=r.h.body,controller=name(r.c),start=t,expires=t+(slide and 1.0 or .55+draw(6)/10)}
        if slide then
            j.botSlide,j.origin,j.id,j.route=true,at(p),r.id,route
            if route then
                j.x,j.y,j.speed=v.X/speed,v.Y/speed,math.max(580,math.min(650,speed))
            else
                local d=math.sqrt(best)
                local dx,dy=(threat.X-r.pos.X)/d,(threat.Y-r.pos.Y)/d
                local side=draw(2)==1 and -1 or 1
                if side==h.slideSide and draw(4)>1 then side=-side end
                h.slideSide=side
                local forward=d<600 and -.45 or (draw(3)-1)*.22
                local scale=math.sqrt(1+forward*forward)
                j.x,j.y,j.speed=(-side*dy+forward*dx)/scale,(side*dx+forward*dy)/scale,410
                j.combat=true
            end
            j.previous=j.origin
            j.extra=0
        end
        s.evasion=s.evasion or {}
        p:SetManualCrouching(true)
        if slide then pcall(function()p:Crouch(false)end) end
        s.evasion[k]=j
        log("AI "..(slide and "slide " or "crouch ")..r.id)
    end
    -- Lightweight pass between roster samples. Do not update respawn history.
    function api.travelCheck(s,w,t)
        if not s.history or t<(s.nextTravelCheck or 0) then return end
        s.nextTravelCheck=t+.22
        local live={}
        for _,ps in ipairs(list("PlayerState")) do
            if same(ps,w) then
                local c=ref(function()return ps:GetOwner()end)
                local h=c and s.history[name(c)]
                if h and h.body and name(c.PlayerState)==name(ps) then
                    local p=botBody(c,h.body)
                    local a=p and not dead(p) and at(p)
                    local team=ps:GetTeam()
                    if a and (team==0 or team==1) then
                        live[#live+1]={h=h,c=c,ps=ps,id=h.id,pos=a,live=true,team=team,human=not name(c):find("BotAIController",1,true)}
                    end
                end
            end
        end
        -- Match roster refreshes are 1.9s apart. Reuse the live movement pass.
        if #live>0 then
            local ok,err=pcall(smoke.combat,s,w,t,live)
            if not ok and not s.smokePollError then
                s.smokePollError=true log("Firefight sampling error "..tostring(err):sub(-150))
            end
        end
        for _,r in ipairs(live) do
            if not r.human then
                api.tryDash(s,r,live,t)
                api.evade(s,r,live,t)
            end
        end
    end
    function api.evasionTick(s,w,t,players,flush)
        for k,j in pairs(s.evasion or {}) do
            local ps=players[k]
            local c=ps and get(function()return ps:GetOwner()end)
            local p=c and name(c)==j.controller and botBody(c,j.body)
            if not p or flush or t>=j.expires or api.busy(s,k,ps) or not api.grounded(p) then
                if p then
                    pcall(function()p:SetManualCrouching(false)end)
                    if j.botSlide then pcall(function()p:UnCrouch(false)end) end
                    local a=at(p)
                    if j.origin and a then log("AI slide end "..j.id.." cm="..math.floor(math.sqrt(dist2(a,j.origin))).." addedCm="..math.floor(j.extra or 0).." route="..tostring(j.route==true).." reason="..(j.stop or (t>=j.expires and "complete" or "interrupted"))) end
                end
                s.evasion[k]=nil
            elseif j.x then
                local age=t-j.start
                local dt=math.max(0,math.min(.06,t-(j.last or j.start)))
                j.last=t
                local pos=at(p)
                if pos and dt>0 then
                    local prev=j.previous or j.origin
                    local moved=(pos.X-prev.X)*j.x+(pos.Y-prev.Y)*j.y
                    local v=get(function()return p:GetVelocity()end)
                    local turn=v and v.X*v.X+v.Y*v.Y>200^2 and v.X*j.x+v.Y*j.y<.45*math.sqrt(v.X*v.X+v.Y*v.Y)
                    if (not j.combat and (turn or moved< -10)) or moved>130 then
                        j.stop="turn" j.expires=t
                    else
                        local sec=math.max(0,age-dt*.5)
                        local burst=math.max(0,math.min(1,(.21-sec)/.105))
                        local target=j.speed*(1+3*burst)*(1-.76*math.max(0,(sec-.16)/.84))
                        local left=math.max(0,target*dt-math.max(0,moved))
                        while left>.05 do
                            j.step=math.min(22,left)
                            local ok,clear=pcall(stride,w,c,p,pos,j.x*100,j.y*100,0,dt,j,t)
                            local after=at(p)
                            local gain=after and (after.X-pos.X)*j.x+(after.Y-pos.Y)*j.y or 0
                            j.extra=(j.extra or 0)+math.max(0,gain)
                            if not ok or not clear or gain<.05 then
                                j.stop=ok and "blocked" or "sweep error" j.expires=t break
                            end
                            pos=after
                            left=left-gain
                        end
                        j.previous=pos
                    end
                end
            end
        end
    end
    function api.duels(s,live,t)
        if not api.harderBots then s.duels=nil return end
        local nextGroup={}
        for _,r in ipairs(live) do
            local body=r.h.body
            if not r.human and r.live and r.h.stable>=2 and (r.team==0 or r.team==1 or (s.ffa and tri.palette[r.team]))
                and name(r.c):find("BotAIController",1,true) and body
                and not body:find("Profession8_PlayerCharacter",1,true) and not body:find("VOD_PlayerCharacter",1,true) then
                local foe=enemy(r,live,3200)
                if foe then
                    local k=name(r.ps)
                    local m=s.duels and s.duels[k]
                    if not m or m.body~=body or m.team~=r.team or m.target~=foe.h.body then
                        m={body=body,controller=name(r.c),team=r.team,id=r.id,duel=true,
                           target=foe.h.body,key=name(foe.ps),pause=t+draw(15)*.01}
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
        if not other or not tri.foe(m.team,other:GetTeam()) then return end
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
                m.pause=t+.14+draw(32)*.01
                m.remaining=nil
                return
            end
            if not m.remaining then
                m.remaining=3+draw(3)
                m.side=draw(2)==1 and -1 or 1
            else
                m.side=-m.side
            end
            m.remaining=m.remaining-1
            m.turn=t+.15+draw(15)*.01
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
        if m.seek and (not job or job.vod) then
            local foe=players[m.seek]
            local owner=foe and tri.foe(m.team,foe:GetTeam()) and ref(function()return foe:GetOwner()end)
            local enemy=owner and botBody(owner,m.foe)
            local b=enemy and at(enemy)
            local d=b and math.sqrt(dist2(a,b))
            if d and d>=90 and d<=150 and (m.foe:find("Profession8_PlayerCharacter",1,true) or m.foe:find("VOD_PlayerCharacter",1,true)) and los(c,enemy)
                and get(function()return p.CharacterMovement:IsFalling()end)~=true then
                sprint(p,m,false)
                m.sample=nil
                -- Both fighters turn the same way relative to their own facing.
                if not job or not job.pending then
                    local dx,dy=b.X-a.X,b.Y-a.Y
                    local side=m.orbit or 1
                    local moved=stride(w,c,p,a,-side*dy+.08*dx,side*dx+.08*dy,165,dt,{botSlide=true},t)
                    if not moved and t>=(m.turnAt or 0) then m.orbit,m.turnAt=-side,t+.6 end
                end
            elseif d and d>vodReach and get(function()return p.CharacterMovement:IsFalling()end)~=true
                and get(function()return p.bIsCrouched end)~=true then
                local v=get(function()return p:GetVelocity()end)
                local dx,dy=b.X-a.X,b.Y-a.Y
                if not los(c,enemy) then
                    -- Follow native navigation around corners.
                    dx,dy=v and v.X or 0,v and v.Y or 0
                end
                if not v or math.abs(v.Z)<55 then
                    sprint(p,m,true)
                    local pace=math.min(650,(d-95)/dt)
                    stride(w,c,p,a,dx,dy,pace,dt,{botSlide=true},t)
                    if not m.sample or t-m.sample>=.5 then
                        if m.sample and t-m.sample<1 then
                            log("AI VOD pursuit "..m.id.." measuredCmPerSec="..math.floor(math.sqrt(dist2(a,m.lastPos))/(t-m.sample)))
                        end
                        m.sample,m.lastPos=t,{X=a.X,Y=a.Y}
                    end
                end
            else m.sample=nil end
        end
        if not job or not job.vod then return end
        local other=players[job.targetKey]
        if not other or not tri.foe(m.team,other:GetTeam()) then return end
        local oc=ref(function()return other:GetOwner()end)
        local target=oc and botBody(oc,job.target)
        local b=target and at(target)
        if not b or distance(a,b)>vodReach or not los(c,target) then return end
        local d=math.sqrt(dist2(a,b))
        if d<vodSpace then
            stride(w,c,p,a,a.X-b.X,a.Y-b.Y,175,dt,m,t)
        end
        strikePose(p,target,job,t)
    end
    local function releaseDash(j,p)
        if not j.release or not p or name(p)~=j.body then return end
        local method=j.release
        local owner=p
        if j.component then
            owner=ref(function()return p.QuickSkill end)
            if not owner or name(owner)~=j.component then return end
        end
        local ok=pcall(function()owner[method](owner)end)
        if ok then j.release=nil else log("AI dash release failed "..j.id) end
    end
    local function dashPawn(j,ps)
        local c=ps and ref(function()return ps:GetOwner()end)
        if c and name(c)==j.controller and name(c.PlayerState)==name(ps) then return botBody(c,j.body),c end
    end
    function api.cancelDash(j,ps)
        j.cancelled=true
        local p=dashPawn(j,ps)
        if p then
            releaseDash(j,p)
            if j.run or j.speedCap then sprint(p,j,false) end
        end
    end
    function api.holdArc(j,p)
        if not j.arc or not j.input or j.cancelled then return end
        if not p.AddMovementInput then return end
        p:AddMovementInput({X=j.dx,Y=j.dy,Z=0},1,true)
        j.samples=(j.samples or 0)+1
    end
    function api.dashStep(j,w,t,ps)
        if j.cancelled then return false end
        local p,c=dashPawn(j,ps)
        local age=t-j.start
        if not p or ps:GetTeam()~=j.team or ps.bDoingObjective or
            (get(function()return p:GetHealth()end) or 1)<=0 then return false end
        local a=at(p)
        local moved=(a.X-j.x)*j.dx+(a.Y-j.y)*j.dy
        j.travel=moved
        if j.arc then api.holdArc(j,p) end
        if j.lead then
            if not api.grounded(p) or age>.65 or moved>=j.length then return false end
            if age<.18 then return true end
            local state=get(function()return p.QuickSkill:CanActivate()end)
            if state==8 and age<.36 then return true end
            if state~=8 and readySkill(p,true) and get(function()return p:CanUseSkills()end)~=false then
                if p:QuickSkillPressed()==false then return false end
                j.input,j.release="QuickSkillPressed","QuickSkillReleased"
            elseif state==8 and get(function()return p:CanUseSkills()end)~=false then
                j.input=nil
                sprint(p,j,false)
            else return false end
            log("AI dash after sprint "..j.id.." state="..tostring(state).." via="..(j.input or "assisted"))
            j.lead=nil
            j.start,j.last,age=t,t,0
        end
        if j.input then
            if j.release and age>=j.hold then releaseDash(j,p)

            end
            local active=get(function()return p:IsQuickSkillActive(false)end)==true
            local moving=get(function()return p:IsDashing()end)==true or get(function()return p.bIsSliding end)==true
            active=active or get(function()return p.QuickSkill:IsSkillActive(false)end)==true
            j.active=j.active or active
            j.moving=j.moving or moving
            if j.arc and (j.active or j.moving) and not active and not moving and not j.release then return false end
            if j.active or j.moving or age<j.hold+(j.arc and .15 or .30) or moved>350 or j.release then
                return age<1.5 and (age<j.hold+.35 or active or moving)
            end
            -- Native button cycle completed with no observed skill or burst.
            j.failedInput,j.input=j.input,nil
            if j.run or j.speedCap then sprint(p,j,false) end
            j.start,j.last,age=t,t,0
            log("AI dash no native response "..j.id.." trying assisted travel")

        end
        if not api.grounded(p) or age>.75 then return false end
        if moved>=j.length-1 or moved< -100 then return false end
        local dt=math.min(.065,t-j.last)
        j.last=t
        if not j.assist and moved>(t-j.start)*1250+35 then
            j.native=true
            return true
        end
        if j.native then return false end
        if t-j.start<.055 then return true end
        j.assist=true
        local left=math.min(j.length-moved,dt*j.speed)
        for stepIndex=1,7 do
            if left<=0.01 then break end
            j.step=math.min(40,left)
            if not stride(w,c,p,a,j.dx*100,j.dy*100,0,dt,j,t) then return false end
            local b=at(p)
            local gain=(b.X-a.X)*j.dx+(b.Y-a.Y)*j.dy
            if gain<.01 then return false end
            j.travel=j.travel+gain
            left=left-gain
            a=b
            if j.travel>=j.length-1 then return false end
        end
        return true
    end
    function api.motion(s,w,t,players)
        local dt=math.min(.065,t-(s.motionTime or t-.05))
        s.motionTime=t
        if dt<=0 then return end
        for k,j in pairs(s.dashes or {}) do
            local ok,more=pcall(api.dashStep,j,w,t,not (s.held and s.held[k]) and players[k])
            if not ok or not more or (s.held and s.held[k]) then
                if j.release or j.run or j.speedCap then pcall(api.cancelDash,j,players[k]) end
                s.dashes[k]=nil
                log("AI dash "..j.id.." cm="..math.floor(j.travel or 0).." input="..tostring(j.input or j.failedInput or "fallback").." activeObserved="..tostring(j.active==true).." movementStateObserved="..tostring(j.moving==true).." directionSamples="..tostring(j.samples or 0).." assisted="..tostring(j.assist==true)..(ok and "" or " error="..tostring(more)))
            end
        end
        for _,group in ipairs({s.strides or {},s.brawlers or {},s.duels or {}}) do
            for k,m in pairs(group) do
                if t>(m.expires or m.untilTime) then
                    if m.goal or m.duel then group[k]=nil end
                elseif not (s.dashes and s.dashes[k]) and not (s.evasion and s.evasion[k]) and (m.goal or m.duel or m.seek or (s.weaponJobs and s.weaponJobs[k])) then
                    local ok,err=pcall(steer,s,k,m,w,t,players[k],players,dt)
                    if not ok and not m.warned then
                        log("AI movement error "..m.id.." "..tostring(err):sub(1,140))
                        m.warned=true
                    end
                end
            end
        end
    end
    function api.arcPending(s)
        if s and s.motionEnabled and s.dashes then
            for _,j in pairs(s.dashes) do if j.arc and j.input then return true end end
        end
        return false
    end
    function api.frame(s,inputOnly)
        if not s or s.switching or s.travel or s.request or not s.motionEnabled then return end
        if not next(s.dashes or {}) and not next(s.flights or {}) and not next(s.evasion or {}) and not next(s.strides or {}) and not next(s.brawlers or {}) and not next(s.duels or {}) then return end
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
        if inputOnly then
            for k,j in pairs(s.dashes or {}) do
                local ps=players[k]
                if j.arc and j.input and ps and t-j.start<1.5 and not ps.bDoingObjective and ps:GetTeam()==j.team then
                    local p=dashPawn(j,ps)
                    if p and (get(function()return p:GetHealth()end) or 1)>0 then api.holdArc(j,p) end
                end
            end
            return
        end
        api.evasionTick(s,w,t,players,false)
        api.react(s,players,t)
        api.motion(s,w,t,players)
        if next(s.flights or {}) then api.flights(s,w,t,players,false) end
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
                    pcall(strikePose,p,target,j,j.stroke+.15)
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
        if get(function()return p:IsPreviewingDeploySkillLocation()end)==true then return done("melee restricted") end
        if get(function()return p:CanUseSkills()end)==false then
            j.blocked=j.blocked or t
            if t-j.blocked>.55 then return done("melee restricted") end
            j.nextHit=t+.08
            return
        end
        j.blocked=nil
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
                            pcall(extendArm,p,j,0)
                            j.pending=t+.15
                            j.stroke,j.strokeArm,j.impact,j.point=t,key,nil,nil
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
    -- Use the live game energy bank. Never award or directly deduct energy.
    local function query(o,k)
        if not o or not get(function()return o[k]end) then return end
        local a=sig(o,k)
        if a and #a==0 then return get(function()return o[k](o)end) end
    end
    local function allowed(skill)
        local state=query(skill,"CanActivate")
        return state==0 or state==true or tostring(state):match("ActivateOk$")~=nil
    end
    local function funded(p,ps,g)
        local skill=ref(function()return p.OverchargeSkill end)
        local enough=query(g,"HasEnoughEnergyToFire")
        local energy=query(ps,"GetSkillEnergy") or query(p,"GetSkillEnergy") or get(function()return ps.SkillEnergy end)
            or query(skill,"GetCurrentSkillEnergyCharge")
        local cost=query(g,"GetEnergyToFire")
        local ready=not skill or allowed(skill)
        local summary=tostring(energy).."/"..tostring(cost).." eligible="..tostring(enough).." skillReady="..tostring(ready)
        local key="energy:"..name(ps)..":"..name(g)
        if signatures[key]~=summary then
            signatures[key]=summary
            log("AI alt energy "..short(name(g)).." "..summary)
        end
        if enough==false or not ready then return false end
        if type(energy)=="number" and (energy<=0 or (type(cost)=="number" and energy<cost)) then return false end
        return enough==true or (type(energy)=="number" and (skill~=nil or (type(cost)=="number" and cost>0)))
    end
    local function input(g,k)
        local a=sig(g,k)
        return a and #a==1 and a[1][2]=="FloatProperty"
    end
    local function grip(p,g,j)
        if slot(p,4) and name(slot(p,4))~=j.gun then return false end
        if get(function()return g.bCanBeStabilized end)==false then return false end
        if not j.saved then
            j.saved={}
            for _,k in ipairs({"LeftGrabAxisValue","LeftTriggerAxisValue","LeftHandWantsAttach"}) do
                local v=get(function()return p[k]end)
                if type(v)=="number" or type(v)=="boolean" then j.saved[k]=v end
            end
        end
        if type(j.saved.LeftGrabAxisValue)=="number" then p.LeftGrabAxisValue=1.0 end
        if type(j.saved.LeftHandWantsAttach)=="boolean" then p.LeftHandWantsAttach=true end
        -- Convert the two world-space grip points to a tracked hand offset.
        local primary=query(p,"GetPrimaryGrabLocation") or query(g,"GetPrimaryGrabLocation")
        local secondary=query(p,"GetSecondaryGrabLocation") or query(g,"GetSecondaryGrabLocation")
        if primary and secondary then
            pcall(function()
                local gap=distance(primary,secondary)
                if gap<5 or gap>105 then return end
                local yaw=math.rad((p.TrackedHeadOrientation.Yaw or 0)-p:K2_GetActorRotation().Yaw)
                local x,y=secondary.X-primary.X,secondary.Y-primary.Y
                local a,b=p.TrackedController1Location,p.TrackedController2Location
                if not j.left then
                    local h=math.rad(p.TrackedHeadOrientation.Yaw)
                    j.left=((a.Y-b.Y)*math.cos(h)-(a.X-b.X)*math.sin(h)<=0) and 1 or 2
                    local v=j.left==1 and a or b
                    j.rest={X=v.X,Y=v.Y,Z=v.Z}
                end
                local right=j.left==1 and b or a
                p["TrackedController"..j.left.."Location"]={X=right.X+x*math.cos(yaw)-y*math.sin(yaw),
                    Y=right.Y+x*math.sin(yaw)+y*math.cos(yaw),Z=right.Z+secondary.Z-primary.Z}
            end)
        end
        if not j.attachRequested then
            local a=sig(p,"LeftHandWantsAttach")
            if a and #a==0 then pcall(function()p:LeftHandWantsAttach()end) end
            j.attachRequested=true
        end
        local held=query(p,"IsStabilizingWeapon")
        if held==nil then held=get(function()return g.bIsStabilized end) end
        return held==true or name(slot(p,4))==j.gun
    end
    local function offhand(p,g,j)
        if g and j.charging then pcall(function()g:SetSecondaryTriggerValue(0.0)end) end
        if j.rest then pcall(function()p["TrackedController"..j.left.."Location"]=j.rest end) end
        for k,v in pairs(j.saved or {}) do pcall(function()p[k]=v end) end
    end
    local function charge(c,p,ps,g,j,t,done)
        if get(function()return c:IsFiring()end)==true then
            local stopFire=sig(c,"StopFireEquippedWeapon")
            if not stopFire or #stopFire~=0 then return done("native fire") end
            c:StopFireEquippedWeapon()
        end
        j.gripStart=j.gripStart or t
        if not grip(p,g,j) then
            if j.charging or t-j.gripStart>1 then done("left grip unavailable") end
            return
        end
        if not j.charging then
            if not funded(p,ps,g) then return done("energy unavailable") end
            j.charging=t
            if type(j.saved.LeftTriggerAxisValue)=="number" then p.LeftTriggerAxisValue=1.0 end
            if g:SetSecondaryTriggerValue(1.0)==false then return done("charge rejected") end
            log("AI alt grip + left trigger "..j.id)
            return
        end
        local pct=query(g,"GetCurrentChargePct") or get(function()return g.ChargePct end)
        local full=get(function()return g.bIsCharged end)
        if full~=true and not (type(pct)=="number" and pct>=.999 and pct<=1) then return end
        local energy=query(ps,"GetSkillEnergy") or query(p,"GetSkillEnergy") or get(function()return ps.SkillEnergy end)
        local cost=query(g,"GetEnergyToFire")
        if query(g,"HasEnoughEnergyToFire")==false or (type(energy)=="number" and type(cost)=="number" and energy<cost) or query(p,"CanFireWeapons")==false then return done("fire blocked") end
        j.mode="trigger"
        if g:SetPrimaryTriggerValue(1.0)==false then return done("trigger rejected") end
        j.untilTime=t+.22
        log("AI alt charged right trigger "..j.id.." "..short(j.gun))
    end
    local function compact(g)
        if not g then return false end
        local id=normalize(short(name(g)))
        return id:find("smg",1,true) or id:find("pistol",1,true) or id:find("sidearm",1,true)
            or id:find("handcannon",1,true) or id:find("revolver",1,true)
    end
    local function leftSlot(p,g)
        for _,method in ipairs({"SetActorInAttachmentSlot_Common","SetActorInAttachmentSlot"}) do
            local args=sig(p,method)
            if args then
                local vals,object,index,ok={},false,false,true
                for i,v in ipairs(args) do
                    if v[2]=="ObjectProperty" and not object then vals[i]=g object=true
                    elseif (v[2]=="EnumProperty" or v[2]=="ByteProperty") and not index then vals[i]=4 index=true
                    elseif v[2]=="BoolProperty" then vals[i]=false
                    else ok=false end
                end
                if ok and object and index then
                    pcall(function()p[method](p,table.unpack(vals,1,#args))end)
                    if name(slot(p,4))==name(g) then return true end
                end
            end
        end
    end
    local function pairType(g)
        if not g then return end
        local kind=family(short(name(g))) or classify(g,name(g))
        if kind=="smg" then return "smg" end
        if kind=="cannon" or kind=="pistol" then return "pistol" end
    end
    local function reloadPair(g,j,key,t)
        if get(function()return g:GetAmmoInClip()end)~=0 then
            if j[key] then log("AI dual refilled "..j.id.." "..key) end
            j[key],j[key.."Next"]=nil,nil
            return false
        end
        if t<(j[key] or 0) or query(g,"IsReloading")==true then return true end
        j[key]=t+2.5
        local methods={"AI_Reload","Reload","StartReload","ServerReload"}
        for step=0,#methods-1 do
            local index=((j[key.."Next"] or 1)+step-1)%#methods+1
            local method=methods[index]
            local args=sig(g,method)
            if args and #args==0 then
                local ok,result=pcall(function()return g[method](g)end)
                if ok and result~=false then
                    j[key.."Next"]=index+1
                    log("AI dual reload "..j.id.." "..key.." "..method)
                    return true
                end
            end
        end
        if not j.reloadWarning then log("AI dual reload unavailable "..j.id) j.reloadWarning=true end
        return true
    end
    local function drawPartner(p,g,j)
        for _,i in ipairs({3,0,2,5}) do
            local candidate=slot(p,i)
            if candidate and name(candidate)~=name(g) and pairType(candidate)==j.pairType
                and (not j.leftName or name(candidate)==j.leftName) then
                if swap(p,4,i) then
                    local held=slot(p,4)
                    if name(held)==name(candidate) then j.leftStore=i return held end
                end
                return nil,true
            end
        end
    end
    local function pairGun(p,g,j)
        local other=slot(p,4)
        if other then
            if name(other)~=name(g) and (short(name(other))==short(name(g)) or (j.pairType and pairType(other)==j.pairType)) then return other end
            return
        end
        if ref(function()return p:GetActorInAttachSlot(4)end) then return end
        if j.pairType then
            local held,failed=drawPartner(p,g,j)
            if held or failed then return held end
        end
        local cls=ref(function()return g:GetClass()end)
        local w=ref(function()return p:GetWorld()end)
        if not cls or not w then return end
        local copy=ref(function()return w:SpawnActor(cls,at(p),p:K2_GetActorRotation())end)
        if not copy or name(copy)==name(g) then return end
        pcall(function()copy:SetLifeSpan(6)end)
        pcall(function()copy:SetOwner(p)end)
        pcall(function()copy.Instigator=p end)
        pcall(function()copy:SetActorEnableCollision(false)end)
        if not leftSlot(p,copy) then
            pcall(function()copy:K2_DestroyActor()end)
            return
        end
        pcall(function()copy:SetActorHiddenInGame(false)end)
        j.createdLeft=true
        return copy
    end
    local function dualTick(c,p,target,gun,j,t,done)
        if not j.leftName then
            local left=pairGun(p,gun,j)
            if not left then
                if j.ranged then j.dual=false return end
                return done("offhand unavailable")
            end
            j.leftName=name(left)
            log("AI dual equipped "..j.id.." "..short(j.gun))
            return
        end
        local left=slot(p,4)
        if not left and j.pairType and not ref(function()return p:GetActorInAttachSlot(4)end) then
            left=drawPartner(p,gun,j)
        end
        if name(left)~=j.leftName then return done("offhand changed") end
        if j.mode or j.leftMode then
            if t<j.pauseAt then return end
            if j.leftMode then pcall(release,left,j.leftMode) end
            if j.mode then pcall(release,gun,j.mode) end
            j.mode,j.leftMode=nil,nil
            return
        end
        local waitingLeft,waitingRight
        if j.pairType then
            waitingLeft=reloadPair(left,j,"leftReload",t)
            waitingRight=reloadPair(gun,j,"rightReload",t)
            if (waitingLeft or waitingRight) and not j.extended then
                j.extended=true
                j.deadline=math.max(j.deadline,t+4)
                if j.createdLeft then pcall(function()left:SetLifeSpan(6)end) end
            end
        end
        if get(function()return p:CanFireWeapons()end)==false then return end
        for _,item in ipairs({{left,"leftMode"},{gun,"mode"}}) do
            local weapon,key=item[1],item[2]
            if not (key=="leftMode" and waitingLeft or key=="mode" and waitingRight)
                and get(function()return weapon:GetAmmoInClip()end)~=0 and
                (key=="leftMode" or get(function()return c:IsFiring()end)~=true) then
                local mode=fireMode(weapon,false)
                if mode then
                    j[key]=mode
                    if mode=="trigger" then weapon:SetPrimaryTriggerValue(1.0)
                    elseif mode=="target" then weapon:AI_Fire(target)
                    else weapon:AI_Fire() end
                end
            end
        end
        j.pauseAt=t+.32
        if not j.leftMode and not waitingLeft then return done("left empty or unsupported") end
    end
    local function stop(s,key,job,c,p,why)
        s.weaponJobs[key]=nil
        if p then
            local gun=not job.vod and slot(p,job.hand)
            if job.bow and job.bowSide and name(gun)==job.gun then pcall(drawHands,p,job,0,true) end
            if job.vod then
                pcall(extendArm,p,job,0)
                punchRelease(p,job)
                pcall(guard,p,nil,false,0,job)
            elseif job.mode then
                for _,i in ipairs({job.hand,0,3,2,5,1,4}) do
                    local check=slot(p,i)
                    if check and name(check)==job.gun then pcall(release,check,job.mode) break end
                end
            end
            if job.dual then
                local left=slot(p,4)
                if left and name(left)==job.leftName then
                    if job.leftMode then pcall(release,left,job.leftMode) end
                    if job.leftStore and not slot(p,job.leftStore) and not ref(function()return p:GetActorInAttachSlot(job.leftStore)end) and why~="burst finished" then swap(p,4,job.leftStore) end
                    if job.createdLeft then
                        leftSlot(p,nil)
                        pcall(function()left:K2_DestroyActor()end)
                    end
                end
                log("AI dual end "..job.id.." "..why)
            end
            if job.alt then
                local held
                for _,i in ipairs({1,4,0,3,2,5}) do
                    local candidate=slot(p,i)
                    if name(candidate)==job.gun then held=candidate break end
                end
                offhand(p,held,job)
                log("AI alt end "..job.id.." "..why)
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
            if v.pos and ((support and v.team==r.team) or (not support and tri.foe(r.team,v.team))) then
                local d=distance(r.pos,v.pos)
                if d<(kind=="smoke" and 2700 or 1900) and (support or d>(kind=="smoke" and 350 or 700)) and math.abs(r.pos.Z-v.pos.Z)<350 then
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
    -- Resolve the reflected RPC object type instead of assuming every build takes an actor.
    local function throwObject(g,arg)
        if not (arg[3] or ""):lower():find("absorbablecomponent",1,true) then return g end
        return ref(function()return g.GrenadeAbsorbable end)
            or ref(function()return g.AbsorbableComp end)
            or ref(function()return g.AbsorbableComponent end)
    end
    local function pouchAction(bag,action,g)
        local a=sig(bag,action)
        if not a or #a~=1 or a[1][2]~="ObjectProperty" then return false end
        local ok,res=pcall(function()return bag[action](bag,g)end)
        return ok and res~=false
    end
    local function drawGrenade(p,bag,g,n,start,v)
        local remove=sig(bag,"RemoveGrenade")
        local add=sig(bag,"AddGrenade")
        if not remove or not add or #remove~=1 or #add~=1 or remove[1][2]~="ObjectProperty"
            or add[1][2]~="ObjectProperty" then return false,"unsupported pouch" end
        local _,hand=ref(function()return p:GetActorInAttachSlot(4)end)
        if not empty(hand) then return false,"left hand busy" end
        if not pouchAction(bag,"RemoveGrenade",g) then return false,"draw rejected" end
        local nextItem,state=ref(function()return bag:GetNextAvailableGrenade()end)
        if name(nextItem)==name(g) then return false,"still stored" end
        local function rollback(why)
            if valid(g) and not dead(g) then pouchAction(bag,"AddGrenade",g) end
            return false,why
        end
        if not nextItem and not empty(state) then return rollback("unknown pouch state") end
        if not valid(g) or dead(g) then return false,"item retired" end
        local parent,attached=ref(function()return g:GetAttachParentActor()end)
        if parent then
            if name(parent)~=name(bag) and name(parent)~=name(p) then return rollback("unexpected parent") end
            pcall(function()g:K2_DetachFromActor(1,1,1)end)
            parent,attached=ref(function()return g:GetAttachParentActor()end)
        end
        if not empty(attached) then return rollback("detach failed") end
        local len=math.sqrt(v.X*v.X+v.Y*v.Y)
        if len>0 then
            local out={X=start.X+85*v.X/len,Y=start.Y+85*v.Y/len,Z=start.Z}
            local hit={}
            local ok,moved=pcall(function()return g:K2_SetActorLocation(out,true,hit,false)end)
            if hit.bBlockingHit then return rollback("obstructed") end
            if ok and moved~=false then start.X,start.Y=out.X,out.Y end
        end
        pcall(function()g:SetActorHiddenInGame(false)end)
        return true,"detached"
    end
    local function toss(s,r,p,live,t)
        if t<(r.h.throwAt or 0) or t-s.active<6 or t<((s.throwTeam or {})[r.team] or 0) then return end
        r.h.throwAt=t+2.5
        local count=sig(p,"GetCurrentGrenadeCount")
        if not count or #count~=0 then return end
        local n=get(function()return p:GetCurrentGrenadeCount()end)
        if type(n)~="number" or n<=0 then grenadeLog(r,"empty count="..tostring(n)) return end
        if get(function() return p.bForceGrenadesDisabled end)==true then return end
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
            if ty=="ObjectProperty" and (k=="absorbabletothrow" or k=="thrownactor") then values[i]=throwObject(g,v) seen.item=values[i]~=nil
            elseif ty=="StructProperty" and (k=="initiallocation" or k=="initialthrowposition" or k=="throwposition") then values[i]=start seen.pos=true
            elseif ty=="StructProperty" and (k=="initialvelocity" or k=="initialthrowvelocity" or k=="throwvelocity") then values[i]=velocity seen.vel=true
            elseif ty=="FloatProperty" and k=="servertimewhenthrown" then values[i]=t
            else return end
        end
        if not (seen.item and seen.pos and seen.vel) then return end
        if get(function()return r.c:IsFiring()end)==true then
            local stopFire=sig(r.c,"StopFireEquippedWeapon")
            if not stopFire or #stopFire~=0 then return end
            r.c:StopFireEquippedWeapon()
        end
        -- Never prime a stored item or invoke a slot-wide trigger.
        if query(g,"IsPrimedForThrow")==true then return end
        local item=name(g)
        local drawn,reason=drawGrenade(p,pouch,g,n,start,velocity)
        local proxy=false
        if not drawn and reason=="unsupported pouch" then
            -- Separate world actor. Never pass the inventory item to throw or trigger calls.
            local world=ref(function()return p:GetWorld()end) or ref(function()return r.ps:GetWorld()end)
            local cls=ref(function()return g:GetClass()end)
            local speed=math.sqrt(velocity.X^2+velocity.Y^2)
            if not world or not cls or speed<1 then return grenadeLog(r,desc.." no launch context") end
            local _,hand=ref(function()return p:GetActorInAttachSlot(4)end)
            if not empty(hand) then return grenadeLog(r,desc.." left hand busy") end
            local spawn={X=start.X+95*velocity.X/speed,Y=start.Y+95*velocity.Y/speed,Z=start.Z}
            local copy=ref(function()return world:SpawnActor(cls,spawn,{Pitch=0,Yaw=math.deg(math.atan(velocity.Y,velocity.X)),Roll=0})end)
            if not copy or name(copy)==item then return grenadeLog(r,desc.." spawn failed") end
            local function discard()
                pcall(function()copy:K2_DestroyActor()end)
                grenadeLog(r,desc.." copy rejected")
            end
            pcall(function()copy:SetLifeSpan(9)end)
            local _,parent=ref(function()return copy:GetAttachParentActor()end)
            local loc=at(copy)
            if not empty(parent) or not loc or distance(loc,spawn)>100 then return discard() end
            pcall(function()copy:SetOwner(p)end)
            pcall(function()copy.Instigator=p end)
            pcall(function()copy:SetActorHiddenInGame(false)end)
            pcall(function()copy:SetActorEnableCollision(true)end)
            for i,arg in ipairs(args) do
                if arg[2]=="ObjectProperty" then
                    values[i]=throwObject(copy,arg)
                    if not values[i] then return discard() end
                elseif values[i]==start then values[i]=loc end
            end
            g,item,start,proxy,reason=copy,name(copy),loc,true,"world actor"
        elseif not drawn then return grenadeLog(r,desc.." draw="..reason) end
        grenadeLog(r,desc.." draw="..reason)
        local ok,result=pcall(function()return p:ServerThrowAbsorbable(table.unpack(values))end)
        if proxy and valid(g) and not dead(g) then
            log("AI grenade world actor "..r.id.." nativeCall="..tostring(ok and result~=false))
            ok,result=true,true
        end
        if ok and result~=false then
            s.flights=s.flights or {}
            s.flights[name(r.ps)]={id=r.id,body=r.h.body,item=item,team=r.team,
                origin=start,velocity=velocity,n=n,since=t,desc=desc,actorClass=short(item),proxy=proxy}
        elseif not proxy and valid(g) and not dead(g) then
            pouchAction(pouch,"AddGrenade",g)
        end
        r.h.throwAt=t+16
        s.throwTeam=s.throwTeam or {}
        s.throwTeam[r.team]=t+3
        local after=get(function()return p:GetCurrentGrenadeCount()end)
        grenadeLog(r,desc.." target="..target.id.." requested="..tostring(ok and result~=false).." count="..n.."->"..tostring(after))
        return ok and result~=false
    end

    function api.watchDrone(s,w,live,t)
        local ball
        for _,b in ipairs(list("CaptureBall")) do
            if same(b,w) then
                if ball then s.drone=nil return end
                ball=b
            end
        end
        local a=ball and at(ball)
        if not a or get(function()return ball.bSelfDestructActivated end)==true or get(function()return ball:IsHidden()end)==true
            or ref(function()return ball:GetAttachParentActor()end)
            or ref(function()return ball:GetOwner()end) then s.drone=nil return end
        local j=s.drone
        if not j or j.id~=name(ball) or distance(a,j.a)>25 then
            s.drone={id=name(ball),a=a,start=t,near=0}
            return
        end
        local near=false
        for _,r in ipairs(live) do
            if distance(a,r.pos)<175 then
                if r.ps.bDoingObjective then s.drone=nil return end
                near=true
            end
        end
        if not near then j.near=0 return end
        j.near=j.near+1
        if j.near<3 or t-j.start<10 or t<(j.retry or 0) then return end
        j.retry=t+15
        local col=ref(function()return ball.GrabCollider end)
        if not col then
            local class=ref(function()return StaticFindObject("/Script/Engine.PrimitiveComponent")end)
            if class then
                local parts=ball:K2_GetComponentsByClass(class)
                local function check(c)
                    if valid(c) and name(c):lower():find("grabcollider",1,true) then col=c end
                end
                if type(parts)=="table" then for _,c in pairs(parts) do check(c) end
                else parts:ForEach(function(_,item)check(item:get())end) end
            end
        end
        if not col then log("Uplink stationary drone: grab collider unavailable") return end
        if col:GetCollisionEnabled()==0 then col:SetCollisionEnabled(1) end
        if col:GetGenerateOverlapEvents() then col:SetGenerateOverlapEvents(false) end
        col:SetGenerateOverlapEvents(true)
        log("Uplink refreshed drone pickup overlaps after "..math.floor(t-j.start).."s stationary")
    end
    function api.calimaDirection(p,c,x,y)
        local v=get(function()return p:GetVelocity()end)
        if v then
            local speed=math.sqrt(v.X*v.X+v.Y*v.Y)
            if speed>10 then return v.X/speed,v.Y/speed,"velocity" end
        end
        local yaw=get(function()return p:GetBaseAimRotation().Yaw end)
            or get(function()return c:GetControlRotation().Yaw end)
        if yaw then return math.cos(math.rad(yaw)),math.sin(math.rad(yaw)),"view" end
        local f=get(function()return p:GetActorForwardVector()end)
        if f then
            local d=math.sqrt(f.X*f.X+f.Y*f.Y)
            if d>.01 then return f.X/d,f.Y/d,"forward" end
        end
        return x,y,"targetEstimate"
    end
    function api.tryDash(s,r,live,t)
        if r.human or not r.live or not r.pos or r.h.stable<1 or not s.active or t-s.active<.4 or
            not name(r.c):find("BotAIController",1,true) or not r.h.body or
            not (r.h.body:find("ARCL6_PlayerCharacter",1,true) or r.h.body:find("Infiltrator_PlayerCharacter",1,true)) then return end
        local key=name(r.ps)
        if t<(r.h.dashAt or 0) or s.dashes and s.dashes[key] then return end
        local function blocked(reason)
            if t>=(r.h.dashLogAt or 0) then
                log("AI dash deferred "..r.id.." "..reason)
                r.h.dashLogAt=t+5
            end
        end
        if api.busy(s,key,r.ps) then return blocked("objective or held skill") end
        local p=botBody(r.c,r.h.body)
        if not p then return blocked("pawn") end
        local arc=r.h.body:find("ARCL6_PlayerCharacter",1,true)
        local foe,range=enemy(r,live,4200)
        local travel=not foe or range>(arc and 3600 or 2600)
        local velocity=get(function()return p:GetVelocity()end)
        local pace=velocity and math.sqrt(velocity.X^2+velocity.Y^2) or 0
        if travel then
            if pace<300 then return end
            if r.h.runBody~=r.h.body then
                r.h.runBody,r.h.runReady=r.h.body,t+.1+draw(55)/100
            end
            if t<r.h.runReady then return end
        end
        if s.evasion and s.evasion[key] then return blocked("evasion") end
        if not api.grounded(p) then return blocked("airborne") end
        if query(p,"IsDashing")==true then return blocked("already dashing") end
        local skill=ref(function()return p.QuickSkill end)
        local state=skill and query(skill,"CanActivate")
        local dx,dy,limit,direction
        if travel then
            dx,dy=velocity.X/pace,velocity.Y/pace
            limit,direction=arc and 1200 or 800,"route"
        else
            dx,dy=foe.pos.X-r.pos.X,foe.pos.Y-r.pos.Y
            local len=math.sqrt(dx*dx+dy*dy)
            if len<250 then return blocked("too close") end
            dx,dy=dx/len,dy/len
            direction="target"
            limit=math.min(arc and 1200 or 800,len-200)
            if arc and len<1450 and (skill or get(function()return p.QuickSkillPressed end)) then
                local side=draw(2)==1 and -1 or 1
                if side==r.h.lastBoostSide then side=-side end
                r.h.lastBoostSide=side
                local toward=len<600 and -.35 or .4
                local scale=math.sqrt(1+toward*toward)
                dx,dy=(toward*dx-side*dy)/scale,(toward*dy+side*dx)/scale
                limit,direction=1200,"combat diagonal"
            end
        end
        if not arc and not travel then
            local x,y,source=api.calimaDirection(p,r.c,dx,dy)
            if x*dx+y*dy<.9 then limit=800 end
            dx,dy,direction=x,y,source
        end
        local component
        local input,release
        local press=sig(p,"QuickSkillPressed")
        local up=sig(p,"QuickSkillReleased")
        local paired=press and #press==0 and up and #up==0
        local lead=arc and paired and state==8
        if lead then
            if query(p,"CanUseSkills")==false or get(function()return p:IsQuickSkillActive(false)end)==true
                or get(function()return p:IsPreviewingDeploySkillLocation()end)==true then return blocked("sprint restricted") end
            local target=not travel and botBody(foe.c,foe.h.body)
            if target then pcall(function()r.c:K2_SetFocus(target)end) end
            input="sprint"
        elseif skill or paired then
            local native=skill and sig(skill,"ActivateSkill")
            local finish=skill and sig(skill,"DeactivateSkill")
            local direct=native and #native==0 and finish and #finish==0
                and (state==nil or allowed(skill))
            if get(function()return p:IsQuickSkillActive(false)end)==true
                or get(function()return skill:IsSkillActive(false)end)==true
                or query(p,"CanUseSkills")==false or query(p,"IsQuickSkillAvailable")==false
                or (not direct and query(p,"CanUseQuickSkill")==false) then
                r.h.dashAt=t+.5
                return blocked("unavailable "..name(skill).." state="..tostring(state))
            end
            if get(function()return p:IsPreviewingDeploySkillLocation()end)==true and
                (not direct or get(function()return p:IsDeploySkillActive()end)==true) then
                return blocked("deploy preview")
            end
            local target=not travel and botBody(foe.c,foe.h.body)
            if arc then
                if target then pcall(function()r.c:K2_SetFocus(target)end) end
                pcall(function()p:AddMovementInput({X=dx,Y=dy,Z=0},1,true)end)
            end
            if paired and readySkill(p,true) then
                input,release="QuickSkillPressed","QuickSkillReleased"
            elseif direct then
                component=name(skill)
                input,release="ActivateSkill","DeactivateSkill"
                local button=sig(skill,"ButtonReleased")
                if button and #button==0 then release="ButtonReleased" end
            elseif paired then
                input,release="QuickSkillPressed","QuickSkillReleased"
            else
                local act=sig(p,"ActivateQuickSkill")
                if not act or #act~=0 or (state~=nil and not allowed(skill)) then return end
                input="ActivateQuickSkill"
                local stop=sig(p,"DeactivateQuickSkill")
                if stop and #stop==0 then release="DeactivateQuickSkill" end
            end
            local owner=component and skill or p
            local ok,result=pcall(function()return owner[input](owner)end)
            if not ok or result==false then
                r.h.dashAt=t+1
                log("AI dash rejected "..r.id.." "..tostring(result))
                return
            end
        end
        do
            r.h.dashAt=t+(arc and 6 or 4)
            r.h.routeSlideAt=t+1.6+draw(60)/100
            s.dashes=s.dashes or {}
            s.dashes[key]={id=r.id,team=r.team,body=r.h.body,controller=name(r.c),
                direction=direction,arc=arc~=nil,input=input,release=release,component=component,lead=lead,hold=arc and .65 or .04,
                active=get(function()return skill:IsSkillActive(false)end)==true,
                moving=get(function()return p:IsDashing()end)==true,
                start=t,last=t,x=r.pos.X,y=r.pos.Y,dx=dx,dy=dy,
                length=limit,speed=arc and 3600 or 3000}
            if lead then sprint(p,s.dashes[key],true) end
            log("AI dash request "..r.id.." "..(skill and short(name(skill)) or "unknown").." via="..(input or "fallback").." direction="..direction)
            return true
        end
    end
    local function rangedSlot(guns,calima)
        local shotgun,side=false,nil
        for _,i in ipairs({1,3,0,2,5}) do
            local g=guns[i]
            if g then
                local kind=family(short(name(g))) or classify(g,name(g))
                if kind=="shotgun" then shotgun=true end
                if not side and ((calima and kind=="smg") or (not calima and (kind=="pistol" or kind=="cannon")))
                    and rating(g,2100)>=0 then side=i end
            end
        end
        if not calima or shotgun then return side end
    end
    function api.plan(s,r,live,t)
        if r.human or not r.live or not r.pos or r.h.stable<2 or t-s.active<3 or (r.team~=0 and r.team~=1 and not (s.trial and tri.palette[r.team]))
            or not name(r.c):find("BotAIController",1,true) then return false end
        local key=name(r.ps)
        if s.weaponJobs and s.weaponJobs[key] then return true end
        if (s.held and s.held[key]) or t<(r.h.weaponNext or 0) or get(function() return r.ps.bDoingObjective end)==true then return false end
        local p=botBody(r.c,r.h.body)
        if not p or get(function() return p:IsPreviewingDeploySkillLocation() end)==true then return false end
        if s.dashes and s.dashes[key] then return true end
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
        local calima=r.h.body:find("Infiltrator_PlayerCharacter",1,true) or r.h.body:find("Calima_PlayerCharacter",1,true)
        local rangeRole=useBotSecondaries and (calima or r.h.body:find("Salters_PlayerCharacter",1,true))
        if not target and (chi or vod or bow or rangeRole or (useBotSecondaries and t>=(r.h.switchAfter or 0))) then target,d=enemy(r,live,bow and 7500 or nil) end
        if vod then
            s.brawlers=s.brawlers or {}
            local m=s.brawlers[key]
            if not m or m.body~=r.h.body then
                m={body=r.h.body,controller=name(r.c),id=r.id,team=r.team}
                s.brawlers[key]=m
            end
            m.untilTime=t+4.5
            if target then
                m.seek,m.foe=name(target.ps),target.h.body
                sprint(p,m,d>vodReach)
            end
        end
        if vod and target and d<=vodReach then
            if d<=vodReach then pcall(function()r.c:StopMovement()end) end
            s.weaponJobs=s.weaponJobs or {}
            s.weaponJobs[key]={id=r.id,team=r.team,body=r.h.body,controller=name(r.c),
                target=target.h.body,targetKey=name(target.ps),foe=target.id,vod=true,
                left=r.h.leftFirst==true,since=t,nextHit=math.max(t,s.brawlers[key].cooldown or 0),deadline=t+3.1}
            r.h.leftFirst=not r.h.leftFirst
            return true
        end
        if api.harderBots and not heal then
            local ok,thrown=pcall(toss,s,r,p,live,t)
            if not ok then grenadeLog(r,"error "..tostring(thrown):sub(1,110)) elseif thrown then return true end
        end
        local ranged,loadout
        if rangeRole and target and d and d>2000 then
            loadout=inventory(p,r)
            ranged=rangedSlot(loadout,calima)
        end
        if rangeRole and not ranged and t<(r.h.switchAfter or 0) then target,d=nil,nil end
        local pairEligible=not chi and not bow and not vod and not r.h.body:find("Bones_PlayerCharacter",1,true)
        local preferPair=ranged or pairEligible and target and (compact(slot(p,1)) or (d and d<=1800 and compact(slot(p,3))))
        if not heal and not bow and not vod then
            local foe,range=enemy(r,live,4200)
            if api.tryDash(s,r,live,t) then return true end
            if not preferPair and foe and range>300 and t>=(r.h.altAt or 0) and query(p,"IsReloading")==true then return false end
            if not preferPair and foe and range>300 and t>=(r.h.altAt or 0) then
                r.h.altAt=t+2
                local g=slot(p,1)
                if g and not medic(g) and (query(g,"GetAmmoInClip") or 1)>0 and input(g,"SetSecondaryTriggerValue")
                    and input(g,"SetPrimaryTriggerValue") and funded(p,r.ps,g) then
                    r.h.altAt=t+10
                    s.weaponJobs=s.weaponJobs or {}
                    s.weaponJobs[key]={id=r.id,team=r.team,body=r.h.body,controller=name(r.c),hand=1,alt=true,
                        gun=name(g),target=foe.h.body,targetKey=name(foe.ps),since=t,deadline=t+4}
                    return true
                end
            end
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
                    if tri.foe(r.team,v.team) and v.pos then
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
                        sprint(p,m,true)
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
            if t>=(r.h.chase or 0) then
                r.h.chase=t+.55
                local foe=botBody(target.c,target.h.body)
                if foe then pcall(function()
                    StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(r.c,foe)
                end) end
            end
            return false
        end
        local guns=loadout or inventory(p,r)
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
        local pair
        if pairEligible and hand==1 and not ranged then
            if calima and pairType(guns[1])=="smg" then
                pair="smg"
                for _,g in pairs(guns) do
                    if (family(short(name(g))) or classify(g,name(g)))=="shotgun" then pair=nil break end
                end
            elseif (r.h.body:find("ARCL6_PlayerCharacter",1,true) or r.h.body:find("Hunter_PlayerCharacter",1,true) or r.h.body:find("Evander_PlayerCharacter",1,true))
                and pairType(guns[1])=="pistol" then pair="pistol" end
        end
        local store,gun
        if pair then gun=guns[1]
        elseif ranged then
            gun=guns[ranged]
            if hand~=ranged then store=ranged end
        elseif heal then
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
            if pairEligible and hand==1 then
                if compact(guns[1]) and score>=0 then store,gun=nil,guns[1]
                elseif d<=1800 then
                    for _,i in ipairs({3,0,2,5}) do
                        if compact(guns[i]) and rating(guns[i],d)>=0 and get(function()return guns[i]:GetClass()end) then
                            store,gun=i,guns[i] break
                        end
                    end
                end
            end
            if not gun then return false end
        end
        local dual=pairEligible and hand==1 and (pair or compact(gun)) and true or false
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
            pairType=pair,ranged=ranged,dual=dual,bow=bow,since=t,deadline=t+(dual and 4 or heal and 4 or bow and 4.75 or 1.8)}

        r.h.weaponNext=t+(ranged and .6 or chi and 1 or 2)
        if not heal and not ranged then r.h.switchAfter=t+(dual and 4 or 7) end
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
        if not p or flush or not other or t<j.since or (j.alt and s.held and s.held[key]) then return done("transition") end
        if get(function()return ps:GetTeam()end)~=j.team or not get(function()local k=other:GetTeam() return (j.heal and k==j.team) or (not j.heal and tri.foe(j.team,k)) end)
            or get(function()return ps.bDoingObjective end)==true then return done("role changed") end
        local oc=get(function()return other:GetOwner()end)
        local target=valid(oc) and botBody(oc,j.target)
        if not target then return done("target gone") end
        local a,b=at(p),at(target)
        if not a or not b or distance(a,b)>(j.vod and vodReach or j.heal and 2000 or j.bow and 7800 or 4800) or not los(c,target) then return done("lost target") end
        if j.ranged and distance(a,b)<=2000 then return done("back in primary range") end
        if j.vod then
            if distance(a,b)<=vodReach then pcall(function()c:StopMovement()end) end
            return punch(c,p,target,j,t,done)
        end
        if j.heal then
            local fraction,hp=health(target)
            j.after=hp
            if not fraction or fraction>=.99 then return done("health limit") end
        end
        if t>=j.deadline or (j.untilTime and t>=j.untilTime) then return done(j.alt and not j.mode and "charge timeout" or "burst finished") end
        local gun=slot(p,j.hand)
        if not gun or name(gun)~=j.gun or (get(function()return gun:GetHolstered()end)==true) then
            if j.mode or t-j.since>=.8 then return done("swap failed") end
            return
        end
        if j.bow then return bowTick(c,p,target,gun,j,t,a,b,done) end
        if j.heal and not medic(gun) then return done("not a beam") end
        local focus=name(get(function() return c:GetFocusActor() end))
        if j.alt and j.charging and focus~=j.target then return done("focus changed") end
        if focus~=j.target and (j.heal or j.alt) then
            j.focus=pcall(function() c:K2_SetFocus(target) end)
            if not j.mode and not j.aimed then j.aimed=true return end
            focus=name(get(function()return c:GetFocusActor()end))
        end
        if focus~=j.target then
            if j.mode or j.charging then return done("focus changed") end
            if not j.heal and focus~="none/unknown" then return done("native combat") end
            j.focus=pcall(function() c:K2_SetFocus(target) end)
            return
        end
        if j.dual then return dualTick(c,p,target,gun,j,t,done) end
        if j.mode then
            if j.alt and not grip(p,gun,j) then return done("grip lost") end
            if j.heal then sustain(c,p,target,gun,j,t) end
            return
        end
        if j.alt then return charge(c,p,ps,gun,j,t,done) end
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
                    local nearest,foe,best=nil,nil,4500
                    for id,op in pairs(players) do
                        if a and tri.foe(m.team,get(function()return op:GetTeam()end)) then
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
                            sprint(p,m,best>vodReach)
                            if best<=vodReach then pcall(function()c:StopMovement()end) end
                            s.weaponJobs=s.weaponJobs or {}
                            j={id=m.id,team=m.team,body=m.body,controller=m.controller,target=m.foe,
                                targetKey=nearest,foe=short(m.foe),vod=true,left=m.left==true,since=t,
                                nextHit=math.max(t,m.cooldown or 0),deadline=t+3.1}
                            m.left=not m.left
                            s.weaponJobs[key]=j
                            log("AI VOD intercept "..m.id.." cm="..math.floor(best))
                        elseif switched or t>=(m.moveAfter or 0) then
                            m.moveAfter=t+.35
                            sprint(p,m,best>vodReach)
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
    -- No stored UObject references. Reacquire only the exact launched actor.
    local function reviewFlight(f,ps,w,t)
        local c=ref(function()return ps:GetOwner()end)
        local p=c and name(c):find("BotAIController",1,true) and botBody(c,f.body)
        if not p or ps:GetTeam()~=f.team or t<f.since then return "cancelled" end
        local count=get(function()return p:GetCurrentGrenadeCount()end)
        if t-f.since>1.6 then return "expired count="..tostring(count) end
        if type(count)~="number" then return end
        local bag=ref(function()return p:GetActorInAttachSlot(6)end)
        if not bag then return end
        local nextItem,state=ref(function()return bag:GetNextAvailableGrenade()end)
        if name(nextItem)==f.item or (not nextItem and not empty(state)) then return end
        local actors=list(f.actorClass)
        if #actors==0 then actors=list("HandGrenadeBase") end
        for _,g in ipairs(actors) do
            if name(g)==f.item and same(g,w) and not dead(g) then
                local _,parent=ref(function()return g:GetAttachParentActor()end)
                if not empty(parent) then return end
                local pos,owner=at(g),at(p)
                if not pos or not owner then return end
                if f.arc then
                    if dist2(pos,f.last)>15^2 or math.abs(pos.Z-f.last.Z)>15 then
                        f.arc=nil -- native movement took over
                    else
                        local dt=math.min(t-f.step,.1)
                        if dt<=0 then return end
                        f.step=t
                        local v=f.velocity
                        local hit={}
                        g:K2_AddActorWorldOffset({X=v.X*dt,Y=v.Y*dt,Z=v.Z*dt-490*dt*dt},true,hit,false)
                        v.Z=v.Z-980*dt
                        pos=at(g)
                        if not pos then return "actor lost" end
                        f.last=pos
                        if hit.bBlockingHit then f.arc=nil end
                    end
                elseif t-f.since>=.12 and dist2(pos,f.origin)<30^2 and not f.assisted then
                    f.assisted=true
                    local root=ref(function()return g.RootComponent end)
                    local physics=get(function()return root:IsSimulatingPhysics()end)
                    if physics==true then
                        root:SetPhysicsLinearVelocity(f.velocity,false,FName("None"))
                        log("AI grenade velocity "..f.id)
                    elseif (physics==false or f.proxy) and get(function()return g:GetActorEnableCollision()end)==true then
                        f.arc,f.last,f.step=true,pos,t
                        log("AI grenade swept throw "..f.id)
                    end
                end
                if f.armed then return not f.arc and "arc finished" or nil end
                if not pos or not owner or dist2(pos,owner)<550^2 or dist2(pos,f.origin)<550^2 then return end
                local v=f.velocity
                if (pos.X-f.origin.X)*v.X+(pos.Y-f.origin.Y)*v.Y<=0 then return end
                if not f.proxy and count>=f.n and query(g,"IsPrimedForThrow")~=true then
                    local check=sig(bag,"Contains")
                    if not check or #check~=1 or check[1][2]~="ObjectProperty" or bag:Contains(g)~=false then return end
                end
                if f.proxy then
                    local trigger=sig(p,"ServerTriggerGrenade")
                    if trigger and #trigger==1 and trigger[1][2]=="ObjectProperty" and trigger[1][1]:lower():find("grenade") then
                        p:ServerTriggerGrenade(g)
                        log("AI grenade triggered launched actor "..f.id)
                    end
                end
                if query(g,"IsPrimedForThrow")==true then
                    if f.arc then f.armed=true return end
                    return "already primed in flight"
                end
                local prime=sig(g,"SetPrimedForThrow")
                if not prime or #prime~=1 or prime[1][2]~="BoolProperty" then return "native flight" end
                g:SetPrimedForThrow(true)
                if f.arc then
                    f.armed=true
                    log("AI grenade prime requested in flight "..f.id)
                    return
                end
                return "prime requested in flight"
            end
        end
    end
    function api.flights(s,w,t,byName,flush)
        for key,f in pairs(s.flights or {}) do
            if flush or not f.review or t-f.review>=.04 or t<f.review then
            f.review=t
            local ok,status=true,"cancelled"
            if not flush and byName[key] then ok,status=pcall(reviewFlight,f,byName[key],w,t) end
            if not ok or status then
                s.flights[key]=nil
                log("AI grenade review "..f.id.." "..f.desc.." "..tostring(status))
            end
        end
        end
    end
    function api.service(s,w,t,flush)
        if not next(s.flights or {}) and not next(s.weaponJobs or {}) and not next(s.brawlers or {}) and not next(s.duels or {}) then return end
        local byName={}
        for _,ps in ipairs(list("PlayerState")) do if same(ps,w) then byName[name(ps)]=ps end end
        api.flights(s,w,t,byName,flush)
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
    api.sprintSignature=function(p)return sig(p,"SetSprintEnabled")end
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
-- Keep the normal tracked-hand locomotion state. Supply only the missing
-- horizontal travel, using the live walking direction and swept capsule.
local trackedRun={held=false}
-- Only claim our own named restriction, or an unset Boolean on the
-- local character. Never clear another system's named restrictions.
function trackedRun.native(p,block)
    local r=trackedRun
    local id=name(p)
    if r.owner~=id then r.owner,r.lock,r.checked=id,nil,nil end
    if block and (r.checked or r.failed==id) then return end
    if not block and not r.lock then r.checked=nil return end
    local mode=r.lock
    if block then
        local a=teamWeapons.sprintSignature(p)
        if a and #a==2 then
            if a[1][2]=="BoolProperty" and a[2][2]=="NameProperty" then mode="bool-name"
            elseif a[2][2]=="BoolProperty" and a[1][2]=="NameProperty" then mode="name-bool" end
        end
        if not mode and get(function()return p.ForcedSprintingDisabled end)==false then mode="flag" end
    end
    local ok,result=pcall(function()
        if mode=="flag" then
            p.ForcedSprintingDisabled=block
            return p.ForcedSprintingDisabled==block
        elseif mode=="bool-name" then return p:SetSprintEnabled(not block,FName("RevivalTrackedRun"))
        elseif mode=="name-bool" then return p:SetSprintEnabled(FName("RevivalTrackedRun"),not block) end
        return false
    end)
    if ok and result~=false then r.lock=block and mode or nil end
    r.checked=block or nil
    log("Tracked sprint native guard="..tostring(r.lock or "none").." requested="..tostring(block))
end
function trackedRun.stop()
    trackedRun.held,trackedRun.body,trackedRun.last,trackedRun.speed=false,nil,nil,nil
    trackedRun.stride=nil
    trackedRun.sampleAt,trackedRun.cm,trackedRun.allowedAt=nil,0,nil
end
function trackedRun.ledge(p,m,now,falling)
    local r=trackedRun
    local old=r.air
    if old then
        if old.id~=name(p) or old.component~=name(m) then r.air=nil return end
        if falling then return end
        r.air=nil
        for key,x in pairs(old.saved) do
            pcall(function()if m[key]==x.set then m[key]=x.before end end)
        end
        return
    end
    if not falling or not r.held or r.body~=name(p) or not r.speed or not r.last
        or now<r.last or now-r.last>.085 or p.bManualCrouch or p.bIsCrouched
        or m.bWantsToCrouch or (p.CrouchAlpha or 0)>.15
        or get(function()return p:IsDashing()end)==true then return end
    local v=p:GetVelocity()
    local speed=math.sqrt(v.X*v.X+v.Y*v.Y)
    local target=r.speed
    if speed<80 or speed>=target or (v.Z or 0)>5 then return end
    local extra=(target-speed)/speed
    local ok=pcall(function()p:LaunchCharacter({X=v.X*extra,Y=v.Y*extra,Z=0},false,false)end)
    if not ok then return end
    r.speed=nil
    local a={id=name(p),component=name(m),saved={}}
    r.air=a
    local function tune(o,k,val)
        pcall(function()
            local before=o[k]
            if type(before)==type(val) and before~=val then
                o[k]=val
                a.saved[k]={before=before,set=o[k]}
            end
        end)
    end
    tuneAir(m,tune)
    local cap=get(function()return m.MaxWalkSpeed end)
    if type(cap)=="number" and cap>0 and cap<target then tune(m,"MaxWalkSpeed",target) end
    log(("Sprint ledge carry %.0f -> %.0f cm/s"):format(speed,target))
end
function trackedRun.advance(pc)
    local r=trackedRun
    if not r.held then return end
    local p=pc:K2_GetPawn()
    if not valid(p) or name(p)~=r.body or dead(p) or not pc:IsLocalController()
        or name(p:GetController())~=name(pc) or get(function()return p:IsUsingImmersiveSprint()end)==true
        or get(function()return p.bImmersiveSprinting end)==true then r.stop() return end
    local now=pc:GetWorld().GameState:GetServerWorldTimeSeconds()
    -- UE4SS may expose World.DeltaTimeSeconds as a TrivialObject.
    -- Use one 120 Hz sample on press, then elapsed server time.
    local dt=r.last and now-r.last or 1/120
    local m=p.CharacterMovement
    if m.MovementMode==3 or get(function()return m:IsFalling()end)==true then
        r.ledge(p,m,now,true)
        return
    end
    r.last,r.speed=now,nil
    if not teamWeapons.grounded(p) or p.bIsCrouched==true or p.bManualCrouch==true or m.bWantsToCrouch==true
        or (p.CrouchAlpha or 0)>.15 or get(function()return p:IsManualCrouching()end)==true
        or get(function()return p:IsDashing()end)==true then return end
    if p.bSprinting==true then
        pcall(function()p:EndSprint()end)
        if p.bSprinting==true then p.bSprinting=false pcall(function()p:OnRep_Sprinting()end) end
    end
    if dt<=0 or dt>.075 then return end
    if get(function()return pc:IsMoveInputIgnored()end)==true then return end
    -- Do not restart the acceleration curve during a short native lockout.
    if not r.lock and get(function()return p:CanSprint()end)==false then
        if not r.allowedAt or now-r.allowedAt>=.35 then
            if not r.sampleAt or now-r.sampleAt>=1 then log("Tracked sprint waiting for CanSprint") r.sampleAt=now end
            return
        end
    else r.allowedAt=now end
    local v=p:GetVelocity()
    local x,y=v.X,v.Y
    local speed=math.sqrt(x*x+y*y)
    if speed<80 or speed>700 then return end
    -- Reach the same speed on the initial click as on a sustained full stick.
    if r.speedOwner~=r.body then
        r.speedOwner,r.limit=r.body,640
        local model=short(r.body):lower()
        if model:find("guardian_playercharacter",1,true) or model:find("thal_playercharacter",1,true) then
            -- Highest observed native Guardian sample. Only accept a lower
            -- curve endpoint in plausible cm/s units, never a normalized ratio.
            r.limit=610
            local curve=ref(function()return p.SprintSpeedCurve end) or ref(function()return m.SprintSpeedCurve end)
            local endpoint=curve and get(function()return curve:GetFloatValue(60)end)
            if type(endpoint)=="number" and endpoint>=350 and endpoint<610 then r.limit=endpoint end
            log("Thal sprint curve="..name(curve).." sample60="..tostring(endpoint).." cap="..r.limit)
        end
    end
    local target=math.min(r.limit or 640,speed*3.2)
    r.speed=math.max(target,speed)
    local extra=math.min(12,(target-speed)*dt)
    if extra<=.01 then return end
    local a=at(p)
    if not a then return end
    local hit={}
    p:K2_AddActorWorldOffset({X=x/speed*extra,Y=y/speed*extra,Z=0},true,hit,false)
    local b=at(p)
    if not b then return end
    local gain=math.max(0,((b.X-a.X)*x+(b.Y-a.Y)*y)/speed)
    if gain>=extra*.5 then
        r.stride=(r.stride or 95)+speed*dt+gain
        if r.stride>=165 then
            r.stride=r.stride-165
            pcall(r.footstep,p,now)
        end
    end
    r.cm=(r.cm or 0)+gain
    if gain<extra*.5 then r.speed=speed end
    if not r.sampleAt or now-r.sampleAt>=.6 then
        log(("Tracked sprint walk=%.0f target=%.0f addedCm=%.1f"):format(speed,target,r.cm))
        r.cm,r.sampleAt=0,now
    end
end
function trackedRun.step(pc)
    local ok,err=pcall(trackedRun.advance,pc)
    if ok then return end
    local r=trackedRun
    local p=ref(function()return pc:K2_GetPawn()end)
    if p and name(p)==r.body then
        r.failed=r.body
        if r.lock then pcall(r.native,p,false) end
    end
    r.stop()
    log("Tracked sprint fallback "..tostring(err):sub(1,150))
end
local stickJump=(function()
    local rise
    local probe,body,armed,readyAt,previous,reported=nil,nil,false,0,nil,false
    local flight
    local function stopSprint(p)
        if get(function()return p.bSprinting end)==true or get(function()return p:IsSprinting()end)==true then
            pcall(function()p:EndSprint()end)
            if get(function()return p.bSprinting end)==true then
                p.bSprinting=false
                pcall(function()p:OnRep_Sprinting()end)
            end
        end
    end
    local airBody,airStart,jumped
    local function blockSprint(pc,p)
        local m=get(function()return p.CharacterMovement end) or ref(function()return p:GetMovementComponent()end)
        local now=get(function()return pc:GetWorld().GameState:GetServerWorldTimeSeconds()end)
        if not m or type(now)~="number" then return false end
        if airBody~=name(p) or (airStart and now<airStart) then
            airBody,airStart,jumped=name(p),nil,nil
        end
        local falling=get(function()return m:IsFalling()end)==true or get(function()return m.MovementMode end)==3
        if falling then
            airStart=airStart or now
            if jumped then jumped="air" end
        elseif jumped~="pending" or now-airStart>.18 then
            airStart,jumped=nil,nil
            return false
        end
        if jumped or now-airStart>=.15-1e-6 then
            stopSprint(p)
            return true
        end
        return false
    end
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
        if (bank[kind.."Rank"] or 0)>=10 or (down and not crouching) then return end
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
            if belongs(id) and (id:lower():find("sprint") or id:lower():find("run")) then
                remember("Sprint",get(function()return notify.FootStepCue end),9)
            end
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
                    local base=id:lower():match("%.([^%.]+)$") or ""
                    if class=="SoundCue" and base:find("footstep") and not (base:find("loop") or base:find("jump") or base:find("land") or base:find("crouch") or base:find("slide")) then
                        remember("Sprint",asset,(base:find("sprint") or base:find("run")) and 10 or 5)
                    end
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
                if kind=="Sprint" then
                    pc:ClientPlaySound(obj,.85,1)
                    if not bank.running then log("Sprint footstep "..name(obj)) bank.running=true end
                    return
                end
                pc:ClientPlaySound(obj,1,1)
                log("Jump audio played "..kind.." "..name(obj))
            end
        end)
        if not ok then bank.safe=false log("Jump audio error "..tostring(err):sub(-200)) end
    end
    trackedRun.footstep=function(p,now) sound(p,"Sprint",now) end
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
        -- Keep steering and collision under native physics after takeoff.
        tuneAir(m,tune)
        tune(p,"bEnableCrouchTracking",false)
        local z=teamWeapons.jumpSpeed(m)
        -- Ground sprint contributes swept distance outside CharacterMovement.
        -- Add only the missing horizontal velocity once, never on later ticks.
        local dx,dy,carry=0,0,0
        if trackedRun.held and trackedRun.body==j.id and trackedRun.speed and trackedRun.last
            and now>=trackedRun.last and now-trackedRun.last<=.075 then
            local v=get(function()return p:GetVelocity()end)
            if v then
                local speed=math.sqrt(v.X*v.X+v.Y*v.Y)
                local target=math.min(640,trackedRun.speed)
                if speed>=80 and speed<target then
                    carry=target-speed
                    dx,dy=v.X*carry/speed,v.Y*carry/speed
                    local cap=get(function()return m.MaxWalkSpeed end)
                    if type(cap)=="number" and cap>0 and cap<target then tune(m,"MaxWalkSpeed",target) end
                end
            end
        end
        stopSprint(p)
        p:LaunchCharacter({X=dx,Y=dy,Z=z},false,true)
        trackedRun.stop()
        log(("Jump sprint carry addedXY=%.1f cm/s"):format(carry))
        airBody,airStart,jumped=name(p),now,"pending"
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
        if not flight and not cameraFX.sliding then pcall(observe,p,now) end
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
    return {blockSprint=blockSprint,reset=function(...) airBody,airStart,jumped=nil,nil,nil return reset(...) end,sample=function(pc)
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
        log(("Slide ledge remaining=%.3f airControl=%s"):format(1.0-age,val(function()return m.AirControl end)))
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
                if now-slide.prev>.12 or now-slide.start>=1.0 or p:GetVelocity().Z>30 then slide=nil return end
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
            local boost=trackedRun.body==id and trackedRun.speed
            if speed>=100 and boost then
                run={t=now,x=x/speed,y=y/speed,speed=boost}
            elseif speed>=250 and (get(function()return p.bSprinting end)==true or get(function()return p:IsSprinting()end)==true) then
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
        if age>=1.0 or dt>.12 or along < -50 or (speed>200 and along<speed*.3) then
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
        local coast=ease((sec-.16)/.84)
        local target=math.min(900+1900*burst,slide.speed*(1+3.00*burst)*(1-.76*coast))
        local cap=8+48*burst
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
-- Standard sprint only. Leave pawn movement, weapon state and tracking data native.
local sprintArms=(function()
    local fields={"SprintArmsBlend","SprintLeftArmBlend","SprintRightArmBlend","bStandardSprinting","bSprinting"}
    local reported={}
    local api={active=false}
    local function clearBlend(anim,key)
        local value=anim[key]
        if type(value)=="number" then
            if value~=0 then anim[key]=0 end
        elseif type(value)=="boolean" then
            if value then anim[key]=false end
        else return false end
        return true
    end
    function api.sample(pc)
        api.active=false
        if not valid(pc) or not pc:IsLocalController() or name(pc):find("Bot",1,true) then return end
        local p=ref(function()return pc:K2_GetPawn()end)
        if not p or dead(p) or spectator(name(p)) or name(p:GetController())~=name(pc) then return end
        if get(function()return p:IsUsingImmersiveSprint()end)==true or
            get(function()return p.bImmersiveSprinting end)==true then return end
        local standard=get(function()return p:IsStandardSprinting()end)
        if standard~=true and not (standard==nil and get(function()return p.bSprinting end)==true
            and (get(function()return p:IsUsingImmersiveSprint()end)==false or get(function()return p.bImmersiveSprinting end)==false)) then return end
        local anim=ref(function()return p.MeshFirstPerson:GetAnimInstance()end)
        local id=short(name(p))
        if not anim then
            if not reported[id] then log("Sprint arms no first-person animation "..id) reported[id]=true end
            return
        end
        local n=0
        for _,key in ipairs(fields) do
            local ok,found=pcall(clearBlend,anim,key)
            if ok and found then n=n+1 end
        end
        -- EHandBlendMode Full=0, Sprint=1. Preserve Bypass and other modes.
        if get(function()return anim.HandBlendMode end)==1 then
            if pcall(function()anim.HandBlendMode=0 end) then n=n+1 end
        end
        api.active=n>0
        local class=short(name(anim))
        if not reported[class] then
            log("Sprint arms "..id.." anim="..class.." controls="..n)
            reported[class]=true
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
    local resume=false
    -- Independent of vest connectivity. Keep only values, never weapon references.
    local fireLock,releaseSamples,shots=false,0,{}
    local function firing(p)
        local live=get(function()return p:IsFiringAWeapon()end)==true
        for _,slot in ipairs({1,4}) do
            local g=get(function()return p:GetWeaponInAttachSlot(slot)end)
            if weaponObject(g) and get(function()return g:GetHolstered()end)~=true then
                local id=name(g)
                local prev=shots[slot]
                local clip,count,active=reading(g,shots,id)
                local tr=get(function()return g.PrimaryTrigger end)
                if active or (valid(tr) and (get(function()return tr.bSimulatingWeaponFire end)==true
                    or get(function()return tr.bTriggerDown end)==true)) or
                    (prev and prev.id==id and ((clip and prev.clip and clip<prev.clip) or
                    (count and prev.count and count>prev.count))) then live=true end
                shots[slot]={id=id,clip=clip,count=count}
            else shots[slot]=nil end
        end
        return live
    end
    local crouched,upSamples=false,0
    local gaps,eligible,stable,assisted=0,0,0,false
    local function armored(p)
        local active=get(function()return p:IsInArmor()end)
        if type(active)=="boolean" then return active end
        if get(function()return p.bIsArmorActive end)==true or get(function()return p.bInArmor end)==true then return true end
        local state=get(function()return p:GetArmorState()end) or get(function()return p.ArmorState end)
        if state==1 or tostring(state)=="EArmorFormState::Active" then return true end
        if name(p):lower():find("bosun") then
            return get(function()return p.Mesh:GetAnimInstance().bInArmor end)==true
        end
        return false
    end
    local pendingCloak,lastPhase
    local function sprintBlock(p)
        local id=short(name(p)):lower()
        local bosun=id:find("bosun_playercharacter",1,true)
        local hunter=id:find("hunter_playercharacter",1,true) or id:find("evander_playercharacter",1,true)
        local guardian=id:find("guardian_playercharacter",1,true) or id:find("thal_playercharacter",1,true)
        if armored(p) then return "Bosun armor" end
        if not (bosun or guardian or hunter) then return end
        local skill=ref(function()return p.QuickSkill end)
        local active=get(function()return p:IsQuickSkillActive(false)end)==true
            or (skill and get(function()return skill:IsSkillActive(false)end)==true)
        if bosun then
            if active or (skill and (get(function()return skill:IsInArmor()end)==true
                or get(function()return skill.ArmorState end)==1)) then return "Bosun armor" end
            return
        end
        if hunter then
            -- The game owns FullCloakDurationBase and its modifiers.
            local cloaked=active or get(function()return p:GetIsCloaked()end)==true
                or get(function()return p:IsCloaked()end)==true
                or (skill and get(function()return skill.bCloakIsActive end)==true)
            local full
            if cloaked then
                full=get(function()return skill:GetIsFullCloaked()end)
                if type(full)~="boolean" then full=get(function()return skill.bIsFullCloak end) end
                if type(full)~="boolean" then full=get(function()return p:GetIsFullCloaked()end) end
                if type(full)~="boolean" then full=get(function()return p.bIsFullCloak end) end
                if type(full)~="boolean" then full=get(function()return p:CanSprintInterruptQuickSkill()end)==false end
            end
            local phase=not cloaked and "off" or full and "full" or "late"
            if phase~=lastPhase then log("Evander cloak "..phase.." skill="..name(skill)) lastPhase=phase end
            if phase=="late" then return "Evander late cloak",skill end
            return
        end
        local actor=skill and ref(function()return skill.SpawnedShieldActor end)
        local enabled=actor and get(function()return actor:IsShieldEnabled()end)
        if enabled==nil and skill then enabled=get(function()return skill:IsShieldEnabled()end) end
        if enabled==nil then enabled=active end
        if enabled==true then return "Thal gun shield" end
    end
    local function cancelSprint(p,reason)
        if not fireLock then log(reason and ("Sprint blocked by "..reason) or "Sprint cancelled by weapon fire") end
        pendingCloak=nil
        fireLock,releaseSamples=true,0
        holding,resume,crouched,upSamples=false,false,false,0
        gaps,eligible,stable,assisted=0,0,0,false
        rearm,known=0,false
        trackedRun.stop()
        if get(function()return p.bSprinting end)==true then
            pcall(function()p:EndSprint()end)
            if p.bSprinting==true then p.bSprinting=false pcall(function()p:OnRep_Sprinting()end) end
        end
    end
    local function reset()
        crouched,upSamples=false,0
        pendingCloak,lastPhase=nil,nil
        fireLock,releaseSamples,shots=false,0,{}
        trackedRun.stop()
        resume=false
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
            -- The bridge reads SteamVR independently. Keep the click on a
            -- private action so neither native sprint handler receives it.
            local private="RevivalTrackedRun"
            local saved={}
            for _,action in ipairs({click,"SprintHold","Sprint","SprintToggle","ToggleSprint"}) do
                if has(action) then saved[#saved+1]=action end
            end
            if #saved>0 then
                local added=not has(private)
                if added then settings:AddActionMapping(binding(private,valve),true) end
                if not has(private) then return end
                restoreIndex=function()
                    for _,action in ipairs(saved) do
                        if not has(action) then settings:AddActionMapping(binding(action,valve),true) end
                        if not has(action) then error("click restore failed") end
                    end
                    if added and has(private) then settings:RemoveActionMapping(binding(private,valve),true) end
                end
                for _,action in ipairs(saved) do
                    settings:RemoveActionMapping(binding(action,valve),true)
                    if has(action) then restoreIndex() restoreIndex=nil return end
                end
            end
            log("Hold sprint Index private="..tostring(has(private)).." native hold="..tostring(has("SprintHold")).." click="..tostring(has(click)))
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
    local function sample(pc,pressed)
        if not enabled or not valid(pc) or get(function()return pc:IsLocalController()end)~=true
            or short(name(pc)):find("BotPlayerController",1,true) then reset() return end
        local p=ref(function()return pc:K2_GetPawn()end)
        if p and dead(p) and trackedRun.owner==name(p) then trackedRun.native(p,false) end
        if not p or dead(p) or name(get(function()return p:GetController()end))~=name(pc)
            or spectator(name(p)) then reset() return end
        local airBlocked=stickJump.blockSprint(pc,p)
        if get(function()return p:IsUsingImmersiveSprint()end)==true or
            get(function()return p.bImmersiveSprinting end)==true then
            trackedRun.native(p,false)
            if restoreIndex then
                if pcall(restoreIndex) then restoreIndex=nil prepared=false attempts=0
                else log("Hold sprint click restore failed") end
            end
            if body~=name(p) then log("Hold sprint immersive skipped") end
            reset() body=name(p) return
        end
        if name(p)~=body then reset() body=name(p) end
        local vr=pressed or direct()
        if not prepared and attempts<3 then
            local ok,err=pcall(prepare,probe and true or false)
            if not ok then log("Hold sprint setup "..tostring(err):sub(1,120)) end
        end
        if probe and vr and vr~="offline" and get(function()return p.CharacterMovement end) then
            trackedRun.native(p,true)
        elseif trackedRun.lock then trackedRun.native(p,false) end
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
        if trackedRun.air then
            local m=p.CharacterMovement
            if m and m.MovementMode~=3 and get(function()return m:IsFalling()end)~=true then
                trackedRun.ledge(p,m,0,false)
            end
        end
        local shooting=firing(p)
        local reason,cloak=sprintBlock(p)
        if not down or reason~="Evander late cloak" then pendingCloak=nil end
        if reason=="Evander late cloak" and down and not shooting and not holding and not fireLock then
            -- A sustained click at expiry must not break cloak. A new click
            -- requests deactivation once and waits for native confirmation.
            if not pendingCloak then
                pendingCloak=true
                local ok=cloak and pcall(function()cloak:DeactivateSkill()end)
                if not ok and get(function()return p:IsQuickSkillActive(false)end)==true then
                    pcall(function()p:QuickSkillPressed() p:QuickSkillReleased()end)
                end
                log("Evander sprint requested cloak release")
            end
            reason=sprintBlock(p)
            if reason then return end
            pendingCloak=nil
        end
        if (shooting or reason) and (down or holding or trackedRun.held or p.bSprinting==true) then
            cancelSprint(p,reason)
            return
        end
        if fireLock then
            if down then releaseSamples=0 return end
            if vr=="stick-up" or vr=="action-up" or (not usedVR and readable) then
                releaseSamples=releaseSamples+1
                if not usedVR or releaseSamples>=3 then fireLock=false end
            end
            return
        end
        local active=get(function()return p.bSprinting end)
        local m=get(function()return p.CharacterMovement end)
        local falling=airBlocked or (m and (get(function()return m:IsFalling()end)==true or get(function()return m.MovementMode end)==3))
        local low=get(function()return p.bManualCrouch end)==true or get(function()return p.bIsCrouched end)==true
            or get(function()return p:IsManualCrouching()end)==true or get(function()return m.bWantsToCrouch end)==true
            or (get(function()return p.CrouchAlpha end) or 0)>=.52
        -- Detect a new click separately from the longer sprint-release filter.
        crouched=low and not falling
        if not crouched then upSamples=0
        elseif down then
            if not holding or upSamples>=3 or gaps>=2 then
                pcall(function()p:SetManualCrouching(false)end)
                pcall(function()p:UnCrouch(false)end)
                log("Sprint click requested stand")
            end
            upSamples=0
        elseif vr=="stick-up" or vr=="action-up" then
            upSamples=math.min(3,upSamples+1)
        end
        if m and (trackedRun.air or (falling and not low and trackedRun.held)) then
            local clock=get(function()return pc:GetWorld().GameState:GetServerWorldTimeSeconds()end)
            if type(clock)=="number" then trackedRun.ledge(p,m,clock,falling) end
        end
        if falling or low then trackedRun.stop() end
        if down and (falling or low) then
            holding,activeKey,known,resume=true,down,active,true
            gaps,eligible,stable,assisted=0,0,0,false
            return
        end
        -- Ignore transient up samples only on a connected SteamVR hold.
        if holding and usedVR and not down then
            gaps=gaps+1
            if gaps<4 then return end
        end
        if not down then trackedRun.stop() end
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
            if trackedRun.failed~=body and m and get(function()return pc:GetWorld().GameState:GetServerWorldTimeSeconds()end)
                and get(function()return p:GetVelocity()end) and get(function()return p.K2_AddActorWorldOffset end) then
                holding,activeKey,rearm,known,resume=true,down,0,active,false
                trackedRun.body,trackedRun.held=body,true
                trackedRun.step(pc)
                if trackedRun.failed~=body then return end
            end
            if resume then
                holding,activeKey,rearm=true,down,0
                if active==true then resume=false
                elseif active==false and get(function()return p:CanSprint()end)==true then
                    p.bSprinting=true
                    pcall(function()p:OnRep_Sprinting()end)
                    resume,assisted,known=false,true,true
                    log("Hold sprint resumed "..down)
                end
                return
            end
            if probe and trackedRun.failed~=body then
                -- Normal starts remain native when the bridge is present.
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
            resume=false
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
    local function quickPress(pc)
        if trackedRun.held then
            local p=ref(function()return pc:K2_GetPawn()end)
            if p and name(p)==body then
                local reason=sprintBlock(p)
                if reason or firing(p) then cancelSprint(p,reason) return end
            end
            trackedRun.step(pc)
            return
        end
        if not body or not probe or (holding and not crouched) then return end
        local state=direct()
        if fireLock then
            if state=="stick-up" or state=="action-up" then
                releaseSamples=releaseSamples+1
                if releaseSamples>=3 then fireLock=false end
            else releaseSamples=0 end
            return
        end
        if holding and crouched then
            if state=="stick-up" or state=="action-up" then
                upSamples=math.min(3,upSamples+1)
                return
            end
            if upSamples<3 then upSamples=0 return end
        end
        if state=="stick" or state=="action" then sample(pc,state) end
    end
    return {quickPress=quickPress,sample=sample,reset=reset,active=function()return holding end}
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

tri.ffaTitle="Free-For-All"
tri.ffaDesc="Solo Deathmatch. Everyone is an opponent. VOD and Chi are unavailable."
function tri.blocked(id)
    return id=="Bones" or id=="Chi" or id=="VOD" or id=="Profession8"
end
function tri.draft(s,w,pc,t)
    if t<(s.draftAt or 0) then return end
    s.draftAt=t+.5
    s.kits=s.kits or catalog()
    s.botPicks=s.botPicks or {}
    local pool={}
    for _,id in ipairs(classes) do
        if not tri.blocked(id) and s.kits[id] then pool[#pool+1]=id end
    end
    if #pool==0 then s.kits=nil s.draftAt=t+2 return end
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local old=nextPick(ps)
            local human=name(ps)==name(pc.PlayerState)
            if tri.blocked(old) or (not human and old=="Vampire") then
                local id=pool[draw(#pool)]
                local ok=assignBot(s,{ps=ps,pick=old,key=name(ps),team=ps:GetTeam()},id)
                log("FFA replacement "..old.." -> "..id.." accepted="..tostring(ok))
            end
        end
    end
end
-- Distances in cm. Treat vertically stacked positions conservatively.
function tri.clearance(q,occupied)
    local d=math.huge
    for _,p in ipairs(occupied) do d=math.min(d,dist2(p,q)) end
    return d
end
function tri.best(points,occupied)
    local best,score=nil,-1
    for _,q in ipairs(points) do
        local d=tri.clearance(q,occupied)
        if d>score then best,score=q,d end
    end
    return best,score
end
function tri.seed(s,w,gs)
    if s.seeded then return end
    s.points=s.points or {}
    s.anchor=s.anchor or position(w)
    if not s.anchor then return end
    for i=1,6 do
        local p=randomPoint(w,s.anchor,12500,false)
        if p and tri.clearance(p,s.points)>300^2 then table.insert(s.points,p) end
    end
    if #s.points<48 then return end
    s.seeded=true
    local cls=StaticFindObject("/Script/Firestorm.FirestormPlayerStart")
    if not valid(cls) then return end
    local used={}
    for k=0,11 do
        local q,d=tri.best(s.points,used)
        if not q or d<500^2 then break end
        local yaw=math.deg(math.atan(s.anchor.Y-q.Y,s.anchor.X-q.X))
        local a=w:SpawnActor(cls,q,{Pitch=0,Yaw=yaw,Roll=0})
        if valid(a) then
            a.bAllowAnyTeam=true
            a.bSpecialCasePlayerStart=false
            if type(a.Team)=="number" then
                a.Team=k
                local pool=poolFor(gs,k)
                if pool and type(a.Pool)=="number" then a.Pool=pool end
                if a.Team==k then a.bAllowAnyTeam=false end
            end
            used[#used+1]=q
        end
    end
    log("FFA distributed starts="..#used)
end
function tri.space(s,w)
    local rows,seen={},{}
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local pawn=get(function()return ps:GetOwner():K2_GetPawn()end)
            local p=valid(pawn) and not spectator(name(pawn)) and not dead(pawn) and at(pawn)
            if p then
                local id=name(pawn)
                seen[id]=true
                rows[#rows+1]={pawn=pawn,pos=p,fresh=not (s.spawnSeen or {})[id]}
            end
        end
    end
    s.spawnSeen=seen
    for _,r in ipairs(rows) do
        if r.fresh then
            local occupied={}
            for _,v in ipairs(rows) do if v~=r then occupied[#occupied+1]=v.pos end end
            local before=tri.clearance(r.pos,occupied)
            if before<1200^2 then
                local opts={}
                for i=1,16 do
                    local q=randomPoint(w,r.pos,10000,false)
                    if q then opts[#opts+1]=q end
                end
                for i=1,3 do
                    local best,d=tri.best(opts,occupied)
                    if not best or d<=before then break end
                    if get(function()return r.pawn:K2_TeleportTo(best,r.pawn:K2_GetActorRotation())end)==true then
                        r.pos=at(r.pawn) or best
                        break
                    end
                    for j,q in ipairs(opts) do if q==best then table.remove(opts,j) break end end
                end
                log("FFA spawn nearest cm "..math.floor(math.sqrt(before)).." -> "..math.floor(math.sqrt(tri.clearance(r.pos,occupied))))
            end
        end
    end
end

function tri.combat(s,w,pc,t)
    if t<(s.nextCombat or 0) then return end
    s.nextCombat=t+.65
    local live={}
    for _,ps in ipairs(list("PlayerState")) do
        if same(ps,w) then
            local c=ref(function()return ps:GetOwner()end)
            local human=name(ps)==name(pc.PlayerState)
            if c and same(c,w) and (human or name(c):find("BotAIController",1,true)) and name(c.PlayerState)==name(ps) then
                local r=inspect(s,c,ps,human,t)
                if r.live and r.pos and tri.palette[r.team] then live[#live+1]=r end
            end
        end
    end
    if s.ffa and s.active and t-s.active>=3 then
        local ok,err=pcall(teamWeapons.duels,s,live,t)
        if not ok and not s.duelError then s.duelError=true log("FFA strafe scan "..tostring(err):sub(-120)) end
    end
    pcall(smoke.combat,s,w,t,live)
    if not s.ffa and t>=(s.dronePoll or 0) then
        s.dronePoll=t+1.9
        local ok,err=pcall(teamWeapons.watchDrone,s,w,live,t)
        if not ok and not s.droneError then s.droneError=true log("Uplink pickup check "..tostring(err)) end
    end
    if not s.center and #live>=6 then
        local x,y=0,0
        for _,r in ipairs(live) do x=x+r.pos.X y=y+r.pos.Y end
        s.center={X=x/#live,Y=y/#live}
    end
    for _,r in ipairs(live) do
        local h=r.h
        if not r.human then
            local started,dashing=pcall(teamWeapons.tryDash,s,r,live,t)
            if not started and not s.dashError then s.dashError=true log("AI dash error "..tostring(dashing)) end
            local moved,moveErr=pcall(teamWeapons.evade,s,r,live,t)
            if not moved and not s.evadeError then s.evadeError=true log("AI evasion error "..tostring(moveErr):sub(1,140)) end
            if h.stable==1 or h.spawnBody~=h.body then
                h.spawnBody,h.startPos,h.checkAt,h.leftSpawn,h.chase,h.routeStart=h.body,r.pos,t+5,false,nil,nil
                log(string.format("FFA spawn %s %s %.0f %.0f %.0f",tri.palette[r.team][1],r.id,r.pos.X,r.pos.Y,r.pos.Z))
            end
            if not h.leftSpawn and dist2(r.pos,h.startPos)>350^2 then
                h.leftSpawn=true
                log("FFA departed "..tri.palette[r.team][1].." "..r.id)
            end
            local vod=h.body:find("Profession8_PlayerCharacter",1,true) or h.body:find("VOD_PlayerCharacter",1,true)
            if vod then
                local ok,err=pcall(teamWeapons.plan,s,r,live,t)
                if not ok and not h.planError then h.planError=true log("FFA VOD "..tostring(err)) end
            end
            if not h.leftSpawn and t>=h.checkAt and not (s.weaponJobs and s.weaponJobs[name(r.ps)])
                and get(function()return r.ps.bDoingObjective end)~=true then
                h.checkAt=t+4
                local best,near=nil,math.huge
                for _,v in ipairs(live) do
                    if tri.foe(r.team,v.team) then
                        local d=dist2(r.pos,v.pos)
                        if d<near then best,near=v,d end
                    end
                end
                if best and near>800^2 then
                    h.tries=(h.tries or 0)+1
                    local sent=h.tries%2==1 and pcall(function()
                        StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToActor(r.c,best.c:K2_GetPawn())
                    end)
                    if not sent then pcall(advance,r,w,s,t) end
                    log("FFA spawn retry "..tri.palette[r.team][1].." "..r.id.." "..h.tries)
                end
            end
        end
    end
end

-- Only mutate a live world's effects manager. Never retain a UObject across travel.
local bulletMarks=(function()
    local function matches(path)
        local n=path:lower():gsub("[^%w]","")
        for _,term in ipairs({"blood","footstep","footprint","splat","scorch","explosion","melee","slam","spray","grenade"}) do
            if n:find(term,1,true) then return false end
        end
        for _,term in ipairs({"bullet","gunshot","gunhit","weaponimpact","projectilehit","projectileimpact","shotmark","shotimpact","impacthole","decalimpact","impactdecal"}) do
            if n:find(term,1,true) then return true end
        end
        return false
    end
    local function update(state,w,gs,gm,t)
        if state.markNext and t<state.markNext then return end
        state.markNext=t+3
        local mgr=ref(function()return gs.EffectsManager end) or ref(function()return gm.EffectsManager end)
        if not mgr or not same(mgr,w) then
            mgr=nil
            for _,candidate in ipairs(list("EffectsManager")) do
                if same(candidate,w) then mgr=candidate break end
            end
        end
        if not mgr then
            if not state.markMissing then log("Bullet holes waiting for EffectsManager") state.markMissing=true end
            return
        end
        local key=name(mgr)
        local report=state.markReport~=key
        local changed=0
        mgr.DecalTypes:ForEach(function(index,entry)
            local row=entry:get()
            local keep,first=false,nil
            row.DecalMaterials:ForEach(function(_,item)
                local mat=item:get()
                local id=name(mat)
                first=first or id
                local path=id:match("^%S+ (/.+)$")
                local n=id:lower():gsub("[^%w]","")
                if n:find("footstep") or n:find("footprint") or n:find("bootprint") or n:find("shoeprint") then
                    keep=keep or cameraFX.footprints
                elseif n:find("blood") or n:find("gore") or n:find("splatter") then
                    keep=keep or cameraFX.blood
                elseif n:find("scorch") or n:find("explosion") or n:find("blastmark") or n:find("burnmark") or n:find("grenadedecal") then
                    keep=keep or cameraFX.blasts
                    state.scorchPath=path or state.scorchPath
                elseif matches(id) then
                    keep=keep or cameraFX.bullets
                    state.impactPath=state.impactPath or path
                end
            end)
            if keep then
                -- Avoid zero lifetime (some pools interpret it as immediate expiry).
                -- Grow ahead of actual usage without preallocating a giant pool.
                local used=get(function()return row.Decals:GetArrayNum()end) or get(function()return #row.Decals end)
                local quota=type(used)=="number" and used+1024 or (state.markReserve or 1024)
                -- No pair of normalized surface normals can reach a dot product of 2.
                if type(row.DecalOverlapNormalDot)=="number" then row.DecalOverlapNormalDot=2 end
                if type(row.DecalOverlapPercentage)=="number" then row.DecalOverlapPercentage=0 end
                if row.LifeTime~=100000000 then row.LifeTime=100000000 end
                if row.OpacityFadeTime~=0 then row.OpacityFadeTime=0 end
                if not used or used+256>=row.DecalQuota then row.DecalQuota=math.max(row.DecalQuota,quota) end
                if row.LifeTime==100000000 and row.DecalQuota>=(used or 0) then changed=changed+1 end
            end
            if report then log("Bullet holes group "..tostring(index).." keep="..tostring(keep).." material="..tostring(first)) end
        end)
        if report or state.markCount~=changed then log("Persistent decal groups="..changed.." "..short(key)) end
        state.markReserve=(state.markReserve or 1024)+1024
        state.markReport,state.markCount=key,changed
    end
    return function(state,w,gs,gm,t)
        local ok,err=pcall(update,state,w,gs,gm,t)
        if not ok and not state.markError then state.markError=true log("Bullet holes error "..tostring(err):sub(-180)) end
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
        if terminal and not terminal.travel and not terminal.request then sprintWorld=name(w) bulletMarks(terminal,w,gs,gm,terminal.time) end
        session=nil
        if terminal and (cameraFX.enabled or cameraFX.blasts or smoke.fog or recoilScale>0) and not terminal.request and not terminal.travel and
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
        session={ffa=tri.solo and tri.target==playlist[index].map and playlist[index].mode==modes[3],trial=tri.solo and playlist[index].mode==modes[3] and tri.target==playlist[index].map,index=index,key=name(gm),marks={},count=0,history={},serial=0}
    end
    local s=session
    if not s.travel then bulletMarks(s,w,gs,gm,t) end
    s.thunder=playlist[index].map=="PL_Endeavor_P"
    s.time=t
    s.motionEnabled=false
    if next(s.evasion or {}) and (phase~="InProgress" or s.travel or s.switching or get(function()return gs:IsMatchBetweenRounds()end) or get(function()return gs:IsInPostMatchLinger()end)) then
        local byName={}
        for _,ps in ipairs(list("PlayerState")) do if same(ps,w) then byName[name(ps)]=ps end end
        teamWeapons.evasionTick(s,w,t,byName,true)
    end
    if next(s.dashes or {}) or (s.flights and next(s.flights)) or (s.held and next(s.held)) or (s.weaponJobs and next(s.weaponJobs)) or (s.brawlers and next(s.brawlers)) then
        local flush=phase~="InProgress" or s.travel~=nil or s.switching==true
            or get(function() return gs:IsMatchBetweenRounds() end)==true
            or get(function() return gs:IsInPostMatchLinger() end)==true
        if next(s.dashes or {}) then
            local players={}
            for _,ps in ipairs(list("PlayerState")) do if same(ps,w) then players[name(ps)]=ps end end
            for k,j in pairs(s.dashes) do
                if flush or t-j.start>1.6 then
                    pcall(teamWeapons.cancelDash,j,players[k])
                    s.dashes[k]=nil
                end
            end
        end
        finishSkills(s,w,t,flush)
        teamWeapons.service(s,w,t,flush)
    end
    if pending and (index~=pending.from or phase=="PreMatchCountdown" or phase=="WaitingToStart") then
        log("rotation arrived "..playlist[index].label)
        pending=nil
    end
    if phase=="InProgress" and not s.travel and not s.switching and gm.NumPlayers==1 then
        tri.keepSkins(s,w,pc)
    end
    if terminal then log("entered match "..playlist[index].label) terminal=nil end
    if s.trial then
        terminal=nil
        tri.poll(s,w,gm,gs,pc,t,phase)
        local rendered,why=pcall(tri.ui,s,w,gs,pc,t)
        if not rendered and not s.uiError then s.uiError=true log("FFA UI error "..tostring(why)) end
        if phase=="PreMatchCountdown" then
            s.countdown=s.countdown or t
            if s.ffa then
                tri.draft(s,w,pc,t)
                if s.balanced then tri.seed(s,w,gs) end
            elseif s.balanced then randomRoster(s,w,pc,t) end
        elseif phase=="InProgress" and not get(function()return gs:HasMatchEnded()end) then
            s.played=true
            sprintWorld=name(w)
            s.motionEnabled=true
            s.motionWorld=sprintWorld
            s.active=s.active or t
            if s.ffa then
                if s.balanced then tri.space(s,w) end
                tri.draft(s,w,pc,t)
            end
            if s.balanced then tri.combat(s,w,pc,t) end
        elseif s.played and s.balanced and (phase=="WaitingPostMatch" or phase=="PostMatch" or get(function()return gs:HasMatchEnded()end)) then
            finish(s,w,gs,pc,t)
        end
        return
    end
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
    if ready and (cameraFX.enabled or cameraFX.blasts or smoke.fog or recoilScale>0 or impact.power>0) and not s.shotError then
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
    if s.sample and t-s.sample<(heist and 0.48 or 1.9) then
        local ok,err=pcall(teamWeapons.travelCheck,s,w,t)
        if not ok and not s.travelCheckError then s.travelCheckError=true log("AI slide check "..tostring(err)) end
        return
    end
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
    pcall(smoke.combat,s,w,t,live)
    if playlist[index].mode==modes[1] then
        local ok,err=pcall(teamWeapons.watchDrone,s,w,live,t)
        if not ok and not s.droneError then s.droneError=true log("Uplink pickup check "..tostring(err)) end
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
        if not r.human then
            local tactical=t>=(r.h.nextTactics or 0)
            if tactical then
            local started,dashing=pcall(teamWeapons.tryDash,s,r,live,t)
            if not started and not s.dashError then s.dashError=true log("AI dash error "..tostring(dashing)) end
            end
            local moved,moveErr=pcall(teamWeapons.evade,s,r,live,t)
            if not moved and not s.evadeError then s.evadeError=true log("AI evasion error "..tostring(moveErr):sub(1,140)) end
            if tactical then r.h.nextTactics=t+1.25 end
            if tactical and not (s.evasion and s.evasion[name(r.ps)] and s.evasion[name(r.ps)].botSlide) and not (s.dashes and s.dashes[name(r.ps)]) then candidates[#candidates+1]=r end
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
log("Loaded v1.54. Startup hold: 20 seconds before first game poll.")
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
        if teamWeapons.arcPending(session) then pcall(teamWeapons.frame,session,true) end
        if not sprintWorld or not (holdSprint.quickPress or trackedRun.held or crouchSlide.active() or sprintArms.active) then return end
        local pc=controller(false)
        if valid(pc) and name(pc:GetWorld())==sprintWorld then
            if holdSprint.quickPress then holdSprint.quickPress(pc) end
            if sprintArms.active then pcall(sprintArms.sample,pc) end
            if crouchSlide.active() then crouchSlide.sample(pc,session,terminal) end
        else sprintArms.active=false crouchSlide.reset() end
        return
    end
    if main then
        i=i+1
        tick(i)
    end
    sprintArms.active=false
    if sprintWorld then
        local ok,err=pcall(function()
            local pc=controller(false)
            if valid(pc) and name(pc:GetWorld())==sprintWorld then
                crouchSlide.sample(pc,session,terminal)
                cameraFX.sliding=crouchSlide.active()
                holdSprint.sample(pc)
                pcall(sprintArms.sample,pc)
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
    cameraFX.sliding=crouchSlide.active()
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
    if slideOnly and (skipPolls>0 or ((not sprintWorld or not ((holdSprint and holdSprint.quickPress) or (trackedRun and trackedRun.held) or crouchSlide.active() or (sprintArms and sprintArms.active))) and not (session and teamWeapons.arcPending(session)))) then return false end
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
    if not main and not sprintWorld and not shotSession and not (session and session.motionEnabled and (session.strides or session.brawlers or next(session.dashes or {}))) then return false end
    waiting=0
    generation=generation+1
    local ticket=generation
    queued=true
    local scheduled,why=pcall(function()
        ExecuteInGameThread(function()
            if ticket~=generation then return end
            -- All references expire before returning to Unreal, even on errors.
            frameCache={}
            local ok,err=pcall(dispatch,main,slideOnly)
            frameCache=nil
            queued=false
            if not ok then crouchSlide.reset() shotSession=nil log("tick failed "..tostring(err):sub(-150)) end
        end)
    end)
    if not scheduled then queued=false log("schedule failed "..tostring(why):sub(-120)) end
    return false
end)
