-- groups.lua: list every enabled skill group with its standard-config DPS (player and minion).
-- Usage: bin/lab lua/groups.lua --build=FILE   (use it to choose a profile's "skills")
local lab = require("lab")
local A = lab.args()
lab.load(A.build, A.name)
local profile = lab.loadProfile(nil)
lab.applyStandardConfig(profile)
local calc = build.calcsTab:GetMiscCalculator()
io.write("main=", tostring(build.mainSocketGroup), "\n")
for i, g in ipairs(build.skillsTab.socketGroupList) do
  if g.enabled ~= false and g.gemList[1] then
    local ok, out = pcall(calc, {mainSocketGroup=i}, false, nil, true)
    if ok and out then
      local m = out.Minion
      local names = {}
      for _, gm in ipairs(g.gemList) do names[#names+1] = gm.nameSpec end
      io.write(string.format("%2d %-24s comb=%-10.0f tot=%-10.0f full=%-10s minion=%s  [%s]\n", i, g.gemList[1].nameSpec,
        out.CombinedDPS or 0, out.TotalDPS or 0, tostring(out.FullDPS and math.floor(out.FullDPS)),
        m and string.format("%.0f/%.0f", m.CombinedDPS or 0, m.TotalDPS or 0) or "-", table.concat(names, ",")))
    else io.write(i, " err ", tostring(out), "\n") end
  end
end
