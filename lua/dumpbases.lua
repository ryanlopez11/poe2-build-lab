-- dumpbases.lua: write PoB's item bases (class, tags, level requirement) to JSON for tools/filter.py.
-- Usage: bin/lab lua/dumpbases.lua --out=out/bases.json
local lab = require("lab")
local A = lab.args()
lab.boot()
local t = {}
for name, b in pairs(data.itemBases) do
	local tags = {}
	for k in pairs(b.tags or {}) do tags[#tags + 1] = k end
	table.sort(tags)
	t[#t + 1] = { name = b.name or name, id = name, type = b.type, subType = b.subType, tags = tags, level = b.req and b.req.level or 0, hidden = b.hidden or nil }
end
table.sort(t, function(a, b) return a.name < b.name end)
lab.write(A.out or (lab.ROOT .. "/out/bases.json"), lab.json({ pob = lab.versions().POB_COMMIT, bases = t }))
lab.say("wrote %d bases", #t)
