-- fight.lua: boss-fight simulator. Plays a fight out in small time steps with every skill on the bar,
-- using each skill's own numbers from Path of Building (cooldown, use time, Rage cost and gain, damage
-- at each Rage level), and searches rotations for the most total damage.
--
-- Why: hand-written uptime formulas only count the effects someone thought of. The old Rage formula
-- missed Ferocious Roar's 40 Rage and put Flame Breath's cooldown after the channel (GOTCHAS #84, #85).
-- Here every skill in the profile takes part, and the search finds the rotation.
--
-- What comes from PoB / game data (per skill): DPS at 0 and at max Rage, cooldown and stored uses,
-- use time (attack time or warcry cast time), Rage per melee hit (Rage supports), Rage on use
-- (warcries: per enemy Power, boss = 20), channel Rage cost, free channel time, minimum channel time,
-- Empowered Rage cost change, Rageforged spend and skip chance, "cannot gain Rage during use",
-- max Rage, Rage regeneration, inherent Rage loss and its delay.
--
-- Rules the data can't settle are ASSUMPTIONS (F.ASSUMPTIONS): each has a default, a profile override
-- (profile.fight.assume) and the in-game test that settles it. Guides must list the open ones.
local lab = require("lab")
local F = {}
F._calcCache = {}

-- Rules not in the data. status: "in game" (Ryan tested), "source" (written down somewhere), "not checked".
F.ASSUMPTIONS = {
	cooldownStartsOnUse = { value = true, status = "in game",
		text = "A cooldown starts when the skill is used, not when a channel ends",
		test = "Channel for longer than the cooldown, stop, press again at once: it should fire" },
	channelBlocksOtherSkills = { value = true, status = "not checked",
		text = "While channelling you can't use other skills (no Roar or Rend mid-breath)",
		test = "Hold the channel and press another skill: does the channel end?" },
	inherentLossDuringChannel = { value = false, status = "not checked",
		text = "The 10 Rage/s inherent loss does not apply while a Rage-costing channel is draining Rage",
		test = "Time a channel with Rage regeneration off: length should be free time + Rage / cost" },
	warcryUsesBossPower = { value = true, status = "in game",
		text = "A boss counts as 20 enemy Power for warcries (Ferocious Roar fills Rage)",
		test = "Roar next to a boss with 0 Rage: Rage should jump to full" },
	empowered = { value = true, status = "not checked",
		text = "Flame Breath is Empowered (a Power Charge is up) for every channel",
		test = "Watch Power Charges before each breath" },
	attackRageforgedSpend = { value = false, status = "not checked",
		text = "Rageforged's Rage spend is not simulated on a mana channel played as attacks (Cyclone); Rage is assumed to stay near max from Rage on hit",
		test = "Spin on a boss for 10 s with Rageforged and Rage I: the Rage bar should stay near full" },
	everyAttackHits = { value = true, status = "not checked",
		text = "Every attack hits the boss (Rage on hit counts every use)",
		test = "Rend a boss for 3 s and count Rage gained" },
}

---------------------------------------------------------------- reading gem stats
-- All stats of one gem at its level and quality: flags = 1, level values, constant stats, quality stats.
local function gemStats(gem, t)
	local ge = gem.gemData and gem.gemData.grantedEffect
	if not ge then return t end
	for _, ss in ipairs(ge.statSets or {}) do
		local lv = ss.levels and (ss.levels[gem.level] or ss.levels[1]) or {}
		for k, s in ipairs(ss.stats or {}) do t[s] = (t[s] or 0) + (lv[k] or 1) end
		for _, c in ipairs(ss.constantStats or {}) do t[c[1]] = (t[c[1]] or 0) + (c[2] or 1) end
	end
	for _, q in ipairs(ge.qualityStats or {}) do t[q[1]] = (t[q[1]] or 0) + (q[2] or 0) * (gem.quality or 0) end
	return t
end

-- Merged stats of a socket group (active gem + enabled supports).
function F.groupStats(g)
	local t = {}
	for _, gem in ipairs(g.gemList) do if gem.enabled ~= false then gemStats(gem, t) end end
	return t
end

local function activeGem(g) return g.gemList[1] and g.gemList[1].gemData and g.gemList[1] end
local function skillTypes(g)
	local ge = activeGem(g) and g.gemList[1].gemData.grantedEffect
	return ge and ge.skillTypes or {}
end

---------------------------------------------------------------- describing the bar
local function setRage(r)
	build.configTab.input.multiplierRage = r
	build.configTab:BuildModList() lab.frames(1)
end

-- One record per skill in `names` (default: profile.fight.skills, else profile.skills).
-- Calls PoB twice per skill (at 0 and max Rage). Restores the Rage config afterwards.
function F.describe(profile, names)
	names = names or (profile.fight and profile.fight.skills) or profile.skills
	local assume = F.assumptions(profile)
	local calc = build.calcsTab:GetMiscCalculator()
	local base = calc({}, false, nil, false)
	local Rmax = base.MaximumRage or 0
	local old = build.configTab.input.multiplierRage
	local out = { Rmax = Rmax, regen = base.RageRegenRecovery or 0, loss = base.InherentRageLoss or 10,
		lossDelay = base.InherentRageLossDelay or 2, skills = {} }
	-- skills the build doesn't have are skipped (a profile can list Ferocious Roar for every stage)
	local have = {}
	for _, g in ipairs(build.skillsTab.socketGroupList) do
		if g.enabled ~= false and g.gemList[1] then have[g.gemList[1].nameSpec] = true if g.label then have[g.label] = true end end
	end
	local present = {}
	for _, n in ipairs(names) do if have[n] then present[#present + 1] = n else lab.log("fight: no skill group '" .. n .. "', skipped") end end
	local groups = lab.findGroups(present)
	-- PoB numbers per skill, cached by the skill's own gems and max Rage: changing one skill's supports
	-- (stagesupports) only recalculates that skill
	local at, todo = {}, {}
	for _, x in ipairs(groups) do
		local sig = { tostring(Rmax), tostring(base.RageRegenRecovery) }
		for _, gem in ipairs(build.skillsTab.socketGroupList[x.group].gemList) do
			if gem.enabled ~= false then sig[#sig + 1] = gem.nameSpec .. "@" .. tostring(gem.level) .. "/" .. tostring(gem.quality) end
		end
		x.sig = table.concat(sig, ",")
		if F._calcCache[x.sig] then at[x.name] = F._calcCache[x.sig] else todo[#todo + 1] = x end
	end
	if #todo > 0 then
		for _, R in ipairs({ 0, Rmax }) do
			setRage(R)
			calc = build.calcsTab:GetMiscCalculator()
			for _, x in ipairs(todo) do
				local o = calc({ mainSocketGroup = x.group }, false, nil, false)
				at[x.name] = at[x.name] or {}
				at[x.name][R] = { dps = lab.dpsOf(o, x.name), Cooldown = o.Cooldown, StoredUses = o.StoredUses,
					WarcryCastTime = o.WarcryCastTime, Speed = o.Speed, HitChance = o.HitChance, WarcryPower = o.WarcryPower }
			end
		end
		setRage(old)
		for _, x in ipairs(todo) do F._calcCache[x.sig] = at[x.name] end
	end
	for _, x in ipairs(groups) do
		local g = build.skillsTab.socketGroupList[x.group]
		local st = F.groupStats(g)
		local ty = skillTypes(g)
		local o0, o1 = at[x.name][0], at[x.name][Rmax]
		local gem = g.gemList[1]
		-- item-granted skills (a Talisman's Rend) carry no gemData until PoB has processed the item's group
		local ge = gem.gemData and gem.gemData.grantedEffect
		local lv = ge and ge.levels[gem.level] or {}
		-- a "channel" here is a Rage-costing channel (Flame Breath); other channelled skills (Oil Barrage)
		-- are treated as attacks at PoB's use rate
		local rageCostPM = lv.cost and lv.cost.RagePerMinute or 0
		local channel = (ty[SkillType.Channel] and rageCostPM > 0) and true or false
		local warcry = ty[SkillType.Warcry] and true or false
		local s = {
			name = x.name, group = x.group, channel = channel, warcry = warcry,
			dps0 = o0.dps, dps1 = o1.dps,
			cooldown = (o0.Cooldown and o0.Cooldown > 0) and o0.Cooldown or nil,
			uses = o0.StoredUses or 1,
			useTime = warcry and (o0.WarcryCastTime or 0.8) or ((not channel and (o0.Speed or 0) > 0) and 1 / o0.Speed or 0.5),
			ragePerHit = st.gain_x_rage_on_melee_hit or 0,
			hitRate = (o0.HitChance or 100) / 100,
			rageOnUse = assume.warcryUsesBossPower and
				((st.bear_warcry_gain_X_centirage_per_enemy_power or 0) / 100 + (st.warcry_grant_X_rage_per_5_power or 0) / 5)
				* (o0.WarcryPower or 20) or 0,
		}
		if not assume.everyAttackHits then s.hitRate = s.hitRate * 0.9 end
		if channel then
			local cost = rageCostPM / 60
			if assume.empowered then cost = cost * (1 + (st.wyvern_devour_empowered_flame_breath_rage_consumption_ or
				st["wyvern_devour_empowered_flame_breath_rage_consumption_+%"] or 0) / 100) end
			s.rageCost = cost
			s.freeTime = (st.channelled_skill_suppress_ongoing_rage_cost_for_first_X_ms or 0) / 1000
			s.minChannel = (st.base_minimum_channel_time_ms or 0) / 1000
			s.noRageDuring = (st.skill_cannot_gain_rage_during_use or 0) > 0
			s.spend = (st.support_rageforged_consumes_X_rage_to_enrage_skill_use or 0) * (1 - (st.rage_skip_consume_chance_ or
				st["rage_skip_consume_chance_%"] or 0) / 100)
		end
		out.skills[#out.skills + 1] = s
	end
	return out
end

function F.assumptions(profile)
	local a = {}
	for k, v in pairs(F.ASSUMPTIONS) do a[k] = v.value end
	for k, v in pairs((profile.fight and profile.fight.assume) or {}) do a[k] = v end
	return a
end

---------------------------------------------------------------- the simulation
-- policy = { channel = name|nil, start = Rage to start channelling at, builders = { names in priority },
--            filler = name|nil (attack used whenever nothing else is ready) }
-- Returns total damage, per-skill damage and time, channel uptime and average Rage while channelling.
local DT = 0.05
function F.simulate(desc, policy, seconds, assume)
	seconds = seconds or 60
	assume = assume or {}
	local by = {}
	for _, s in ipairs(desc.skills) do by[s.name] = s end
	local cd, charges = {}, {}
	for _, s in ipairs(desc.skills) do cd[s.name] = 0 charges[s.name] = s.uses end
	local rage, lastGain, t = 0, -1e9, 0
	local busy, act = 0, nil                    -- current action ends at `busy`
	local chan = nil                            -- { s, elapsed }
	local dmg, time, rageSum = {}, {}, {}
	local chanTime, chanRage, events = 0, 0, {}
	local function gain(x) if x > 0 then rage = math.min(desc.Rmax, rage + x) lastGain = t end end
	local function ready(s) return charges[s.name] > 0 end
	local function use(s)
		if s.cooldown then
			charges[s.name] = charges[s.name] - 1
			if cd[s.name] <= 0 then cd[s.name] = s.cooldown end
		end
	end
	local function dps(s) return s.dps0 + (s.dps1 - s.dps0) * (desc.Rmax > 0 and rage / desc.Rmax or 0) end
	local function log(fmt, ...) if #events < 40 then events[#events + 1] = string.format("%5.1fs " .. fmt, t, ...) end end

	while t < seconds do
		-- cooldowns tick (stored uses refill one at a time)
		for _, s in ipairs(desc.skills) do
			if s.cooldown and charges[s.name] < s.uses then
				cd[s.name] = cd[s.name] - DT
				if cd[s.name] <= 0 then charges[s.name] = charges[s.name] + 1 cd[s.name] = charges[s.name] < s.uses and s.cooldown or 0 end
			end
		end
		if chan then
			local s = chan.s
			dmg[s.name] = (dmg[s.name] or 0) + dps(s) * DT
			time[s.name] = (time[s.name] or 0) + DT
			chanTime = chanTime + DT chanRage = chanRage + rage * DT
			chan.elapsed = chan.elapsed + DT
			if chan.elapsed > s.freeTime then rage = math.max(0, rage - s.rageCost * DT) end
			if not s.noRageDuring then rage = math.min(desc.Rmax, rage + desc.regen * DT) end
			if rage <= 0 and chan.elapsed >= math.max(s.minChannel, s.freeTime) then
				log("%s ends (%.1fs)", s.name, chan.elapsed) chan = nil busy = t
				if not assume.cooldownStartsOnUse and s.cooldown then cd[s.name] = s.cooldown end
			end
		elseif t >= busy then
			-- pick the next action
			local c = policy.channel and by[policy.channel]
			local pick
			if c and ready(c) and rage >= math.min(policy.start, desc.Rmax) then pick = c
			else
				for _, n in ipairs(policy.builders or {}) do
					local b = by[n]
					if b and (not b.cooldown or ready(b)) and rage < desc.Rmax then pick = b break end
				end
				if not pick and policy.filler then pick = by[policy.filler] end
			end
			if pick == c and c then
				use(c)
				if not assume.cooldownStartsOnUse then charges[c.name] = charges[c.name] + 0 end
				local spent = math.min(rage, c.spend or 0) rage = rage - spent
				chan = { s = c, elapsed = 0 }
				log("%s starts at %.0f Rage", c.name, rage + spent)
			elseif pick then
				use(pick)
				-- start from the previous action's end, not the step: an attack faster than the 0.05 s step
				-- (Cyclone 0.11 s) would otherwise lose up to a step per use (GOTCHAS #89)
				busy = ((busy > t - DT) and busy or t) + pick.useTime
				act = pick
				dmg[pick.name] = (dmg[pick.name] or 0) + dps(pick) * pick.useTime
				time[pick.name] = (time[pick.name] or 0) + pick.useTime
				rageSum[pick.name] = (rageSum[pick.name] or 0) + rage * pick.useTime
				gain(pick.rageOnUse + pick.ragePerHit * pick.hitRate)
				if pick.warcry then log("%s: Rage %.0f", pick.name, rage) end
			else
				busy = t + DT
			end
		end
		-- Rage outside a channel: regeneration, then inherent loss after the delay without gains
		if not chan then
			if desc.regen > 0 then rage = math.min(desc.Rmax, rage + desc.regen * DT) lastGain = t end
			if t - lastGain > desc.lossDelay then rage = math.max(0, rage - desc.loss * DT) end
		elseif assume.inherentLossDuringChannel and t - lastGain > desc.lossDelay then
			rage = math.max(0, rage - desc.loss * DT)
		end
		t = t + DT
	end
	local total = 0
	for _, v in pairs(dmg) do total = total + v end
	local rageBy = {}
	for k, v in pairs(rageSum) do rageBy[k] = (time[k] or 0) > 0 and v / time[k] or 0 end
	return { total = total, dps = total / seconds, dmg = dmg, time = time, uptime = chanTime / seconds, rageBy = rageBy,
		rage = chanTime > 0 and chanRage / chanTime or 0, events = events, policy = policy }
end

---------------------------------------------------------------- rotation search
-- Tries every channel start Rage (in steps of 2), every subset order of the Rage builders (skills that
-- give Rage: warcries, Rage-supported attacks) and every attack as filler. Keeps the best total damage,
-- or with objective = name the most damage from that one skill (used to rank a channel's supports: an
-- unsupported Flame Breath can lose to Oil Barrage on total damage, which says nothing about its supports).
function F.search(desc, profile, seconds, objective)
	local assume = F.assumptions(profile)
	local main = profile.fight and profile.fight.channel
	local channels, builders, fillers = {}, {}, { false }
	for _, s in ipairs(desc.skills) do
		if s.channel then channels[#channels + 1] = s.name end
		if s.rageOnUse > 0 or s.ragePerHit > 0 then builders[#builders + 1] = s.name end
		if not s.channel and not s.warcry and s.dps0 > 0 then fillers[#fillers + 1] = s.name end
	end
	-- fight.channel must be a Rage-costing channel (Flame Breath). A mana channel such as Cyclone is played
	-- as an attack at PoB's hit rate (filler), so it can gain Rage on hit like any attack (GOTCHAS #89).
	local mainIsRageChannel = false
	for _, s in ipairs(desc.skills) do if s.name == main and s.channel then mainIsRageChannel = true end end
	if main and mainIsRageChannel then channels = { main } elseif main then channels = {} end
	if #channels == 0 then channels = { false } end
	-- builder orders: none, each alone, and all pairs both ways (bars rarely have more than 2-3)
	local orders = { {} }
	for _, a in ipairs(builders) do
		orders[#orders + 1] = { a }
		for _, b in ipairs(builders) do if b ~= a then orders[#orders + 1] = { a, b } end end
	end
	local best
	for _, c in ipairs(channels) do
		-- highest start Rage first, so ties go to "start with full Rage"
		local starts = { 0 }
		if c then starts = { desc.Rmax } for r = desc.Rmax - desc.Rmax % 2, 0, -2 do if r ~= desc.Rmax then starts[#starts + 1] = r end end end
		for _, st in ipairs(starts) do
			for _, ord in ipairs(orders) do
				for _, f in ipairs(fillers) do
					local p = { channel = c or nil, start = st, builders = ord, filler = f or nil }
					local r = F.simulate(desc, p, seconds, assume)
					r.score = objective and (r.dmg[objective] or 0) or r.total
					if not best or r.score > best.score then best = r end
				end
			end
		end
	end
	return best
end

-- The best rotation's channel uptime and average Rage while channelling, for lab.evaluator.
-- Describes the bar once per build state (pass refresh = true after changing gems or gear).
local cache
function F.channelModel(profile, refresh)
	if refresh or not cache then cache = F.describe(profile) end
	local main = (profile.fight and profile.fight.channel) or profile.skills[1]
	local best = F.search(cache, profile, profile.fight and profile.fight.seconds or 60, main)
	if best.uptime == 0 and best.time[main] then
		-- attack-style main skill (mana channel such as Cyclone): uptime = its share of the fight,
		-- Rage = the fight's average Rage while it is used
		local secs = profile.fight and profile.fight.seconds or 60
		return math.min(1, best.time[main] / secs), best.rageBy and best.rageBy[main] or best.rage, best
	end
	return best.uptime, best.rage, best
end
function F.reset() cache = nil F._calcCache = {} end

-- Open (not tested in game) assumptions, as text, for reports and guides.
function F.openAssumptions(profile)
	local a, out = F.assumptions(profile), {}
	for k, v in pairs(F.ASSUMPTIONS) do
		if v.status ~= "in game" then out[#out + 1] = { key = k, value = a[k], text = v.text, test = v.test, status = v.status } end
	end
	table.sort(out, function(x, y) return x.key < y.key end)
	return out
end

return F
