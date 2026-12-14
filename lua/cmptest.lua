-- cmptest.lua: exact PoB value of swapping in test items (accuracy check for the Compare-an-item estimate).
-- Usage: bin/lab lua/cmptest.lua --build=FILE --profile=P.json --items=tests.json --out=res.json
-- tests.json: [{slot, raw}] (PoB item text). Writes [{slot, dmg, tough, ar, ev, es}] (% vs what is worn).
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local base = ev()
local out = {}
for _, t in ipairs(lab.readJSON(A.items)) do
	local ok, item = pcall(function() return new("Item"):Item(t.raw) end)
	local row = { slot = t.slot }
	if ok and item and item.base then
		local r = ev({ repSlotName = t.slot, repItem = item })
		local a = item.armourData or {}
		row.dmg = (r.dps / math.max(base.dps, 1e-9) - 1) * 100
		row.tough = (r.defense.ehp / math.max(base.defense.ehp, 1) - 1) * 100
		row.ar, row.ev, row.es = a.Armour or 0, a.Evasion or 0, a.EnergyShield or 0
	end
	out[#out + 1] = row
end
lab.write(A.out, lab.json(out))
lab.say("wrote %d results", #out)
