-- combos.lua: DPS of named support combos on one skill group. Usage: bin/lab lua/combos.lua --build=B --profile=P --group=N --combos="A+B;C" [--sub=2 (active skill entry, e.g. crossbow ammo skills)]
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local ev = lab.evaluator(profile)
local g = build.skillsTab.socketGroupList[tonumber(A.group)]
local byName = {}
for id, gd in pairs(build.data.gems) do byName[gd.name] = byName[gd.name] or {id=id, gd=gd} end
local first = g.gemList[1]
for combo in A.combos:gmatch("[^;]+") do
  g.gemList = { first }
  for nm in combo:gmatch("[^+]+") do local c = byName[nm] assert(c, nm)
    g.gemList[#g.gemList+1] = { nameSpec=c.gd.name, gemId=c.id, skillId=c.gd.grantedEffectId, level=1, quality=0, enabled=true, enableGlobal1=true, enableGlobal2=true, count=1, qualityId="Default" } end
  build.skillsTab:ProcessSocketGroup(g) build.buildFlag = true lab.frames(1)
  if A.sub then g.mainActiveSkill = tonumber(A.sub) build.buildFlag=true lab.frames(1) end
  local r = ev()
  lab.say("%-50s DPS %.1f", combo, r.dps)
end
