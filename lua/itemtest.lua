-- itemtest.lua: exact Path of Building check of ONE item pasted from the game (Ctrl+C text), any slot incl. weapons.
-- Usage: bin/lab lua/itemtest.lua --build=FILE --profile=P.json --item=item.txt --slots="Weapon 1" --out=res.json
-- Swaps the item into each slot in --slots (comma list) and writes, per slot: % damage, % toughness, % score
-- (the lab score: dps x uptime x D^weight), life, resistances and Spirit before/after, and the attribute shortfall.
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local base = ev()
local raw = lab.read(A.item):gsub("\r", "")
local ok, item = pcall(function() return new("Item"):Item(raw) end)
local res = { ok = ok and item and item.base and true or false, name = ok and item and item.name or nil, base = {
	dps = base.dps, ehp = base.defense.ehp, life = base.defense.life, es = base.defense.es, res = base.defense.res,
	spirit = base.defense.spiritUnreserved, attr = base.attrDeficit }, slots = {} }
if res.ok then
	for slot in (A.slots or "Weapon 1"):gmatch("[^,]+") do
		local worn = build.itemsTab.slots[slot]
		local wi = worn and build.itemsTab.items[worn.selItemId]
		local r = ev({ repSlotName = slot, repItem = item })
		res.slots[#res.slots + 1] = {
			slot = slot, worn = wi and wi.name or nil,
			dmg = (r.dps / math.max(base.dps, 1e-9) - 1) * 100,
			tough = (r.defense.ehp / math.max(base.defense.ehp, 1) - 1) * 100,
			score = (r.score / math.max(base.score, 1e-9) - 1) * 100,
			life = r.defense.life, es = r.defense.es, res = r.defense.res, spirit = r.defense.spiritUnreserved,
			attr = r.attrDeficit,
		}
	end
end
lab.write(A.out, lab.json(res))
lab.say("item %s: %d slots", tostring(res.name), #res.slots)
