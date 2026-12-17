-- stagesupports.lua: rank every support a skill could use at a road map stage, then the best full sets.
-- Usage: bin/lab lua/stagesupports.lua --build=FILE --profile=P.json --skill="Rend" [--tier=2]
--        [--slots=3] [--top=10] [--rage=30] [--baserage=0] [--exclude="Hit and Run,Ambrosia I"] [--keep="Rage II"] [--json=out.json]
-- --keep: supports that stay in every set for a reason PoB's single-skill DPS can't see (Rage II on Rend refills
-- Flame Breath's Rage, fight simulator); they count toward --slots and the rest are ranked around them.
-- Strips the skill's supports, tries each support gem with 1 <= Tier <= --tier that PoB says can
-- support it (one at a time), keeps the --top best, then tries every --slots-sized set of those.
-- Rage: PoB only counts Rage you tell it about. --rage is the average Rage while a Rage support
-- (Rage I/II/III) is in the set, --baserage without one (e.g. from Ferocious Roar). Rage is
-- more damage for every attack, so the result lists every profile skill, not just this one.
-- --exclude: supports PoB can't judge fairly (usage conditions, flask charges, triggered bolts); list
-- them in the guide as 'not measured' instead of ranking them.
-- Tier 0 gems (tier unknown in PoB) are skipped: check them in game (GOTCHAS #51).
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local ev = lab.evaluator(profile)
local maxTier, nSlots, topK = tonumber(A.tier or 2), tonumber(A.slots or 3), tonumber(A.top or 10)
local rageOn, rageOff = tonumber(A.rage or 0), tonumber(A.baserage or 0)
local g, gi
for i, sg in ipairs(build.skillsTab.socketGroupList) do
	if sg.gemList[1] and sg.gemList[1].nameSpec == A.skill and not g then g, gi = sg, i end
end
assert(g, "no socket group whose first gem is " .. tostring(A.skill))
local orig = {} for k, gem in ipairs(g.gemList) do orig[k] = gem end
local main = A.skill
local function setRage(n)
	build.configTab.input.multiplierRage = n build.configTab:BuildModList()
end
local keep = {}
local function setSupports(list)
	local full = {} for _, c in ipairs(keep) do full[#full + 1] = c end
	for _, c in ipairs(list) do full[#full + 1] = c end
	list = full
	for k = #g.gemList, 2, -1 do g.gemList[k] = nil end
	local rage = false
	for _, c in ipairs(list) do
		g.gemList[#g.gemList + 1] = { nameSpec = c.gd.name, gemId = c.id, skillId = c.gd.grantedEffectId, level = 1, quality = 0,
			enabled = true, enableGlobal1 = true, enableGlobal2 = true, count = 1, qualityId = "Default" }
		if c.gd.name:match("^Rage I") then rage = true end
	end
	build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
	if profile.mechanics.rage == "channel" then
		-- channelled Rage skill: Rage and uptime come from the fight simulator (lab.applyRage)
		lab.applyRage(profile)
	else
		setRage(rage and rageOn or rageOff)
	end
	build.buildFlag = true lab.frames(1)
	local r = ev()
	-- rank by damage over the whole cycle: channel uptime counts (Rageforged shortens the channel)
	for k, v in pairs(r.skills) do r.skills[k] = v * (k == main and r.uptime or 1) end
	return r
end
-- the active skill, for PoB's own compatibility check
local base = setSupports({})
local active
for _, s in ipairs(build.calcsTab.mainEnv and build.calcsTab.mainEnv.player.activeSkillList or {}) do
	if s.socketGroup == g and not s.activeEffect.grantedEffect.support then active = active or s end
end
local excl = {} for _, n in ipairs(lab.split(A.exclude)) do excl[n] = true end
local cands = {}
for id, gd in pairs(build.data.gems) do
	local ge = gd.grantedEffect
	if ge and ge.support and (gd.Tier or 0) >= 1 and gd.Tier <= maxTier and not gd.name:match("^Lineage") and not excl[gd.name]
		and (not active or calcLib.canGrantedEffectSupportActiveSkill(ge, active)) then
		cands[#cands + 1] = { id = id, gd = gd }
	end
end
for _, n in ipairs(lab.split(A.keep)) do
	local found
	for id, gd in pairs(build.data.gems) do if gd.name == n and gd.grantedEffect and gd.grantedEffect.support then found = { id = id, gd = gd } end end
	assert(found, "--keep: no support gem named " .. n)
	keep[#keep + 1] = found excl[n] = true
end
for i = #cands, 1, -1 do if excl[cands[i].gd.name] then table.remove(cands, i) end end
nSlots = nSlots - #keep
if #keep > 0 then base = setSupports({}) end
local function line(r)
	local t = {}
	for _, n in ipairs(profile.skills) do t[#t + 1] = string.format("%s %.0f", n, r.skills[n] or 0) end
	return table.concat(t, ", ")
end
local function pct(r) return ((r.skills[main] or 0) / math.max(base.skills[main] or 1, 1) - 1) * 100 end
lab.say("%s, no supports: %s (Rage %d)", main, line(base), rageOff)
local cur = {}
for k = 2, #orig do
	for _, c in ipairs(cands) do if c.gd.name == orig[k].nameSpec then cur[#cur + 1] = c end end -- kept gems are added by setSupports
end
local rc = setSupports(cur)
local names = {} for _, c in ipairs(cur) do names[#names + 1] = c.gd.name end
lab.say("CURRENT %s: %s", table.concat(names, " + "), line(rc))
lab.say("%d candidate supports (tier 1-%d, compatible with %s)", #cands, maxTier, main)
local singles = {}
for _, c in ipairs(cands) do
	local r = setSupports({ c })
	singles[#singles + 1] = { c = c, r = r, p = pct(r) }
end
table.sort(singles, function(a, b) return a.p > b.p end)
lab.say("\nSINGLE SUPPORT (alone in the skill)")
for i = 1, math.min(25, #singles) do
	local s = singles[i]
	lab.say("%2d. %-26s tier %d  %s %+6.1f%%   %s", i, s.c.gd.name, s.c.gd.Tier, main, s.p, line(s.r))
end
-- every nSlots-set from the top K singles
local pool = {} for i = 1, math.min(topK, #singles) do pool[i] = singles[i].c end
local sets = {}
local function rec(start, chosen)
	if #chosen == nSlots then
		local r = setSupports(chosen)
		local nm = {} for _, c in ipairs(chosen) do nm[#nm + 1] = c.gd.name end
		sets[#sets + 1] = { names = table.concat(nm, " + "), r = r, p = pct(r) }
		return
	end
	for i = start, #pool do chosen[#chosen + 1] = pool[i] rec(i + 1, chosen) chosen[#chosen] = nil end
end
rec(1, {})
table.sort(sets, function(a, b) return a.p > b.p end)
lab.say("\nBEST %d-SUPPORT SETS (from the top %d singles)", nSlots, #pool)
for i = 1, math.min(10, #sets) do
	local s = sets[i]
	lab.say("%2d. %-70s %s %+6.1f%%  %s", i, s.names, main, s.p, line(s.r))
end
lab.say("CURRENT set vs best: %s %.0f vs %.0f (%+.1f%%)", main, rc.skills[main] or 0, sets[1] and sets[1].r.skills[main] or 0,
	sets[1] and ((rc.skills[main] or 0) / math.max(sets[1].r.skills[main] or 1, 1) - 1) * 100 or 0)
if A.json then
	local o = { skill = main, tier = maxTier, slots = nSlots, rage = rageOn, baserage = rageOff, singles = {}, sets = {} }
	for i = 1, math.min(25, #singles) do o.singles[i] = { name = singles[i].c.gd.name, tier = singles[i].c.gd.Tier, pct = singles[i].p } end
	for i = 1, math.min(10, #sets) do o.sets[i] = { names = sets[i].names, pct = sets[i].p, skills = sets[i].r.skills } end
	lab.write(A.json, lab.json(o))
end
