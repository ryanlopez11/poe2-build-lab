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
	-- 2. quest rewards: checkboxes on, choice rewards set to an explicit option
	for var, vd in pairs(configVars()) do
		if var:match("^quest") then
			if vd.type == "check" then input[var] = true
			elseif vd.type == "list" then
				local choice = (profile and profile.questChoices and profile.questChoices[var]) or std.questChoices[var]
				if choice then input[var] = checkListValue(var, choice)
				else lab.log("WARN no quest choice for " .. var) end
			end
		end
	end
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
	build.configTab:BuildModList()
	lab.frames(3)
	return applied
end

function lab.restoreConfig(saved)
	local input = build.configTab.input
	for k in pairs(input) do input[k] = nil end
	for k, v in pairs(saved) do input[k] = v end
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

-- Channel-and-release skills that PoB shows as "average damage per release" (showAverage) and whose
-- stage count PoB 0.25 has no config input for (GOTCHAS #39). The lab injects the stage multiplier and
-- scores DPS = hit per release / (channel time + end animation) + sustained DoT.
lab.RELEASE = {
	Flameblast = { stageVar = "Multiplier:FlameblastStage", maxStages = 10, endAnim = 0.6 },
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
			LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = { name = r.stageVar, type = "BASE", value = stages }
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
			LAB_EXTRAMODS[#LAB_EXTRAMODS + 1] = { name = "Multiplier:ChannellingTime", type = "BASE", value = o.ChannelTime }
			lab.log(string.format("release model: channelling time %.2fs", o.ChannelTime))
			build.configTab:BuildModList() lab.frames(2)
		end
	end
end

-- Rage drained while channelling: average Rage over a cycle and the share of time spent channelling.
-- Channel: T = 5 + (r - spend)/3 s from a start of r Rage (poe2db: 4 s free + 1 s from 20% quality, then 3 Rage/s while
-- Empowered; the skill cannot gain Rage while channelling). Rageforged spends Rage when the channel starts (I: 10; II: 10
-- with a 30% skip, so 7 on average) (GOTCHAS #82; Ryan timed 7 s / 11 s Empowered at 30 Rage with Rageforged I).
-- The 6 s cooldown starts when the channel STARTS (Ryan in game, 2026-12-16; GOTCHAS #84), so after a channel of 6 s or
-- more Flame Breath is ready at once and the limit is refilling Rage: D = max(6 - T, r / gain) seconds between channels,
-- gain = Rage per second outside the channel (lab.rageGain). The start Rage r (spend..R) that gives the most damage
-- (uptime x (1 + avg Rage %)) is used: with slow gain it can pay to breathe again before Rage is full.
-- These constants came from the Flame Breath Oracle work; check them for any new build that uses it.
function lab.rageModel(R, spend, gain)
	spend = spend or 0
	gain = gain or 5
	local best
	for r = math.min(spend, R), R do
		local x = math.max(0, r - spend)
		local T = 5 + x / 3
		local avg = (5 * x + (x / 3) * (x / 2)) / T
		local D = math.max(6 - T, gain > 0 and r / gain or (r > 0 and math.huge or 0))
		local up = T / (T + D)
		local v = up * (1 + avg / 100)
		if not best or v > best.v then best = { v = v, avg = avg, up = up, r = r, T = T, D = D } end
	end
	return best.avg, best.up, best
end

-- Rage per second outside the channel: Rage regeneration (Eternal Rage) plus the fastest melee skill carrying a
-- Rage support (Rage I: 3 per hit, Rage II/III: 5 per hit) times its attack rate (every attack assumed to hit).
function lab.rageGain()
	local o = build.calcsTab.mainOutput
	local gain = o.RageRegenRecovery or 0
	local per = { ["Rage I"] = 3, ["Rage II"] = 5, ["Rage III"] = 5 }
	local best = 0
	for i, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false and g.gemList[1] then
			local n = 0
			for _, gem in ipairs(g.gemList) do if gem.enabled ~= false and per[gem.nameSpec] then n = per[gem.nameSpec] end end
			if n > 0 then
				local out = build.calcsTab:GetMiscCalculator()({ mainSocketGroup = i }, false, nil, false)
				best = math.max(best, n * (out.Speed or 0))
			end
		end
	end
	return gain + best
end

-- Rage a channelled Flame Breath group spends up front from Rageforged (0 if none).
function lab.rageSpend()
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false and g.gemList[1] and g.gemList[1].nameSpec == "Flame Breath" then
			for _, gem in ipairs(g.gemList) do
				if gem.enabled ~= false and gem.nameSpec == "Rageforged II" then return 7 end
				if gem.enabled ~= false and gem.nameSpec == "Rageforged I" then return 10 end
			end
		end
	end
	return 0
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
			local _, up = lab.rageModel(first.MaximumRage or 30, lab.rageSpend(), lab.rageGain())
			uptime = uptime * up
		end
		local D = lab.defenseValue(d, metric)
		return {
			skills = skills, dps = dps, defense = d, D = D, uptime = uptime,
			score = dps * uptime * D ^ weight, out = first,
			attrDeficit = lab.attrDeficit(first),
		}
	end
end

-- Set the Rage config input to the channel-cycle average (profile.mechanics.rage == "channel")
function lab.applyRage(profile)
	if profile.mechanics.rage ~= "channel" then return end
	local R = build.calcsTab.mainOutput.MaximumRage or 30
	build.configTab.input.multiplierRage = math.floor(lab.rageModel(R, lab.rageSpend(), lab.rageGain()) + 0.5)
	build.configTab:BuildModList() lab.frames(2)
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
