-- pointorder.lua: the order to take the final tree's passives in, for the guide.
-- Usage: bin/lab lua/pointorder.lua --build=FINAL.xml --profile=P.json [--out=out/x/order.json] [--unlock-at=N]
-- Starts from an empty tree (class start only) and repeatedly takes the node of the FINAL tree
-- whose path (made only of FINAL-tree nodes) gives the most score per point. Values use the
-- endgame gear and standard config, so treat the order as "what matters most first", not exact
-- leveling DPS. Weapon-set nodes and ascendancy are listed separately (ascendancy by value).
-- Every notable/keystone is printed with its text straight from the tree data, so the guide
-- can quote it instead of describing it from memory.
local lab = require("lab")
local A = lab.args()
assert(A.build and A.profile, "need --build and --profile")
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local spec = build.spec

-- Oracle-only (and similar) nodes carry unlockConstraint = { ascendancy, nodes = {ids} }: they can only be taken once
-- that ascendancy node is allocated (Comradery needs The Unseen Path, the 3rd Oracle trial). GOTCHAS #41.
-- --unlock-at=N: such nodes become eligible only from point N (the point count when the unlocking trial is done).
local UNLOCK_AT = tonumber(A["unlock-at"] or 0)
local function needs(n)
	if not (n and n.unlockConstraint) then return nil end
	local t = {}
	for _, id in ipairs(n.unlockConstraint.nodes or {}) do local u = build.spec.nodes[id] t[#t + 1] = u and u.dn or tostring(id) end
	return table.concat(t, ", ")
end
local function text(n) return table.concat(n.sd or {}, " / ") end
local function kind(n) return n.type == "Keystone" and "Keystone" or ((n.type == "Notable" or n.isNotable) and "Notable") or (n.type == "Socket" and "Jewel socket") or n.type end

-- record the final tree
local final, asc, ws, attrChoice, wsMode = {}, {}, {}, {}, {}
for id, n in pairs(spec.allocNodes) do
	if n.ascendancyName then
		if n.type ~= "AscendClassStart" then asc[#asc + 1] = n end
	elseif n.type ~= "ClassStart" then
		-- weapon-set nodes are ordered too (main nodes can sit behind them); they are labelled
		final[id] = true
		if (n.allocMode or 0) ~= 0 then ws[#ws + 1] = n wsMode[id] = n.allocMode end
		if n.isAttribute then attrChoice[id] = n.dn end
	end
end
local undo = spec:CreateUndoState()

-- ascendancy value: remove each notable alone
local ev = lab.evaluator(profile)
local full = ev()
local ascRows = {}
for _, n in ipairs(asc) do
	if n.type == "Notable" or n.isNotable then
		local r = ev({ removeNodes = { [n] = true } })
		ascRows[#ascRows + 1] = { name = n.dn, id = n.id, valuePct = (full.score / math.max(r.score, 1) - 1) * 100, text = text(n) }
	end
end
table.sort(ascRows, function(a, b) return a.valuePct > b.valuePct end)

-- empty the main tree (keep class), then greedy re-add
local keepState = { classId = undo.classId, ascendClassId = undo.ascendClassId, secondaryAscendClassId = undo.secondaryAscendClassId,
	hashList = {}, weaponSets = {}, hashOverrides = {}, masteryEffects = {}, treeVersion = undo.treeVersion }
-- keep class start and the ascendancy (Oracle's Entwined Realities etc. change what can be allocated)
for id, n in pairs(spec.allocNodes) do
	if n.type == "ClassStart" or n.ascendancyName then keepState.hashList[#keepState.hashList + 1] = id end
end
spec:RestoreUndoState(keepState)
spec:BuildAllDependsAndPaths()
lab.frames(1)
ev = lab.evaluator(profile)

local order, point, guard = {}, 0, 0
local remaining = 0
for _ in pairs(final) do remaining = remaining + 1 end
while remaining > 0 and guard < 400 do
	guard = guard + 1
	local base = ev().score
	local best, bestG, fallback, fbLen, bestPath, fbPath
	for id in pairs(final) do
		local n = spec.nodes[id]
		-- nodes that a keystone lets you take unconnected (e.g. Oracle's Entwined Realities) cost 1 point
		local leap = n and n.intuitiveLeapLikesAffecting and #n.intuitiveLeapLikesAffecting > 0
		local npath = n and (leap and { n } or n.path)
		if n and not n.alloc and npath and #npath > 0 then
			local inside = true
			local add = {}
			local locked = false
			for _, p in ipairs(npath) do if not final[p.id] then inside = false end add[p] = true if p.unlockConstraint and point < UNLOCK_AT then locked = true end end
			if locked then inside = false npath = nil end
			if inside then
				local g = (ev({ addNodes = add }).score - base) / #npath
				if not bestG or g > bestG then best, bestG, bestPath = n, g, npath end
			elseif npath and (not fbLen or #npath < fbLen) then fallback, fbLen, fbPath = n, #npath, npath end
		end
	end
	if not best then best, bestPath = fallback, fbPath end
	if not best then break end
	local path = {}
	for i = #bestPath, 1, -1 do path[#path + 1] = bestPath[i] end -- nearest to tree first
	spec:AllocNode(best)
	for _, p in ipairs(path) do
		if attrChoice[p.id] then spec:SwitchAttributeNode(p.id, spec:GetAttributeIndexForNodeId(p.id, attrChoice[p.id])) end
	end
	spec:BuildAllDependsAndPaths() lab.frames(1)
	for _, p in ipairs(path) do
		point = point + 1
		if final[p.id] then remaining = remaining - 1 end
		order[#order + 1] = { point = point, id = p.id, name = spec.nodes[p.id].dn, kind = kind(p), text = text(spec.nodes[p.id]), offTree = not final[p.id], weaponSet = wsMode[p.id], needs = needs(spec.nodes[p.id]) }
	end
end

do
	local got, missing = 0, {}
	for id in pairs(final) do if spec.allocNodes[id] then got = got + 1 else missing[#missing + 1] = spec.nodes[id].dn end end
	lab.log(string.format("ordered %d of final tree's nodes; loop guard %d; remaining %d; missing: %s", got, guard, remaining, table.concat(missing, ", ")))
end
if remaining > 0 then lab.say("WARNING: %d final-tree nodes could not be ordered", remaining) end
-- report
lab.say("PASSIVE ORDER (point number = points spent incl. weapon-set points; travel nodes collapsed)")
local run = {}
local function flush()
	if #run > 0 then lab.say("  %3d-%-3d  %d travel/small nodes", run[1], run[#run], #run) run = {} end
end
for _, o in ipairs(order) do
	if o.kind == "Notable" or o.kind == "Keystone" or o.kind == "Jewel socket" then
		flush()
		lab.say("  %3d      %-9s %-32s %s%s%s%s", o.point, o.kind, o.name, o.text, o.offTree and "  [NOT in final tree]" or "", o.weaponSet and ("  [weapon set " .. o.weaponSet .. "]") or "", o.needs and ("  [needs " .. o.needs .. "]") or "")
	else run[#run + 1] = o.point end
end
flush()
lab.say("\nASCENDANCY (score lost if removed, highest first; take in this order where the tree allows)")
for _, r in ipairs(ascRows) do lab.say("  %+7.2f%%  %-30s %s", r.valuePct, r.name, r.text) end
lab.say("\nWEAPON-SET NODES (%d)", #ws)
table.sort(ws, function(a, b) return (a.allocMode or 0) < (b.allocMode or 0) end)
for _, n in ipairs(ws) do if n.type == "Notable" or n.isNotable then lab.say("  set %d  %-30s %s", n.allocMode, n.dn, text(n)) end end

-- leave the build as it was
spec:RestoreUndoState(undo) spec:BuildAllDependsAndPaths() lab.frames(1)
if A.out then
	os.execute("mkdir -p \"$(dirname '" .. A.out .. "')\"")
	local wsOut = {}
	for _, n in ipairs(ws) do wsOut[#wsOut + 1] = { set = n.allocMode, name = n.dn, kind = kind(n), text = text(n) } end
	lab.write(A.out, lab.json({ order = order, ascendancy = ascRows, weaponSet = wsOut }))
	lab.say("wrote %s", A.out)
end
