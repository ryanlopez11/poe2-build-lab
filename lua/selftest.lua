-- Smoke test run by setup.sh: PoB boots, the cooldown patch is present, and a build calculates.
local lab = require("lab")
lab.boot()
local src = lab.read("Modules/CalcOffence.lua")
assert(src:find("LAB_NOCDCAP", 1, true), "patch 0001 (NOCDCAP) not applied")
newBuild()
assert(build and build.calcsTab and build.calcsTab.mainOutput, "PoB did not produce a build")
lab.say("selftest OK: PoB booted, patch present, empty build Life=%s", tostring(build.calcsTab.mainOutput.Life))
