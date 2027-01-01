local f=assert(io.open("payload/ue4ss/Mods/CanalProbe/scripts/main.lua","rb"))
local code=assert(f:read("*a"):match('^(.-)log%("Loaded v1%.54%.'));f:close()
local calls,controllers=0,0
function FindAllOf() calls=calls+1 return {} end
local pc={IsValid=function()return true end,IsLocalController=function()return true end,GetFullName=function()return "Local"end}
function FindFirstOf()controllers=controllers+1 return pc end
local frame=assert(load(code..[[
return function()
 frameCache={}
 for i=1,11 do list("PlayerState") controller(false) end
 frameCache=nil
end
]]))()
frame() assert(calls==1 and controllers==1)
frame() assert(calls==2 and controllers==2)
