-- grants.lua: active skills that no gem vendor sells: they come with a weapon base, a unique item or an ascendancy passive.
--   local list = require("grants").sources()   -- { [gemId] = { source, ... } }, best source first
-- PoB keeps them as gems of tier 0, so a search over buyable gems never sees them (GOTCHAS #121). A source is
--   { kind = "base",   name, slot, base = key of data.itemBases, level = needed level }
--   { kind = "unique", name, slot, raw = the item as PoB writes it, level }
--   { kind = "ascendancy", name = ascendancy, node = passive, id = its id, effect = the choice to make on it }
-- plus noSupports / triggered as PoB reads them from the item. The item decides which skill it is: several share a name.
local M = {}
local SLOT = { ["Body Armour"] = "Body Armour", Helmet = "Helmet", Gloves = "Gloves", Boots = "Boots", Belt = "Belt", Ring = "Ring 1",
	Amulet = "Amulet", Shield = "Weapon 2", Focus = "Weapon 2", Quiver = "Weapon 2" }
for _, t in ipairs({ "Bow", "Claw", "Crossbow", "Dagger", "Flail", "One Hand Axe", "One Hand Mace", "One Hand Sword", "Sceptre", "Spear", "Staff",
	"Talisman", "Trap", "Two Hand Axe", "Two Hand Mace", "Two Hand Sword", "Wand" }) do SLOT[t] = "Weapon 1" end
local function slotOf(base) return SLOT[base.type] end -- charms, flasks and jewels: nil

function M.versions(u, item)
	local first, list = item(u.raw), {}
	if not first then return list end
	if not first.variantList then return { first } end
	if not first:HasVariantGroups() then
		for v = 1, #first.variantList do local it = item(u.raw) it.variant = v it:BuildAndParseRaw() list[#list + 1] = it end
		return list
	end
	for group in pairs(first.variantGroups) do
		for _, v in ipairs(first:GetVariantGroupOptions(group, false)) do
			local it = item(u.raw)
			it.variantGroupSelections[group] = v
			it:BuildAndParseRaw()
			list[#list + 1] = it
		end
	end
	return list
end

function M.sources()
	local out, seen, left = {}, {}, {}
	local function add(skill, s)
		local id = data.skills[skill.skillId] and data.gemForSkill[data.skills[skill.skillId]]
		if not id or data.gems[id].grantedEffect.support then left[tostring(skill.skillId)] = s.name return end
		local key = id .. s.kind .. s.name
		if seen[key] then return end
		seen[key] = true
		s.noSupports, s.triggered = skill.noSupports or nil, skill.triggered or nil
		out[id] = out[id] or {}
		table.insert(out[id], s)
	end
	local function item(raw) local ok, it = pcall(function() return new("Item"):Item(raw) end) return ok and it and it.base and it or nil end

	for key, b in pairs(data.itemBases) do
		if tostring(b.implicit or ""):find("Grants Skill", 1, true) and not b.hidden and slotOf(b) then
			local name = b.name or key
			local lines = {}
			for l in b.implicit:gmatch("Grants Skill[^\n]*") do lines[#lines + 1] = l end
			local it = item(table.concat({ "Rarity: RARE", "Grant", name, "Item Level: 90", "Implicits: " .. #lines, table.concat(lines, "\n") }, "\n"))
			for _, sk in ipairs(it and it.grantedSkills or {}) do
				add(sk, { kind = "base", name = name, slot = slotOf(b), base = key, level = b.req and b.req.level or 0 })
			end
		end
	end
	for _, u in pairs(main.uniqueDB.list) do
		local slot = u.base and slotOf(u.base)
		if slot and u.raw:find("Grants Skill", 1, true) and not u.raw:find("No longer obtainable", 1, true) then
			-- every version of the item a player can choose; which skill it grants may depend on it
			for _, it in ipairs(M.versions(u, item)) do
				for _, sk in ipairs(it and it.grantedSkills or {}) do
					add(sk, { kind = "unique", name = it.title or it.name, slot = slot, raw = it:BuildRaw(), base = it.baseName, level = it.requirements and it.requirements.level or 0 })
				end
			end
		end
	end
	for _, n in pairs(build.spec.tree.nodes) do
		if n.ascendancyName then
			local function read(list, option)
				for _, sk in ipairs(list and list:List(nil, "ExtraSkill") or {}) do
					add(sk, { kind = "ascendancy", name = n.ascendancyName, id = n.id, node = option and option.dn or n.dn, effect = option and option.effectId, level = 0 })
				end
			end
			read(n.modList)
			for _, o in pairs(n.isMultipleChoiceVariant and n.options or {}) do read(o.modList, o) end
		end
	end
	-- a base anyone can pick up first (the newest one), then uniques, then a passive
	local rank = { base = 1, unique = 2, ascendancy = 3 }
	for _, l in pairs(out) do
		table.sort(l, function(a, b)
			if a.kind ~= b.kind then return rank[a.kind] < rank[b.kind] end
			if a.level ~= b.level then return a.level > b.level end
			return a.name < b.name
		end)
	end
	return out, left
end

return M
