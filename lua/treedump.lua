-- treedump.lua: dump every passive tree node (position, links, type, stringId) plus the build's allocation,
-- for drawing tree pictures (tools/treeimage.py).
-- Usage: bin/lab lua/treedump.lua --build=FILE --out=out/x/tree.json
local lab = require("lab")
local A = lab.args()
lab.load(A.build)
local spec = build.spec
local nodes = {}
for id, n in pairs(spec.nodes) do
	if n.x and n.y and not n.isProxy then
		local links = {}
		for _, o in ipairs(n.linked or {}) do links[#links + 1] = o.id end
		nodes[#nodes + 1] = { id = id, sid = n.stringId, x = n.x, y = n.y, name = n.dn, type = n.type,
			notable = n.isNotable or nil, asc = n.ascendancyName, alloc = spec.allocNodes[id] and true or nil,
			links = links, ws = n.allocMode and n.allocMode > 0 and n.allocMode or nil, classStart = n.type == "ClassStart" or nil }
	end
end
lab.write(A.out, lab.json({ nodes = nodes }))
lab.say("wrote %d nodes", #nodes)
