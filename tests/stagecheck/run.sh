#!/usr/bin/env bash
# Realistic-stage checker: generated gear must stay close to a real character's, and the checks must fire.
set -euo pipefail
cd "$(dirname "$0")/../.."
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
bin/lab tests/stagecheck/gearfit.lua --build=builds/grisst/now-lvl.xml --skill=Rend --quality=typical >"$o/a" 2>/dev/null &
bin/lab tests/stagecheck/gearfit.lua --build=builds/grisst/lvl56/grisst.xml --skill=Rend --quality=typical >"$o/b" 2>/dev/null &
python3 tools/stagecheck.py builds/meatloaf-cyclone --only 12,22 --jobs 2 >"$o/m" 2>&1 || { cat "$o/m"; exit 1; }
python3 tools/stagecheck.py builds/grisst --only 14 --jobs 1 >"$o/g" 2>&1 || { cat "$o/g"; exit 1; }
wait
python3 - "$o" <<'P'
import re, sys
o = sys.argv[1]
def fail(m): sys.exit("FAIL: " + m)
for f in "ab":
    rows = {l.split("\t")[0]: [float(x) for x in l.split("\t")[3:]] for l in open(f"{o}/{f}") if l.count("\t") >= 7}
    real, gen = rows["real"], rows["typical"]
    for i, what, lo, hi in ((0, "DPS", .5, 2), (1, "life", .7, 1.4), (3, "EHP", .6, 1.6)):
        x = gen[i] / real[i]
        if not lo <= x <= hi: fail(f"generated gear gives {x:.2f}x the real character's {what}")
m, g = open(f"{o}/m").read(), open(f"{o}/g").read()
if not re.search(r"\| 22 \| WARN \| MANA \| Cyclone", m): fail("Cyclone's mana drain at 22 not reported")
if not re.search(r"\| 22 \| NOTE \| SWITCH \| Cyclone does [12]\.", m): fail("Bloodied Blade to Cyclone not compared")
# Rend is granted by the Talisman: its supports must count (GOTCHAS #105)
dps = float(re.search(r"\| 14 \| Rend \| [^|]+\| ([\d,]+)", g).group(1).replace(",", ""))
if dps < 400: fail(f"Rend at 14 scores {dps:.0f}: supports not applied")
print("stagecheck regression: gear fit, mana, switch and Talisman skills OK")
P
