-- lab.lua: shared library for every lab script.
-- Loads a build into headless Path of Building, applies the standard config and a
-- build profile, and computes the numbers every tool uses (DPS, EHP, max hit, score).
local json = require("dkjson")
local lab = {}
lab.ROOT = os.getenv("LAB_ROOT") or ".."

---------------------------------------------------------------- small helpers
function lab.read(path)
	local f = assert(io.open(path, "rb"), "cannot open " .. tostring(path))
	local s = f:read("*a") f:close() return s
end
function lab.write(path, s)
	local f = assert(io.open(path, "wb"), "cannot write " .. tostring(path))
	f:write(s) f:close()
end
function lab.json(t) return json.encode(t, { indent = true }) end
function lab.readJSON(path) local t, _, err = json.decode(lab.read(path)) assert(t, err) return t end
function lab.log(...) io.stderr:write(table.concat({ ... }, " "), "\n") io.stderr:flush() end
function lab.say(fmt, ...) io.stdout:write(string.format(fmt, ...), "\n") io.stdout:flush() end

-- --key=value arguments -> table; bare words go to t[1], t[2], ...
function lab.args(argv)
	local t = {}
	for _, a in ipairs(argv or arg or {}) do
		local k, v = a:match("^%-%-([%w_%-]+)=(.*)$")
		if k then t[k] = v elseif a:match("^%-%-") then t[a:sub(3)] = "1" else t[#t + 1] = a end
	end
	return t
end
function lab.split(s) local t = {} for x in tostring(s or ""):gmatch("[^,]+") do t[#t + 1] = x:match("^%s*(.-)%s*$") end return t end

---------------------------------------------------------------- PoB boot / load
local booted = false
function lab.boot()
	if booted then return end
	-- HeadlessWrapper prints loading chatter to stdout; send it to stderr so tool output stays clean
	local realPrint = print
	print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end io.stderr:write(table.concat(t, "\t"), "\n") end
	dofile("HeadlessWrapper.lua")
	print = realPrint
	booted = true
end

function lab.frames(n)
	build.buildFlag = true
	for _ = 1, n or 3 do runCallback("OnFrame") end
end

-- Accepts a PoB XML file or a file holding a PoB/poe.ninja code (base64url + zlib).
function lab.loadXML(path)
	local s = lab.read(path)
	if s:match("^%s*<") then return s end
	local p = assert(io.popen(string.format("python3 -I %q %q", lab.ROOT .. "/tools/decode.py", path)))
	local xml = p:read("*a") p:close()
	assert(xml:match("^%s*<"), "could not decode " .. path)
	return xml
end

function lab.load(path, name)
	lab.boot()
	loadBuildFromXML(lab.loadXML(path), name or "lab")
	lab.frames(3)
	-- PoB swallows errors raised during OnFrame into launch.promptMsg; the only visible symptom is
	-- a nil calcsTab.miscCalculator later (GOTCHAS #37). Fail loudly instead.
	if launch and launch.promptMsg then error("PoB raised an error while loading the build:\n" .. tostring(launch.promptMsg)) end
	return build
end

---------------------------------------------------------------- config
local varList
local function configVars()
	if not varList then
		varList = {}
		for _, v in ipairs(require("Modules.ConfigOptions")) do if v.var then varList[v.var] = v end end
	end
	return varList
end

function lab.isConfigVar(var) return configVars()[var] ~= nil end

-- Validates a list choice and returns PoB's exact value. Multi-line options can be named by their first line.
local function checkListValue(var, val)
	local vd = configVars()[var]
	if not (vd and vd.type == "list") then return val end
	for _, o in ipairs(vd.list) do if o.val == val then return val end end
	for _, o in ipairs(vd.list) do
		if type(o.val) == "string" and o.val:match("^[^\n]*") == val then return o.val end
	end
	error(string.format("config %s: %q is not a valid choice", var, tostring(val)))
end

-- Snapshot of the build's own config (for "as exported" numbers and the toggle sweep)
function lab.exportedConfig()
	local t = {}
	for k, v in pairs(build.configTab.input) do t[k] = v end
	return t
end

-- Quest rewards are nodes on the passive tree since PoB 0.27 (GOTCHAS #100), not config inputs. They cost no
-- point and hang off nothing, so tools that count or move passive points must skip them: lab.isQuest(node).
function lab.isQuest(n) return n.isQuestReward == true end

-- Take exactly the rewards configs/standard.json lists ("take": true, false, or the choice by name or stat text),
-- after the profile's own "quests": { "<node name>": { "value": ..., "why": ... } }. A profile with
-- "quests": "from code" keeps what the character's code has (codes made by PoB 0.27+ carry the real rewards).
function lab.applyQuests(profile, std)
	std = std or lab.readJSON(lab.ROOT .. "/configs/standard.json")
	local own = profile and profile.quests or {}
	if own == "from code" then return end
	local spec, seen = build.spec, {}
	local mode = spec.allocMode
	spec.allocMode = 0
	for id, n in pairs(spec.nodes) do
		if lab.isQuest(n) then
			-- the tree's own node: spec nodes take the chosen option's name
			local name = spec.tree.nodes[id].dn
			local q = assert(std.quests[name], "quest reward missing from configs/standard.json: " .. tostring(name))
			seen[name] = true
			local want = q.take
			if own[name] ~= nil then
				assert(own[name].why and own[name].why ~= "", "profile quest " .. name .. " needs a 'why'")
				want = own[name].value
				if want == true then want = q.take or true end
			end
			if want and not n.alloc then spec:AllocNode(n)
			elseif not want and n.alloc then spec:DeallocNode(n) end
			if want and spec.tree.nodes[id].isMultipleChoiceVariant then
				local effect
				for _, o in ipairs(spec.tree.nodes[id].options) do
					if o.dn == want or (o.sd and o.sd[1] == want) then effect = effect or o.effectId end
				end
				assert(effect, string.format("quest %s: %q is not a choice", name, tostring(want)))
				spec:SwitchVariantNode(id, effect)
			end
			assert((n.alloc or false) == (want and true or false), "could not set quest reward " .. name)
		end
	end
	spec.allocMode = mode
	for name in pairs(own) do assert(seen[name], "unknown quest reward in profile: " .. name) end
	spec:BuildAllDependsAndPaths()
end

-- Config checkboxes this build's gems, items or tree react to that are off. A new PoB version can split a
-- condition into its own box (0.27: Blazing Critical), which silently lowers the numbers (GOTCHAS #101).
function lab.untickedConditions()
	local used, out = build.calcsTab.mainEnv.conditionsUsed or {}, {}
	for var, vd in pairs(configVars()) do
		if vd.type == "check" and type(vd.ifCond) == "string" and used[vd.ifCond] and not build.configTab.input[var] then
			out[#out + 1] = var
		end
	end
	table.sort(out)
	return out
end

function lab.dropFight()
	lab.fightSig = nil
	if package.loaded.fight then package.loaded.fight.reset() end
end

-- Apply the standard config (configs/standard.json) then the build profile's justified overrides.
-- Returns a list of {var, value, why} that were set on top of PoB defaults.
function lab.applyStandardConfig(profile, standardPath)
	local std = lab.readJSON(standardPath or (lab.ROOT .. "/configs/standard.json"))
	local input = build.configTab.input
	local applied = {}
	-- 1. reset every config input exactly as a fresh PoB config set does (wipes the exporter's
	--    fight assumptions). Do NOT copy configTab.defaultState: it holds 0 for numeric inputs that
	--    are normally unset, and an explicit 0 (e.g. enemy attack speed) makes EHP come out NaN.
	for k in pairs(input) do input[k] = nil end
	for var, vd in pairs(configVars()) do
		if vd.defaultIndex then input[var] = vd.list[vd.defaultIndex].val
		elseif vd.defaultState ~= nil then input[var] = vd.defaultState end
	end
	-- 2. quest rewards: tree nodes since PoB 0.27 (GOTCHAS #100)
	lab.applyQuests(profile, std)
	-- 3. standard fight settings, then the build's own justified toggles
	local function set(var, val, why)
		assert(configVars()[var], "unknown config var " .. var)
		val = checkListValue(var, val)
		input[var] = val
		applied[#applied + 1] = { var = var, value = val, why = why }
	end
	for var, e in pairs(std.set or {}) do set(var, e.value, "standard: " .. (e.why or "")) end
	for var, e in pairs((profile and profile.config) or {}) do
		assert(e.why and e.why ~= "", "profile config " .. var .. " needs a 'why'")
		set(var, e.value, e.why)
	end
	table.sort(applied, function(a, b) return a.var < b.var end)
	lab.dropFight() -- a fight simulated under another config is not this one (GOTCHAS #109)
	build.configTab:BuildModList()
	lab.frames(3)
	return applied
end

function lab.restoreConfig(saved)
	local input = build.configTab.input
	for k in pairs(input) do input[k] = nil end
	for k, v in pairs(saved) do input[k] = v end
	lab.dropFight()
	build.configTab:BuildModList()
	lab.frames(3)
end

---------------------------------------------------------------- profile + mechanics
-- A profile (builds/<slug>/profile.json) says which skills to score and which fight
-- assumptions this build can justify. See README "Build profiles".
function lab.loadProfile(path)
	local p = (path and path ~= "") and lab.readJSON(path) or {}
	p.config = p.config or {}
	p.skills = p.skills or {}
	p.defense = p.defense or {}
	p.mechanics = p.mechanics or {}
	return p
end

-- Leveling view of a profile: the act boss a level-N character meets, with that act's resistance penalty and only
-- the quest rewards of finished acts. Fills in only what the profile doesn't set itself. Area levels per act are
-- PoB's (Data/WorldAreas.lua, 1.0); a reward counts once its act is done, so a real character can be slightly ahead.
lab.ACT_END = { 15, 32, 45, 53, 60, 64 }
function lab.actAt(level)
	for act, last in ipairs(lab.ACT_END) do if level <= last then return act end end
	return 7
end
function lab.stageView(profile, level)
	local act = lab.actAt(level)
	local function default(var, value, why) profile.config[var] = profile.config[var] or { value = value, why = why } end
	if act <= 6 then
		default("enemyIsBoss", "Boss", "campaign act boss")
		default("resistancePenalty", -10 * (act - 1), "PoB's penalty for act " .. act)
	end
	default("enemyLevel", math.min(level + 2, 82), "a boss two levels above the character")
	if type(profile.quests) ~= "string" then
		profile.quests = profile.quests or {}
		for name, q in pairs(lab.readJSON(lab.ROOT .. "/configs/standard.json").quests) do
			local a = tonumber((q.from or ""):match("^Act (%d)"))
			if a and a >= act and q.take and profile.quests[name] == nil then
				profile.quests[name] = { value = false, why = "act " .. a .. " is not finished at level " .. level }
			end
		end
	end
	return act
end

-- Channel-and-release skills that PoB shows as "average damage per release" (showAverage). The lab sets the
-- gem's own stage count (PoB's "Stages" box, 1 by default) and scores
-- DPS = hit per release / (channel time + end animation) + sustained DoT (GOTCHAS #39, #102).
lab.RELEASE = {
	Flameblast = { maxStages = 10, endAnim = 0.6 },
}

-- Extra raw mods added after every configTab:BuildModList (so sweeps and rebuilds keep them).
LAB_EXTRAMODS = LAB_EXTRAMODS or {}
local function hookBuildModList()
	local ct = build.configTab
	if ct._labHooked then return end
	local orig = ct.BuildModList
	ct.BuildModList = function(self, ...)
		local r = orig(self, ...)
		for _, m in ipairs(LAB_EXTRAMODS) do
			if m.enemy then self.enemyModList:NewMod(m.name, m.type, m.value, "Lab")
			elseif m.tag then self.modList:NewMod(m.name, m.type, m.value, "Lab", m.tag)
			else self.modList:NewMod(m.name, m.type, m.value, "Lab") end
		end
		return r
	end
	ct._labHooked = true
end

-- Applies globals the patched PoB reads (see patches/) and drain models.
function lab.applyMechanics(profile)
	LAB_NOCDCAP = profile.mechanics.noCooldownCap and true or nil
	hookBuildModList()
	LAB_EXTRAMODS = {}
	lab.releaseModel = nil
	-- Shotgun skills (crossbow pellet skills): PoB 0.25 counts one pellet per shot (GOTCHAS #63).
	-- profile.mechanics.pellets = { ["Incendiary Shot"] = 3 } -> pellets that hit one target per shot.
	lab.pelletModel = nil
	for name, n in pairs(profile.mechanics.pellets or {}) do
		lab.pelletModel = lab.pelletModel or {}
		lab.pelletModel[name] = tonumber(n)
		-- PoB's own "more DPS" multiplier for that skill: hits x N, and ignite/ailment stacks x N before the
		-- one-ignite cap (CalcOffence ailmentStacks uses output.DpsMultiplier), as its Shrapnel Ballista overlap does.
		LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = { name = "DPS", type = "MORE", value = (tonumber(n) - 1) * 100,
			tag = { type = "SkillName", skillName = name } }
		lab.log(string.format("pellet model: %s, %s pellets hit per shot", name, tostring(n)))
	end
	for _, name in ipairs(profile.skills or {}) do
		local r = lab.RELEASE[name]
		if r then
			local stages = profile.mechanics.releaseStages or r.maxStages
			for _, sg in ipairs(build.skillsTab.socketGroupList) do
				local gem = sg.gemList[1]
				if gem and gem.nameSpec == name then gem.skillStageCount = stages gem.skillStageCountCalcs = stages end
			end
			-- one release lands per cycle, so about one ignite per ignite duration: PoB otherwise counts
			-- per-stage "hits" (~16 per duration) and takes the strongest roll, crits included (GOTCHAS #39)
			LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = { name = "Multiplier:IgniteStacks", type = "BASE", value = 1, enemy = true }
			-- the release happens while channelling, after the whole channel (Burgeon etc. read these)
			LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = { name = "Condition:Channelling", type = "FLAG", value = true }
			lab.releaseModel = lab.releaseModel or {}
			lab.releaseModel[name] = { stages = stages, endAnim = r.endAnim }
			lab.log(string.format("release model: %s at %d stages (+%.2fs end animation)", name, stages, r.endAnim))
		end
	end
	build.configTab:BuildModList() lab.frames(2)
	if lab.releaseModel then
		-- second pass: channelling time = the channel time PoB computes for the first scored release skill
		local g = lab.findGroups(profile.skills)[1]
		local o = build.calcsTab:GetMiscCalculator()({ mainSocketGroup = g.group }, false, nil, true)
		if o.ChannelTime then
			lab.releaseModel.time = { name = "Multiplier:ChannellingTime", type = "BASE", value = o.ChannelTime }
			LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = lab.releaseModel.time
			lab.log(string.format("release model: channelling time %.2fs", o.ChannelTime))
			build.configTab:BuildModList() lab.frames(2)
		end
	end
end

-- Rage-channel skills (profile.mechanics.rage == "channel", e.g. Flame Breath): uptime and Rage come from
-- the fight simulator (lua/fight.lua), which plays the profile's fight bar (profile.fight.skills) with PoB's
-- numbers and picks the best rotation. It replaced a hand-written formula in 2026-12 (GOTCHAS #84, #85).
-- The bar is described once and reused while its gems and max Rage stay the same.
local fightUp, fightRage
local function fightModel(profile, Rmax)
	local F = require("fight")
	local names = (profile.fight and profile.fight.skills) or profile.skills
	local sig = { tostring(Rmax) }
	local want = {}
	for _, n in ipairs(names) do want[n] = true end
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false and g.gemList[1] and (want[g.gemList[1].nameSpec] or want[g.label or ""]) then
			for _, gem in ipairs(g.gemList) do
				if gem.enabled ~= false then sig[#sig + 1] = gem.nameSpec .. "@" .. tostring(gem.level) .. "/" .. tostring(gem.quality) end
			end
		end
	end
	sig = table.concat(sig, ",")
	if sig ~= lab.fightSig then
		fightUp, fightRage = F.channelModel(profile, true)
		lab.fightSig = sig
	end
	return fightUp, fightRage
end

-- A tree node that can't be allocated yet: it has an unlockConstraint (Oracle-only nodes need The Unseen Path,
-- the 3rd trial) whose unlocking node isn't allocated in the current tree (GOTCHAS #45, #53, #87).
function lab.lockedNow(n)
	if not (n and n.unlockConstraint) then return false end
	for _, id in ipairs(n.unlockConstraint.nodes or {}) do
		local u = build.spec.nodes[id]
		if u and u.alloc then return false end
	end
	return true
end

---------------------------------------------------------------- skills + numbers
-- Resolve skill names (first gem nameSpec or group label) to socket group indices.
function lab.findGroups(names)
	local out = {}
	for _, want in ipairs(names) do
		local found
		for i, g in ipairs(build.skillsTab.socketGroupList) do
			local first = g.gemList[1] and g.gemList[1].nameSpec
			if g.enabled ~= false and (first == want or g.label == want) then found = i break end
		end
		assert(found, "skill group not found: " .. want .. " (use the first gem's name or the group label)")
		out[#out + 1] = { name = want, group = found }
	end
	return out
end

function lab.groupNames()
	local t = {}
	for i, g in ipairs(build.skillsTab.socketGroupList) do
		t[#t + 1] = { group = i, label = g.label, enabled = g.enabled ~= false, first = g.gemList[1] and g.gemList[1].nameSpec }
	end
	return t
end

-- Player DPS; falls back to the minion's DPS for minion/command skills (GOTCHAS #38), and uses the
-- release-cycle model for channel-and-release skills (GOTCHAS #39).
local function dpsOf(o, skillName)
	local rm = lab.releaseModel and skillName and lab.releaseModel[skillName]
	if rm and o.AverageHit and o.ChannelTime then
		local cycle = o.ChannelTime + rm.endAnim
		local dot = o.TotalDotDPS or 0
		-- Ignite roll/crit selection is fixed by the IgniteStacks override in applyMechanics; here only
		-- scale Ignite by its uptime if it does not last the whole cycle (GOTCHAS #39).
		local ig = o.IgniteDPS or 0
		if ig > 0 then dot = dot - ig + ig * math.min(1, (o.IgniteDuration or cycle) / cycle) end
		return o.AverageHit / cycle + dot
	end
	local d = (o.CombinedDPS and o.CombinedDPS > 0) and o.CombinedDPS or (o.TotalDPS or 0)
	if d <= 0 and o.Minion then d = o.Minion.CombinedDPS or o.Minion.TotalDPS or 0 end
	return d
end
lab.dpsOf = dpsOf

local DMG = { "Physical", "Fire", "Cold", "Lightning", "Chaos" }
function lab.defense(o)
	local mh, minHit = {}, math.huge
	for _, t in ipairs(DMG) do mh[t] = o[t .. "MaximumHitTaken"] or 0 minHit = math.min(minHit, mh[t]) end
	return {
		life = o.Life or 0, es = o.EnergyShield or 0, armour = o.Armour or 0, evasion = o.Evasion or 0,
		ehp = o.TotalEHP or 0, minMaxHit = minHit, maxHit = mh,
		res = { fire = o.FireResist, cold = o.ColdResist, lightning = o.LightningResist, chaos = o.ChaosResist },
		block = o.EffectiveBlockChance or 0, spellBlock = o.EffectiveSpellBlockChance or 0,
		spiritUnreserved = o.SpiritUnreserved or 0,
	}
end

-- Defense number D used in the score. Default "blend" = sqrt(TotalEHP * smallest max hit),
-- so the optimizer cannot trade away one-shot protection or layered mitigation for damage.
function lab.defenseValue(d, metric)
	metric = metric or "blend"
	if metric == "ehp" then return d.ehp
	elseif metric == "maxhit" then return d.minMaxHit
	elseif metric == "lifees" then return d.life + d.es
	else return math.sqrt(math.max(d.ehp, 1) * math.max(d.minMaxHit, 1)) end
end

-- Evaluator bound to the current build state. Returns fn(override) -> result table.
-- result = { skills = {name=dps}, dps = geomean, defense = {...}, D, uptime, score, out = last output }
function lab.evaluator(profile)
	local groups = lab.findGroups(profile.skills)
	local metric = profile.defense.metric or "blend"
	local weight = profile.defense.weight or 0.5
	return function(override)
		-- fetch each call: PoB rebuilds the calculator whenever the build changes
		local calc = build.calcsTab:GetMiscCalculator()
		override = override or {}
		local logsum, out, skills = 0, nil, {}
		for i, g in ipairs(groups) do
			local ov = {}
			for k, v in pairs(override) do ov[k] = v end
			ov.mainSocketGroup = g.group
			-- EHP only needs computing once (it does not depend on the main skill)
			out = calc(ov, false, nil, i > 1)
			-- a swapped item, node or support can change the channel time; PoB counts whole seconds of it (Burgeon)
			local ct = lab.releaseModel and lab.releaseModel.time
			if ct and lab.RELEASE[g.name] and out.ChannelTime and math.floor(out.ChannelTime) ~= math.floor(ct.value) then
				ct.value = out.ChannelTime
				build.configTab:BuildModList()
				calc = build.calcsTab:GetMiscCalculator()
				out = calc(ov, false, nil, i > 1)
			end
			if i == 1 then skills._def = lab.defense(out) skills._out = out end
			skills[g.name] = dpsOf(out, g.name)
			logsum = logsum + math.log(math.max(skills[g.name], 1))
		end
		local first = skills._out
		local d = skills._def
		skills._out, skills._def = nil, nil
		local dps = math.exp(logsum / #groups)
		local uptime = profile.uptime or 1
		if profile.mechanics.rage == "channel" then
			uptime = uptime * fightModel(profile, first.MaximumRage or 0)
		end
		local D = lab.defenseValue(d, metric)
		return {
			skills = skills, dps = dps, defense = d, D = D, uptime = uptime,
			score = dps * uptime * D ^ weight, out = first,
			attrDeficit = lab.attrDeficit(first),
		}
	end
end

-- Set the Rage config input to the simulator's average Rage while channelling (profile.mechanics.rage == "channel")
function lab.applyRage(profile)
	if profile.mechanics.rage ~= "channel" then return end
	local _, rage = fightModel(profile, build.calcsTab.mainOutput.MaximumRage or 0)
	build.configTab.input.multiplierRage = math.floor(rage + 0.5)
	build.configTab:BuildModList() lab.frames(2)
end

-- What comes back without a flask while the skill is used: regeneration (negative when a buff drains), leech and
-- on-hit gain, minus the skill's own cost. gem = the skill's gem instance (for channels charged once per use).
function lab.sustain(o, gem)
	local function n(k) return tonumber(o[k]) or 0 end
	-- a channel that charges its mana once per use (Flame Breath): PoB multiplies that cost by the hit rate (GOTCHAS #107)
	local manaCost = n("ManaPerSecondCost")
	local ge = gem and gem.gemData and gem.gemData.grantedEffect
	local c1 = ge and ge.levels and ge.levels[1] and ge.levels[1].cost
	if c1 and c1.Mana and not c1.ManaPerMinute and ge.skillTypes[SkillType.Channel] then
		manaCost = n("ManaCost") / math.max(n("Cooldown"), 1)
	end
	local s = {
		life = n("Life"), lifePool = n("LifeUnreserved"), lifeCost = n("LifePerSecondCost"),
		lifeIn = (o.NetLifeRegen and n("NetLifeRegen") or n("LifeRegenRecovery")) + n("LifeLeechGainRate"),
		mana = n("ManaUnreserved"), manaCost = manaCost,
		manaIn = (o.NetManaRegen and n("NetManaRegen") or n("ManaRegenRecovery")) + n("ManaLeechGainRate"),
	}
	local lifeNet, manaNet = s.lifeIn - s.lifeCost, s.manaIn - s.manaCost
	s.lifeNet = lifeNet
	s.lifeNetPct = s.life > 0 and lifeNet / s.life * 100 or 0
	s.manaSeconds = manaNet < 0 and s.mana / -manaNet or nil -- nil: never runs out
	s.lifeSeconds = lifeNet < 0 and s.lifePool / -lifeNet or nil
	return s
end

function lab.attrDeficit(o)
	local d = 0
	for _, a in ipairs({ "Str", "Dex", "Int" }) do d = d + math.max(0, (o["Req" .. a] or 0) - (o[a] or 0)) end
	return d
end

---------------------------------------------------------------- versions / provenance
function lab.versions()
	local v = {}
	for line in lab.read(lab.ROOT .. "/versions.lock"):gmatch("[^\n]+") do
		local k, val = line:match("^([A-Z0-9_]+)=(.*)$")
		if k then v[k] = val end
	end
	local p = io.popen("git -C " .. lab.ROOT .. " rev-parse --short HEAD 2>/dev/null")
	v.LAB_COMMIT = (p:read("*l") or "uncommitted") p:close()
	return v
end

function lab.summaryLine(r)
	local parts = {}
	for k, v in pairs(r.skills) do parts[#parts + 1] = string.format("%s=%.0f", k, v) end
	table.sort(parts)
	return string.format("%s | EHP=%.0f minMaxHit=%.0f life=%d es=%d | D=%.0f uptime=%.3f | score=%.4g",
		table.concat(parts, " "), r.defense.ehp, r.defense.minMaxHit, r.defense.life, r.defense.es, r.D, r.uptime, r.score)
end

return lab
