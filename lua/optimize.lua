-- optimize.lua: swap search on the passive tree, starting from a real player's tree.
--
-- Usage:
--   bin/lab lua/optimize.lua --build=BASE --profile=P.json --out=out/x/start1 [--tree-from=DONOR]
--                            [--time-limit=500] [--iters=200] [--kmax=12] [--cands=6] [--patience=4] [--resume]
--
-- BASE gives gear, gems and config. --tree-from replaces BASE's tree with DONOR's tree (same
-- class) as the starting point, so several top players' trees can be tried on one gear set
-- (see tools/multistart.py). Each loop: rank removable branches by score lost per point, remove
-- the cheapest, refill the freed points greedily by score gained per point (long paths allowed),
-- keep the swap only if the objective improves. Stops after --time-limit seconds of CPU and
-- saves state, so it can be re-run with --resume in chunks (the cloud container pauses between
-- tool calls; run in the foreground, ~9 minutes per chunk).
--
-- Objective = score * 0.5^(violation/5). score = DPS x uptime x D^w (lab.evaluator).
-- violation = elemental resistance below the BASE tree's (capped 75), Spirit below BASE's
-- unreserved Spirit, and unmet attribute requirements beyond BASE's. A finished tree must have 0.
-- Guards: keystones, sockets, ascendancy and weapon-set nodes are never removed; main and
-- weapon-set point counts must not change; nodes whose AllocNode fails are skipped.
local lab = require("lab")
local A = lab.args()
assert(A.out, "need --out=PREFIX")
local T0 = os.clock()
local LIMIT = tonumber(A["time-limit"] or 500)
local ITER = tonumber(A.iters or 200)
local KMAX = tonumber(A.kmax or 12)
local NCANDS = tonumber(A.cands or 6)
local PATIENCE = tonumber(A.patience or 4)

