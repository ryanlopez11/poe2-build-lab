-- supportorder.lua: greedy support order for a skill (added as a new group if the build lacks it).
-- Usage: bin/lab lua/supportorder.lua --build=B --profile=P --skill="Gas Grenade" --level=5 [--tier=2] [--slots=3]
--        [--exclude="Multishot I,..."] [--sub=N active skill entry]
-- Prints: best 1st support, best 2nd given the 1st, ... with the DPS after each, plus the runner-up at each step.
-- Tier 0 gems (tier unknown in PoB, GOTCHAS #51) are skipped.
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
profile.skills = { A.skill }
lab.load(A.build)
local byName = {}
for id, gd in pairs(build.data.gems) do if not byName[gd.name] then byName[gd.name] = { id = id, gd = gd } end end
local function gemEntry(name, level)
  local c = assert(byName[name], "unknown gem " .. name)
  return { nameSpec = c.gd.name, gemId = c.id, skillId = c.gd.grantedEffectId, level = level or 1, quality = 0, enabled = true,
    enableGlobal1 = true, enableGlobal2 = true, count = 1, qualityId = "Default" }
end
local g
for _, sg in ipairs(build.skillsTab.socketGroupList) do if sg.gemList[1] and sg.gemList[1].nameSpec == A.skill then g = sg end end
if not g then
  g = { label = "", enabled = true, gemList = { gemEntry(A.skill, tonumber(A.level or 1)) }, mainActiveSkill = 1, mainActiveSkillCalcs = 1,
        set1 = true, set2 = true, set3 = true, slotEnabled = true }
  table.insert(build.skillsTab.socketGroupList, g)
end
g.gemList = { g.gemList[1] }
build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local ev = lab.evaluator(profile)
local function eval()
  build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
  if A.sub then g.mainActiveSkill = tonumber(A.sub) build.buildFlag = true lab.frames(1) end
  return ev().dps
end
local base = eval()
lab.say("%s (level %s): no supports %.1f DPS", A.skill, A.level or 1, base)
local excl = {}
for _, n in ipairs(lab.split(A.exclude)) do excl[n] = true end
local maxTier = tonumber(A.tier or 2)
local cands = {}
for _, c in pairs(byName) do
  local gd = c.gd
  if gd.grantedEffect and gd.grantedEffect.support and (gd.Tier or 0) >= 1 and gd.Tier <= maxTier and not excl[gd.name] then cands[#cands + 1] = gd.name end
end
table.sort(cands)
local chosen, prev = {}, base
for slot = 1, tonumber(A.slots or 3) do
  local best, second = nil, nil
  for _, nm in ipairs(cands) do
    local used = false
    for _, c in ipairs(chosen) do if c == nm then used = true end end
    if not used then
      g.gemList[slot + 1] = gemEntry(nm, 1)
      local ok, d = pcall(eval)
      if ok then
        if not best or d > best.d then second = best best = { n = nm, d = d } elseif not second or d > second.d then second = { n = nm, d = d } end
      end
    end
  end
  if not best then break end
  g.gemList[slot + 1] = gemEntry(best.n, 1)
  chosen[#chosen + 1] = best.n
  lab.say("  %d. %-26s (tier %s) -> %.1f DPS (%+.1f%%)   runner-up: %s %+.1f%%", slot, best.n, tostring(byName[best.n].gd.Tier), best.d,
    (best.d / prev - 1) * 100, second and second.n or "-", second and (second.d / prev - 1) * 100 or 0)
  prev = best.d
end
