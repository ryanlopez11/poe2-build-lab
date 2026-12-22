-- api.lua: the questions the Build Book can ask the engine. One global, ENGINE(json) -> json.
-- Request {cmd=..., ...}; answer {ok=true, r=...} or {ok=false, error="plain text", trace=...}.
-- All scoring goes through the lab's own lua/lab.lua, so the page and the lab can't disagree (tests/engine).
local json = require("dkjson")
local lab = require("lab")
local fight = require("fight")
local calcs = build.calcsTab.calcs
lab.ROOT = "../lab"
lab.log = function() end
lab.boot = function() end -- prelude.lua already booted PoB

local api = {}
local contexts = {}   -- { name, profile, config, lab state } in the order the page asked for them
local history = {}    -- XML before each apply, for undo
local TYPES = { "Physical", "Fire", "Cold", "Lightning", "Chaos" }

local function fail(msg) error({ plain = msg }, 0) end
local function clean(s) return s and StripEscapes(tostring(s)) or nil end
local function num(v) if type(v) == "number" and v == v and v > -math.huge and v < math.huge then return v end end

---------------------------------------------------------------- recalculating
-- PoB's own misc calculator without its extra base pass and Full DPS roll-up, which the lab doesn't read
local function calculator(override, _, _, skipEHP)
	local env = calcs.initEnv(build, "CALCULATOR", override)
	env.triggerSourceCache = {}
	calcs.perform(env, skipEHP)
	return env.player.output
end

-- PoB redraws its window tables on every frame (about 0.3 s). Nothing here is drawn, so do only the part that
-- changes numbers: one main pass, which also adds and drops the skills that items and passives grant.
-- tests/engine checks the results against PoB's full frame.
local function recalc()
	local tab = build.calcsTab
	local function pass()
		wipeGlobalCache()
		tab.mainEnv = calcs.initEnv(build, "MAIN")
		calcs.perform(tab.mainEnv)
	end
	for _, node in pairs(build.spec.nodes) do node.finalModList = node.modList end
	pass()
	local charms = build.itemsTab:ReconcileCharmSlots(tab.mainEnv.player.output.CharmLimit)
	if build.skillsTab:ReconcileSocketGroupWeaponSets(tab.mainEnv) or charms then
		pass()
		build.skillsTab:CacheSocketGroupWeaponSetValidity(tab.mainEnv)
	end
	tab.mainOutput = tab.mainEnv.player.output
	tab.mainOutput.SkillDPS = tab.mainOutput.SkillDPS or {} -- PoB reads it when it stores a build
	tab.miscCalculator = { calculator }
	build.buildFlag = false
end
lab.frames = recalc -- the lab asks for PoB frames after each config change

---------------------------------------------------------------- contexts (boss / now / ...)
-- Everything that differs between two contexts: PoB's config lists and the lab's per-profile globals.
local function useContext(c)
	local ct = build.configTab
	ct.input = c.input
	local set = ct.configSets[ct.activeConfigSetId]
	set.input = c.input
	-- placeholders hold the enemy's damage and level for the chosen boss type; the calculation reads them
	ct.placeholder, set.placeholder = c.placeholder, c.placeholder
	ct.modList, ct.enemyModList, ct.enemyLevel = c.modList, c.enemyModList, c.enemyLevel
	LAB_NOCDCAP, LAB_EXTRAMODS = c.nocap, c.extra
	lab.releaseModel, lab.pelletModel = c.release, c.pellet
end

-- The evaluator can rebuild the config mods for a new channel time; keep the lists that go with that value
local function rememberMods(c)
	c.modList, c.enemyModList = build.configTab.modList, build.configTab.enemyModList
end

