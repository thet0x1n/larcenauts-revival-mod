-- Mock UE4SS reflection and gameplay, including both teams and a human patient.
local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v0%.72%.'));f:close()
local api=assert(load(code.."\nreturn teamWeapons"))()
local function obj(n)
 return {GetFullName=function()return n end,IsValid=function()return true end}
end
local function fn(args,action)
 local o={}
 function o:ForEachProperty(cb)
    for _,a in ipairs(args) do
        local function field(n) return {GetFName=function()return {ToString=function()return n end}end} end
        local p=field(a[1]); p.GetClass=function()return field(a[2])end
        cb(p)
    end
 end
 return setmetatable(o,{__call=function(_,...) return action(...) end})
end
local w=obj("world")
local roster={}
function FindAllOf(k) if k=="PlayerState" then return roster end return {} end
local function row(id,team,hp,x,person)
 local ps=obj("state "..id)
 local c=obj((person and "PlayerController " or "BotAIController ")..id)
 local p=obj(id.." "..team)
 local r={id=id,c=c,ps=ps,team=team,human=person,live=true,h={body=p:GetFullName(),stable=4},pos={X=x,Y=0,Z=0}}
 c.PlayerState=ps
 function ps:GetOwner()return c end
 function ps:GetWorld()return w end
 function ps:GetTeam()return r.team end
 function c:K2_GetPawn()return p end
 function c:LineOfSightTo(other)return not other.hidden end
 function c:K2_SetFocus(a)self.focus=a end
 function c:GetFocusActor()return self.focus end
 function c:K2_ClearFocus()self.focus=nil end
 function p:GetController()return c end
 p.hp=hp
 function p:GetHealth()return self.hp end
 function p:GetMaxHealth()return 100 end
 function p:K2_GetActorLocation()return r.pos end
 p.slots={}
 function p:GetWeaponInAttachSlot(i)return self.slots[i]end
 p.SwapAttachmentSlots_Common=fn({{"Slot1","ByteProperty"},{"Slot2","ByteProperty"}},function(self,i,j)
    assert(not person)
    if self.reject then return false end
    self.slots[i],self.slots[j]=self.slots[j],self.slots[i]
 end)
 roster[#roster+1]=ps
 return r,p
end
local nav=obj("nav")
function StaticFindObject()return nav end
function nav:K2_ProjectPointToNavigation(world,a,out) out.ProjectedLocation=a return not self.ledge end
function nav:NavigationRaycast()return self.wall==true end
local blue,p=row("Blue",0,100,0)
local red,q=row("Red",1,100,1000)
local human,h=row("Human",0,100,-900,true)
local vod,v=row("VOD_PlayerCharacter",1,100,1800)
local players,live={}, {blue,red,human,vod}
for _,r in ipairs(live) do players[r.ps:GetFullName()]=r.ps end
local function setup(p)
    p.left,p.right,p.n=0,0,0
    function p:K2_AddActorWorldOffset(d,sweep,hit,teleport)
        assert(sweep and not teleport and d.Z==0 and math.abs(d.X)<.01 and math.abs(d.Y)<=12)
        self.n=self.n+1
        if d.Y>0 then self.left=self.left+1 else self.right=self.right+1 end
    end
end
setup(p) setup(q) setup(v) setup(h)
blue.c.focus=q red.c.focus=p
local s={}
local function simulate(t)
    api.duels(s,live,t)
    for i=1,40 do api.motion(s,w,t+i*.05,players) end
end
for i=1,5 do simulate(i*2) end
assert(p.left*p.right*q.left*q.right>0 and v.n==0 and h.n==0)
assert(p.n<190 and q.n<190)
local n=p.n+q.n
nav.wall=true simulate(12)
nav.wall=false nav.ledge=true simulate(14) nav.ledge=false
blue.ps.bDoingObjective=true s.weaponJobs={["state Red"]={heal=true}} simulate(16)
blue.ps.bDoingObjective=false s.weaponJobs=nil
p.hidden=true q.hidden=true h.hidden=true v.hidden=true simulate(18)
assert(p.n+q.n==n)
print("Both teams reverse and pause, human, VOD, healing, objective, walls, ledges and hidden targets passed")
