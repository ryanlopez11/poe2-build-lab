-- basetest.lua: rank every item base of one class as a BARE crafting base (implicit + base defences/damage only)
-- in one slot of a build. Mods you craft later are the same on any base, so the ranking is what the base adds.
-- Usage: bin/lab lua/basetest.lua --build=FILE --profile=P.json --type=Ring --slot="Ring 1" --out=res.json [--mods=FILE]
-- --mods: explicit mod lines added to every base (same mods on every base, e.g. a typical weapon roll), so
-- bases whose damage scales with % mods (weapons) are ranked fairly.
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local out = { slot = A.slot, type = A.type, bases = {} }
-- reference: the slot empty
local worn = build.itemsTab.slots[A.slot]
local names = {}
local seen = {}
for key, b in pairs(data.itemBases) do
	local name = b.name or key
	if b.type == A.type and not b.hidden and not (b.tags and b.tags.demigods) and not seen[name] then
		seen[name] = true; names[#names + 1] = name
	end
end
table.sort(names)
for _, name in ipairs(names) do
	local b
	for key, v in pairs(data.itemBases) do if (v.name or key) == name then b = v break end end
	-- implicits must be written out; use the middle of every (a-b) range
	local imp = {}
	for line in tostring(b.implicit or ""):gmatch("[^\n]+") do
		imp[#imp + 1] = line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", function(a, c) local m = (tonumber(a) + tonumber(c)) / 2 return tostring(math.floor(m + 0.5)) end)
	end
	local raw = "Rarity: NORMAL\n" .. name .. "\n" .. (#imp > 0 and ("Implicits: " .. #imp .. "\n" .. table.concat(imp, "\n") .. "\n") or "Implicits: 0\n")
	if A.mods then raw = raw .. lab.read(A.mods):gsub("\r", "") end
	local ok, item = pcall(function() return new("Item"):Item(raw) end)
	if ok and item and item.base then
		local r = ev({ repSlotName = A.slot, repItem = item })
		out.bases[#out.bases + 1] = { name = name, dps = r.dps, ehp = r.defense.ehp, life = r.defense.life, es = r.defense.es,
			score = r.score, res = r.defense.res, attr = r.attrDeficit, req = b.req, implicit = b.implicit }
	end
end
lab.write(A.out, lab.json(out))
lab.say("%s: %d bases", A.type, #out.bases)
