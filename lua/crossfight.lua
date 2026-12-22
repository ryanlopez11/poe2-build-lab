-- crossfight.lua: a boss fight with a crossbow, bolt by bolt, with dodge pauses. For clips, reloads, one charged-shot skill
-- and Fresh Clip, whose bonus is lost when you stop firing (PoB assumes you never stop).
-- Usage: bin/lab lua/crossfight.lua --build=FILE --profile=P.json --clip="Galvanic Rounds" --shot="Plasma Blast"
--        [--shot-from=OTHER.xml]   copy the shot skill's group (gem and supports) from another build first
--        [--clip-from=OTHER.xml]   the same for the clip skill
--        [--seconds=60] [--fights=200] [--json=F]
--
-- From PoB: bolts per clip, firing rate, reload time (with the average chance of an instant reload), charge time, damage per
-- hit, and the clip skill's damage at 0 and at N bolts reloaded in the last 8 s. Dodges come at random moments (same seeds
-- for every plan), so a charge that is cut short is lost.
-- NOT CHECKED IN GAME (printed with the result): each ammo type reloads while the other one fires or while dodging; a dodge
-- costs 0.8 s; a dodge loses the charge; every bolt hits.
local lab = require("lab")
local A = lab.args()
local seconds, fights = tonumber(A.seconds or 60), tonumber(A.fights or 200)
local DODGE = 0.8

local function groupOf(name)
	for _, g in ipairs(build.skillsTab.socketGroupList) do if g.gemList[1] and g.gemList[1].nameSpec == name then return g end end
end
local function copyGroup(file, name)
	lab.load(file)
	local out = {}
	for _, gem in ipairs(assert(groupOf(name), file .. " has no " .. name).gemList) do
		out[#out + 1] = { nameSpec = gem.nameSpec, gemId = gem.gemId, skillId = gem.skillId, level = gem.level, quality = gem.quality, enabled = true,
			enableGlobal1 = true, enableGlobal2 = true, count = 1, qualityId = gem.qualityId or "Default" }
	end
	return out
