-- statweights.lua: per-stat weights for the Build Book's "Compare an item" box (armour and jewellery only).
-- Usage: bin/lab lua/statweights.lua --build=FILE --profile=P.json --out=out/x/weights.json [--level=33]
-- For every mod wording that can roll on a ring, amulet, belt, helmet, gloves, boots, body armour, shield,
-- focus or quiver (affixes and base implicits), appends one average-roll line to a jewellery host item and
-- records % damage and % toughness per point. Armour / Evasion / Energy Shield get per-point weights too
-- (added as global flat values), so an armour piece is valued by its displayed defences instead of its
-- local defence mods. Also writes each worn non-weapon item (mods, defences) and a base -> defences table.
-- Linear estimates: right for one item swap, they drift for big gear changes.
local lab = require("lab")
local A = lab.args()
assert(A.build and A.profile and A.out, "need --build, --profile and --out")
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local base = ev()
local LEVEL = tonumber(A.level or build.characterLevel or 50)
lab.say("BASE  %s", lab.summaryLine(base))

local ARMOUR_TYPES = { ["Helmet"] = 1, ["Gloves"] = 1, ["Boots"] = 1, ["Body Armour"] = 1, ["Shield"] = 1, ["Focus"] = 1, ["Buckler"] = 1 }
local TYPES = { ["Ring"] = 1, ["Amulet"] = 1, ["Belt"] = 1, ["Quiver"] = 1 }
for k in pairs(ARMOUR_TYPES) do TYPES[k] = 1 end

local function shape(line) return (line:gsub("^{[^}]*}", ""):gsub("%([%d%.%-]+%)", "#"):gsub("[%d%.]+", "#")) end
local function roll(line, f)
	return (line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", function(lo, hi)
		lo, hi = tonumber(lo), tonumber(hi)
		local v = lo + (hi - lo) * f
		if math.floor(lo) == lo and math.floor(hi) == hi then v = math.floor(v + 0.5) else v = math.floor(v * 10 + 0.5) / 10 end
		return tostring(v)
	end))
