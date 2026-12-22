-- resnodes.lua: passive nodes with resistance within --maxdist points of the current tree, and the
-- damage each costs if you refund your least valuable nodes to pay for it.
-- Usage: bin/lab lua/resnodes.lua --build=FILE --profile=P.json [--maxdist=3] [--skill="Flame Breath"] [--paths] [--json=out.json]
-- --paths: print each path (taken node it starts from, then the nodes to take, with ids); --json: rows with node ids
-- (draw them with tools/pathimage.py so the player can find them on the tree).
local lab = require("lab")
local A = lab.args()
local profile = lab.loadProfile(A.profile)
lab.load(A.build)
lab.applyMechanics(profile) lab.applyStandardConfig(profile)
local maxd = tonumber(A.maxdist or 3)
local spec = build.spec
spec:BuildAllDependsAndPaths()
local calc = build.calcsTab:GetMiscCalculator()
local skill = A.skill or profile.skills[1]
local base = calc({}, false, nil, false)
local function dps(o) return lab.dpsOf(o, skill) end
local b = dps(base)
lab.say("%s %.0f DPS; res f/c/l/ch %d/%d/%d/%d (totals, no penalty in profile)", skill, b, base.FireResistTotal, base.ColdResistTotal, base.LightningResistTotal, base.ChaosResistTotal)
-- 1. resistance nodes in reach
local rows = {}
for id, n in pairs(spec.nodes) do
  if not n.alloc and not lab.isQuest(n) and n.pathDist and n.pathDist <= maxd and not n.ascendancyName and n.sd then
    local txt = table.concat(n.sd, " / ")
    if txt:match("Resistance") then
      local add = {} for _, p in ipairs(n.path or {}) do add[p] = true end
      local o = calc({ addNodes = add }, false, nil, false)
      rows[#rows + 1] = { name = n.dn, txt = txt, dist = n.pathDist,
        f = o.FireResistTotal - base.FireResistTotal, c = o.ColdResistTotal - base.ColdResistTotal,
        l = o.LightningResistTotal - base.LightningResistTotal, ch = o.ChaosResistTotal - base.ChaosResistTotal,
        d = (dps(o) / b - 1) * 100, path = {} }
      local r = rows[#rows]
      -- n.path runs from the target back to the first unallocated node; the taken neighbour is where it starts
      for i = #n.path, 1, -1 do local p = n.path[i] r.path[#r.path + 1] = { id = p.id, name = p.dn } end
      local first = n.path[#n.path]
      for _, l in ipairs(first.linked) do if l.alloc then r.from = { id = l.id, name = l.dn } break end end
    end
  end
end
table.sort(rows, function(x, y) return (x.f + x.c + x.l) / x.dist > (y.f + y.c + y.l) / y.dist end)
lab.say("\nRESISTANCE NODES within %d points (gain if you take the whole path)", maxd)
for _, r in ipairs(rows) do
  lab.say("%-28s %d pt  f%+d c%+d l%+d ch%+d  dmg %+.1f%%  [%s]", r.name, r.dist, r.f, r.c, r.l, r.ch, r.d, r.txt)
  if A.paths then
    local t = {} for _, p in ipairs(r.path) do t[#t + 1] = string.format("%s (%d)", p.name, p.id) end
    lab.say("      from %s (%d): %s", r.from and r.from.name or "?", r.from and r.from.id or 0, table.concat(t, " -> "))
  end
end
if A.json then lab.write(A.json, lab.json({ rows = rows })) end
-- 2. cheapest allocated nodes to refund (leaf nodes only: removing them does not cut the tree)
local cost = {}
for id, n in pairs(spec.nodes) do
  if n.alloc and not lab.isQuest(n) and not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "AscendClassStart" then
    local leaf = (#(n.depends or {}) <= 1)
    if leaf then
      local o = calc({ removeNodes = { [n] = true } }, false, nil, false)
      cost[#cost + 1] = { name = n.dn, d = (dps(o) / b - 1) * 100, txt = table.concat(n.sd or {}, " / "),
        f = o.FireResistTotal - base.FireResistTotal, l = o.LightningResistTotal - base.LightningResistTotal, c = o.ColdResistTotal - base.ColdResistTotal }
    end
  end
end
table.sort(cost, function(x, y) return x.d > y.d end)
lab.say("\nCHEAPEST NODES TO REFUND (leaf nodes, damage lost)")
for i = 1, math.min(10, #cost) do local r = cost[i]
  lab.say("%-28s dmg %+.1f%%  res f%+d c%+d l%+d  [%s]", r.name, r.d, r.f, r.c, r.l, r.txt) end
