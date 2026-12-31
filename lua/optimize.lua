-- optimize.lua: swap search on the passive tree, starting from a real player's tree.
--
-- Usage:
--   bin/lab lua/optimize.lua --build=BASE --profile=P.json --out=out/x/start1 [--tree-from=DONOR]
--                            [--time-limit=500] [--iters=400] [--kmax=12] [--reach=14] [--cands=6] [--patience=4]
--                            [--new-jewels=0] [--style=swap] [--points=N] [--resume]
--
-- --points=N: grow BASE's tree to N main points first (idea finder: BASE has gear and an ascendancy but no tree yet).
-- BASE gives gear, gems, jewels and config. --tree-from replaces BASE's tree with DONOR's tree (same class) as the
-- starting point, so several top players' trees can be tried on one gear set (see tools/multistart.py). Two moves:
--   SWAP   remove the branch that costs least per point, refill the freed points greedily (long paths allowed)
--   REACH  walk to a far keystone, jewel socket or notable first, then trim the cheapest points elsewhere
-- A move is kept only if the objective improves. When nothing improves any more, everything that failed earlier is
-- tried once more on the finished tree. Stops after --time-limit seconds of CPU and saves state, so it can be
-- re-run with --resume in chunks (run in the foreground, ~9 minutes per chunk).
--
-- Objective = score * 0.5^(violation/5). score = DPS x uptime x D^w (lab.evaluator).
-- violation = elemental resistance below the BASE tree's (capped 75), Spirit below BASE's unreserved Spirit, unmet
-- attribute requirements beyond BASE's, and healing or mana that runs out sooner than on BASE (the score itself
-- doesn't see either). A finished tree must have 0.
-- Keystones: configs/keystones.json says which ones PoB judges fully; the rest are never added or removed.
-- Jewels: BASE's jewels move freely between sockets (radius jewels stay put). --new-jewels=N also lets the search
-- buy up to N extra rare jewels with 3 mods at an average roll; they are listed in the result.
-- Guards: ascendancy and weapon-set nodes are never changed; main and weapon-set point counts must not change;
-- nodes whose AllocNode fails are skipped.
local lab = require("lab")
local G = require("stagegear")
local A = lab.args()
assert(A.out, "need --out=PREFIX")
local T0 = os.clock()
local LIMIT = tonumber(A["time-limit"] or 500)
local ITER = tonumber(A.iters or 400)
local KMAX = tonumber(A.kmax or 12)
local NCANDS = tonumber(A.cands or 6)
local PATIENCE = tonumber(A.patience or 4)
local REACH = tonumber(A.reach or 14)
local LAZY = 24 -- nodes measured again per step; the others keep their last measured gain
local EXTRA = 4 -- REACH moves take this many points too many, so a cluster can be judged as a whole

