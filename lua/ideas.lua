-- ideas.lua: how strong can a skill get with nothing but itself? The workhorse of the idea finder (tools/ideas.py).
-- Usage: bin/lab lua/ideas.lua --stage=screen --out=DIR --part=1/4 [--only="Skill A,Skill B"] [--skip=names.json] [--level=90]
--        bin/lab lua/ideas.lua --stage=ascend --out=DIR --build=DIR/screen/Skill.xml --skill="Skill" [--level=90]
--
-- screen: every skill a player can have, each alone on a bare character: weapons it can be used with, self-found
--   gear for the level (lua/stagegear.lua, mods picked for this skill), the best 5 supports found greedily, no
--   passives. Same gear budget for every skill, so the numbers compare. Writes DIR/screen/<skill>.xml and .json.
--   Skills that come with a weapon base, a unique or an ascendancy are worn or taken with their source (lua/grants.lua);
--   --kind=gems or --kind=granted measures only one half.
-- finish: --build=DIR/tree/X.xml --skill="Skill" --name=X: new gear, supports and Spirit buffs chosen for the grown tree, with
--   mana and healing counted. Writes DIR/finish/X.xml. --gear=strong: six top-tier mods
--   per item instead of self-found ones, in DIR/finish-strong.
-- ascend: what each ascendancy adds to the finished screen build (its best notables, each with its path).
--
-- PoB's damage is one skill used without pause on one boss. Skills PoB can't judge that way are marked in "flags":
-- they need a corpse, a trigger, a cooldown or minions. Nothing here has been played.
local lab = require("lab")
local G = require("stagegear")
local grants = require("grants")
LAB_KEEPGROUPS = true -- the skill under test stays our own group when its item or passive is there too (GOTCHAS #122)
LAB_CRITAILMENT = true -- crit-only bleed, poison and ignite size counts for crits only (GOTCHAS #123)
local A = lab.args()
assert(A.out and A.stage, "need --out and --stage")
local level = tonumber(A.level or 90)
local SUPPORTS, TIER = 5, 5

-- weapon sets to try per weapon type PoB lists for a skill ("Staff" there means quarterstaff)
local SETS = {
	["Two Hand Sword"] = { ["Weapon 1"] = "Two Hand Sword" }, ["Two Hand Axe"] = { ["Weapon 1"] = "Two Hand Axe" },
	["Two Hand Mace"] = { ["Weapon 1"] = "Two Hand Mace" }, Bow = { ["Weapon 1"] = "Bow", ["Weapon 2"] = "Quiver" },
	Crossbow = { ["Weapon 1"] = "Crossbow" }, Talisman = { ["Weapon 1"] = "Talisman" },
	Staff = { ["Weapon 1"] = { type = "Staff", subType = "Warstaff" } },
	Spear = { ["Weapon 1"] = "Spear" }, Flail = { ["Weapon 1"] = "Flail" },
	Dagger = { ["Weapon 1"] = "Dagger", ["Weapon 2"] = "Dagger" }, Claw = { ["Weapon 1"] = "Claw", ["Weapon 2"] = "Claw" },
	["One Hand Sword"] = { ["Weapon 1"] = "One Hand Sword", ["Weapon 2"] = "One Hand Sword" },
	["One Hand Axe"] = { ["Weapon 1"] = "One Hand Axe", ["Weapon 2"] = "One Hand Axe" },
	["One Hand Mace"] = { ["Weapon 1"] = "One Hand Mace", ["Weapon 2"] = "One Hand Mace" },
	Trap = { ["Weapon 1"] = "Trap" }, None = {},
}
local CASTER = { { name = "Caster staff", w = { ["Weapon 1"] = "Staff" } }, { name = "Wand + focus", w = { ["Weapon 1"] = "Wand", ["Weapon 2"] = "Focus" } } }
local MINION = { { name = "Sceptre + focus", w = { ["Weapon 1"] = "Sceptre", ["Weapon 2"] = "Focus" } } }

---------------------------------------------------------------- what there is to measure
-- Basic attacks come free with a weapon. The one-handed versions are left out: two weapons beat one.
local BASIC = { ["2HSword"] = "Two Hand Sword", ["2HMace"] = "Two Hand Mace", Bow = "Bow", Crossbow = "Crossbow", Quarterstaff = "Staff", Spear = "Spear",
	SpearThrow = "Spear", SwordSword = "One Hand Sword", MaceMace = "One Hand Mace", DaggerDagger = "Dagger" }
local ATTR = { "strength", "dexterity", "intelligence" }
local function main_attr(s, d, i) s, d, i = s or 0, d or 0, i or 0 return s >= math.max(d, i) and 1 or d >= i and 2 or 3 end
-- every skill: { id, gd, label (its name; with the source when two share a name), sources (granted skills only) }
local function entries()
	local src, list, count = grants.sources(), {}, {}
	for id, gd in pairs(data.gems) do
		local ge = gd.grantedEffect
		if ge and not ge.support then
			local basic = id:match("SkillGemPlayerDefault(%w+)$")
			local e = { id = id, gd = gd, basic = basic and BASIC[basic] or id:match("SkillGemShrapnelTrap$") and "Trap" }
			if (gd.Tier or 0) < 1 then e.sources = src[id] end
			if (gd.Tier or 0) >= 1 or e.sources or e.basic then list[#list + 1] = e count[gd.name] = (count[gd.name] or 0) + 1 end
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	for _, e in ipairs(list) do
		local from = e.basic or e.sources and e.sources[1].name
		e.label = (count[e.gd.name] > 1 and from and e.gd.name .. " (" .. from .. ")" or e.gd.name):gsub(",", "") -- --only is a comma list
	end
	-- still two of a kind (Byrnabas' cold and lightning storms): PoB's id tells them apart
	local seen = {}
	for _, e in ipairs(list) do if seen[e.label] then e.label = e.label .. " " .. e.id:match("(%w+)$") end seen[e.label] = true end
	return list
end
local function entry(label) for _, e in ipairs(entries()) do if e.label == label then return e end end error("no such skill: " .. tostring(label)) end
-- ways to hold it: { name, w = weapons for G.wear, fixed = uniques for G.wear, source }
local function setups(e)
	local own = {}
	if e.basic then return { { name = e.basic, w = SETS[e.basic] } } end
	for w in pairs(e.gd.grantedEffect.weaponTypes or {}) do if SETS[w] then own[#own + 1] = { name = w, w = SETS[w] } end end
	if #own == 0 then own = e.gd.tags.minion and MINION or CASTER end
	table.sort(own, function(a, b) return a.name < b.name end)
	if not e.sources then return own end
	local out, n = {}, {}
	for _, s in ipairs(e.sources) do
		n[s.kind] = (n[s.kind] or 0) + 1
		-- the newest base and the first uniques; more would only cost time
		if s.level <= level - 4 and n[s.kind] <= (s.kind == "unique" and 4 or 1) then
			local function add(w, name) out[#out + 1] = { name = name and s.name .. " + " .. name or s.name, w = w, fixed = s.kind == "unique" and { [s.slot] = s.raw } or nil, source = s } end
			if s.kind == "ascendancy" then for _, o in ipairs(own) do out[#out + 1] = { name = o.name, w = o.w, source = s } end
			elseif s.slot == "Weapon 1" or s.slot == "Weapon 2" then
				local b = G.baseNamed(s.base)
				local other = s.slot == "Weapon 1" and "Weapon 2" or "Weapon 1"
				local with
				if b.type == "Wand" or b.type == "Sceptre" then with = { "Focus" }
				elseif s.slot == "Weapon 1" then with = { SETS[b.type] and SETS[b.type][other] or false }
				elseif b.type == "Quiver" then with = { "Bow" }
				elseif b.type == "Focus" then with = { "Wand" }
				else
					with = {}
					for _, o in ipairs(own) do local t = o.w["Weapon 1"] if type(t) == "string" and (t:match("^One Hand") or t == "Spear" or t == "Flail" or t == "Claw" or t == "Dagger" or t == "Wand") then with[#with + 1] = t end end
				end
				for _, t in ipairs(with) do
					local w = { [other] = t or nil }
					if s.kind == "base" then w[s.slot] = { type = b.type, base = s.base } end
					add(w, t)
				end
			else for _, o in ipairs(own) do add(o.w, o.name) end end
		end
	end
	return out
end
-- the attribute the character is built on: the gem's, else its item's, else its class's
local function attribute(e, source)
	local gd = e.gd
	if math.max(gd.reqStr or 0, gd.reqDex or 0, gd.reqInt or 0) > 0 or not source then return ATTR[main_attr(gd.reqStr, gd.reqDex, gd.reqInt)] end
	if source.kind == "ascendancy" then
		for _, c in pairs(build.spec.tree.classes) do for _, a in pairs(c.classes or {}) do if a.name == source.name then return ATTR[main_attr(c.base_str, c.base_dex, c.base_int)] end end end
	end
	local req = source.base and G.baseNamed(source.base).req or {}
	return ATTR[main_attr(req.str, req.dex, req.int)]
end

---------------------------------------------------------------- a bare character
local profile = { skills = {}, mechanics = { releaseStages = 10 }, defense = {}, config = {
	purpleFlameStacks = { value = 0, why = "PoB assumes 10 Flames of Chayula are always held (+80 to 240% damage on any skill); on a boss they have to be collected" },
} }
local function gemInstance(id, lv)
	local gd = data.gems[id]
	return { nameSpec = gd.name, gemId = id, skillId = gd.grantedEffectId, level = lv, quality = 0, enabled = true, enableGlobal1 = true,
		enableGlobal2 = true, count = 1, qualityId = "Default" }
end
local function gemLevel(gd, lv) -- the highest level a character of level lv may use (20 is the natural cap)
	local best = 1
	for i, l in pairs(gd.grantedEffect.levels or {}) do if i <= 20 and (l.levelRequirement or 0) <= lv and i > best then best = i end end
	return best
end
local function bare(classId)
	local spec = build.spec
	spec:SelectClass(classId) spec:SelectAscendClass(0) spec:ResetNodes() spec:BuildAllDependsAndPaths()
	for _, slot in pairs(build.itemsTab.slots) do if slot.selItemId and slot.selItemId ~= 0 then slot:SetSelItemId(0) end end
	local list = build.skillsTab.socketGroupList
	for i = #list, 1, -1 do table.remove(list, i) end
	build.mainSocketGroup = 1
	build.characterLevel = level
	lab.frames(2)
end
local subject -- the entry under test
local function setSkill(id, supports)
	local list = build.skillsTab.socketGroupList
	local g = list[1]
	if not g or g.source then g = { enabled = true, includeInFullDPS = true } table.insert(list, 1, g) end
	g.label = subject.label
	g.gemList = { gemInstance(id, gemLevel(data.gems[id], level)) }
	for _, s in ipairs(supports or {}) do g.gemList[#g.gemList + 1] = gemInstance(s, 1) end
	profile.skills = { subject.label }
	build.skillsTab:ProcessSocketGroup(g)
	lab.frames(1)
end
local function active()
	for _, s in ipairs(build.calcsTab.mainEnv and build.calcsTab.mainEnv.player.activeSkillList or {}) do
		if s.socketGroup == build.skillsTab.socketGroupList[1] and not s.activeEffect.grantedEffect.support then return s end
	end
end
local function dps() local ok, r = pcall(lab.evaluator(profile)) return ok and r.dps or 0, ok and r or nil end
-- damage that can be kept up: halved for every 3 s of mana short of 10 s, for every 1% of life lost per second and for every
-- 15 attribute points short of what the gems need; nothing when more Spirit is reserved than there is
local function playable()
	local ok, r = pcall(lab.evaluator(profile))
	if not ok or r.defense.spiritUnreserved < 0 then return 0, ok and r or nil, ok and lab.sustain(r.out) or nil end
	local su = lab.sustain(r.out, build.skillsTab.socketGroupList[1].gemList[1])
	return r.score * 0.5 ^ (math.max(0, 10 - (su.manaSeconds or 99)) / 3 + math.max(0, 0.5 - su.lifeNetPct) + r.attrDeficit / 15), r, su
end
local measure = dps

---------------------------------------------------------------- supports
local supportGems
local function allSupports()
	if supportGems then return supportGems end
	supportGems = {}
	for id, gd in pairs(data.gems) do
		local ge = gd.grantedEffect
		if ge and ge.support and (gd.Tier or 0) >= 1 and gd.Tier <= TIER and not gd.name:match("^Lineage") then supportGems[#supportGems + 1] = id end
	end
	table.sort(supportGems)
	return supportGems
end
local function family(name) return (name:gsub(" I+$", "")) end
-- Greedy: measure all alone, then add the best again and again, re-measuring only the front runners.
-- supports PoB scores without their price, so they win every ranking (GOTCHAS #114)
local EXCLUDE = {
	Hourglass = true, -- the cooldown it adds
	["Hit and Run"] = true, -- the skill only works after walking a set distance
	Extraction = true, -- sacrifices life on every cast
	["Minion Instability"] = true, -- PoB counts the minion's death as steady damage
}
local function bestSupports(id, again, source)
	setSkill(id, {})
	if source and source.noSupports then local d = measure() return {}, {}, d, d end
	local act = active()
	local base = measure()
	local cands = {}
	for _, s in ipairs(again or allSupports()) do
		if act and not EXCLUDE[data.gems[s].name] and calcLib.canGrantedEffectSupportActiveSkill(data.gems[s].grantedEffect, act) then
			setSkill(id, { s })
			cands[#cands + 1] = { id = s, name = data.gems[s].name, d = (measure()) }
		end
	end
	table.sort(cands, function(a, b) if a.d ~= b.d then return a.d > b.d end return a.name < b.name end)
	local chosen, names, fam, cur = {}, {}, {}, base
	while #chosen < SUPPORTS do
		local best, bestD
		local tried = 0
		for _, c in ipairs(cands) do
			if not c.used and not fam[family(c.name)] and tried < 14 then
				tried = tried + 1
				local t = {} for _, x in ipairs(chosen) do t[#t + 1] = x end t[#t + 1] = c.id
				setSkill(id, t)
				local d = measure()
				if not bestD or d > bestD then best, bestD = c, d end
			end
		end
		if not best or bestD <= cur * 1.001 then break end
		best.used = true fam[family(best.name)] = true
		chosen[#chosen + 1] = best.id names[#names + 1] = best.name cur = bestD
	end
	setSkill(id, chosen)
	local front = {}
	for i = 1, math.min(24, #cands) do front[i] = cands[i].id end
	return front, names, base, cur
end

---------------------------------------------------------------- screen
local function safe(name) return (name:gsub("[^%w]+", "_")) end
local function flagsOf(gd, act, o, source)
	local t, f = gd.tags or {}, {}
	if t.trigger or t.meta or source and source.triggered or act and act.skillTypes and act.skillTypes[SkillType.InbuiltTrigger] then f[#f + 1] = "triggered" end
	if t.minion then f[#f + 1] = "minion" end
	if t.totem then f[#f + 1] = "totem" end
	if t.persistent then f[#f + 1] = "persistent" end
	if t.channelling then f[#f + 1] = "channelling" end
	if t.payoff then f[#f + 1] = "payoff" end
	-- what the skill uses up, which PoB assumes is always there
	local ge = gd.grantedEffect
	if act and act.skillTypes and act.skillTypes[SkillType.RequiresCorpse or -1] or (ge.description or ""):find("Consume a Corpse", 1, true) then f[#f + 1] = "corpse" end
	for _, set in ipairs(ge.statSets or {}) do
		for _, c in ipairs(set.constantStats or {}) do
			if c[1] == "active_skill_requires_X_glory" and not f.glory then f.glory = true f[#f + 1] = "glory" end
			if c[1] == "flask_throw_base_charges_used" and not f.flask then f.flask = true f[#f + 1] = "flask charges" end
		end
	end
	f.glory, f.flask = nil, nil
	if o and (o.Cooldown or 0) > 0 then f[#f + 1] = string.format("cooldown %.1fs", o.Cooldown) end
	return f
end
local CLASS = { strength = 6, dexterity = 2, intelligence = 7 } -- only its starting attributes matter here
local ARMOUR = { strength = "str", dexterity = "dex", intelligence = "int" }
if A.stage == "screen" then
	lab.load(lab.ROOT .. "/builds/flame-breath-oracle/pob-code.txt")
	local part, parts = (A.part or "1/1"):match("(%d+)/(%d+)")
	local only = {} for _, n in ipairs(lab.split(A.only)) do only[n] = true end
	local skip = {} for _, n in ipairs(A.skip and lab.readJSON(A.skip) or {}) do skip[n] = true end
	local list = {}
	for _, e in ipairs(entries()) do
		local granted = (e.gd.Tier or 0) < 1
		if (not A.kind or (A.kind == "granted") == granted) and (not next(only) or only[e.label]) and not skip[e.gd.name] then list[#list + 1] = e end
	end
	if A.reverse then table.sort(list, function(a, b) return a.id > b.id end) end -- a helper that starts at the far end
	for i, e in ipairs(list) do
		local id, gd = e.id, e.gd
		subject = e
		local file = A.out .. "/screen/" .. safe(e.label)
		local done = io.open(file .. ".json")
		if done then done:close()
		elseif i % tonumber(parts) == tonumber(part) % tonumber(parts) then
			local t0 = os.clock()
			local sets = setups(e)
			local best
			local ok, err = pcall(function()
				-- pick the weapon on quick gear (weapon only), then dress and support the winner
				local quick = {}
				for _, s in ipairs(sets) do
					bare(CLASS[attribute(e, s.source)]) setSkill(id, {}) lab.applyMechanics(profile) lab.applyStandardConfig(profile)
					local keep = {} for _, sl in ipairs(G.SLOTS) do keep[sl] = true end
					G.wear(level, { quality = "typical", weapons = s.w, fixed = s.fixed, keep = keep, profile = profile })
					quick[#quick + 1] = { s = s, d = dps() }
				end
				table.sort(quick, function(a, b) if a.d ~= b.d then return a.d > b.d end return a.s.name < b.s.name end)
				if not quick[1] then best = { dps = 0, weapon = "" } return end
				if quick[1].d <= 1 then best = { dps = 0, weapon = quick[1].s.name } return end
				local s = quick[1].s
				local attr = attribute(e, s.source)
				bare(CLASS[attr]) setSkill(id, {}) lab.applyMechanics(profile) lab.applyStandardConfig(profile)
				-- supports first: they decide which gear mods are worth having
				G.wear(level, { quality = "typical", weapons = s.w, fixed = s.fixed, keep = (function() local k = {} for _, sl in ipairs(G.SLOTS) do k[sl] = true end return k end)(), profile = profile })
				local front = bestSupports(id, nil, s.source)
				G.wear(level, { quality = "typical", weapons = s.w, fixed = s.fixed, armour = ARMOUR[attr], profile = profile })
				local _, names, base = bestSupports(id, front, s.source)
				lab.applyMechanics(profile)
				local d, r = dps()
				local o = r.out
				local su = lab.sustain(o, build.skillsTab.socketGroupList[1].gemList[1])
				best = { dps = d, bare = base, weapon = s.name, supports = names, ehp = r.defense.ehp, mana = su.manaSeconds, manaCost = su.manaCost,
					speed = o.Speed, cooldown = o.Cooldown, flags = flagsOf(gd, active(), o, s.source), source = s.source and { kind = s.source.kind, name = s.source.name, node = s.source.node, id = s.source.id, effect = s.source.effect, level = s.source.level },
					parts = { hit = o.TotalDPS, dot = o.TotalDotDPS, ignite = o.IgniteDPS, poison = o.PoisonDPS, bleed = o.BleedDPS, crit = o.CritChance, area = o.AreaOfEffectRadiusMetres } }
				lab.write(file .. ".xml", build:SaveDB("lab"))
			end)
			best = best or {}
			if not ok then best.error = tostring(err):sub(1, 300) end
			best.name, best.skill, best.tier, best.type = e.label, gd.name, gd.Tier, gd.gemType
			best.tags = {} for t in pairs(gd.tags or {}) do best.tags[#best.tags + 1] = t end table.sort(best.tags)
			best.seconds = os.clock() - t0
			lab.write(file .. ".json", lab.json(best))
			lab.say("%-28s %12.0f  %-16s %s %s  %.0fs", e.label, best.dps or 0, best.weapon or "", table.concat(best.supports or {}, ", "), best.error or "", best.seconds)
			if A["time-limit"] and os.clock() > tonumber(A["time-limit"]) then lab.say("time limit") return end
		end
	end
	lab.say("PART DONE")
end

---------------------------------------------------------------- ascend
if A.stage == "ascend" then
	assert(A.build and A.skill, "need --build and --skill")
	lab.load(A.build)
	profile.skills = { A.skill }
	lab.applyMechanics(profile) lab.applyStandardConfig(profile)
	-- a skill that is an ascendancy passive belongs to that ascendancy, and the passive is part of the 8 points
	local source = lab.readJSON(string.format("%s/screen/%s.json", A.out, safe(A.skill))).source
	if source and source.kind ~= "ascendancy" then source = nil end
	local spec, rows = build.spec, {}
	local ev = lab.evaluator(profile)
	local function used() local _, a = spec:CountAllocNodes() return a end
	-- PoB counts "damage lost over 4 seconds instead" as damage that never comes: EHP x50
	local MISREAD = { ["Grasping Wounds"] = true }
	local function dress(classId, ascId)
		spec:SelectClass(classId) spec:SelectAscendClass(ascId) spec:ResetNodes() spec:BuildAllDependsAndPaths() lab.frames(1)
		local base = ev()
		local names, budget = {}, 8
		local start = used()
		if source then
			if source.effect then spec:SwitchVariantNode(source.id, source.effect) end
			spec:AllocNode(spec.nodes[source.id]) lab.frames(1)
			assert(spec.nodes[source.id].alloc, "can't take " .. source.node)
			names[1] = source.node
		end
		while used() - start < budget do
			local now, left = ev().score, budget - (used() - start)
			local best, bestG
			for id, n in pairs(spec.nodes) do
				if n.ascendancyName and not MISREAD[n.dn] and not n.alloc and n.path and #n.path > 0 and #n.path <= left and n.ascendancyName == spec.curAscendClassName then
					local add, clean = {}, true
					for _, p in ipairs(n.path) do add[p] = true if MISREAD[p.dn] then clean = false end end
					local ok, r = pcall(ev, { addNodes = add })
					-- a node that drains more life than comes back (Demonic Possession) is no gain
					if ok and lab.sustain(r.out, nil).lifeNetPct < -2 then clean = false end
					local g = ok and clean and (r.score / now - 1) / #n.path or 0
					if g > 0.0005 and (not bestG or g > bestG or (g == bestG and id < best.id)) then best, bestG = n, g end
				end
			end
			if not best then break end
			local before = used()
			spec:AllocNode(best) lab.frames(1)
			if used() == before then break end
			if best.type == "Notable" or best.isMultipleChoiceOption then names[#names + 1] = best.dn end
		end
		local r = ev()
		return { name = spec.curAscendClassName, classId = classId, ascId = ascId, names = names, points = used() - start,
			dps = r.dps, ehp = r.defense.ehp, score = r.score, gain = r.score / base.score - 1, dpsGain = r.dps / base.dps - 1 }
	end
	for classId, c in pairs(spec.tree.classes) do
		for ascId, a in pairs(c.classes or {}) do
			if ascId ~= 0 and a.name ~= "None" and (not source or a.name == source.name) then rows[#rows + 1] = dress(classId, ascId) end
		end
	end
	table.sort(rows, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
	for i = 1, math.min(tonumber(A.top or 3), #rows) do
		dress(rows[i].classId, rows[i].ascId)
		rows[i].xml = string.format("%s/ascend/%s--%s.xml", A.out, safe(A.skill), safe(rows[i].name))
		lab.write(rows[i].xml, build:SaveDB("lab"))
	end
	lab.write(string.format("%s/ascend/%s.json", A.out, safe(A.skill)), lab.json({ skill = A.skill, rows = rows }))
	lab.write(string.format("%s/ascend/%s.profile.json", A.out, safe(A.skill)), lab.json({ name = A.skill, skills = { A.skill }, keepGroups = true, critAilment = true, mechanics = { releaseStages = 10 },
		defense = { metric = "blend", weight = 0.5 }, config = profile.config, notes = "Idea finder: nothing switched on." }))
	for i = 1, math.min(8, #rows) do local r = rows[i] lab.say("%-22s score %+6.0f%%  damage %+6.0f%%  EHP %7.0f  %s", r.name, r.gain * 100, r.dpsGain * 100, r.ehp, table.concat(r.names, ", ")) end
end

---------------------------------------------------------------- finish
if A.stage == "finish" then
	local MOUNT = { ["Rhoa Mount"] = true } -- riding changes how every other skill is used
	assert(A.build and A.skill and A.name, "need --build, --skill and --name")
	local screen = lab.readJSON(string.format("%s/screen/%s.json", A.out, safe(A.skill)))
	lab.load(A.build)
	profile.skills = { A.skill }
	lab.applyMechanics(profile) lab.applyStandardConfig(profile)
	measure = playable
	local e = entry(A.skill)
	subject = e
	local id, wear = e.id, nil
	for _, x in ipairs(setups(e)) do if x.name == screen.weapon then wear = x end end
	assert(wear, "the screen's weapons are gone: " .. tostring(screen.weapon))
	local attr = attribute(e, wear.source)
	local function show(tag)
		local _, r, su = playable()
		lab.say("%-9s %s | life %+.1f%%/s | mana %s | Spirit left %d | attributes short %d", tag, lab.summaryLine(r), su.lifeNetPct, su.manaSeconds and string.format("%.0f s", su.manaSeconds) or "ok", r.defense.spiritUnreserved, r.attrDeficit)
		return r, su
	end
	-- Str, Dex or Int on each attribute passive
	local function attributes()
		for id, n in pairs(build.spec.allocNodes) do
			if n.isAttribute and n.options then
				local was = build.spec:GetAttributeIndexForNodeId(id, n.dn)
				local best, bestI = playable(), was
				for i = 1, #n.options do
					if i ~= was then
						build.spec:SwitchAttributeNode(id, i) build.spec:BuildAllDependsAndPaths() lab.frames(1)
						local j = playable()
						if j > best * 1.0001 then best, bestI = j, i end
					end
				end
				build.spec:SwitchAttributeNode(id, bestI) build.spec:BuildAllDependsAndPaths() lab.frames(1)
			end
		end
	end
	show("tree")
	G.wear(level, { quality = A.gear == "strong" and G.QUALITY.strong or "typical", weapons = wear.w, fixed = wear.fixed, armour = A.armour or ARMOUR[attr], profile = profile })
	show("gear")
	local front, names = bestSupports(id, nil, wear.source)
	show("supports")
	attributes()
	show("attribs")
	-- Spirit buffs, best first, while Spirit lasts
	local buffs, tried = {}, {}
	for bid, b in pairs(data.gems) do
		local ge = b.grantedEffect
		if ge and not ge.support and (b.Tier or 0) >= 1 and ge.levels then
			local lv = gemLevel(b, level)
			local res = ge.levels[lv] and ge.levels[lv].spiritReservationFlat
			-- lower gem levels need fewer attributes
			if res and res > 0 and not MOUNT[b.name] then for _, l in ipairs({ lv, 14, 9, 5 }) do
				if l <= lv then tried[#tried + 1] = { id = bid, name = b.name, lv = l, res = res } end
			end end
		end
	end
	table.sort(tried, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.lv > b.lv end)
	local list = build.skillsTab.socketGroupList
	for _ = 1, 4 do
		local base, r = playable()
		local free = r.defense.spiritUnreserved
		local best, bestJ
		for _, b in ipairs(tried) do
			if not b.used and b.res <= free then
				local g = { enabled = true, label = "", gemList = { gemInstance(b.id, b.lv) } }
				list[#list + 1] = g build.skillsTab:ProcessSocketGroup(g) lab.frames(1)
				local j, r2 = playable()
				if r2 and r2.defense.spiritUnreserved >= 0 and j > base * 1.01 and (not bestJ or j > bestJ) then best, bestJ = b, j end
				-- by identity: PoB may have put a group of its own after this one (GOTCHAS #118)
				for i = #list, 1, -1 do if list[i] == g then table.remove(list, i) end end
				lab.frames(1)
			end
		end
		if not best then break end
		for _, b in ipairs(tried) do if b.name == best.name then b.used = true end end
		buffs[#buffs + 1] = string.format("%s level %d (%d Spirit)", best.name, best.lv, best.res)
		local g = { enabled = true, label = "", gemList = { gemInstance(best.id, best.lv) } }
		list[#list + 1] = g build.skillsTab:ProcessSocketGroup(g) lab.frames(1)
		lab.say("  buff %s %+.0f%%", buffs[#buffs], (bestJ / base - 1) * 100)
	end
	local _, names2 = bestSupports(id, front, wear.source)
	attributes()
	local r, su = show("finished")
	local o = r.out
	local own = 0
	for _, g in ipairs(list) do if not g.source then own = own + 1 end end
	local dir = A.gear == "strong" and "finish-strong" or "finish"
	lab.write(string.format("%s/%s/%s.xml", A.out, dir, A.name), build:SaveDB("lab"))
	lab.write(string.format("%s/%s/%s.json", A.out, dir, A.name), lab.json({ name = A.name, skill = A.skill, dps = r.dps, defense = r.defense, sustain = su,
		supports = names2, buffs = buffs, groups = own, attr = { Str = o.Str, Dex = o.Dex, Int = o.Int, reqStr = o.ReqStr, reqDex = o.ReqDex, reqInt = o.ReqInt } }))
	lab.say("supports %s | buffs %s | Str %d/%d Dex %d/%d Int %d/%d", table.concat(names2, ", "), table.concat(buffs, ", "), o.Str or 0, o.ReqStr or 0, o.Dex or 0, o.ReqDex or 0, o.Int or 0, o.ReqInt or 0)
end
