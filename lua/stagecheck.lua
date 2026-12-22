-- stagecheck.lua: can a normal player really play this stage? One stage at a time; tools/stagecheck.py runs a guide's
-- whole leveling plan and compares stages.
-- Usage: bin/lab lua/stagecheck.lua --build=STAGE.xml --profile=P.json --out=stage.json [--level=N]
--            [--gear=typical|thin|good|own] [--gear-plan=plan.json] [--skills="A,B"] [--supports=all]
-- --gear=own keeps the build's items (a real character's code). Otherwise lua/stagegear.lua dresses it in self-found
-- rares for that level; --gear-plan is { "armour": "str", "weapons": { "Weapon 1": "Two Hand Sword" },
-- "items": { "Ring 2": "<raw item text>" } } (items = pieces the guide tells the player to buy by then).
-- Writes numbers plus a list of findings { level = "ERROR"|"WARN"|"NOTE", rule, text }.
local lab = require("lab")
local G = require("stagegear")
local A = lab.args()
assert(A.build and A.profile, "need --build and --profile")
local profile = lab.loadProfile(A.profile)
if A.skills then profile.skills = lab.split(A.skills) end
lab.load(A.build)
local level = tonumber(A.level) or build.characterLevel
local act = lab.stageView(profile, level)
local found = {}
local function find(sev, rule, fmt, ...) found[#found + 1] = { level = sev, rule = rule, text = string.format(fmt, ...) } end

---------------------------------------------------------------- the supports a real player has by now
-- Guides list supports in the order to add them. Keep the first ones a player of this level has the sockets and the
-- tiers for (configs/player.json); --supports=all keeps the whole list.
local function player(lv)
	local cur
	for _, s in ipairs(lab.readJSON(lab.ROOT .. "/configs/player.json").steps) do if s.level <= lv then cur = s end end
	return cur
end
local dropped = {}
if A.supports ~= "all" and A.gear ~= "own" then
	local lim, byName = player(level), {}
	for id, gd in pairs(data.gems) do if gd.grantedEffect and gd.grantedEffect.support then byName[gd.name] = id end end
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		local n, i = 0, 2
		while g.gemList[i] do
			local d = g.gemList[i].gemData
			local support = d and d.grantedEffect and d.grantedEffect.support
			-- a tier the player can't have yet: use the lower version of the same support (Feeding Frenzy II -> I)
			local name = support and d.name
			while name and (d.Tier or 0) > lim.tier do
				if name:match(" III$") then name = name:gsub(" III$", " II") elseif name:match(" II$") then name = name:gsub(" II$", " I") else break end
				local id = byName[name]
				if id then
					d = data.gems[id]
					g.gemList[i] = { nameSpec = d.name, gemId = id, skillId = d.grantedEffectId, level = 1, quality = 0, enabled = true,
						enableGlobal1 = true, enableGlobal2 = true, count = 1 }
				end
			end
			if not support then i = i + 1
			elseif n < lim.supports and (d.Tier or 0) <= lim.tier then n = n + 1 i = i + 1
			else
				local skill = g.gemList[1].nameSpec
				dropped[skill] = dropped[skill] or {}
				table.insert(dropped[skill], g.gemList[i].nameSpec)
				table.remove(g.gemList, i)
			end
		end
		build.skillsTab:ProcessSocketGroup(g)
	end
	lab.frames(1)
end
local gear = A.gear or "typical"
local worn = {}
if gear ~= "own" then
	local plan = A["gear-plan"] and lab.readJSON(A["gear-plan"]) or {}
	-- skills are scored on the gear, so the fight setup must be in place while it is chosen
	lab.applyMechanics(profile) lab.applyStandardConfig(profile)
	local keep = {}
	for slot, raw in pairs(plan.items or {}) do
		G.equip(slot, assert(G.item(raw), "gear plan: bad item in " .. slot)) keep[slot] = true
	end
	worn = G.wear(level, { quality = gear, armour = plan.armour, weapons = plan.weapons, keep = keep, profile = profile })
end
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
lab.applyRage(profile)

-- the supports each scored skill really used
local used = {}
for _, g in ipairs(lab.findGroups(profile.skills)) do
	local l = {}
	for i, gem in ipairs(build.skillsTab.socketGroupList[g.group].gemList) do if i > 1 then l[#l + 1] = gem.nameSpec end end
	used[g.name] = table.concat(l, ", ")
end

---------------------------------------------------------------- numbers per scored skill
local r = lab.evaluator(profile)()
local groups = lab.findGroups(profile.skills)
local calc = build.calcsTab:GetMiscCalculator()
local skills = {}
for _, g in ipairs(groups) do
	local o = calc({ mainSocketGroup = g.group }, false, nil, false)
	local gem = build.skillsTab.socketGroupList[g.group].gemList[1]
	local function n(k) return tonumber(o[k]) or 0 end
	-- recovery that needs no flask: regeneration (negative when a buff drains), leech and on-hit gain
	-- a channel that charges its mana once per use (Flame Breath): PoB multiplies that cost by the hit rate
	local manaCost = n("ManaPerSecondCost")
	local ge = gem.gemData and gem.gemData.grantedEffect
	local c1 = ge and ge.levels and ge.levels[1] and ge.levels[1].cost
	if c1 and c1.Mana and not c1.ManaPerMinute and ge.skillTypes[SkillType.Channel] then
		manaCost = n("ManaCost") / math.max(n("Cooldown"), 1)
	end
	local lifeIn = (o.NetLifeRegen and n("NetLifeRegen") or n("LifeRegenRecovery")) + n("LifeLeechGainRate")
	local manaIn = (o.NetManaRegen and n("NetManaRegen") or n("ManaRegenRecovery")) + n("ManaLeechGainRate")
	skills[#skills + 1] = {
		name = g.name, gemLevel = gem.level, dps = r.skills[g.name], uptime = r.uptime,
		life = n("Life"), lifePool = n("LifeUnreserved"), lifeIn = lifeIn, lifeCost = n("LifePerSecondCost"),
		mana = n("ManaUnreserved"), manaIn = manaIn, manaCost = manaCost,
		speed = n("Speed"), hitChance = n("AccuracyHitChance"),
	}
end

---------------------------------------------------------------- healing and mana
for _, s in ipairs(skills) do
	local lifeNet, manaNet = s.lifeIn - s.lifeCost, s.manaIn - s.manaCost
	s.lifeNetPct = s.life > 0 and lifeNet / s.life * 100 or 0
	s.manaSeconds = manaNet < 0 and s.mana / -manaNet or nil
	s.lifeSeconds = lifeNet < 0 and s.lifePool / -lifeNet or nil
	if s.lifeSeconds then
		find(s.lifeSeconds < 20 and "ERROR" or "WARN", "LIFE", "%s: using it costs more life than comes back (%.0f per second, %.1f%% of life): %.0f seconds from full to dead with no enemy",
			s.name, lifeNet, s.lifeNetPct, s.lifeSeconds)
	end
	if not s.lifeSeconds and act >= 3 and s.lifeNetPct < 0.7 then
		find("WARN", "HEALING", "%s: only %.1f%% of life comes back per second without a flask (real characters here: 1 to 11%%)", s.name, s.lifeNetPct)
	end
	-- a mana flask and pauses between packs cover a slow drain; a pool that empties inside one breath doesn't
	if s.manaSeconds then
		find(s.manaSeconds < 6 and "ERROR" or (s.manaSeconds < 20 and "WARN" or "NOTE"), "MANA",
			"%s: costs %.0f mana per second, %.0f comes back, pool %.0f: empty after %.0f seconds", s.name, s.manaCost, s.manaIn, s.mana, s.manaSeconds)
	end
	if s.hitChance > 0 and s.hitChance < 80 then find("WARN", "ACCURACY", "%s: hits only %.0f%% of the time", s.name, s.hitChance) end
	if s.dps <= 1 then find("ERROR", "DAMAGE", "%s: no damage in PoB (wrong weapon, or PoB can't model it)", s.name) end
end

---------------------------------------------------------------- can the character use its gems?
local o = r.out
-- every attribute node on the tree can be switched to the missing attribute (+5 each)
local spare = 0
for _, n in pairs(build.spec.allocNodes) do if n.isAttribute then spare = spare + 5 end end
for _, a in ipairs({ { "Str", "Strength" }, { "Dex", "Dexterity" }, { "Int", "Intelligence" } }) do
	local miss = (o["Req" .. a[1]] or 0) - (o[a[1]] or 0)
	if miss > 0 then
		find(miss > spare and "ERROR" or (miss > 15 and "WARN" or "NOTE"), "ATTRIBUTE", "%d %s short (needs %d): pick it on %d attribute nodes, or gems and items switch off",
			miss, a[2], o["Req" .. a[1]], math.ceil(miss / 5))
	end
end
if gear == "own" then
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		local gem = g.gemList[1]
		local d = gem and gem.gemData
		if g.enabled ~= false and not g.source and d and not d.grantedEffect.support then
			-- the highest level of this gem the character could already use
			local best = 0
			for gl, row in pairs(d.grantedEffect.levels or {}) do
				if gl <= 20 and (row.levelRequirement or 0) <= level and gl > best then best = gl end
			end
			if best - gem.level >= 3 then
				find("WARN", "GEM LEVEL", "%s is level %d; a level %d character can use level %d", gem.nameSpec, gem.level, level, best)
			end
		end
	end
end
-- with a real code the character may already have this act's Spirit reward, which stageView leaves out
if (o.SpiritUnreserved or 0) < 0 then find(gear == "own" and "WARN" or "ERROR", "SPIRIT", "%d more Spirit reserved than the character has", -o.SpiritUnreserved) end
if act > 6 then
	for _, k in ipairs({ "fire", "cold", "lightning" }) do
		local v = r.defense.res[k] or 0
		if v < 60 then find("WARN", "RESISTANCE", "%s resistance is %d%% in maps on %s gear", k, v, gear) end
	end
end

local out = { level = level, act = act, gear = gear, worn = worn, dropped = dropped, used = used, skills = skills, dps = r.dps * r.uptime, ehp = r.defense.ehp,
	life = o.Life, es = o.EnergyShield, minMaxHit = r.defense.minMaxHit, res = r.defense.res, spiritFree = o.SpiritUnreserved, findings = found }
if A.out then lab.write(A.out, lab.json(out)) end
lab.say("level %d act %d, %s gear: DPS %.0f, EHP %.0f, life %.0f, res %d/%d/%d", level, act, gear, out.dps, out.ehp, out.life,
	out.res.fire or 0, out.res.cold or 0, out.res.lightning or 0)
for _, s in ipairs(skills) do lab.say("  %-20s %10.0f DPS | life %+.1f%%/s | mana %s", s.name, s.dps, s.lifeNetPct, s.manaSeconds and string.format("empty in %.0f s", s.manaSeconds) or "sustained") end
for _, f in ipairs(found) do lab.say("  %-5s %-10s %s", f.level, f.rule, f.text) end
