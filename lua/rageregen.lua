-- rageregen.lua: maximum Rage and Rage regeneration per second for a build (PoB output).
-- Usage: bin/lab lua/rageregen.lua --build=FILE
local lab = require("lab")
local A = lab.args()
lab.load(A.build)
local o = build.calcsTab.mainOutput
lab.say("MaximumRage=%s RageRegen/s=%s", tostring(o.MaximumRage), tostring(o.RageRegenRecovery))
