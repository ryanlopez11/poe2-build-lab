-- resquests.lua: how much resistance each quest reward gives under a profile (toggle one quest off at a time).
-- Usage: bin/lab lua/resquests.lua --build=FILE --profile=P.json
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local inp = build.configTab.input
local function res()
  build.configTab:BuildModList() build.buildFlag = true runCallback("OnFrame")
  local o = build.calcsTab:GetMiscCalculator()({}, false, nil, false)
  return o.FireResistTotal, o.ColdResistTotal, o.LightningResistTotal, o.ChaosResistTotal
end
local f0, c0, l0, h0 = res()
lab.say("all quests as profile: %d/%d/%d/%d", f0, c0, l0, h0)
for var, val in pairs(inp) do
  if var:match("^quest") and val and val ~= false then
    inp[var] = (type(val) == "boolean") and false or "None"
    local f, c, l, h = res()
    if f ~= f0 or c ~= c0 or l ~= l0 or h ~= h0 then lab.say("%-60s %s  f%+d c%+d l%+d ch%+d", var, tostring(val), f0-f, c0-c, l0-l, h0-h) end
    inp[var] = val
  end
end
res()
