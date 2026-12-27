local jump=assert(package.loadlib("./mock.so","RevivalJump"))
local states={"neutral","up","other","up","offline","offline","offline"}
local read=assert(package.loadlib("./mock.so","RevivalLeft"))
local step=assert(package.loadlib("./mock.so","test_next"))
for i,expected in ipairs({"stick-up","stick","action","stick-up","offline","action","action-up"}) do
    local ok,result=pcall(read,"stick","action","stick-up","action-up","offline")
    assert(ok and result==expected,tostring(result))
    assert(jump("rising","up","neutral","other","offline")==states[i])
    step()
end
print("Native-Lua bridge result ordering, axis selection, touch rejection, action and loss passed")
