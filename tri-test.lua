local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local tri,refresh,selected,travel=assert(load(code.."\nreturn tri,refreshCard,selected,travel"))()
function FName(s)return {ToString=function()return s end} end
FText=FName
local function block(s)return {Text=FName(s),SetText=function(self,x)self.Text=x end} end
local function card()return {IsValid=function()return true end,Title=block("All Modes"),Description=block("old"),PlaylistName=FName("AllModes")} end
local ui={CurrentPlaylistIndex=0,AvailablePlayListNames={FName("Other"),FName("AllModes"),FName("TDM")},UI_PlaylistItem_Selected=card(),UI_PlaylistItem_Left01=card(),JoinButton={ButtonText=block("Join Game")}}
local r={}
refresh(ui,r)
assert(r.ffa==4 and r.slot==0 and selected(ui,r))
assert(ui.UI_PlaylistItem_Left01.Title.Text:ToString()==tri.ffaTitle)
ui.CurrentPlaylistIndex=r.ffa
refresh(ui,r)
assert(selected(ui,r) and ui.UI_PlaylistItem_Selected.Title.Text:ToString()==tri.ffaTitle)
ui.bSlideAnimPlaying=true assert(not selected(ui,r)) ui.bSlideAnimPlaying=false
ui.CurrentPlaylistIndex=1 assert(not selected(ui,r))
local r2={} refresh(ui,r2) assert(r2.ffa==4 and #ui.AvailablePlayListNames==5)
assert(tri.pick().ffa)
assert(tri.kind("UI_Scoreboard_C")=="board" and tri.kind("UI_WeaponScore_C")=="gun" and not tri.kind("UI_ScoreboardEntry_C"))
local serial=0
local function obj(c)
    serial=serial+1
    local id=c.." "..serial
    local a={children={}}
    function a:IsValid()return true end
    function a:GetFullName()return id end
    function a:AddChildToCanvas(child)table.insert(self.children,child)return self end
    function a:GetChildAt(i)return self.children[i+1]end
    function a:GetChildrenCount()return #self.children end
    function a:SetContent(child)self.child=child end
    function a:GetContent()return self.child end
    function a:SetText(v)self.label=v:ToString()end
    function a:SetBrushFromTexture(tex)self.tex=tex end
    function a:SetBrushColor(v)self.color=v end
    for _,method in ipairs({"SetVisibility","SetAnchors","SetOffsets","SetZOrder","SetJustification","SetColorAndOpacity","SetStretch"})do a[method]=function()end end
    return a
end
function StaticFindObject(path)return path end
function StaticConstructObject(c)return obj(c)end
local cache={}
assert(tri.kind("UI_ScoreboardMatchProgress_C")=="gun")
local moves=0
local testWorld=obj("World")
local function actor(c)
 local a=obj(c)
 function a:GetWorld()return testWorld end
 return a
end
local function makePlayer(k,x)
 local ps,c,p=actor("PS"),actor("BotAIController"),actor("Guardian")
 c.PlayerState=ps
 function ps:GetOwner()return c end
 function ps:GetTeam()return k end
 function c:K2_GetPawn()return p end
 function p:GetController()return c end
 function p:K2_GetActorLocation()return {X=x,Y=0,Z=0} end
 return ps
end
local testPC={}
ui.CurrentPlaylistIndex=r2.ffa
refresh(ui,r2)
assert(r2.ffa==4 and selected(ui,r2) and ui.UI_PlaylistItem_Selected.Title.Text:ToString()=="Free-For-All")
local d=tri.pick(nil,true)
for i=1,60 do local n=tri.pick(d,true) assert(n.map~=d.map and n.ffa and n.mode=="TeamDeathmatch_GameModeBP") d=n end
assert(tri.blocked("Bones") and tri.blocked("VOD") and tri.blocked("Chi") and not tri.blocked("Salters"))
local g={MaxTeams=2,BotBackfillSize=6,NumPlayers=1,NumBots=0}
local gs2={MatchTeamScoreList={},TeamSpawnPoolList={}}
local solo={trial=true,ffa=true}
tri.configure(solo,g,gs2,"WaitingToStart")
assert(g.MaxTeams==12 and g.BotBackfillSize==1)
local people={}
function FindAllOf(c)if c=="PlayerState" then return people end end
for i=1,12 do
 people[i]=makePlayer(i-1,0)
 gs2.MatchTeamScoreList[i]=i
 gs2.TeamSpawnPoolList[i]=0
end
g.NumBots=11
testPC.PlayerState=people[1]
tri.poll(solo,testWorld,g,gs2,testPC,0,"InProgress")
assert(solo.balanced)
local ranked=tri.snapshot(testWorld,gs2,testPC,true)
assert(#ranked==12 and ranked[1].score==12)
function StaticFindObject(path)return path end
local screen=obj("CanvasPanel")
tri.paint({WidgetTree={RootWidget=screen}},"board",ranked,{})
assert(#screen.children[1].children==9+12*9)
local points,used={},{}
for i=1,12 do points[i]={X=i*1500,Y=0,Z=0} end
for i=1,12 do local q,gap=tri.best(points,used) assert(gap>=1500^2) used[i]=q end
local moved=0
local nav=obj("NavigationSystemV1")
local seq=0
function nav:K2_GetRandomReachablePointInRadius(w,p,out)
 seq=seq+1
 out.X=6000*math.cos(seq*math.pi/8) out.Y=6000*math.sin(seq*math.pi/8) out.Z=0
 return true
end
function StaticFindObject()return nav end
for _,ps in ipairs(people) do
 local pawn=ps:GetOwner():K2_GetPawn()
 function pawn:K2_GetActorRotation()return {} end
 function pawn:K2_TeleportTo(q) moved=moved+1 self.K2_GetActorLocation=function()return q end return true end
end
tri.space(solo,testWorld)
assert(moved==11)
tri.space(solo,testWorld)
assert(moved==11)
-- Regression: team totals stay zero while individual kills change.
for i=1,12 do gs2.MatchTeamScoreList[i]=0 people[i].Kills=0 people[i].PlayerScore=500 end
people[7].Deaths=3 people[7].Assists=5
people[7].GetProfession=function()return FName("Hunter")end
solo.kits={Hunter={icon="/Game/HunterIcon"}}
people[7].Kills=4 people[1].Kills=2
local function refreshFFA()
 local board=assert(tri.snapshot(testWorld,gs2,testPC,true,solo))
 assert(board.source=="kills" and board[12].score==0)
 return board
end
local board=refreshFFA()
assert(board[1].id==6 and board[1].score==4 and board[2].score==2)
local full={WidgetTree={RootWidget=obj("CanvasPanel")}}
local compact={WidgetTree={RootWidget=obj("CanvasPanel")}}
local icon=obj("Texture2D")
function StaticFindObject(path)if path=="/Game/HunterIcon" then return icon end return path end
local function render(top,second)
 tri.paint(full,"board",board,cache)
 tri.paint(compact,"gun",board,cache)
 local gun=compact.WidgetTree.RootWidget.children[1].children
 assert(gun[1].child.child.label==top and gun[2].child.child.label==second)
 local cells=full.WidgetTree.RootWidget.children[1].children
 assert(#cells==117 and cells[16].child.label==top)
 local offset=top=="4" and 0 or 9
 assert(cells[12+offset].tex==icon and cells[17+offset].child.label=="3" and cells[18+offset].child.label=="5")
 assert(cells[19-offset].color.R==.42 and cells[15].child.label=="500")
end
-- Supply unique identities to exercise cached updates.
full.GetFullName=function()return "Full" end
compact.GetFullName=function()return "Compact" end
full.IsValid=function()return true end
compact.IsValid=full.IsValid
render("4","2")
people[1].Kills=6
board=refreshFFA()
assert(board[1].id==0 and board[2].id==6)
render("6","4")
for i=1,12 do people[i].Kills=0 end
gs2.RoundTeamScoreList={1,0,0,0,0,0,0,0,0,0,0,0}
assert(tri.snapshot(testWorld,gs2,testPC,true).source=="round")
