-- stagegear.lua: what a character really wears at level N. Used by lua/stagecheck.lua and the idea finder.
--   local G = require("stagegear")
--   G.wear(level, { quality = "typical", armour = "str", weapons = { ["Weapon 1"] = "Two Hand Sword" }, keep = {...}, profile = P })
-- It dresses the loaded build in self-found rares: the newest base the character could have picked up a few levels
-- ago, with a few mods a player would look for (life, the lowest resistance, the best damage mod for this build),
-- one tier below the best that can drop and at an average roll. The quality levels are fitted to the gear of real
-- characters (tests/stagecheck/gearfit.lua prints the comparison): "typical" is their middle, not the best case.
local lab = require("lab")
local G = {}

-- mods per item that help the build, tiers below the best that can drop at that level, age of the item in levels
G.QUALITY = {
	thin    = { mods = 2, tier = 2, age = 6 },
	typical = { mods = 3, tier = 1, age = 4 },
	good    = { mods = 4, tier = 0, age = 2 },
	strong  = { mods = 6, tier = 0, age = 2 }, -- what money buys: six best mods, average rolls
}

-- slots in the order resistances are handed out
G.SLOTS = { "Body Armour", "Helmet", "Gloves", "Boots", "Belt", "Ring 1", "Ring 2", "Amulet" }
local TYPE = { ["Body Armour"] = "Body Armour", Helmet = "Helmet", Gloves = "Gloves", Boots = "Boots", Belt = "Belt",
	["Ring 1"] = "Ring", ["Ring 2"] = "Ring", Amulet = "Amulet" }
local ARMOUR_TAG = { str = "str_armour", dex = "dex_armour", int = "int_armour", str_dex = "str_dex_armour",
	str_int = "str_int_armour", dex_int = "dex_int_armour" }
-- real players' rings and boots carry a second resistance instead of life (gear fit, 11 characters, 2026-12-22)
local NO_LIFE = { ["Ring 1"] = true, ["Ring 2"] = true, Boots = true }

-- "(10-20)% increased X" -> "15% increased X"
function G.roll(line, f)
	return (line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", function(lo, hi)
		lo, hi = tonumber(lo), tonumber(hi)
		local v = lo + (hi - lo) * (f or 0.5)
		if math.floor(lo) == lo and math.floor(hi) == hi then v = math.floor(v + 0.5) else v = math.floor(v * 10 + 0.5) / 10 end
		return tostring(v)
	end))
end

function G.eligible(mod, tags)
	for i, key in ipairs(mod.weightKey or {}) do
		if tags[key] then return (mod.weightVal[i] or 0) > 0 end
	end
	return false
end

-- newest droppable base of a type (and armour kind) at item level `lvl`
function G.base(itemType, lvl, armour, subType)
	local best, bestL, bestB
	for key, b in pairs(data.itemBases) do
		local name = b.name or key
		local req = b.req and b.req.level or 0
		local tags = b.tags or {}
		if b.type == itemType and not b.hidden and not tags.demigods and not tags.not_for_sale and req <= lvl
			and (not armour or tags[ARMOUR_TAG[armour] or armour]) and (not subType or b.subType == subType) then
			if not best or req > bestL or (req == bestL and name < best) then best, bestL, bestB = name, req, b end
		end
	end
	return bestB, best
end

function G.baseNamed(want) -- a base's name, or its key in PoB when several share the name
	if data.itemBases[want] then return data.itemBases[want] end
	for key, b in pairs(data.itemBases) do if (b.name or key) == want then return b end end
end

