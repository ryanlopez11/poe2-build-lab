-- gearcheck.lua: what each piece of gear is worth, and what to look for.
-- Usage: bin/lab lua/gearcheck.lua --build=FILE --profile=P.json [--out=out/x/gear.json]
--                                [--uniques="Name A,Name B"] [--top=8] [--slots="Helmet,Gloves"] [--ilvl=82]
-- For every equipped slot:
--   * value of each existing mod (score change when that one line is removed)
--   * best mods you could add, per mod group, at two realistic tiers:
--       top   = highest tier a drop of item level --ilvl (default 82) can roll, average roll
--       next  = the tier below it, average roll   (usually far cheaper to buy)
--     only for rare/magic items, and it assumes an open prefix/suffix (exports do not say
--     which affixes are open, so check the item in game).
--   * each --uniques item in every slot it fits, against what is worn now.
-- All numbers are score changes under the standard config (configs/standard.json + profile).
local lab = require("lab")
local A = lab.args()
assert(A.build and A.profile, "need --build and --profile")
local TOP = tonumber(A.top or 8)
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local base = ev()
lab.say("BASE  %s", lab.summaryLine(base))

local function pct(r) return (r.score / base.score - 1) * 100 end
local function dpct(r) return (r.dps / base.dps - 1) * 100 end
local function epct(r) return (r.defense.ehp / math.max(base.defense.ehp, 1) - 1) * 100 end

-- "(10-20)% increased X" -> "15% increased X" at roll fraction f
local function roll(line, f)
	return (line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", function(lo, hi)
		lo, hi = tonumber(lo), tonumber(hi)
		local v = lo + (hi - lo) * f
		if math.floor(lo) == lo and math.floor(hi) == hi then v = math.floor(v + 0.5) else v = math.floor(v * 10 + 0.5) / 10 end
		return tostring(v)
	end))
end

local function shape(line) return (line:gsub("^{[^}]*}", ""):gsub("%([%d%.%-]+%)", "#"):gsub("[%d%.]+", "#")) end

local function eligible(mod, tags)
	for i, key in ipairs(mod.weightKey or {}) do
		if tags[key] then return (mod.weightVal[i] or 0) > 0 end
	end
	return false
end

local function tryItem(slotName, raw)
	local ok, item = pcall(function() return new("Item"):Item(raw) end)
	if not ok or not item or not item.base then return nil end
	return ev({ repSlotName = slotName, repItem = item })
end

local result = { base = { score = base.score, dps = base.dps, ehp = base.defense.ehp }, slots = {}, uniques = {} }
local onlySlots = A.slots and {} or nil
if onlySlots then for _, s in ipairs(lab.split(A.slots)) do onlySlots[s] = true end end