-- Skills the build has out of the profile's list; falls back to the build's main skill.
local function presentSkills(names)
	local out = {}
	for _, n in ipairs(names or {}) do
		if pcall(lab.findGroups, { n }) then out[#out + 1] = n end
	end
	if #out == 0 then
		local g = build.skillsTab.socketGroupList[build.mainSocketGroup]
		local first = g and g.gemList[1] and g.gemList[1].nameSpec
		if not first then fail("This code has no skills in it.") end
		out[1] = first
	end
	return out
end

-- PoB walks the whole tree again after every single node it takes or drops. Quest rewards hang off nothing, so for a
-- batch of them once at the end is enough (saves 2-3 s per kept change).
local function batchNodes(f, ...)
	local spec = build.spec
	spec.BuildAllDependsAndPaths = function() end
	local ok, err = pcall(f, ...)
	spec.BuildAllDependsAndPaths = nil -- back to the class's own
	spec:BuildAllDependsAndPaths()
	if not ok then error(err, 0) end
end
local applyQuests = lab.applyQuests
function lab.applyQuests(...) batchNodes(applyQuests, ...) end

-- Quest rewards are nodes on the tree since PoB 0.27. Codes made by it carry the ones the character has; older codes
-- have none, so take the standard list, minus what a character of that level usually hasn't done (typical levels, the
-- same list as tools/refresh_gear.py). One choice for all contexts, because they share the tree.
local QUEST_LEVELS = { ["Sisters of Garukhan"] = 28, ["Gemrot Skull"] = 38, ["The Flame Core"] = 40, ["Eye of Hinekora"] = 50,
	["Mysterious Vial"] = 57, ["Gemcrust Skull"] = 60 }
local questSource
local questChoice = {}   -- {name = true|false}: rewards the player ticked or unticked on the page
local function chooseQuests()
	for _, n in pairs(build.spec.allocNodes) do
		if lab.isQuest(n) then questSource = "code" return "from code" end
	end
	local out = {}
	questSource = "all"
	for name, level in pairs(QUEST_LEVELS) do
		if build.characterLevel < level then
			questSource = "level"
			out[name] = { value = false, why = "usually done around level " .. level }
		end
	end
	for name, has in pairs(questChoice) do out[name] = { value = has, why = "set by the player" } end
	return out
end

-- Full setup, exactly what lua/eval.lua does for one profile. Slow part: the Rage fight simulation.
local function setupContext(c, quests)
	local ct = build.configTab
	local set = ct.configSets[ct.activeConfigSetId]
	for _, k in ipairs({ "input", "placeholder" }) do -- each context owns its tables
		local own = {}
		for var, v in pairs(set[k]) do own[var] = v end
		ct[k], set[k] = own, own
	end
	fight.reset()
	c.profile = lab.loadProfile()
	for k, v in pairs(c.source) do c.profile[k] = v end
	c.profile.quests = quests
	c.profile.skills = presentSkills(c.source.skills)
	if c.profile.mechanics.rage == "channel" then
		local channel = c.profile.fight and c.profile.fight.channel or c.profile.skills[1]
		if not pcall(lab.findGroups, { channel }) then
			c.profile.mechanics = { noCooldownCap = c.profile.mechanics.noCooldownCap, pellets = c.profile.mechanics.pellets }
		end
	end
	lab.applyMechanics(c.profile)
	lab.applyStandardConfig(c.profile)
	lab.applyRage(c.profile)
	c.input, c.placeholder, c.modList, c.enemyModList, c.enemyLevel = ct.input, ct.placeholder, ct.modList, ct.enemyModList, ct.enemyLevel
	c.nocap, c.extra, c.release, c.pellet = LAB_NOCDCAP, LAB_EXTRAMODS, lab.releaseModel, lab.pelletModel
end

local function setupAll()
	local quests = chooseQuests()
	for _, c in ipairs(contexts) do setupContext(c, quests) end
	if launch.promptMsg then
		local m = clean(launch.promptMsg)
		launch.promptMsg = nil
		error(m, 0)
	end
end

