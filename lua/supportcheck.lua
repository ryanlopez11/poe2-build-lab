-- supportcheck.lua: which support gems help a skill most, one swap at a time.
-- Usage: bin/lab lua/supportcheck.lua --build=FILE --profile=P.json [--group=1] [--tier=2]
-- For each support slot of socket group --group (default 1), tries every support gem with
-- Tier <= --tier in that slot (level 1, no quality) and prints the top 25 by DPS change, plus
-- the DPS change from removing each current support. Tier 0 in PoB data means "tier unknown"
-- (474 gems, including lineage supports and Bleed I-III), not "available from the start":
-- check in game before recommending one of those (GOTCHAS #39).
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local ev = lab.evaluator(profile)
local base = ev()
lab.say("BASE %s", lab.summaryLine(base))
local g = build.skillsTab.socketGroupList[tonumber(A.group or 1)]
local maxTier = tonumber(A.tier or 2)
local cands = {}
for id, gd in pairs(build.data.gems) do
  if gd.grantedEffect and gd.grantedEffect.support and (gd.Tier or 99) <= maxTier then cands[#cands+1] = {id=id, gd=gd} end
end
local function setGem(k, id, gd)
  g.gemList[k] = { nameSpec = gd.name, gemId = id, skillId = gd.grantedEffectId, level = 1, quality = 0, enabled = true,
    enableGlobal1 = true, enableGlobal2 = true, count = 1, qualityId = "Default" }
  build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
end
local orig = {}
for k, gem in ipairs(g.gemList) do orig[k] = gem end
local rows = {}
for slot = 2, #orig do
  for _, c in ipairs(cands) do
    setGem(slot, c.id, c.gd)
    local r = ev()
    rows[#rows+1] = {slot=slot, name=c.gd.name, tier=c.gd.Tier, pct=(r.dps/base.dps-1)*100, sc=(r.score/base.score-1)*100}
    g.gemList[slot] = orig[slot] build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
  end
end
-- also try removing each support
for slot = 2, #orig do
  table.remove(g.gemList, slot) build.skillsTab:ProcessSocketGroup(g) build.buildFlag=true lab.frames(1)
  local r = ev() lab.say("remove %s: DPS %+.1f%%", orig[slot].nameSpec, (r.dps/base.dps-1)*100)
  table.insert(g.gemList, slot, orig[slot]) build.skillsTab:ProcessSocketGroup(g) build.buildFlag=true lab.frames(1)
end
table.sort(rows, function(a,b) return a.pct > b.pct end)
for i = 1, math.min(25, #rows) do local r = rows[i] lab.say("slot %d (replacing %s) -> %-28s tier %s  DPS %+6.1f%%", r.slot, orig[r.slot].nameSpec, r.name, tostring(r.tier), r.pct) end
