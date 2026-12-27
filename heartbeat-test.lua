for _,mode in ipairs({"ready","late","offline","missing","failed"}) do
    heartbeatTestMode=mode
    dofile("startup-test.lua")
end