local profile = lab.loadProfile(A.profile)
if A.skills then profile.skills = lab.split(A.skills) end
assert(#profile.skills > 0, "profile needs skills to score")

local stateFile = A.out .. ".state.json"
local state = A.resume and lab.readJSON(stateFile) or nil

local function setup(path)
	lab.load(path)
	lab.applyMechanics(profile)
	lab.applyStandardConfig(profile)
	lab.applyRage(profile)
end

local spec
local function mainCount()
	local c = 0
	for _, n in pairs(build.spec.allocNodes) do
		if not n.ascendancyName and n.type ~= "ClassStart" and (n.allocMode or 0) == 0 and n.isFreeAllocate == nil then c = c + 1 end
	end
	return c
end
local function wsSig()
	local a, b = 0, 0
	for _, n in pairs(build.spec.allocNodes) do if n.allocMode == 1 then a = a + 1 elseif n.allocMode == 2 then b = b + 1 end end
	return a .. ":" .. b
end
local function treeCounts() return { main = mainCount(), ws = wsSig() } end

---------------------------------------------------------------- load + guards
local guards
if state then
	setup(A.out .. ".xml")
	guards = state.guards
else
	setup(A.build)
	local r = lab.evaluator(profile)()
	guards = { spirit = math.min(r.defense.spiritUnreserved, 0) >= 0 and 0 or r.defense.spiritUnreserved,
		attr = r.attrDeficit, res = {}, main = mainCount(), ws = wsSig(), baseScore = r.score }
	-- Spirit: may not go below 0 unreserved (or below BASE if BASE is already negative)
	guards.spirit = math.min(0, r.defense.spiritUnreserved)
	for _, k in ipairs({ "fire", "cold", "lightning" }) do guards.res[k] = math.min(75, r.defense.res[k] or 0) end
	lab.say("BASE  %s", lab.summaryLine(r))
	if A["tree-from"] then
		-- read the donor's tree, then put it on BASE
		lab.load(A["tree-from"])
		local donor = build.spec:CreateUndoState()
		local donorName = build.spec.curAscendClassName
		setup(A.build)
		if build.spec.curAscendClassName ~= donorName then lab.log("WARN donor ascendancy " .. tostring(donorName) .. " differs from base") end
		build.spec:RestoreUndoState(donor)
		lab.applyQuests(profile) -- the donor's tree brings its own quest rewards
		lab.frames(3)
		lab.say("DONOR tree from %s: main=%d ws=%s (base main=%d ws=%s)", A["tree-from"], mainCount(), wsSig(), guards.main, guards.ws)
	end
end

local ev = lab.evaluator(profile)
local function violation(r)
	local v = 0
	for k, min in pairs(guards.res) do v = v + math.max(0, min - math.min(75, r.defense.res[k] or 0)) end
	v = v + math.max(0, guards.spirit - r.defense.spiritUnreserved)
	v = v + math.max(0, r.attrDeficit - guards.attr)
	return v
end
local function J(r) return r.score * 0.5 ^ (violation(r) / 5), violation(r) end
local function evalOv(ov) local r = ev(ov) local j, v = J(r) return j, v, r end
local function cur() return evalOv({}) end

---------------------------------------------------------------- tree moves
local BAD = state and state.bad or {}
local function swappable(n)
	return n.alloc and not lab.isQuest(n) and n.type ~= "Socket" and n.type ~= "Keystone" and not n.isJewelSocket and not n.containJewelSocket
		and not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "AscendClassStart" and (n.allocMode or 0) == 0
end

-- Best attribute choice (Str/Dex/Int) for the given attribute nodes. Needs real rebuilds, so only
-- run it on nodes the optimizer just added, plus once at the end over the whole tree.
local function pickAttributes(ids)
	local changed = 0
	for _, id in ipairs(ids) do
		local n = build.spec.allocNodes[id]
		if n and n.isAttribute and n.options then
			local bestJ, bestI = cur(), nil
			local curName = n.dn
			for i = 1, #n.options do
				if n.options[i].dn ~= curName then
					build.spec:SwitchAttributeNode(id, i) build.spec:BuildAllDependsAndPaths() lab.frames(1)
					local j = cur()
					if j > bestJ * 1.0001 then bestJ, bestI = j, i end
				end
			end
			local keep = bestI or build.spec:GetAttributeIndexForNodeId(id, curName)
			build.spec:SwitchAttributeNode(id, keep) build.spec:BuildAllDependsAndPaths() lab.frames(1)
			if bestI then changed = changed + 1 end
		end
	end
	return changed
end

-- Spend `budget` main points greedily by objective gained per point.
local function fill(budget)
	local target, added, guard = mainCount() + budget, {}, 0
	while mainCount() < target and guard < 200 do
		guard = guard + 1
		local left = target - mainCount()
		local base = cur()
		local best, bestG
		for id, n in pairs(build.spec.nodes) do
			if not n.alloc and not lab.isQuest(n) and not BAD[tostring(id)] and n.path and #n.path > 0 and #n.path <= left
				and n.modKey ~= "" and not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "AscendClassStart"
				and not n.isMultipleChoiceOption then
				-- a path through an already-allocated (weapon-set) node would convert it to a main
				-- point on AllocNode, silently moving weapon-set points into the main tree
				-- Also require the path to touch a main-tree node: a path that hangs off weapon-set nodes
				-- makes PoB re-mode those weapon-set nodes to main when it is allocated.
				local add, through, mainLink = {}, false, false
				for _, p in ipairs(n.path) do
					if p.alloc then through = true break end
					add[p] = true
					for _, l in ipairs(p.linked) do
						if l.alloc and (l.allocMode or 0) == 0 and not l.ascendancyName then mainLink = true end
					end
				end
				if not through and mainLink then
					local g = (evalOv({ addNodes = add }) - base) / #n.path
					if not bestG or g > bestG then best, bestG = n, g end
				end
			end
		end
		if not best then break end
		local before, ws0, snap = mainCount(), wsSig(), build.spec:CreateUndoState()
		build.spec:AllocNode(best) lab.frames(1)
		if mainCount() == before then BAD[tostring(best.id)] = true lab.log("ALLOCFAIL " .. tostring(best.dn))
		elseif wsSig() ~= ws0 then
			BAD[tostring(best.id)] = true
			lab.log("WSLEAK " .. tostring(best.dn) .. " " .. ws0 .. " -> " .. wsSig() .. " (undone)")
			build.spec:RestoreUndoState(snap) build.spec:BuildAllDependsAndPaths() lab.frames(1)
		else
			for _, p in ipairs(best.path) do added[#added + 1] = p.id end
		end
	end
	return added
end

-- Remove branches (cheapest objective loss per point first) until main count == target.
local function trimTo(target)
	while mainCount() > target do
		local base, best, bestLoss = cur(), nil, nil
		for _, n in pairs(build.spec.allocNodes) do
			if swappable(n) then
				local rem, ok = {}, true
				for _, d in ipairs(n.depends) do if not swappable(d) then ok = false break end rem[d] = true end
				if ok and #n.depends <= mainCount() - target then
					local loss = (base - evalOv({ removeNodes = rem })) / #n.depends
					if not bestLoss or loss < bestLoss then best, bestLoss = n, loss end
				end
			end
		end
		if not best then lab.log("WARN cannot trim further") break end
		build.spec:DeallocNode(best) lab.frames(1)
	end
end

local function report(tag)
	local j, v, r = cur()
	lab.say("%-8s J=%.4g viol=%.1f | %s | main=%d ws=%s | t=%.0fs", tag, j, v, lab.summaryLine(r), mainCount(), wsSig(), os.clock() - T0)
	return j, v, r
end

local function save(converged, it)
	lab.write(A.out .. ".xml", build:SaveDB("lab"))
	local j, v, r = cur()
	lab.write(stateFile, lab.json({
		guards = guards, tabu = state and state.tabu or {}, bad = BAD, iter = it, converged = converged,
		objective = j, violation = v, score = r.score, dps = r.dps, skills = r.skills, defense = r.defense,
		start = state and state.start or (A["tree-from"] or A.build), base = state and state.base or A.build,
		profile = A.profile, versions = lab.versions(), updated = os.date("!%Y-%m-%dT%H:%M:%SZ"),
	}))
end

---------------------------------------------------------------- fit donor tree to BASE's budget
if not state and A["tree-from"] then
	if mainCount() > guards.main then trimTo(guards.main)
	elseif mainCount() < guards.main then pickAttributes(fill(guards.main - mainCount())) end
	-- A start with a different point budget is not a fair comparison (more weapon-set points =
	-- free power) and the fit above cannot repair every case, so mark it unfit and stop.
	if mainCount() ~= guards.main or wsSig() ~= guards.ws then
		lab.say("DONOR UNFIT: after fitting main=%d ws=%s, base main=%d ws=%s. Use a donor at a similar level.", mainCount(), wsSig(), guards.main, guards.ws)
		lab.write(stateFile, lab.json({ guards = guards, converged = true, unfit = true, objective = 0, violation = 999, score = 0, dps = 0,
			defense = { ehp = 0, minMaxHit = 0 }, start = A["tree-from"], base = A.build, versions = lab.versions() }))
		lab.write(A.out .. ".xml", build:SaveDB("lab"))
		return
	end
end
state = state or { tabu = {}, start = A["tree-from"] or A.build, base = A.build }
state.tabu = state.tabu or {}
local target = { main = mainCount(), ws = wsSig() }
report("start")

---------------------------------------------------------------- main loop
local fails, it0 = 0, state.iter or 0
local converged = false
for it = it0 + 1, it0 + ITER do
	if os.clock() - T0 > LIMIT then lab.say("time limit reached; re-run with --resume") save(false, it - 1) return end
	local base = cur()
	local cands = {}
	for id, n in pairs(build.spec.allocNodes) do
		if swappable(n) and not state.tabu[tostring(id)] then
			local rem, ok = {}, true
			for _, d in ipairs(n.depends) do if not swappable(d) then ok = false break end rem[d] = true end
			if ok and #n.depends <= KMAX then
				cands[#cands + 1] = { n = n, k = #n.depends, loss = (base - evalOv({ removeNodes = rem })) / #n.depends }
			end
		end
	end
	table.sort(cands, function(a, b) return a.loss < b.loss end)
	local improved = false
	for ci = 1, math.min(NCANDS, #cands) do
		local c = cands[ci]
		local snap = build.spec:CreateUndoState()
		local name = c.n.dn
		build.spec:DeallocNode(c.n) lab.frames(1)
		local j, okPts = 0, false
		if wsSig() ~= target.ws then
			-- weapon-set nodes path through this branch; removing it would silently lose those points
			lab.log(string.format("SKIP %s: weapon-set points %s -> %s", name, target.ws, wsSig()))
		else
			local added = fill(target.main - mainCount())
			pickAttributes(added)
			j = cur()
			okPts = mainCount() == target.main and wsSig() == target.ws
			if not okPts then lab.log(string.format("PTSFAIL %s main %d/%d ws %s/%s", name, mainCount(), target.main, wsSig(), target.ws)) end
		end
		if okPts and j > base * 1.0005 then
			improved = true
			lab.say("SWAP it=%d  -%s (%d pts)  J %.4g -> %.4g (%+.2f%%)", it, name, c.k, base, j, (j / base - 1) * 100)
			lab.applyRage(profile)
			save(false, it)
			break
		else
			build.spec:RestoreUndoState(snap) build.spec:BuildAllDependsAndPaths() lab.frames(1)
			state.tabu[tostring(c.n.id)] = true
		end
	end
	if improved then fails = 0 else fails = fails + 1 end
	if fails >= PATIENCE then converged = true break end
	if it % 10 == 0 then report("it" .. it) end
end

---------------------------------------------------------------- finish
local ids = {}
for id, n in pairs(build.spec.allocNodes) do if n.isAttribute then ids[#ids + 1] = id end end
lab.say("attribute pass: %d nodes switched", pickAttributes(ids))
local j, v = report(converged and "final" or "paused")
if v > 0 then lab.say("WARNING: final tree still violates guards by %.1f (see README)", v) end
save(converged, state.iter or 0)
lab.say(converged and "CONVERGED %s.xml" or "PAUSED %s.xml", A.out)