---------------------------------------------------------------- snapshot
local function contextNumbers(c)
	useContext(c)
	wipeGlobalCache()
	local r = lab.evaluator(c.profile)()
	rememberMods(c)
	local o, main = r.out, c.profile.skills[1]
	-- skills the page also wants a number for; they don't count towards the score
	for _, name in ipairs(c.source.show or {}) do
		local ok, g = pcall(lab.findGroups, { name })
		if ok and not r.skills[name] then
			r.skills[name] = lab.dpsOf(calculator({ mainSocketGroup = g[1].group }, nil, nil, true), name)
		end
	end
	local t = {
		dps = r.skills, main = main, mainDps = r.skills[main], uptime = r.uptime, score = r.score,
		life = num(o.Life), es = num(o.EnergyShield), mana = num(o.Mana), armour = num(o.Armour), evasion = num(o.Evasion),
		ehp = num(o.TotalEHP), block = num(o.EffectiveBlockChance), spirit = num(o.Spirit), spiritFree = num(o.SpiritUnreserved),
		moveSpeed = num(o.EffectiveMovementSpeedMod), critChance = num(o.CritChance), critMulti = num(o.CritMultiplier),
		types = {}, split = {},
		heal = {
			LifeRegenRecovery = num(o.LifeRegenRecovery), EnergyShieldRecharge = num(o.EnergyShieldRecharge),
			EnergyShieldRechargeDelay = num(o.EnergyShieldRechargeDelay), LifeFlaskRecovery = num(o.LifeFlaskRecovery),
			LifeOnHitRate = num(o.LifeOnHitRate), LifeLeechGainRate = num(o.LifeLeechGainRate),
		},
	}
	for _, d in ipairs(TYPES) do
		t.types[d] = {
			maxHit = num(o[d .. "MaximumHitTaken"]), pool = num(o[d .. "TotalHitPool"]), armour = num(o[d .. "EffectiveAppliedArmour"]),
			res = num(o[d .. "Resist"]), resTotal = num(o[d .. "ResistTotal"]),
			pen = num(o[d .. "EnemyPen"]),
		}
		t.split[d] = num(o[d .. "StoredCombinedAvg"])
	end
	return t, o
end

local function requirement(gem, level)
	local ge = gem.gemData.grantedEffect
	local lv = ge.levels[level]
	if not lv then return nil end
	local r = { level = lv.levelRequirement or 0 }
	for _, a in ipairs({ "Str", "Dex", "Int" }) do
		r[a:lower()] = calcLib.getGemStatRequirement(r.level, gem.gemData["req" .. a] or 0, ge.support)
	end
	return r
end

-- Highest natural level the character may use (attributes are listed, not checked)
local function usableLevel(gem)
	local best = 1
	for l = 1, gem.gemData.naturalMaxLevel or 20 do
		local lv = gem.gemData.grantedEffect.levels[l]
		if lv and (lv.levelRequirement or 0) <= build.characterLevel then best = l end
	end
	return best
end

