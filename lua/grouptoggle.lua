-- grouptoggle.lua: what each enabled socket group is worth to the profile's skills (disable it alone).
-- Usage: bin/lab lua/grouptoggle.lua --build=FILE --profile=P.json
-- Buffs, curses, marks and debuff skills show their value here; a 0% means PoB applies nothing
-- from that group to the profile skills under this config (check the config toggles it needs).
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local ev = lab.evaluator(profile)
local base = ev()
print("BASE " .. lab.summaryLine(base))
for i, g in ipairs(build.skillsTab.socketGroupList) do
	if g.enabled ~= false and g.gemList[1] then
		g.enabled = false build.buildFlag = true lab.frames(2)
		local r = ev()
		local parts = {}
		for k, v in pairs(r.skills) do parts[#parts + 1] = string.format("%s %+.1f%%", k, (v / math.max(base.skills[k], 1e-9) - 1) * 100) end
		table.sort(parts)
		print(string.format("without %-22s score %+6.1f%%  EHP %+5.1f%%  %s", g.gemList[1].nameSpec, (r.score / base.score - 1) * 100,
			(r.defense.ehp / base.defense.ehp - 1) * 100, table.concat(parts, ", ")))
		g.enabled = true build.buildFlag = true lab.frames(2)
	end
end
