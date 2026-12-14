-- groupsprofile.lua: every enabled skill group's DPS under a profile (e.g. a leveling view), with hit details.
-- Usage: bin/lab lua/groupsprofile.lua --build=FILE --profile=P.json
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local calc = build.calcsTab:GetMiscCalculator()
for i, g in ipairs(build.skillsTab.socketGroupList) do
  if g.enabled ~= false and g.gemList[1] then
    local out = calc({ mainSocketGroup = i }, false, nil, false)
    local names = {}
    for _, gem in ipairs(g.gemList) do names[#names + 1] = gem.nameSpec end
    lab.say("%2d %-22s dps=%-8.1f hit=%-7.1f speed=%-5.2f hitChance=%-5.1f ignite=%-6.1f dot=%-6.1f [%s]", i, names[1],
      lab.dpsOf(out, names[1]), out.AverageHit or 0, out.Speed or 0, out.HitChance or 0, out.IgniteDPS or 0, out.TotalDotDPS or 0,
      table.concat(names, ","))
  end
end
local o = calc({}, false, nil, false)
lab.say("life=%d es=%d mana=%d spirit=%s str=%d dex=%d int=%d res f/c/l/ch=%d/%d/%d/%d", o.Life or 0, o.EnergyShield or 0, o.Mana or 0, tostring(o.Spirit), o.Str or 0, o.Dex or 0, o.Int or 0, o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, o.ChaosResist or 0)