end
local function magnitude(line)
	local n = {}
	for x in line:gmatch("[%d%.]+") do n[#n + 1] = tonumber(x) end
	if #n == 0 then return 0 end
	if line:lower():match("^adds [%d%.]+ to [%d%.]+") and #n >= 2 then return (n[1] + n[2]) / 2 end
	return n[1]
end
local function eligible(mod, tags)
	for i, key in ipairs(mod.weightKey or {}) do
		if tags[key] then return (mod.weightVal[i] or 0) > 0 end
	end
	return false
end

-- host: a worn jewellery piece (flat defences there are global, like any other test line)
local host
for _, name in ipairs({ "Amulet", "Ring 1", "Ring 2", "Belt" }) do
	local s = build.itemsTab.slots[name]
	local it = s and build.itemsTab.items[s.selItemId]
	if it then host = { slot = name, raw = it:BuildRaw() } break end
end
assert(host, "no amulet, ring or belt worn to host the test lines")
local function try(lines)
	local ok, item = pcall(function() return new("Item"):Item(host.raw .. "\n" .. table.concat(lines, "\n")) end)
	if not ok or not item or not item.base then return nil end
	return ev({ repSlotName = host.slot, repItem = item })
end
local function dP(r) return (r.dps / math.max(base.dps, 1e-9) - 1) * 100 end
local function eP(r) return (r.defense.ehp / math.max(base.defense.ehp, 1) - 1) * 100 end

-- one representative tag set per item type
local typeTags = {}
for _, b in pairs(data.itemBases) do
	if TYPES[b.type] and not b.hidden and not typeTags[b.type .. (b.subType or "")] then typeTags[b.type .. (b.subType or "")] = b.tags or {} end
end
-- candidate lines: highest tier a level LEVEL+10 drop can roll (min ilvl 30), average roll
local ilvl = math.max(LEVEL + 10, 30)
local cand = {}
local function offer(line, lvl)
	if not line or line == "" then return end
	local sh = shape(line)
	local c = cand[sh]
	if not c or (lvl > c.lvl and lvl <= ilvl) or (c.lvl > ilvl and lvl < c.lvl) then cand[sh] = { line = roll(line, 0.5), lvl = lvl } end
end
for _, m in pairs(data.itemMods.Item) do
	if (m.type == "Prefix" or m.type == "Suffix") and m[1] then
		local ok = false
		for _, tags in pairs(typeTags) do if eligible(m, tags) then ok = true break end end
		if ok then for k = 1, 4 do offer(m[k], m.level or 1) end end
	end
end
for _, b in pairs(data.itemBases) do
	if TYPES[b.type] and b.implicit then for l in tostring(b.implicit):gmatch("[^\n]+") do offer(l, 1) end end
end

-- skill-level lines that roll on weapons but can also appear on armour/jewellery (uniques, corruptions, amulets)
for _, l in ipairs({ "+1 to Level of all Minion Skills", "+1 to Level of all Spell Skills", "+1 to Level of all Melee Skills",
	"+1 to Level of all Projectile Skills", "+1 to Level of all Attack Skills", "+1 to Level of all Skills",
	"+1 to Level of all Fire Spell Skills", "+1 to Level of all Cold Spell Skills", "+1 to Level of all Lightning Spell Skills",
	"+1 to Level of all Chaos Spell Skills", "+1 to Level of all Physical Spell Skills" }) do
	if not cand[shape(l)] then cand[shape(l)] = { line = l, lvl = 1 } end
end
local weights, n = {}, 0
for sh, c in pairs(cand) do
	local mag = magnitude(c.line)
	if mag > 0 then
		local r = try({ c.line })
		if r then
			n = n + 1
			local d, e = dP(r) / mag, eP(r) / mag
			weights[#weights + 1] = { line = c.line, dmg = d, tough = e }
		end
	end
end
-- global flat defences, per point
local defW = {}
for key, line in pairs({ armour = "+50 to Armour", evasion = "+50 to Evasion Rating", es = "+20 to maximum Energy Shield" }) do
	local r = try({ line })
	local mag = magnitude(line)
	defW[key] = r and { dP(r) / mag, eP(r) / mag } or { 0, 0 }
end
lab.say("%d stat lines weighed (ilvl %d tiers); defences per point: armour %.4f%% / evasion %.4f%% / ES %.4f%% toughness",
	n, ilvl, defW.armour[2], defW.evasion[2], defW.es[2])

-- worn items (no weapons, flasks, charms)
local worn = {}
for name, slot in pairs(build.itemsTab.slots) do
	local it = build.itemsTab.items[slot.selItemId]
	if it and not slot.nodeId and not name:match("Swap") and TYPES[it.base.type] then
		local mods = {}
		local raw, imp, idx = it:BuildRaw(), nil, 0
		local lines = {}
		for l in raw:gmatch("[^\n]+") do lines[#lines + 1] = l end
		local start
		for i, l in ipairs(lines) do if l:match("^Implicits: %d+") then start = i + 1 break end end
		for i = start or (#lines + 1), #lines do
			local l = lines[i]
			if not l:match("^{") or l:match("^{crafted}") or l:match("^{fractured}") or l:match("^{desecrated}") or l:match("^{rune}") or l:match("^{enchant}") then
				mods[#mods + 1] = (l:gsub("^{[^}]*}", ""))
			end
		end
		local a = it.armourData or {}
		worn[#worn + 1] = { slot = name, name = it.name, base = it.baseName, type = it.base.type,
			armour = math.floor((a.Armour or 0) + 0.5), evasion = math.floor((a.Evasion or 0) + 0.5), es = math.floor((a.EnergyShield or 0) + 0.5), mods = mods }
	end
end
table.sort(worn, function(a, b) return a.slot < b.slot end)

local bases = {}
for name, b in pairs(data.itemBases) do
	if ARMOUR_TYPES[b.type] and b.armour and not b.hidden then
		bases[b.name or name] = { b.armour.Armour or b.armour.ArmourBaseMax or 0, b.armour.Evasion or b.armour.EvasionBaseMax or 0, b.armour.EnergyShield or b.armour.EnergyShieldBaseMax or 0 }
	end
end

os.execute("mkdir -p \"$(dirname '" .. A.out .. "')\"")
lab.write(A.out, lab.json({ level = LEVEL, ilvl = ilvl, host = host.slot, base = { dps = base.dps, ehp = base.defense.ehp },
	weights = weights, defence = defW, worn = worn, bases = bases }))
lab.say("wrote %s (%d worn items)", A.out, #worn)
