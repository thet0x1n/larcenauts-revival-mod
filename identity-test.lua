local file=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local src=file:read("*a") file:close()
local retain,paint=assert(load(src:match('^(.-)log%("Loaded v1%.54%.').."\nreturn retainSpecialist,portraits"))()
function FName(n)return {ToString=function()return n end}end
local function obj(n)return {IsValid=function()return true end,GetFullName=function()return n end}end
local world=obj("world")
for team=0,11 do
 for _,id in ipairs({"VOD","Bones","Hunter","Guardian","Infiltrator","ARCL6","Salters","Bosun"}) do
    local ps,c=obj("bot state"),obj("BotAIController mock")
    c.PlayerState=ps
    local skin,kit=id.."-Skin02",id.."-Default"
    local h={body=(id=="VOD" and "Profession8" or id).."_PlayerCharacterBP_C first"}
    local r={ps=ps,c=c,team=team,id="bot",h=h,live=true}
    local s={kits={[id]={icon="/Game/"..id}}}
    function ps:GetProfession()return FName(id)end
    function ps:GetSkin()return FName(skin)end
    function ps:GetWeaponLayout()return FName(kit)end
    function ps:GetTeamOnNextSpawn()return team end
    function ps:GetProfessionOnNextSpawn()return self.ProfessionOnNextSpawn end
    function ps:GetWeaponLayoutOnNextSpawn()return self.WeaponLayoutOnNextSpawn end
    function ps:GetSkinOnNextSpawn()return self.SkinOnNextSpawn end
    for i=1,5 do
        ps.ProfessionOnNextSpawn=FName("Hunter")
        ps.SkinOnNextSpawn=FName("Hunter-Default")
        ps.WeaponLayoutOnNextSpawn=FName("Hunter-Deadeye")
        if i==2 then r.h={body=h.body} end
        r.live=i%2==1
        retain(s,r)
        assert(ps.ProfessionOnNextSpawn:ToString()==id and ps.WeaponLayoutOnNextSpawn:ToString()==kit and ps.SkinOnNextSpawn:ToString()==skin)
    end
    local ui=obj("UI_ScoreboardEntry_C")
    ui.ScoreboardEntry={PlayerState=ps}
    ui.ProfessionImage=obj("image")
    function ui:GetWorld()return world end
    function ui.ProfessionImage:SetBrushFromTexture(tex)self.tex=tex end
    local texture=obj("Texture2D /Game/"..id)
    function StaticFindObject(path)assert(path=="/Game/"..id)return texture end
    function FindAllOf(kind)assert(kind=="UserWidget")return {ui}end
    paint(s,{r},world)
    assert(ui.ProfessionImage.tex==texture)
    ui.ProfessionImage.tex=nil
    ui.ScoreboardEntry.PlayerState=obj("different")
    paint(s,{r},world)
    assert(not ui.ProfessionImage.tex)
    r.human=true
    ps.ProfessionOnNextSpawn=FName("Hunter")
    retain(s,r)
    assert(ps.ProfessionOnNextSpawn:ToString()=="Hunter")
 end
end
print("Two deaths, loadout retention, scoreboard mapping and player exclusion passed")
do
    local ps,c=obj("ai"),obj("BotAIController mock")
    c.PlayerState=ps
    local s={kits={Hunter={layout="Hunter-Deadeye",skin="Hunter-Default",options={"Hunter-Default"}}}}
    function ps:GetProfession()return FName("Vampire")end
    function ps:GetProfessionOnNextSpawn()return self.ProfessionOnNextSpawn end
    function ps:GetSkinOnNextSpawn()return self.SkinOnNextSpawn end
    function ps:GetWeaponLayoutOnNextSpawn()return self.WeaponLayoutOnNextSpawn end
    ps.ProfessionOnNextSpawn=FName("Vampire")
    ps.WeaponLayoutOnNextSpawn=FName("Vampire-Speed")
    ps.SkinOnNextSpawn=FName("Vampire-Default")
    local r={ps=ps,c=c,team=0,h={},human=true}
    retain(s,r)
    assert(ps.ProfessionOnNextSpawn:ToString()=="Vampire")
    r.human=false
    retain(s,r)
    assert(ps.ProfessionOnNextSpawn:ToString()=="Hunter" and ps.WeaponLayoutOnNextSpawn:ToString()=="Hunter-Deadeye")
    print("Imperia bot respawn replacement and player exemption passed")
end
