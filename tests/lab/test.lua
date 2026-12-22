-- Checks what a Path of Building update tends to break (GOTCHAS #100-#102): quest rewards, Flameblast stages,
-- and tools that move passive points around the quest nodes.
local lab = require("lab")
local A = lab.args()
local fails = 0
local function check(ok, fmt, ...) if not ok then fails = fails + 1 lab.say("FAIL: " .. fmt, ...) end end
local function quests()
	local t = {}
	for id, n in pairs(build.spec.allocNodes) do if lab.isQuest(n) then t[build.spec.tree.nodes[id].dn] = n end end
	return t
end
local std = lab.readJSON(lab.ROOT .. "/configs/standard.json").quests

-- every reward as configs/standard.json says, choices included
lab.load(A.fbo)
local p = lab.loadProfile(A.fboprofile)
lab.applyMechanics(p) lab.applyStandardConfig(p)
local q = quests()
for name, s in pairs(std) do check((q[name] ~= nil) == (s.take ~= false), "standard quest %s: taken=%s", name, tostring(q[name] ~= nil)) end
check(q["Karui Lesson"] and q["Karui Lesson"].dn == "Kaom's Lesson", "Karui Lesson choice is %s", q["Karui Lesson"] and q["Karui Lesson"].dn or "missing")
local full = lab.evaluator(p)()

-- a profile can switch one off, and it changes the character
p.quests = { ["Mysterious Vial"] = { value = false, why = "test" } }
lab.applyStandardConfig(p)
local less = lab.evaluator(p)()
check(not quests()["Mysterious Vial"], "profile could not switch a quest off")
check(less.defense.life < full.defense.life, "quest life reward has no effect (%d vs %d)", less.defense.life, full.defense.life)

-- Flameblast: 10 stages, not 11 (GOTCHAS #102)
lab.load(A.gem)
p = lab.loadProfile(A.gemprofile)
lab.applyMechanics(p) lab.applyStandardConfig(p)
build.mainSocketGroup = lab.findGroups(p.skills)[1].group lab.frames(1)
local ms = build.calcsTab.mainEnv.player.mainSkill
local stages = ms.skillModList:Sum("BASE", ms.skillCfg, "Multiplier:FlameblastStage")
check(stages == 10, "Flameblast scored at %s stages", tostring(stages))

if fails == 0 then lab.say("lab regression: quest rewards and Flameblast stages OK") end
os.exit(fails == 0 and 0 or 1)