local function gemList()
	local out = {}
	for gi, g in ipairs(build.skillsTab.socketGroupList) do
		for i, gem in ipairs(g.gemList) do
			local e = { group = gi, index = i, name = gem.nameSpec, level = gem.level, quality = gem.quality or 0,
				enabled = g.enabled ~= false and gem.enabled ~= false, fromItem = g.source and true or false }
			if gem.gemData and gem.gemData.grantedEffect then
				e.support = gem.gemData.grantedEffect.support and true or false
				if not e.support then
					e.usableLevel = usableLevel(gem)
					e.req, e.usableReq = requirement(gem, gem.level), requirement(gem, e.usableLevel)
				end
			end
			out[#out + 1] = e
		end
	end
	return out
end

local function itemInfo(item)
	local lines = {}
	for _, list in ipairs({ item.enchantModLines or {}, item.runeModLines or {}, item.implicitModLines or {}, item.explicitModLines or {} }) do
		for _, l in ipairs(list) do
			if not l.variantList and item:CheckModLineVariant(l) then lines[#lines + 1] = clean(itemLib.formatModLine(l) or l.line) end
		end
	end
	return { name = item.title or item.name, base = item.baseName, rarity = item.rarity, type = item.type, quality = item.quality,
		level = item.requirements and item.requirements.level, lines = lines }
end

local function slotList()
	local out = {}
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		local item = build.itemsTab.items[slot.selItemId or 0]
		if item then
			local e = itemInfo(item)
			e.slot = slot.slotName
			e.jewelNode = slot.nodeId
			if not slot.nodeId or build.spec.allocNodes[slot.nodeId] then out[#out + 1] = e end
		end
	end
	return out
end

-- Rewards and whether they are counted, for the page's checklist (nil when the code itself says which ones it has)
local function questList()
	if questSource == "code" then return nil end
	local std, out = lab.readJSON(lab.ROOT .. "/configs/standard.json").quests, {}
	for id, n in pairs(build.spec.nodes) do
		if lab.isQuest(n) then
			local base = build.spec.tree.nodes[id]
			local gives = {}
			for i, l in ipairs(n.alloc and n.sd or (not base.isMultipleChoiceVariant and base.sd) or {}) do gives[i] = clean(l) end
			out[#out + 1] = { name = base.dn, from = std[base.dn].from, gives = gives, taken = n.alloc and true or false }
		end
	end
	table.sort(out, function(a, b) return a.from .. a.name < b.from .. b.name end)
	return out
end

local function points()
	local used, asc = build.spec:CountAllocNodes()
	return { used = used, ascendancy = asc }
end

-- A tried change can alter attack speed or cooldowns, and with them the simulated fight: play it again for this change
-- only. Returns the undo.
local function replayFight(c)
	if c.profile.mechanics.rage ~= "channel" then return function() end end
	local kept = { input = c.input, modList = c.modList, enemyModList = c.enemyModList }
	c.input = {}
	for k, v in pairs(kept.input) do c.input[k] = v end
	useContext(c)
	lab.dropFight()
	lab.applyRage(c.profile)
	rememberMods(c)
	return function()
		for k, v in pairs(kept) do c[k] = v end
		lab.dropFight()
	end
end

local function snapshot(light)
	local s = { level = build.characterLevel, class = build.spec.curClassName, ascendancy = build.spec.curAscendClassName,
		pob = launch.versionNumber, quests = questSource, canUndo = #history > 0, contexts = {}, order = {} }
	local first
	for i, c in ipairs(contexts) do
		local back = light and replayFight(c)
		local t, o = contextNumbers(c)
		if back then back() end
		t.profile = c.profile.name
		s.contexts[c.name], s.order[i], first = t, c.name, first or o
	end
	s.attrs = {}
	for _, a in ipairs({ "Str", "Dex", "Int" }) do s.attrs[a] = { have = first[a], need = first["Req" .. a] or 0 } end
	s.points = points()
	if not light then s.gems, s.slots, s.questList = gemList(), slotList(), questList() end
	return s
end

---------------------------------------------------------------- changes
-- Each returns a note (what was done) or raises a plain reason. Changes edit the build for real; tryChange puts it back.
local function parseItem(text)
	text = text:gsub("\r", "")
	local ok, item = pcall(function() return new("Item"):Item(text) end)
	if not ok or not item or not item.base then fail("I couldn't read that item. Hover it in game, press Ctrl+C, then paste all of it.") end
	return item
end

local change = {}
function change.item(c)
	local tab, slot = build.itemsTab, build.itemsTab.slots[c.slot or ""]
	if not slot then fail("There is no slot called " .. tostring(c.slot) .. ".") end
	if not c.item or c.item == json.null or c.item == "" then
		slot:SetSelItemId(0)
		return { text = c.slot .. " emptied" }
	end
	local item = parseItem(c.item)
	if not tab:IsItemValidForSlot(item, c.slot) then fail((item.title or item.name) .. " can't go in " .. c.slot .. ".") end
	local need = item.requirements and item.requirements.level or 0
	tab:AddItem(item, true)
	slot:SetSelItemId(item.id)
	return { text = (item.title or item.name) .. " in " .. c.slot, item = itemInfo(item),
		warn = need > build.characterLevel and ("Needs level " .. need .. "; this character is " .. build.characterLevel .. ".") or nil }
end

function change.gem(c)
	local g = build.skillsTab.socketGroupList[c.gem[1]]
	local gem = g and g.gemList[c.gem[2]]
	if not gem then fail("That gem isn't in this build.") end
	local warn
	if c.name then
		local err, data = build.skillsTab:FindSkillGem(c.name)
		if err or not data then fail("I don't know a gem called " .. c.name .. ".") end
		local support = data.grantedEffect.support and true or false
		if support ~= (gem.gemData and gem.gemData.grantedEffect.support and true or false) then
			fail(data.name .. (support and " is a support gem, so it can't replace a skill." or " is a skill, so it can't replace a support."))
		end
		gem.gemId, gem.nameSpec, gem.skillId = data.id, data.name, data.grantedEffectId
		gem.level = math.min(gem.level, data.naturalMaxLevel or gem.level)
	end
	if c.level then
		local ge = gem.gemData and gem.gemData.grantedEffect or gem.grantedEffect
		if not (ge and ge.levels[c.level]) then fail(gem.nameSpec .. " has no level " .. c.level .. ".") end
		gem.level = c.level
	end
	if c.quality then gem.quality = math.max(0, math.min(c.quality, 40)) end
	if c.enabled ~= nil then gem.enabled = c.enabled end
	build.skillsTab:ProcessSocketGroup(g)
	if gem.gemData and not gem.gemData.grantedEffect.support then
		local r = requirement(gem, gem.level)
		if r and r.level > build.characterLevel then warn = "Level " .. gem.level .. " needs character level " .. r.level .. "; this character is " .. build.characterLevel .. "." end
	end
	return { text = gem.nameSpec .. " level " .. gem.level, warn = warn }
end

local function nodeById(id)
	local n = build.spec.nodes[tonumber(id)]
	if not n then fail("Passive " .. tostring(id) .. " isn't on this tree.") end
	return n
end

function change.take(c)
	local names, before = {}, {}
	for id in pairs(build.spec.allocNodes) do before[id] = true end
	for _, id in ipairs(c.take) do
		local n = nodeById(id)
		if not n.alloc then
			if lab.isQuest(n) then fail(n.dn .. " is a quest reward, not a passive point.") end
			if lab.lockedNow(n) then fail(n.dn .. " is locked until a later ascendancy trial unlocks it.") end
			build.spec:AllocNode(n)
			if not n.alloc then fail(n.dn .. " can't be reached from this tree.") end
		end
	end
	local nodes = {}
	for id, n in pairs(build.spec.allocNodes) do
		if not before[id] then nodes[#nodes + 1] = id names[#names + 1] = n.dn end
	end
	table.sort(names)
	return { text = "Took " .. table.concat(names, ", "), took = nodes, cost = #nodes }
end

function change.refund(c)
	local names, nodes, before = {}, {}, {}
	for id, n in pairs(build.spec.allocNodes) do before[id] = n.dn end
	for _, id in ipairs(c.refund) do
		local n = nodeById(id)
		if lab.isQuest(n) then fail(n.dn .. " is a quest reward, not a passive point.") end
		if n.type == "ClassStart" or n.type == "AscendClassStart" then fail("The start of the tree can't be refunded.") end
		if n.alloc then build.spec:DeallocNode(n) end
	end
	for id, name in pairs(before) do
		if not build.spec.allocNodes[id] then nodes[#nodes + 1] = id names[#names + 1] = name end
	end
	table.sort(names)
	return { text = "Refunded " .. table.concat(names, ", "), refunded = nodes,
		warn = #nodes > #c.refund and "Also gives up the passives that were only connected through it." or nil }
end

function change.level(c)
	local l = math.floor(tonumber(c.level) or 0)
	if l < 1 or l > 100 then fail("Level must be 1 to 100.") end
	build.characterLevel = l
	return { text = "Character level " .. l }
end

local function applyChange(c)
	if c.slot then return change.item(c) end
	for _, k in ipairs({ "gem", "refund", "take" }) do if c[k] then return change[k](c) end end
	if c.level then return change.level(c) end
	fail("I don't understand that change.")
end

-- Undo record for the parts of the build the changes touch
local function remember(changes)
	local u = { slots = {}, gems = {} }
	for _, c in ipairs(changes) do
		if c.slot and build.itemsTab.slots[c.slot] then
			local s = build.itemsTab.slots[c.slot]
			u.slots[s] = u.slots[s] or s.selItemId
		elseif c.gem then
			local g = build.skillsTab.socketGroupList[c.gem[1]]
			local gem = g and g.gemList[c.gem[2]]
			if gem and not u.gems[gem] then
				u.gems[gem] = { group = g, level = gem.level, quality = gem.quality, gemId = gem.gemId, nameSpec = gem.nameSpec, skillId = gem.skillId, enabled = gem.enabled }
			end
		elseif c.take or c.refund then u.spec = u.spec or build.spec:CreateUndoState() end
	end
	u.items = {}
	for id in pairs(build.itemsTab.items) do u.items[id] = true end
	u.groups = { unpack(build.skillsTab.socketGroupList) }
	u.main, u.level = build.mainSocketGroup, build.characterLevel
	return u
end

local function putBack(u)
	if u.spec then build.spec:RestoreUndoState(u.spec) end
	for s, id in pairs(u.slots) do s:SetSelItemId(id) end
	for id in pairs(build.itemsTab.items) do if not u.items[id] then
		build.itemsTab.items[id] = nil
		for i, o in ipairs(build.itemsTab.itemOrderList) do if o == id then table.remove(build.itemsTab.itemOrderList, i) break end end
	end end
	-- PoB adds and drops item-granted skill groups while recalculating; put the original list back
	local list = build.skillsTab.socketGroupList
	for i = #list, 1, -1 do list[i] = nil end
	for i, g in ipairs(u.groups) do list[i] = g end
	for gem, o in pairs(u.gems) do
		gem.level, gem.quality, gem.gemId, gem.nameSpec, gem.skillId, gem.enabled = o.level, o.quality, o.gemId, o.nameSpec, o.skillId, o.enabled
		build.skillsTab:ProcessSocketGroup(o.group)
	end
	build.mainSocketGroup, build.characterLevel = u.main, u.level
end

local current -- snapshot of the build as it stands
local currentXML -- the same build as PoB saves it

-- PoB writes its sidebar numbers into a saved build, so it needs one full frame first
local function saveXML()
	if questSource ~= "code" then -- rewards we only assumed don't belong in the character's code
		batchNodes(function()
			for _, n in pairs(build.spec.nodes) do if lab.isQuest(n) and n.alloc then build.spec:DeallocNode(n) end end
		end)
	end
	useContext(contexts[1])
	build.buildFlag = true
	runCallback("OnFrame")
	return build:SaveDB("code")
end

local function deficits(before, after)
	local out = {}
	for _, a in ipairs({ "Str", "Dex", "Int" }) do
		local b, f = before.attrs[a], after.attrs[a]
		local miss = f.need - f.have
		if miss > 0 and miss > b.need - b.have then out[#out + 1] = string.format("%d more %s needed (%d of %d).", math.ceil(miss), a, f.have, f.need) end
	end
	return out
end

---------------------------------------------------------------- commands
local function loadXML(xml)
	launch.promptMsg = nil
	loadBuildFromXML(xml, "Build Book")
	runCallback("OnFrame")
	if launch.promptMsg then local m = clean(launch.promptMsg) launch.promptMsg = nil fail("Path of Building couldn't load this code: " .. m:sub(1, 300)) end
	calcs = build.calcsTab.calcs
	build.characterLevelAutoMode = false -- the level is the one in the code; PoB would guess it from the passives
	setupAll()
	useContext(contexts[1])
	recalc()
	current, currentXML = snapshot(), xml
	return current
end

local function decode(code)
	code = code:gsub("%s+", "")
	if code:match("^https?://") or code:match("^[%w%.]+%.%a+/") then fail("That is a link. Paste the code itself, or use the Copy button on that page.") end
	local raw = common.base64.decode(code:gsub("-", "+"):gsub("_", "/"))
	local xml = raw and #raw > 2 and Inflate(raw)
	if not xml or not xml:match("<PathOfBuilding2") then fail("That isn't a Path of Building code for PoE2. Copy all of it and try again.") end
	return xml
end

-- {code|xml, contexts=[{name, profile}], quests={name: true|false}} -> snapshot
function api.load(q)
	local list = {}
	for _, c in ipairs(q.contexts or {}) do list[#list + 1] = { name = c.name, source = c.profile } end
	if #list == 0 then list[1] = { name = "boss", source = { name = "Standard boss" } } end
	local xml = q.xml or decode(q.code or "")
	contexts, history, current, questChoice = list, {}, nil, q.quests or {}
	return loadXML(xml)
end

-- {changes=[...]} -> {before, after, notes, problems}; the build stays as it was.
function api.tryChange(q)
	if not current then fail("Load a character first.") end
	local u, notes, reasons = remember(q.changes), {}, {}
	local ok, err = xpcall(function()
		for i, c in ipairs(q.changes) do notes[i] = applyChange(c) if notes[i].warn then reasons[#reasons + 1] = notes[i].warn end end
		useContext(contexts[1])
		recalc()
		return snapshot(true)
	end, function(e) return type(e) == "table" and e or { trace = debug.traceback(e, 2) } end)
	putBack(u)
	if not ok then
		if err.plain then return { before = current, invalid = err.plain, notes = notes, problems = {} } end
		error(err.trace, 0)
	end
	for _, r in ipairs(deficits(current, err)) do reasons[#reasons + 1] = r end
	return { before = current, after = err, notes = notes, problems = reasons }
end

-- Same changes, kept. Reloads the build so the numbers are exactly those of a freshly pasted code.
function api.apply(q)
	if not current then fail("Load a character first.") end
	local u = remember(q.changes)
	local ok, err = pcall(function() for _, c in ipairs(q.changes) do applyChange(c) end end)
	if not ok then putBack(u) error(err, 0) end
	local new, old = saveXML(), currentXML
	history[#history + 1] = old
	return loadXML(new)
end

-- Slots the character has now: tree sockets that are taken, the first weapon set, other sets only when in use, and
-- no Ring 3 or extra charm slots without the modifier that gives them
local function usable(slot)
	if slot.nodeId then return build.spec.allocNodes[slot.nodeId] ~= nil end
	local holder = slot.parentSlot or slot
	if holder.weaponSet then return not slot.inactive and (holder.weaponSet == 1 or holder.selItemId ~= 0) end
	return slot.shown() and true or false
end

-- {item} -> every slot the pasted item fits in, with what is worn there now
function api.slotsFor(q)
	if not current then fail("Load a character first.") end
	local item, out = parseItem(q.item or ""), {}
	for _, slot in ipairs(build.itemsTab.orderedSlots) do
		if usable(slot) and build.itemsTab:IsItemValidForSlot(item, slot.slotName) then
			local worn = build.itemsTab.items[slot.selItemId or 0]
			out[#out + 1] = { slot = slot.slotName, worn = worn and (worn.title or worn.name) or nil }
		end
	end
	if #out == 0 then fail((item.title or item.name) .. " doesn't fit any slot of this character.") end
	return { item = itemInfo(item), slots = out }
end

-- Every passive the character could care about: {id, name, stats, type, taken, cost (points to reach), locked}
function api.nodes()
	if not current then fail("Load a character first.") end
	local out, asc = {}, build.spec.curAscendClassName
	for id, n in pairs(build.spec.nodes) do
		local own = not lab.isQuest(n) and (not n.ascendancyName or n.ascendancyName == asc)
		if own and n.dn and n.type ~= "ClassStart" and n.type ~= "AscendClassStart" and (n.alloc or n.path) then
			local stats = {}
			for i, l in ipairs(n.sd or {}) do stats[i] = clean(l) end
			out[#out + 1] = { id = id, name = n.dn, stats = stats, type = n.type, taken = n.alloc and true or false,
				cost = not n.alloc and #n.path or nil, alsoLost = n.alloc and #(n.depends or {}) > 1 and #n.depends - 1 or nil,
				ascendancy = n.ascendancyName, locked = lab.lockedNow(n) or nil, set = n.alloc and n.allocMode ~= 0 and n.allocMode or nil }
		end
	end
	table.sort(out, function(x, y) return x.name == y.name and x.id < y.id or x.name < y.name end)
	return out
end

-- {ids, refund} -> [{id, dps, uptime, ehp, minHit}] per passive, each on its own with the way there. PoB's node
-- override leaves the tree alone, so this is several times faster than tryChange, with the same damage and EHP. uptime is
-- the current fight's: only tryChange plays the fight again (GOTCHAS #120). Refunds: only
-- for passives nothing else hangs on (no alsoLost); PoB drops more than n.depends when a whole branch goes.
function api.measure(q)
	if not current then fail("Load a character first.") end
	local out = {}
	for i, id in ipairs(q.ids) do
		local n = nodeById(id)
		local set = {}
		for _, p in ipairs(not q.refund and n.path or { n }) do set[p] = true end
		out[i] = { id = id }
		for _, c in ipairs(contexts) do
			useContext(c)
			wipeGlobalCache()
			local r = lab.evaluator(c.profile)(q.refund and { removeNodes = set } or { addNodes = set })
			rememberMods(c)
			out[i][c.name] = { dps = r.skills[c.profile.skills[1]], uptime = r.uptime, ehp = num(r.defense.ehp), minHit = num(r.defense.minMaxHit) }
		end
	end
	useContext(contexts[1])
	return out
end

-- {quests={name: true|false}} -> snapshot. Not a change to the build, so there is nothing to undo.
function api.setQuests(q)
	if not current then fail("Load a character first.") end
	questChoice = q.quests or {}
	return loadXML(currentXML)
end

function api.undo()
	if #history == 0 then fail("Nothing to undo.") end
	return loadXML(table.remove(history))
end

function api.snapshot() return current or fail("Load a character first.") end

function api.exportCode()
	if not current then fail("Load a character first.") end
	return (common.base64.encode(Deflate(currentXML)):gsub("+", "-"):gsub("/", "_"))
end

-- Development only (tests call it through the native build)
function api.lua(q) return assert(load(q.lua))() end

function ENGINE(text)
	local q = json.decode(text)
	local ok, r = xpcall(function()
		local f = api[q and q.cmd or ""] or fail("Unknown command.")
		return f(q)
	end, function(e)
		if type(e) == "table" then return e end
		return { trace = debug.traceback(tostring(e), 2) }
	end)
	if ok then return json.encode({ ok = true, r = r }) end
	return json.encode({ ok = false, error = r.plain or "Path of Building hit an error on this one.", trace = r.trace })
end
