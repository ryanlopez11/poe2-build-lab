-- fightsim.lua: simulate a boss fight with the whole bar and print the best rotation.
-- Usage: bin/lab lua/fightsim.lua --build=FILE --profile=P.json [--seconds=60] [--skills="Flame Breath,Rend,Ferocious Roar"]
--        [--channel="Flame Breath"] [--json=out.json]
-- Skills default to profile.fight.skills, else profile.skills. Every number comes from PoB except the
-- rules in fight.ASSUMPTIONS, which are printed with the in-game test that settles each one.
local lab = require("lab")
local F = require("fight")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
profile.fight = profile.fight or {}
if A.skills then profile.fight.skills = lab.split(A.skills) end
if A.channel then profile.fight.channel = A.channel end
-- --assume="empowered=false,everyAttackHits=false" overrides fight.ASSUMPTIONS for this run
profile.fight.assume = profile.fight.assume or {}
for _, kv in ipairs(lab.split(A.assume)) do
	local k, v = kv:match("^(%w+)=(%w+)$")
	assert(k and F.ASSUMPTIONS[k], "unknown assumption: " .. kv)
	profile.fight.assume[k] = (v == "true")
end
local seconds = tonumber(A.seconds or profile.fight.seconds or 60)
local desc = F.describe(profile)
lab.say("Max Rage %d, regen %.1f/s, inherent loss %.0f/s after %.0fs", desc.Rmax, desc.regen, desc.loss, desc.lossDelay)
lab.say("%-18s %9s %9s %6s %6s %7s %7s  %s", "skill", "DPS@0", "DPS@max", "cd", "use s", "Rage/use", "Rage/hit", "channel")
for _, s in ipairs(desc.skills) do
	lab.say("%-18s %9.0f %9.0f %6s %6.2f %7.1f %7.1f  %s", s.name, s.dps0, s.dps1, s.cooldown and string.format("%.1f", s.cooldown) or "-",
		s.useTime, s.rageOnUse, s.ragePerHit,
		s.channel and string.format("free %.1fs, %.1f Rage/s, min %.1fs, spend %.1f%s", s.freeTime, s.rageCost, s.minChannel, s.spend or 0,
			s.noRageDuring and ", no Rage gain" or "") or "")
end
local best = F.search(desc, profile, seconds)
local forMain = profile.fight.channel and F.search(desc, profile, seconds, profile.fight.channel)
local p = best.policy
lab.say("\nBEST ROTATION over %ds: %s", seconds, p.channel and string.format("%s at >= %d Rage", p.channel, p.start) or "no channel")
lab.say("  Rage builders, in order: %s", #p.builders > 0 and table.concat(p.builders, ", ") or "none")
lab.say("  filler: %s", p.filler or "none")
lab.say("  fight DPS %.0f, channel uptime %.1f%%, average Rage while channelling %.1f", best.dps, best.uptime * 100, best.rage)
if forMain and forMain.uptime ~= best.uptime then
	lab.say("  NOTE: the most total damage skips %s; played for it, uptime is %.1f%% (%s first). Its supports may be the issue.",
		profile.fight.channel, forMain.uptime * 100, #forMain.policy.builders > 0 and forMain.policy.builders[1] or "no builder")
end
if best.uptime == 0 and profile.fight.channel and best.rageBy[profile.fight.channel] then
	lab.say("  %s is not a Rage channel: played as an attack at PoB's hit rate; average Rage while using it %.1f",
		profile.fight.channel, best.rageBy[profile.fight.channel])
end
lab.say("\nDamage share:")
for n, d in pairs(best.dmg) do lab.say("  %-18s %5.1f%% of damage, %5.1f%% of time", n, d / best.total * 100, (best.time[n] or 0) / seconds * 100) end
lab.say("\nFirst events:")
for _, e in ipairs(best.events) do lab.say("  %s", e) end
lab.say("\nASSUMPTIONS not tested in game (say so in the guide; the test settles each):")
for _, a in ipairs(F.openAssumptions(profile)) do lab.say("  - %s = %s (%s). Test: %s", a.text, tostring(a.value), a.status, a.test) end
if A.json then lab.write(A.json, lab.json({ desc = desc, best = best, assumptions = F.openAssumptions(profile) })) end