-- best tier of every mod group this base can roll at item level `lvl`, `down` tiers below the top
-- (pool: data.itemMods.Item for gear, data.itemMods.Jewel for jewels)
function G.groups(base, lvl, down, pool)
	local by = {}
	for _, m in pairs(pool or data.itemMods.Item) do
		if (m.type == "Prefix" or m.type == "Suffix") and m[1] and (m.level or 1) <= lvl and G.eligible(m, base.tags or {}) then
			by[m.group] = by[m.group] or {}
			table.insert(by[m.group], m)
		end
	end
	local out = {}
	for g, list in pairs(by) do
		table.sort(list, function(a, b) if a.level ~= b.level then return a.level > b.level end return a[1] < b[1] end)
		out[g] = list[math.min(#list, 1 + down)]
	end
	return out
end

function G.lines(m) local t = {} for k = 1, 4 do if m[k] then t[#t + 1] = G.roll(m[k]) end end return t end

function G.raw(name, base, lvl, mods)
	local imp = {}
	for line in tostring(base.implicit or ""):gmatch("[^\n]+") do imp[#imp + 1] = G.roll(line) end
	local t = { "Rarity: RARE", "Stage Item", name, "Item Level: " .. lvl, "Implicits: " .. #imp }
	for _, l in ipairs(imp) do t[#t + 1] = l end
	for _, m in ipairs(mods) do for _, l in ipairs(G.lines(m)) do t[#t + 1] = l end end
	return table.concat(t, "\n")
end

function G.item(raw)
	local ok, item = pcall(function() return new("Item"):Item(raw) end)
	return ok and item and item.base and item or nil
end

function G.equip(slotName, item)
	build.itemsTab:AddItem(item, true)
	build.itemsTab.slots[slotName]:SetSelItemId(item.id)
end

function G.unequip(slotName) build.itemsTab.slots[slotName]:SetSelItemId(0) end

-- Damage only, without the fight simulator (it doesn't change which mod is best and costs a second per call).
local function plain(profile)
	local p = {}
	for k, v in pairs(profile) do p[k] = v end
	p.mechanics = {}
	for k, v in pairs(profile.mechanics or {}) do if k ~= "rage" then p.mechanics[k] = v end end
	return lab.evaluator(p)
end

-- Dress the build. opts.keep = { [slot] = true } leaves a slot as it is; opts.weapons = { [slot] = type or
-- { type=, subType=, base= } }; opts.fixed = { [slot] = item text }: a unique the build is made around. Returns a list of { slot, base, mods }.
function G.wear(level, opts)
	local q = type(opts.quality) == "table" and opts.quality or G.QUALITY[opts.quality or "typical"]
	local ilvl = math.max(1, level - q.age)
	local ev = plain(opts.profile)
	local keep, worn = {}, {}
	for slot, v in pairs(opts.keep or {}) do keep[slot] = v end
	for slot in pairs(opts.fixed or {}) do keep[slot] = false end
	for name, slot in pairs(build.itemsTab.slots) do
		if not slot.nodeId and not keep[name] and not name:match("Flask") and not name:match("Charm") then G.unequip(name) end
	end
	local fixed = {}
	for slot in pairs(opts.fixed or {}) do fixed[#fixed + 1] = slot end
	table.sort(fixed)
	for _, slot in ipairs(fixed) do
		local it = assert(G.item(opts.fixed[slot]), "bad unique for " .. slot)
		G.equip(slot, it) keep[slot] = true
		worn[#worn + 1] = { slot = slot, base = it.title or it.name, mods = {} }
	end
	lab.frames(1)
	-- the best damage mods of an item, measured on this build
	local function damageMods(slotName, name, base, groups, have, n)
		local base0 = ev({ repSlotName = slotName, repItem = G.item(G.raw(name, base, ilvl, have)) }).dps
		local rows = {}
		for g, m in pairs(groups) do
			local t = { m }
			for _, h in ipairs(have) do t[#t + 1] = h end
			local it = G.item(G.raw(name, base, ilvl, t))
			if it then
				local gain = ev({ repSlotName = slotName, repItem = it }).dps / math.max(base0, 1e-9) - 1
				if gain > 0.001 then rows[#rows + 1] = { m = m, gain = gain, g = g } end
			end
		end
		table.sort(rows, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.g < b.g end)
		local out, count = {}, { Prefix = 0, Suffix = 0 }
		for _, h in ipairs(have) do count[h.type] = count[h.type] + 1 end
		for _, r in ipairs(rows) do
			if #out < n and count[r.m.type] < 3 then out[#out + 1] = r.m count[r.m.type] = count[r.m.type] + 1 end
		end
		return out
	end
	local function put(slotName, name, base, mods)
		G.equip(slotName, assert(G.item(G.raw(name, base, ilvl, mods)), "bad item " .. name))
		lab.frames(1)
		local texts = {}
		for _, m in ipairs(mods) do for _, l in ipairs(G.lines(m)) do texts[#texts + 1] = l end end
		worn[#worn + 1] = { slot = slotName, base = name, mods = texts }
	end
	-- weapons first: they decide whether the skill works at all
	local wnames = {}
	for s in pairs(opts.weapons or {}) do wnames[#wnames + 1] = s end
	table.sort(wnames)
	for _, slotName in ipairs(wnames) do
		if not keep[slotName] then
			local w = opts.weapons[slotName]
			if type(w) == "string" then w = { type = w } end
			local base, name
			if w.base then base = G.baseNamed(w.base) name = base and (base.name or w.base) else base, name = G.base(w.type, ilvl, w.armour, w.subType) end
			assert(base, "no base for " .. slotName .. " at level " .. ilvl)
			put(slotName, name, base, damageMods(slotName, name, base, G.groups(base, ilvl, q.tier), {}, q.mods))
		end
	end
	for _, slotName in ipairs(G.SLOTS) do
		if not keep[slotName] then
			local itemType = TYPE[slotName]
			local isArmour = slotName == "Body Armour" or slotName == "Helmet" or slotName == "Gloves" or slotName == "Boots"
			local base, name = G.base(itemType, ilvl, isArmour and (opts.armour or "str") or nil)
			if base then
				local groups, mods = G.groups(base, ilvl, q.tier), {}
				local function add(m) if m and #mods < q.mods then mods[#mods + 1] = m end end
				-- jewellery first covers an attribute the gems need, as a player would
				if base.type == "Ring" or base.type == "Amulet" then
					local o = ev().out
					local short = {}
					for _, a in ipairs({ { "Str", "Strength" }, { "Dex", "Dexterity" }, { "Int", "Intelligence" } }) do
						local miss = (o["Req" .. a[1]] or 0) - (o[a[1]] or 0)
						if miss > 0 and groups[a[2]] then short[#short + 1] = { g = a[2], miss = miss } end
					end
					table.sort(short, function(x, y) if x.miss ~= y.miss then return x.miss > y.miss end return x.g < y.g end)
					if short[1] then add(groups[short[1].g]) end
				end
				if not NO_LIFE[slotName] then add(groups.IncreasedLife) end
				-- one source of healing, and of mana if the main skill drains it (every real character here has the first)
				if slotName == "Belt" then add(groups.LifeRegeneration) end
				if slotName == "Ring 2" or slotName == "Amulet" then
					local o = ev().out
					if (o.ManaPerSecondCost or 0) > (o.ManaRegenRecovery or 0) then add(groups.ManaRegeneration) end
				end
				-- the resistances the character is lowest on, if this item can roll them
				local o, low = ev().out, {}
				for _, k in ipairs({ "Fire", "Cold", "Lightning" }) do
					local v = o[k .. "ResistTotal"] or o[k .. "Resist"] or 0
					if groups[k .. "Resistance"] and v < 75 then low[#low + 1] = { k = k, v = v } end
				end
				table.sort(low, function(a, b) if a.v ~= b.v then return a.v < b.v end return a.k < b.k end)
				for i = 1, NO_LIFE[slotName] and 2 or 1 do if low[i] then add(groups[low[i].k .. "Resistance"]) end end
				for _, m in ipairs(damageMods(slotName, name, base, groups, mods, q.mods - #mods)) do add(m) end
				put(slotName, name, base, mods)
			end
		end
	end
	return worn
end

return G
