-- spiritrank.lua: rank every skill that reserves Spirit (and fits the free Spirit) by what it adds to the profile.
-- Usage: bin/lab lua/spiritrank.lua --build=FILE --profile=P.json --free=40 [--tier=14] [--level=14] [--addspirit=40]
-- --only="War Banner,Attrition": just these. --set=k=v,...: config inputs (banner planted, valour).
-- --addspirit: Spirit the character has that PoB doesn't see (1.0's Gemcrust Skull: PoB's quest list still has the
-- pre-1.0 Interlude reward, GOTCHAS #99). Without it PoB over-reserves and silently drops the new skill (0% everywhere).
-- Adds each candidate alone as a new socket group (gem level --level, capped by its data), runs the profile's
-- evaluator (fight simulator included) and prints score / damage / EHP change. Uses PoB's own numbers, so a buff
-- that needs a config condition PoB doesn't set (minions, charges, on-kill effects) shows 0%: say "not measured".
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
-- --set="bannerPlanted=true,bannerValour=20": config inputs some buffs need (say which in the answer)
for kv in (A.set or ""):gmatch("[^,]+") do
	local k, v = kv:match("^%s*(.-)%s*=%s*(.-)%s*$")
	if v == "true" then v = true elseif v == "false" then v = false else v = tonumber(v) or v end
	build.configTab.input[k] = v
end
if A.set then build.configTab:BuildModList() build.buildFlag = true lab.frames(2) end
if A.addspirit then
	local cm = build.configTab.input.customMods or ""
	build.configTab.input.customMods = cm .. "\n+" .. A.addspirit .. " to Spirit"
	build.configTab:BuildModList() build.buildFlag = true lab.frames(2)
end
print(string.format("Spirit %s, unreserved %s", tostring(build.calcsTab.mainOutput.Spirit), tostring(build.calcsTab.mainOutput.SpiritUnreserved)))
local ev = lab.evaluator(profile)
local base = ev()
print("BASE " .. lab.summaryLine(base))
local free, maxTier, lvl = tonumber(A.free or 40), tonumber(A.tier or 14), tonumber(A.level or 14)
local have = {}
for _, g in ipairs(build.skillsTab.socketGroupList) do for _, gm in ipairs(g.gemList) do have[gm.nameSpec or ""] = true end end
local rows = {}
for id, gd in pairs(build.data.gems) do
	local ge = gd.grantedEffect
	if ge and not ge.support and (not A.only or ("," .. A.only .. ","):find("," .. gd.name .. ",", 1, true)) and (gd.Tier or 0) >= 1 and gd.Tier <= maxTier and not have[gd.name] and ge.levels then
		local L = math.min(lvl, #ge.levels)
		local res = ge.levels[L] and ge.levels[L].spiritReservationFlat
		if res and res > 0 and res <= free then
			local g = { enabled = true, gemList = { { nameSpec = gd.name, gemId = id, skillId = gd.grantedEffectId, level = L, quality = 0,
				enabled = true, enableGlobal1 = true, enableGlobal2 = true, count = 1, qualityId = "Default" } }, label = "", slot = nil, source = nil }
			table.insert(build.skillsTab.socketGroupList, g)
			build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(2)
			local ok, r = pcall(ev)
			-- by identity: PoB may have put a group of its own after this one (GOTCHAS #118)
			local list = build.skillsTab.socketGroupList
			for i = #list, 1, -1 do if list[i] == g then table.remove(list, i) end end
			build.buildFlag = true lab.frames(2)
			if ok and r then
				local parts = {}
				for k, v in pairs(r.skills) do parts[#parts + 1] = string.format("%s %+.1f%%", k, (v / math.max(base.skills[k] or 1, 1e-9) - 1) * 100) end
				table.sort(parts)
				rows[#rows + 1] = { name = gd.name, tier = gd.Tier, spirit = res, s = (r.score / base.score - 1) * 100,
					e = (r.defense.ehp / base.defense.ehp - 1) * 100, up = r.uptime or 0, txt = table.concat(parts, ", ") }
			end
		end
	end
end
table.sort(rows, function(a, b) return a.s > b.s end)
for _, r in ipairs(rows) do
	print(string.format("%-26s tier %2d  spirit %3d  score %+6.1f%%  EHP %+5.1f%%  uptime %.3f  %s", r.name, r.tier, r.spirit, r.s, r.e, r.up, r.txt))
end
