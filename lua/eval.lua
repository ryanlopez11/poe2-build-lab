-- eval.lua: standard-config evaluator.
-- Usage: bin/lab lua/eval.lua --build=FILE [--profile=builds/x/profile.json] [--skills="A,B"]
--                           [--out=out/x/eval.json] [--sweep] [--name=label]
-- Prints the build's numbers three ways:
--   exported : the exporter's own config (only quest checkboxes fixed) - NOT comparable between players
--   standard : configs/standard.json + the profile's justified toggles - use this for ranking
--   sweep    : standard + each of the exporter's toggles alone, to see what each one is worth
local lab = require("lab")
local A = lab.args()
assert(A.build, "need --build=FILE (PoB XML or code)")
local profile = lab.loadProfile(A.profile)
if A.skills then profile.skills = lab.split(A.skills) end

lab.load(A.build, A.name)
if #profile.skills == 0 then
	local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
	profile.skills = { g.gemList[1].nameSpec }
	lab.log("No skills given; scoring the build's main skill: " .. profile.skills[1])
end
lab.applyMechanics(profile)

local result = {
	name = A.name or A.build, build = A.build, date = os.date("!%Y-%m-%dT%H:%M:%SZ"),
	versions = lab.versions(), profile = A.profile, skills = profile.skills,
	class = build.spec.curClassName, ascendancy = build.spec.curAscendClassName,
	level = build.characterLevel, groups = lab.groupNames(),
}

local function pack(r)
	return { skills = r.skills, dps = r.dps, uptime = r.uptime, D = r.D, score = r.score, defense = r.defense, attrDeficit = r.attrDeficit }
end

-- 1. as exported (quest checkboxes only; choice quests left as the exporter had them)
local exported = lab.exportedConfig()
do
	local input = build.configTab.input
	for k, vd in pairs(require("Modules.ConfigOptions")) do
		if type(vd) == "table" and vd.var and vd.var:match("^quest") and vd.type == "check" then input[vd.var] = true end
	end
	build.configTab:BuildModList() lab.frames(3)
	local ev = lab.evaluator(profile)
	result.exported = pack(ev())
	lab.say("EXPORTED  %s", lab.summaryLine(ev()))
end

-- 2. standard
result.standardConfig = lab.applyStandardConfig(profile)
lab.applyRage(profile)
local ev = lab.evaluator(profile)
local std = ev()
result.standard = pack(std)
lab.say("STANDARD  %s", lab.summaryLine(std))
for _, a in ipairs(result.standardConfig) do lab.say("  config %-40s = %-10s %s", a.var, tostring(a.value), a.why) end

-- 3. sweep: each exporter toggle that differs from the standard state, one at a time
if A.sweep then
	result.sweep = {}
	local base = lab.exportedConfig()
	for var, val in pairs(exported) do
		if not var:match("^quest") and base[var] ~= val and lab.isConfigVar(var) then
			build.configTab.input[var] = val
			build.configTab:BuildModList() lab.frames(2)
			local r = lab.evaluator(profile)()
			local row = {
				var = var, value = val,
				dpsPct = (r.dps / std.dps - 1) * 100,
				ehpPct = (r.defense.ehp / math.max(std.defense.ehp, 1) - 1) * 100,
				scorePct = (r.score / std.score - 1) * 100,
			}
			result.sweep[#result.sweep + 1] = row
			lab.restoreConfig(base)
		end
	end
	table.sort(result.sweep, function(a, b) return math.abs(a.scorePct) > math.abs(b.scorePct) end)
	lab.say("SWEEP (exporter toggle added alone on top of standard)")
	lab.say("  %-42s %-10s %9s %9s %9s", "config", "value", "DPS %", "EHP %", "score %")
	for _, r in ipairs(result.sweep) do
		lab.say("  %-42s %-10s %+9.1f %+9.1f %+9.1f", r.var, tostring(r.value), r.dpsPct, r.ehpPct, r.scorePct)
	end
end

if A.out then
	os.execute("mkdir -p \"$(dirname '" .. A.out .. "')\"")
	lab.write(A.out, lab.json(result))
	lab.say("wrote %s", A.out)
end