end
local borrowed = {}
if A["shot-from"] then borrowed[A.shot] = copyGroup(A["shot-from"], A.shot) end
if A["clip-from"] then borrowed[A.clip] = copyGroup(A["clip-from"], A.clip) end
lab.load(A.build)
for name, gems in pairs(borrowed) do
	if not groupOf(name) then
		local list = build.skillsTab.socketGroupList
		local g = { enabled = true, label = "", gemList = gems }
		list[#list + 1] = g
		build.skillsTab:ProcessSocketGroup(g) lab.frames(2)
	end
end
local profile = lab.loadProfile(A.profile)
profile.skills = { A.clip, A.shot }
lab.applyMechanics(profile) lab.applyStandardConfig(profile)

---------------------------------------------------------------- numbers from PoB
local function numbers(name, bolts)
	build.configTab.input.multiplierBoltsReloadedPer8Seconds = bolts
	build.configTab:BuildModList() lab.frames(1)
	local g = lab.findGroups({ name })[1].group
	local o = build.calcsTab:GetMiscCalculator()({ mainSocketGroup = g }, false, nil, false)
	local h = o.MainHand or o
	local function v(k) return o[k] or h[k] end
	return { dps = lab.dpsOf(o, name), speed = v("Speed"), bolts = v("BoltCount") or v("EffectiveBoltCount"), firing = v("FiringRate"),
		reload = v("EffectiveReloadTime") or v("ReloadTime") }
end
local c0, c50, s = numbers(A.clip, 0), numbers(A.clip, 50), numbers(A.shot)
local free = numbers(A.clip)
local shot = { hit = s.dps / s.speed, reload = s.reload, charge = 1 / s.speed - s.reload }
local clip = { bolts = c0.bolts, gap = 1 / c0.firing, reload = c0.reload, hit = c0.dps / c0.speed, per = (c50.dps / c0.dps - 1) / 50 }

---------------------------------------------------------------- one fight
-- plan.shot: use the charged shot whenever it is loaded; plan.bolts: clip bolts to fire between two shots (nil = no clip skill)
local function fight(plan, every, away, seed)
	math.randomseed(seed)
	local t, dmg, lost = 0, { clip = 0, shot = 0 }, 0
	local left, clipReady, shotReady, since = clip.bolts, 0, 0, 1e9
	local reloads = {}
	local function gap() return every and every * (0.5 + math.random()) or 1e9 end
	local nextDodge = gap()
	local nextAway = away and away.every or 1e9
	while t < seconds do
		if t >= nextAway then t = t + away.length nextAway = nextAway + away.every
		elseif t >= nextDodge then t = t + DODGE nextDodge = t + gap()
		elseif plan.shot and shotReady <= t and (not plan.bolts or since >= plan.bolts) then
			local done = t + shot.charge
			if done > math.min(nextDodge, nextAway) then lost = lost + 1 t = math.min(nextDodge, nextAway) -- cut short
			else t = done shotReady = t + shot.reload since = 0 if t <= seconds then dmg.shot = dmg.shot + shot.hit end end
		elseif plan.bolts and left > 0 and clipReady <= t then
			local fresh = 0
			for i = #reloads, 1, -1 do if t - reloads[i] <= 8 then fresh = fresh + clip.bolts else break end end
			dmg.clip = dmg.clip + clip.hit * (1 + clip.per * fresh)
			left, since, t = left - 1, since + 1, t + clip.gap
			if left == 0 then clipReady = t + clip.reload left = clip.bolts reloads[#reloads + 1] = clipReady end
		else -- nothing loaded: wait for the next reload
			local n = 1e9
			if plan.shot and shotReady > t then n = shotReady end
			if plan.bolts and clipReady > t then n = math.min(n, clipReady) end
			t = math.min(n < 1e9 and n or t + 0.05, nextDodge, nextAway)
		end
	end
	return dmg.clip + dmg.shot, dmg, lost
end
local function average(plan, every, away)
	local sum, cs, ls = 0, 0, 0
	for i = 1, fights do local d, by, l = fight(plan, every, away, i) sum, cs, ls = sum + d, cs + by.shot, ls + l end
	return sum / fights / seconds, sum > 0 and cs / sum or 0, ls / fights
end

lab.say("%s: %d bolts, %.1f a second, reload %.2f s, %.0f a bolt, +%.2f%% per bolt reloaded in 8 s | PoB nonstop %.0f", A.clip, clip.bolts, 1 / clip.gap, clip.reload, clip.hit, clip.per * 100, free.dps)
lab.say("%s: charge %.2f s, reload %.2f s, %.0f a shot | PoB nonstop %.0f", A.shot, shot.charge, shot.reload, shot.hit, s.dps)
local cases = {
	{ "never stops", nil, nil }, { "dodge every 6 s", 6, nil }, { "dodge every 3 s", 3, nil },
	{ "dodge 6 s + boss away 5 of 25 s", 6, { every = 20, length = 5 } },
}
local rows = {}
lab.say("%-32s %10s %10s %10s  %s", "fight", A.clip:match("^%S+"), A.shot:match("^%S+"), "both", "bolts between shots, shot's share, charges lost per fight")
for _, c in ipairs(cases) do
	local a = average({ bolts = 0 }, c[2], c[3])
	local b = average({ shot = true }, c[2], c[3])
	local best, bn, share, lost
	for n = 0, clip.bolts * 3 do
		local d, sh, l = average({ shot = true, bolts = n }, c[2], c[3])
		if not best or d > best then best, bn, share, lost = d, n, sh, l end
	end
	rows[#rows + 1] = { fight = c[1], clip = a, shot = b, both = best, bolts = bn, share = share, lost = lost }
	lab.say("%-32s %10.0f %10.0f %10.0f  %d, %.0f%%, %.1f", c[1], a, b, best, bn, share * 100, lost)
end
lab.say("Not checked in game: the other ammo reloads while you fire or dodge; a dodge costs %.1f s and loses the charge; every bolt hits.", DODGE)
if A.json then lab.write(A.json, lab.json({ clip = clip, shot = shot, rows = rows })) end
