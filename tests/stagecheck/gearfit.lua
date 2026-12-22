-- gearfit.lua: does lua/stagegear.lua dress a character like a real player? Prints real gear against generated
-- gear for a real character's code, with the same tree and gems.
-- Usage: bin/lab tests/stagecheck/gearfit.lua --build=CODE --skill=Rend [--quality=typical]
local lab = require("lab")
local G = require("stagegear")
local A = lab.args()
local profile = { skills = lab.split(A.skill), config = {}, defense = {}, mechanics = {} }
lab.load(A.build)
local level = build.characterLevel
lab.stageView(profile, level)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local function show(tag)
	local r = lab.evaluator(profile)()
	local o = r.out
	local res = 0
	for _, k in ipairs({ "Fire", "Cold", "Lightning" }) do res = res + (o[k .. "ResistTotal"] or o[k .. "Resist"] or 0) end
	lab.say("%s\t%d\t%s\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f", tag, level, A.skill, r.dps, o.Life, o.EnergyShield or 0, r.defense.ehp, res)
	return r
end
show("real")
local weapons, armour = {}, nil
for _, s in ipairs({ "Weapon 1", "Weapon 2", "Weapon 1 Swap", "Weapon 2 Swap" }) do
	local it = build.itemsTab.items[build.itemsTab.slots[s].selItemId]
	if it then weapons[s] = { type = it.base.type, subType = it.base.subType } end
end
local body = build.itemsTab.items[build.itemsTab.slots["Body Armour"].selItemId]
if body then for k, t in pairs({ str = "str_armour", dex = "dex_armour", int = "int_armour", str_dex = "str_dex_armour", str_int = "str_int_armour", dex_int = "dex_int_armour" }) do if body.base.tags[t] then armour = k end end end
for _, q in ipairs(lab.split(A.quality or "thin,typical,good")) do
	local worn = G.wear(level, { quality = q, weapons = weapons, armour = armour, profile = profile })
	show(q)
	if A.verbose then for _, w in ipairs(worn) do lab.say("   %s: %s | %s", w.slot, w.base, table.concat(w.mods, "; ")) end end
end
