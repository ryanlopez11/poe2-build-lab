-- dumpgamedata.lua: write the PoB game data that tools/guidecheck.py checks guides against.
-- Usage: bin/lab lua/dumpgamedata.lua [--out=out/gamedata.json]
-- Gems (tier, support or skill, skill types, support require/exclude expressions, description,
-- stat ids), item bases and uniques (level and attribute requirements), quest rewards.
local lab = require("lab")
local A = lab.args()
lab.boot()
local typeName = {}
for k, v in pairs(SkillType) do typeName[v] = k end
local function names(list)
	local t = {}
	for _, v in ipairs(list or {}) do t[#t + 1] = typeName[v] or tostring(v) end
	return t
end
local function setNames(set)
	local t = {}
	for k, v in pairs(set or {}) do if v then t[#t + 1] = typeName[k] or tostring(k) end end
	table.sort(t) return t
end
local function statIds(ge)
	local t, seen = {}, {}
	local function add(id) if id and not seen[id] then seen[id] = true t[#t + 1] = id end end
	for _, s in ipairs(ge.constantStats or {}) do add(s[1]) end
	for _, s in ipairs(ge.stats or {}) do add(type(s) == "table" and s[1] or s) end
	for _, set in ipairs(ge.statSets or {}) do
		for _, s in ipairs(set.constantStats or {}) do add(s[1]) end
		for _, s in ipairs(set.stats or {}) do add(type(s) == "table" and s[1] or s) end
	end
	table.sort(t) return t
end
local gems = {}
for id, g in pairs(data.gems) do
	local ge = g.grantedEffect
	if ge and g.name then
		gems[#gems + 1] = {
			name = g.name, id = id, tier = g.Tier or 0, support = ge.support and true or false,
			tags = g.tagString,
			unlockLevel = (g.Tier or 0) > 0 and ge.levels and ge.levels[g.Tier] and ge.levels[g.Tier].levelRequirement or nil,
			skillTypes = setNames(ge.skillTypes),
			minionTypes = setNames(ge.minionSkillTypes), ignoreMinionTypes = ge.ignoreMinionTypes or nil,
			extraEffects = (function()
				local t = {}
				for _, e in ipairs(g.additionalGrantedEffects or {}) do
					if not e.support then t[#t + 1] = { skillTypes = setNames(e.skillTypes), minionTypes = setNames(e.minionSkillTypes) } end
				end
				return t
			end)(),
			require = names(ge.requireSkillTypes), exclude = names(ge.excludeSkillTypes),
			add = names(ge.addSkillTypes),
			cannotBeSupported = ge.cannotBeSupported or nil,
			description = ge.description, stats = statIds(ge),
		}
	end
end
table.sort(gems, function(a, b) return a.name < b.name end)
local bases = {}
for name, b in pairs(data.itemBases) do
	local r = b.req or {}
	bases[#bases + 1] = { name = b.name or name, type = b.type, level = r.level or 0, str = r.str or 0, dex = r.dex or 0, int = r.int or 0 }
end
table.sort(bases, function(a, b) return a.name < b.name end)
local uniques = {}
for name, item in pairs(main.uniqueDB.list or {}) do
	local r = item.requirements or {}
	local base = item.base and item.base.req or {}
	uniques[#uniques + 1] = { name = item.title or name, base = item.baseName, level = math.max(r.level or 0, base.level or 0) }
end
table.sort(uniques, function(a, b) return a.name < b.name end)
local quests = {}
local from = lab.readJSON(lab.ROOT .. "/configs/standard.json").quests
for _, n in pairs(build.spec.tree.nodes) do
	if lab.isQuest(n) then
		local opts
		for _, o in ipairs(n.options or {}) do opts = opts or {} opts[#opts + 1] = table.concat(o.sd or {}, " / ") end
		quests[#quests + 1] = { name = n.dn, from = from[n.dn] and from[n.dn].from, stat = not opts and table.concat(n.sd, " / ") or nil, options = opts }
	end
end
table.sort(quests, function(a, b) return a.name < b.name end)
os.execute("mkdir -p \"" .. lab.ROOT .. "/out\"")
lab.write(A.out or (lab.ROOT .. "/out/gamedata.json"), lab.json({ pob = lab.versions().POB_COMMIT,
	gems = gems, bases = bases, uniques = uniques, quests = quests }))
lab.say("wrote %d gems, %d bases, %d uniques, %d quest rewards", #gems, #bases, #uniques, #quests)
