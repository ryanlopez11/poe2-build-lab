-- resview.lua: resistances (total before cap, capped, max) under a profile.
-- Usage: bin/lab lua/resview.lua --build=FILE --profile=P.json [--penalty=-30]
-- NOTE (GOTCHAS #98): the totals do not include the act/endgame penalty; subtract it yourself.
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
if A.penalty then build.configTab.input.resistancePenalty = tonumber(A.penalty) build.configTab:BuildModList() build.buildFlag = true runCallback("OnFrame") end
local o = build.calcsTab:GetMiscCalculator()({}, false, nil, false)
for _, r in ipairs({"Fire","Cold","Lightning","Chaos"}) do
  lab.say("%-9s total=%4d  shown=%4d  max=%3d", r, o[r.."ResistTotal"] or -999, o[r.."Resist"] or 0, o[r.."ResistMax"] or 0)
end
lab.say("life=%d  es=%d  str=%d dex=%d int=%d", o.Life or 0, o.EnergyShield or 0, o.Str or 0, o.Dex or 0, o.Int or 0)
