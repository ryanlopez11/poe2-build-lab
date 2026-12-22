-- nextpoints.lua: for a character that is still leveling, the next passive points to take toward a
-- target tree, valued with the character's OWN gear and gems (not the target's endgame gear).
-- Usage: bin/lab lua/nextpoints.lua --build=CURRENT --target=FINAL --profile=P.json [--points=10]
--                                  [--out=out/x/next.json]
-- 1. Value of every node the character has now (score lost if removed alone), flagging nodes that
--    are not in the target tree (respec candidates later; refunds cost gold).
-- 2. Greedy: repeatedly take the target-tree node whose path (target-tree nodes only) gives the most
--    score per point, starting from the current tree, for --points points. Ties/zero-value steps fall
--    back to the shortest path so travel toward the target still happens.
-- Ascendancy and weapon-set nodes of the target are ignored (the character may not have them yet).
local lab = require("lab")
local A = lab.args()
assert(A.build and A.target and A.profile, "need --build, --target and --profile")
local POINTS = tonumber(A.points or 10)
local profile = lab.loadProfile(A.profile)

local function text(n) return table.concat(n.sd or {}, " / ") end
local function kind(n) return n.type == "Keystone" and "Keystone" or ((n.type == "Notable" or n.isNotable) and "Notable") or (n.type == "Socket" and "Jewel socket") or n.type end

-- target tree: main-tree nodes allocated in the main set, with attribute choices
lab.load(A.target, "target")
local final, attrChoice = {}, {}
for id, n in pairs(build.spec.allocNodes) do
	if not n.ascendancyName and not lab.isQuest(n) and n.type ~= "ClassStart" and (n.allocMode or 0) == 0 then
		final[id] = true
		if n.isAttribute then attrChoice[id] = n.dn end
	end
end

lab.load(A.build, "current")
lab.applyMechanics(profile)
lab.applyStandardConfig(profile)
lab.applyRage(profile)
local spec = build.spec
local ev = lab.evaluator(profile)
local base = ev()
lab.say("CURRENT  %s", lab.summaryLine(base))

local have = {}
for id, n in pairs(spec.allocNodes) do
	if not n.ascendancyName and not lab.isQuest(n) and n.type ~= "ClassStart" then
		local r = ev({ removeNodes = { [n] = true } })
		have[#have + 1] = { id = id, name = n.dn, kind = kind(n), text = text(n), inTarget = final[id] == true,
			valuePct = (base.score / math.max(r.score, 1e-9) - 1) * 100, dpsPct = (base.dps / math.max(r.dps, 1e-9) - 1) * 100 }
	end
end
table.sort(have, function(a, b) return a.valuePct > b.valuePct end)
lab.say("\nNODES YOU HAVE (score lost if removed alone)")
for _, h in ipairs(have) do
	lab.say("  %+7.2f%% (DPS %+6.1f%%)  %-9s %-30s %s%s", h.valuePct, h.dpsPct, h.kind, h.name, h.text, h.inTarget and "" or "  [not in target tree]")
end

local undo = spec:CreateUndoState()
local order, point = {}, 0
while point < POINTS do
	local cur = ev().score
	local best, bestG, bestPath, fb, fbPath
	for id in pairs(final) do
		local n = spec.nodes[id]
		if n and not n.alloc and n.path and #n.path > 0 then
			local inside, add = true, {}
			-- never route through a node the character can't take yet (trial-locked; GOTCHAS #87)
			for _, p in ipairs(n.path) do if not final[p.id] or lab.lockedNow(p) then inside = false end add[p] = true end
			if inside then
				local g = (ev({ addNodes = add }).score - cur) / #n.path
				if g > 1e-9 and (not bestG or g > bestG) then best, bestG, bestPath = n, g, n.path end
				if not fbPath or #n.path < #fbPath then fb, fbPath = n, n.path end
			end
		end
	end
	if not best then best, bestPath = fb, fbPath end
	if not best then break end
	spec:AllocNode(best)
	for _, p in ipairs(bestPath) do
		if attrChoice[p.id] then spec:SwitchAttributeNode(p.id, spec:GetAttributeIndexForNodeId(p.id, attrChoice[p.id])) end
	end
	spec:BuildAllDependsAndPaths() lab.frames(1)
	local after = ev()
	for i = #bestPath, 1, -1 do
		local p = bestPath[i]
		point = point + 1
		order[#order + 1] = { point = point, id = p.id, name = spec.nodes[p.id].dn, kind = kind(p), text = text(spec.nodes[p.id]) }
	end
	order[#order].scorePct = (after.score / base.score - 1) * 100
	order[#order].dpsPct = (after.dps / base.dps - 1) * 100
	order[#order].ehpPct = (after.defense.ehp / math.max(base.defense.ehp, 1) - 1) * 100
end
lab.say("\nNEXT %d POINTS toward the target (cumulative change vs now after each step)", POINTS)
for _, o in ipairs(order) do
	lab.say("  %3d  %-9s %-30s %s%s", o.point, o.kind, o.name, o.text,
		o.scorePct and string.format("   => score %+.1f%%, DPS %+.1f%%, EHP %+.1f%%", o.scorePct, o.dpsPct, o.ehpPct) or "")
end
spec:RestoreUndoState(undo) spec:BuildAllDependsAndPaths() lab.frames(1)
if A.out then
	os.execute("mkdir -p \"$(dirname '" .. A.out .. "')\"")
	lab.write(A.out, lab.json({ current = { dps = base.dps, ehp = base.defense.ehp, score = base.score }, have = have, next = order }))
	lab.say("wrote %s", A.out)
end