local profile = lab.loadProfile(A.profile)
if A.skills then profile.skills = lab.split(A.skills) end
assert(#profile.skills > 0, "profile needs skills to score")
LAB_KEEPGROUPS, LAB_CRITAILMENT = profile.keepGroups, profile.critAilment -- idea finder (GOTCHAS #122, #123)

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

---------------------------------------------------------------- keystone rules
local RULES = lab.readJSON(lab.ROOT .. "/configs/keystones.json").keystones
local own = profile.optimize or {}
assert(not (own.add or own.drop or own.keep) or own.why, "profile.optimize needs a why")
local function setRule(list, field, v)
	for _, name in ipairs(list or {}) do RULES[name] = RULES[name] or {} RULES[name][field] = v end
end
setRule(own.add, "add", true) setRule(own.drop, "drop", true) setRule(own.keep, "drop", false)
local function mayAdd(n) return n.type ~= "Keystone" or (RULES[n.dn] or {}).add == true end
local function mayDrop(n) return n.type ~= "Keystone" or (RULES[n.dn] or {}).drop == true end

---------------------------------------------------------------- jewels
-- The jewels are one pool. An allocated socket holds one jewel of the pool; every free socket shows the next spare
-- jewel, so PoB counts it as soon as the search tries that socket. Radius jewels keep their socket.
local J_ = { pool = {}, pinned = {}, seat = {}, new = 0 }
local function socketNode(id) return build.spec.nodes[id] end
local function mainSocket(n) return n and n.type == "Socket" and not n.ascendancyName and not n.sinister and (n.allocMode or 0) == 0 end
local function readJewels()
	for id, slot in pairs(build.itemsTab.sockets) do
		local it, n = build.itemsTab.items[slot.selItemId], socketNode(id)
		if it and n and n.alloc then
			if it.jewelRadiusIndex or not mainSocket(n) then J_.pinned[id] = true
			else J_.pool[#J_.pool + 1] = it.id end
		end
	end
	table.sort(J_.pool)
end
-- Put the pool into the allocated sockets (jewels already seated stay), show the best spare in the free ones.
local function seat()
	local open, used, ids = {}, {}, {}
	for id in pairs(build.itemsTab.sockets) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local n = socketNode(id)
		if mainSocket(n) and n.alloc and not J_.pinned[id] then
			local have = J_.seat[id]
			if have and not used[have] then used[have] = true else J_.seat[id] = nil open[#open + 1] = id end
		else J_.seat[id] = nil end
	end
	local spare = {}
	for _, j in ipairs(J_.pool) do if not used[j] then spare[#spare + 1] = j end end
	for _, id in ipairs(open) do J_.seat[id] = table.remove(spare, 1) end
	for _, id in ipairs(ids) do
		local n = socketNode(id)
		if mainSocket(n) and not J_.pinned[id] then
			local want = n.alloc and (J_.seat[id] or 0) or (spare[1] or 0)
			if build.itemsTab.sockets[id].selItemId ~= want then build.itemsTab.sockets[id]:SetSelItemId(want) end
		end
	end
	J_.spare = spare
	lab.frames(1)
end
local function clearSpares() -- before saving: a jewel shows only in the socket that uses it
	for id, slot in pairs(build.itemsTab.sockets) do
		local n = socketNode(id)
		if mainSocket(n) and not n.alloc and slot.selItemId ~= 0 then slot:SetSelItemId(0) end
	end
	lab.frames(1)
end
local function snapshot() return { tree = build.spec:CreateUndoState(), seat = copyTable(J_.seat) } end
local function restore(s)
	build.spec:RestoreUndoState(s.tree) build.spec:BuildAllDependsAndPaths()
	J_.seat = copyTable(s.seat) seat()
end

local function sustain(r) -- healing and mana while the first scored skill is used
	return lab.sustain(r.out, build.skillsTab.socketGroupList[lab.findGroups(profile.skills)[1].group].gemList[1])
end

---------------------------------------------------------------- load + guards
local guards
local function bigNames()
	local names = {}
	for _, n in pairs(build.spec.allocNodes) do if (n.type == "Keystone" or n.type == "Notable") and not n.ascendancyName and not lab.isQuest(n) then names[#names + 1] = n.dn end end
	table.sort(names)
	return names
end
if state then
	setup(A.out .. ".xml")
	guards = state.guards
else
	setup(A.build)
	local r = lab.evaluator(profile)()
	guards = { spirit = math.min(r.defense.spiritUnreserved, 0) >= 0 and 0 or r.defense.spiritUnreserved,
		attr = r.attrDeficit, res = {}, main = mainCount(), ws = wsSig(), baseScore = r.score, notables = bigNames() }
	-- Spirit: may not go below 0 unreserved (or below BASE if BASE is already negative)
	guards.spirit = math.min(0, r.defense.spiritUnreserved)
	for _, k in ipairs({ "fire", "cold", "lightning" }) do guards.res[k] = math.min(75, r.defense.res[k] or 0) end
	local su = sustain(r)
	-- keep BASE's healing up to 2% of life per second, and its mana up to 10 s of use (20 s if it never runs out):
	-- above that a flask and the pauses between packs cover it (same limits as lua/stagecheck.lua)
	guards.lifePct = math.min(su.lifeNetPct, 2)
	guards.manaSeconds = su.manaSeconds and math.min(su.manaSeconds, 10) or 20
	lab.say("BASE  %s", lab.summaryLine(r))
	lab.say("      without a flask: %+.1f%% of life per second, mana %s", su.lifeNetPct, su.manaSeconds and string.format("empty after %.0f s", su.manaSeconds) or "never runs out")
	readJewels()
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

if state then J_.pool, J_.new = state.jewels.pool, state.jewels.new for _, id in ipairs(state.jewels.pinned) do J_.pinned[id] = true end end
for id, slot in pairs(build.itemsTab.sockets) do
	local n = socketNode(id)
	if n and n.alloc and not J_.pinned[id] and mainSocket(n) and slot.selItemId > 0 then J_.seat[id] = slot.selItemId end
end
seat()

local ev = lab.evaluator(profile)
local function violation(r)
	local v = 0
	for k, min in pairs(guards.res) do v = v + math.max(0, min - math.min(75, r.defense.res[k] or 0)) end
	v = v + math.max(0, guards.spirit - r.defense.spiritUnreserved)
	v = v + math.max(0, r.attrDeficit - guards.attr)
	-- healing and mana may be up to a tenth worse than on BASE; a point of life per second counts as 5% resistance
	local su = sustain(r)
	v = v + 5 * math.max(0, guards.lifePct - 0.1 * math.abs(guards.lifePct) - su.lifeNetPct)
	v = v + math.max(0, 0.9 * guards.manaSeconds - (su.manaSeconds or 60))
	return v
end
local function J(r) return r.score * 0.5 ^ (violation(r) / 5), violation(r) end
local function evalOv(ov) local r = ev(ov) local j, v = J(r) return j, v, r end
local function cur() return evalOv({}) end

---------------------------------------------------------------- tree moves
local BAD = state and state.bad or {}
local function swappable(n)
	return n.alloc and not lab.isQuest(n) and mayDrop(n) and not n.isJewelSocket and not n.containJewelSocket and not J_.pinned[n.id]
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

-- The nodes to pay for `n`, or nil if the search may not take it.
local function pathTo(n, maxLen)
	if n.alloc or lab.isQuest(n) or BAD[tostring(n.id)] or not n.path or #n.path == 0 or #n.path > maxLen
		or n.ascendancyName or n.type == "ClassStart" or n.type == "AscendClassStart" or n.isMultipleChoiceOption
		or n.sinister or lab.lockedNow(n) or not mayAdd(n) then return end
	if n.type == "Socket" then if not J_.spare[1] then return end elseif n.modKey == "" then return end
	-- a path through an already-allocated (weapon-set) node would convert it to a main
	-- point on AllocNode, silently moving weapon-set points into the main tree
	-- Also require the path to touch a main-tree node: a path that hangs off weapon-set nodes
	-- makes PoB re-mode those weapon-set nodes to main when it is allocated.
	local add, mainLink = {}, false
	for _, p in ipairs(n.path) do
		if p.alloc or (p ~= n and p.type == "Keystone" and not mayAdd(p)) then return end
		add[p] = true
		for _, l in ipairs(p.linked) do
			if l.alloc and (l.allocMode or 0) == 0 and not l.ascendancyName then mainLink = true end
		end
	end
	return mainLink and add or nil
end

-- Take a node with its path. Returns the ids added, or nil (and undoes it) if PoB refuses or moves weapon-set points.
local function take(n)
	local before, ws0, snap, ids = mainCount(), wsSig(), snapshot(), {}
	for _, p in ipairs(n.path) do ids[#ids + 1] = p.id end
	build.spec:AllocNode(n) lab.frames(1)
	if mainCount() == before then BAD[tostring(n.id)] = true lab.log("ALLOCFAIL " .. tostring(n.dn)) return end
	if wsSig() ~= ws0 then
		BAD[tostring(n.id)] = true
		lab.log("WSLEAK " .. tostring(n.dn) .. " " .. ws0 .. " -> " .. wsSig() .. " (undone)")
		restore(snap) return
	end
	for _, id in ipairs(ids) do if socketNode(id).type == "Socket" then seat() break end end
	return ids
end

-- Last measured gain of taking a node with its whole path / loss of removing a branch. Measured in full on every
-- accepted tree; inside a move only the most promising entries are measured again.
local gains, losses = {}, {}
local anchors = {} -- removing these would drop weapon-set points that hang off them (PoB doesn't list those as dependents)
local SMALL = 5 -- small passives further away than this are only judged as part of the path to something bigger
local function big(n) return n.type == "Notable" or n.type == "Keystone" or n.type == "Socket" end
local function measureAll(maxLen)
	gains, losses, anchors = {}, {}, {}
	local base = cur()
	for id, n in pairs(build.spec.nodes) do
		local add = pathTo(n, big(n) and maxLen or SMALL)
		if add then gains[id] = evalOv({ addNodes = add }) - base end
	end
	return base
end
local function branch(n) -- everything that goes when n goes, or nil if something in it must stay
	if not swappable(n) or anchors[n.id] then return end
	local rem = {}
	for _, d in ipairs(n.depends) do if not swappable(d) then return end rem[d] = true end
	return rem, #n.depends
end

-- Spend `budget` main points greedily by objective gained per point.
local function fill(budget, maxLen)
	local target, added, guard, known = mainCount() + budget, {}, 0, setmetatable({}, { __index = gains })
	while mainCount() < target and guard < 200 do
		guard = guard + 1
		local left = math.min(target - mainCount(), maxLen or math.huge)
		local base, v0 = cur()
		local rows = {}
		for id, n in pairs(build.spec.nodes) do
			local add = pathTo(n, big(n) and left or math.min(left, SMALL))
			if add then rows[#rows + 1] = { n = n, add = add, est = known[id] and known[id] / #n.path or math.huge } end
		end
		table.sort(rows, function(a, b) if a.est ~= b.est then return a.est > b.est end return a.n.id < b.n.id end)
		local best, bestG
		for i, row in ipairs(rows) do
			-- with a guard broken, the node that repairs it is worth far more than it was before: measure all
			if i > LAZY and row.est ~= math.huge and v0 == 0 then break end
			local g = evalOv({ addNodes = row.add }) - base
			known[row.n.id] = g
			g = g / #row.n.path
			if not bestG or g > bestG then best, bestG = row.n, g end
		end
		if not best then break end
		for _, id in ipairs(take(best) or {}) do added[#added + 1] = id end
	end
	return added
end

-- Remove branches (cheapest objective loss per point first) until main count == target.
local function trimTo(target)
	local known = setmetatable({}, { __index = losses })
	while mainCount() > target do
		local base, rows = cur(), {}
		for id, n in pairs(build.spec.allocNodes) do
			local rem, k = branch(n)
			if rem and k <= mainCount() - target then rows[#rows + 1] = { n = n, rem = rem, k = k, est = known[id] or -math.huge } end
		end
		table.sort(rows, function(a, b) if a.est ~= b.est then return a.est < b.est end return a.n.id < b.n.id end)
		local best, bestLoss
		for i, row in ipairs(rows) do
			if i > LAZY / 2 and row.est ~= -math.huge then break end
			local loss = (base - evalOv({ removeNodes = row.rem })) / row.k
			known[row.n.id] = loss
			if not bestLoss or loss < bestLoss then best, bestLoss = row.n, loss end
		end
		if not best then lab.log("WARN cannot trim further") break end
		local snap, ws0 = snapshot(), wsSig()
		build.spec:DeallocNode(best) lab.frames(1)
		if wsSig() ~= ws0 then anchors[best.id] = true restore(snap)
		elseif #J_.pool > 0 then seat() end
	end
end

local function report(tag)
	local j, v, r = cur()
	lab.say("%-8s J=%.4g viol=%.1f | %s | main=%d ws=%s | t=%.0fs", tag, j, v, lab.summaryLine(r), mainCount(), wsSig(), os.clock() - T0)
	return j, v, r
end

local function jewelList()
	local l = {}
	for id, j in pairs(J_.seat) do l[#l + 1] = { socket = id, jewel = build.itemsTab.items[j].name, new = J_.newId and J_.newId[j] or nil, raw = build.itemsTab.items[j].raw } end
	table.sort(l, function(a, b) return a.socket < b.socket end)
	return l
end
local function save(converged, it)
	local j, v, r = cur()
	local jewels, names = jewelList(), bigNames()
	clearSpares()
	lab.write(A.out .. ".xml", build:SaveDB("lab"))
	seat()
	local pins = {} for id in pairs(J_.pinned) do pins[#pins + 1] = id end
	lab.write(stateFile, lab.json({
		guards = guards, tabu = state and state.tabu or {}, bad = BAD, iter = it, pass = state and state.pass, converged = converged,
		objective = j, violation = v, score = r.score, dps = r.dps, skills = r.skills, defense = r.defense,
		sustain = sustain(r), notables = names, baseNotables = guards.notables, seated = jewels,
		jewels = { pool = J_.pool, new = J_.new, newId = J_.newId, pinned = pins },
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
if not state and A.points then
	local n = tonumber(A.points) - mainCount()
	assert(n > 0, "--points is below BASE's own count")
	pickAttributes(fill(n, REACH))
	-- a bare character may lack attributes for its gems; the finished one may not
	guards.attr, guards.main = 0, mainCount()
	local ids = {}
	for id, node in pairs(build.spec.allocNodes) do if node.isAttribute then ids[#ids + 1] = id end end
	pickAttributes(ids)
end
state = state or { tabu = {}, start = A["tree-from"] or A.build, base = A.build }
state.tabu = state.tabu or {}
local target = { main = mainCount(), ws = wsSig() }
report("start")

---------------------------------------------------------------- extra jewels
-- An extra rare jewel a player could buy or make: the base and 3 mods that help this build most, average rolls.
local function makeJewel()
	local socket
	for id in pairs(build.itemsTab.sockets) do
		local n = socketNode(id)
		if mainSocket(n) and not n.alloc and (not socket or id < socket.id) then socket = n end
	end
	local slot, level = build.itemsTab.sockets[socket.id].slotName, build.characterLevel
	local function try(item) return (evalOv({ addNodes = { [socket] = true }, repSlotName = slot, repItem = item })) end
	local bestRaw, bestJ
	for _, name in ipairs({ "Ruby", "Emerald", "Sapphire", "Diamond" }) do
		local base = assert(G.baseNamed(name), name)
		local groups, have, count = G.groups(base, level, 0, data.itemMods.Jewel), {}, { Prefix = 0, Suffix = 0 }
		for _ = 1, 3 do
			local pick, pickJ, pickG
			for g, m in pairs(groups) do
				if count[m.type] < 2 then
					local t = { m } for _, h in ipairs(have) do t[#t + 1] = h end
					local it = G.item(G.raw(name, base, level, t))
					local j = it and try(it)
					if j and (not pickJ or j > pickJ or (j == pickJ and g < pickG)) then pick, pickJ, pickG = m, j, g end
				end
			end
			if not pick then break end
			have[#have + 1] = pick groups[pickG] = nil count[pick.type] = count[pick.type] + 1
			if not bestJ or pickJ > bestJ then bestJ, bestRaw = pickJ, G.raw(name, base, level, have) end
		end
	end
	return bestRaw
end
J_.newId = state.jewels and state.jewels.newId or {}
while J_.new < tonumber(A["new-jewels"] or 0) do
	J_.new = J_.new + 1
	local item = G.item((makeJewel():gsub("Stage Item", "New Jewel " .. J_.new, 1)))
	build.itemsTab:AddItem(item, true)
	J_.pool[#J_.pool + 1] = item.id J_.newId[item.id] = true
	lab.say("NEW JEWEL %d: %s", J_.new, table.concat(lab.split((item.raw:gsub("^.-Implicits: %d+\n", ""):gsub("\n", ","))), " / "))
	seat()
end

---------------------------------------------------------------- moves
local base
local function attempt(kind, id, name, apply)
	local snap = snapshot()
	local ok = apply()
	if ok and wsSig() ~= target.ws then
		-- weapon-set nodes path through this branch; removing it would silently lose those points
		lab.log(string.format("SKIP %s %s: weapon-set points %s -> %s", kind, name, target.ws, wsSig())) ok = false
	end
	local j = ok and cur() or 0
	if ok and mainCount() ~= target.main then lab.log(string.format("PTSFAIL %s %s main %d/%d", kind, name, mainCount(), target.main)) ok = false end
	if ok and j > base * 1.0005 then
		lab.say("%-5s -/+ %s  J %.4g -> %.4g (%+.2f%%)  t=%.0fs", kind, name, base, j, (j / base - 1) * 100, os.clock() - T0)
		lab.applyRage(profile)
		return true
	end
	restore(snap)
	lab.log(string.format("no %s %s %.4g t=%.0f", kind, name, j, os.clock() - T0))
	state.tabu[kind .. id] = true
	return false
end
local function swap(n)
	return attempt("SWAP", n.id, n.dn, function()
		build.spec:DeallocNode(n) lab.frames(1)
		if wsSig() ~= target.ws then anchors[n.id] = true return true end
		seat()
		pickAttributes(fill(target.main - mainCount()))
		return true
	end)
end
local function reach(n)
	return attempt("REACH", n.id, n.dn, function()
		local ids = take(n)
		if not ids then return false end
		for _, id in ipairs(fill(EXTRA)) do ids[#ids + 1] = id end
		trimTo(target.main)
		if mainCount() < target.main then for _, id in ipairs(fill(target.main - mainCount())) do ids[#ids + 1] = id end end
		pickAttributes(ids)
		return true
	end)
end

---------------------------------------------------------------- main loop
local fails, it0 = 0, state.iter or 0
state.pass = state.pass or 1
local converged, stale, passGain = false, true, false
for it = it0 + 1, it0 + ITER do
	if os.clock() - T0 > LIMIT then lab.say("time limit reached; re-run with --resume") save(false, it - 1) return end
	if stale then base = measureAll(REACH) stale = false else base = cur() end
	-- what the cheapest k points of the tree are worth, for judging how much a REACH move must bring in
	local cands = {}
	for id, n in pairs(build.spec.allocNodes) do
		local rem, k = branch(n)
		if rem and k <= KMAX then
			losses[id] = losses[id] or (base - evalOv({ removeNodes = rem })) / k
			cands[#cands + 1] = { n = n, k = k, loss = losses[id] }
		end
	end
	table.sort(cands, function(a, b) if a.loss ~= b.loss then return a.loss < b.loss end return a.n.id < b.n.id end)
	local cheap = cands[math.min(#cands, 10)] and cands[math.min(#cands, 10)].loss or 0
	local moves = {}
	for _, c in ipairs(cands) do
		if #moves >= NCANDS then break end
		if not state.tabu["SWAP" .. c.n.id] then moves[#moves + 1] = { f = swap, n = c.n } end
	end
	local far = {}
	for id, g in pairs(gains) do
		local n = build.spec.nodes[id]
		if (n.type == "Keystone" or n.type == "Socket" or n.type == "Notable") and #n.path > 1 and not state.tabu["REACH" .. id] then
			far[#far + 1] = { f = reach, n = n, est = g - cheap * #n.path }
		end
	end
	table.sort(far, function(a, b) if a.est ~= b.est then return a.est > b.est end return a.n.id < b.n.id end)
	-- --style=swap: only SWAP moves in the first pass, a second route to a good tree for multistart.py
	for i = 1, (A.style == "swap" and state.pass == 1) and 0 or math.min(NCANDS, #far) do table.insert(moves, math.min(#moves + 1, 2 * i), far[i]) end
	local improved = false
	for _, m in ipairs(moves) do
		if m.f(m.n) then improved = true break end
		if os.clock() - T0 > LIMIT then break end
	end
	if improved then fails, stale, passGain = 0, true, true save(false, it) else fails = fails + 1 end
	if #moves == 0 or fails >= PATIENCE then
		-- moves that failed early may work on the finished tree: one more pass, until a whole pass changes nothing
		if state.pass > 1 and not passGain then converged = true break end
		state.pass, state.tabu, fails, passGain = state.pass + 1, {}, 0, false
		lab.say("pass %d", state.pass)
	end
	if it % 10 == 0 then report("it" .. it) end
end

---------------------------------------------------------------- finish
local ids = {}
for id, n in pairs(build.spec.allocNodes) do if n.isAttribute and (n.allocMode or 0) == 0 then ids[#ids + 1] = id end end
lab.say("attribute pass: %d nodes switched", pickAttributes(ids))
local j, v = report(converged and "final" or "paused")
if v > 0 then lab.say("WARNING: final tree still violates guards by %.1f (see README)", v) end
for _, x in ipairs(jewelList()) do lab.say("JEWEL %s in socket %d%s", x.jewel, x.socket, x.new and " (NEW: not in BASE)" or "") end
save(converged, state.iter or 0)
lab.say(converged and "CONVERGED %s.xml" or "PAUSED %s.xml", A.out)