local slotNames = {}
for name, slot in pairs(build.itemsTab.slots) do
	local it = build.itemsTab.items[slot.selItemId]
	if it and not slot.nodeId and (not onlySlots or onlySlots[name]) and not name:match("Swap") then slotNames[#slotNames + 1] = name end
end
table.sort(slotNames)

for _, slotName in ipairs(slotNames) do
	local item = build.itemsTab.items[build.itemsTab.slots[slotName].selItemId]
	local raw = item:BuildRaw()
	local tagList = {}
	for t in pairs(item.base.tags or {}) do tagList[#tagList + 1] = t end
	table.sort(tagList)
	local S = { slot = slotName, item = item.name, rarity = item.rarity, itemLevel = item.itemLevel, existing = {}, adds = {},
		baseName = item.baseName, baseType = item.base.type, subType = item.base.subType, tags = tagList, title = item.title }
	lab.say("\n== %s: %s (%s, ilvl %s)", slotName, item.name, item.rarity, tostring(item.itemLevel))
	-- existing lines: remove one at a time (skip header lines)
	local lines = {}
	for l in raw:gmatch("[^\n]+") do lines[#lines + 1] = l end
	local start, explicitStart = 1, 1
	for i, l in ipairs(lines) do
		local n = l:match("^Implicits: (%d+)")
		if n then start = i + 1 explicitStart = i + 1 + tonumber(n) break end
	end
	for i = start, #lines do
		local l = lines[i]
		if not l:match("^{") or l:match("^{crafted}") or l:match("^{fractured}") or l:match("^{desecrated}") then
			local t = {}
			for j, x in ipairs(lines) do if j ~= i then t[#t + 1] = x end end
			local r = tryItem(slotName, table.concat(t, "\n"))
			if r then
				local row = { mod = l:gsub("^{[^}]*}", ""), scorePct = -pct(r), dpsPct = -dpct(r), ehpPct = -epct(r),
					implicit = i < explicitStart or nil, _shape = shape(l:gsub("^{[^}]*}", "")) }
				S.existing[#S.existing + 1] = row
			end
		end
	end
	table.sort(S.existing, function(a, b) return a.scorePct > b.scorePct end)
	lab.say("  existing mods (score lost if removed):")
	for _, r in ipairs(S.existing) do lab.say("    %+7.2f%%  (DPS %+6.1f, EHP %+6.1f)  %s", r.scorePct, r.dpsPct, r.ehpPct, r.mod) end

	-- additions: rare/magic only
	if item.rarity == "RARE" or item.rarity == "MAGIC" then
		-- tiers are looked up for a drop at --ilvl (default 82, the highest tier gate), not for this
		-- item's own level, so "top"/"next" describe what to look for on a replacement
		local tags, ilvl = item.base.tags or {}, tonumber(A.ilvl or 82)
		-- an item cannot roll the same mod group twice; skip groups whose wording is already on it
		local have = {}
		for i = explicitStart, #lines do have[shape(lines[i])] = true end
		-- classify existing lines as prefix/suffix by matching their wording to the mod table
		local shapeType = {}
		for _, m in pairs(data.itemMods.Item) do
			if (m.type == "Prefix" or m.type == "Suffix") and m[1] and eligible(m, tags) then shapeType[shape(m[1])] = m.type end
		end
		local nPre, nSuf = 0, 0
		for i = explicitStart, #lines do
			local t = shapeType[shape(lines[i])]
			if t == "Prefix" then nPre = nPre + 1 elseif t == "Suffix" then nSuf = nSuf + 1 end
		end
		local maxAff = item.rarity == "RARE" and 3 or 1
		S.prefixes, S.suffixes = nPre, nSuf
		-- tag each worn explicit mod with its affix type, so a "no open slot" addition can be netted against
		-- the weakest mod of the same type (tools/gearcard.py)
		for _, r in ipairs(S.existing) do if not r.implicit then r.kind = shapeType[r._shape] end end
		-- hybrid mods (two lines, one affix, e.g. "% increased Physical Damage" + "+ to Accuracy Rating"): give both
		-- lines the same hybrid id and count the affix once
		local byShape = {}
		for _, r in ipairs(S.existing) do if not r.implicit then byShape[r._shape] = r end end
		local hid = 0
		for _, m in pairs(data.itemMods.Item) do
			if (m.type == "Prefix" or m.type == "Suffix") and m[1] and m[2] and eligible(m, tags) then
				local r1, r2 = byShape[shape(m[1])], byShape[shape(m[2])]
				if r1 and r2 and r1 ~= r2 and not r1.hybrid and not r2.hybrid then
					hid = hid + 1
					r1.hybrid, r2.hybrid, r1.kind, r2.kind = hid, hid, m.type, m.type
					if m.type == "Prefix" then nPre = nPre - 1 else nSuf = nSuf - 1 end
				end
			end
		end
		S.prefixes, S.suffixes = nPre, nSuf
		local groups = {}
		for id, m in pairs(data.itemMods.Item) do
			if (m.type == "Prefix" or m.type == "Suffix") and (m.level or 1) <= ilvl and eligible(m, tags)
				and not have[shape(m[1] or "")] then
				local g = groups[m.group] or {}
				g[#g + 1] = m
				groups[m.group] = g
			end
		end
		for gname, mods in pairs(groups) do
			table.sort(mods, function(a, b) return (a.level or 0) > (b.level or 0) end)
			local row = { group = gname, type = mods[1].type }
			for ti, tag in ipairs({ "top", "next" }) do
				local m = mods[ti]
				if m then
					local add = {}
					for k = 1, 4 do if m[k] then add[#add + 1] = roll(m[k], 0.5) end end
					local r = tryItem(slotName, raw .. "\n" .. table.concat(add, "\n"))
					if r then row[tag] = { mod = table.concat(add, " / "), level = m.level, scorePct = pct(r), dpsPct = dpct(r), ehpPct = epct(r) } end
				end
			end
			if row.top then S.adds[#S.adds + 1] = row end
		end
		table.sort(S.adds, function(a, b) return a.top.scorePct > b.top.scorePct end)
		while #S.adds > TOP do table.remove(S.adds) end
		lab.say("  best additions (average roll). Item has %d/%d prefixes, %d/%d suffixes (matched by wording; check in game):", nPre, maxAff, nSuf, maxAff)
		for _, r in ipairs(S.adds) do
			r.open = (r.type == "Prefix" and nPre < maxAff) or (r.type == "Suffix" and nSuf < maxAff)
			local nx = r.next and string.format("next tier %+6.2f%%", r.next.scorePct) or "no lower tier"
			local flag = (r.next and r.top.scorePct > 0 and r.next.scorePct < r.top.scorePct * 0.6) and "  [top tier carries most of the value: expensive]" or ""
			lab.say("    %+7.2f%%  %-6s %-50s (%s)%s%s", r.top.scorePct, r.type, r.top.mod, nx, flag, r.open and "" or "  [no open slot: replaces a mod]")
		end
	end
	result.slots[#result.slots + 1] = S
end

-- uniques
if A.uniques then
	local db = __mainObject__.main.uniqueDB and __mainObject__.main.uniqueDB.list or {}
	lab.say("\n== Uniques (score change vs what is worn now)")
	for _, name in ipairs(lab.split(A.uniques)) do
		local u
		for k, it in pairs(db) do if it.title == name or k == name or it.name == name then u = it break end end
		if not u then lab.say("  %-34s not found in PoB's unique list", name)
		else
			local best
			for slotName in pairs(build.itemsTab.slots) do
				if not slotName:match("Swap") and build.itemsTab:IsItemValidForSlot(u, slotName) then
					local r = tryItem(slotName, u:BuildRaw())
					if r and (not best or r.score > best.r.score) then best = { slot = slotName, r = r } end
				end
			end
			if best then
				lab.say("  %-34s %+7.2f%%  in %-12s (DPS %+6.1f, EHP %+6.1f)", name, pct(best.r), best.slot, dpct(best.r), epct(best.r))
				result.uniques[#result.uniques + 1] = { name = name, slot = best.slot, scorePct = pct(best.r), dpsPct = dpct(best.r), ehpPct = epct(best.r) }
			else lab.say("  %-34s fits no slot", name) end
		end
	end
end

if A.out then
	os.execute("mkdir -p \"$(dirname '" .. A.out .. "')\"")
	for _, S in ipairs(result.slots or {}) do for _, r in ipairs(S.existing or {}) do r._shape = nil end end
	lab.write(A.out, lab.json(result))
	lab.say("\nwrote %s", A.out)
end
