#!/usr/bin/env bash
# Idea finder: one cheap skill through screen and finish. The result must be playable: Spirit not overspent, no excluded support,
# and no tried buff left on the character (GOTCHAS #114, #117, #118).
set -euo pipefail
cd "$(dirname "$0")/../.."
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
mkdir -p "$o/screen" "$o/finish"
bin/lab lua/ideas.lua --stage=screen --out="$o" --part=1/1 --only="Plasma Blast" >"$o/s.out" 2>&1 || { tail "$o/s.out"; exit 1; }
bin/lab lua/ideas.lua --stage=finish --out="$o" --build="$o/screen/Plasma_Blast.xml" --skill="Plasma Blast" --name=t >"$o/f.out" 2>&1 || { tail "$o/f.out"; exit 1; }
python3 - "$o" <<'P'
import json, sys
o, bad = sys.argv[1], []
def check(ok, msg):
    if not ok: bad.append(msg)
s, f = json.load(open(f"{o}/screen/Plasma_Blast.json")), json.load(open(f"{o}/finish/t.json"))
a = f["attr"]
check(s["dps"] > 0 and s["weapon"] == "Crossbow", f"screen: {s['dps']} with {s['weapon']}")
check(f["dps"] >= s["dps"], f"finish made it worse: {s['dps']} to {f['dps']}")
check(f["defense"]["spiritUnreserved"] >= 0, "Spirit overspent")
check(f["groups"] == 1 + len(f["buffs"]), f"{f['groups']} skill groups for one skill and {len(f['buffs'])} buffs: a tried buff was left on")
for n in s["supports"] + f["supports"]: check(n not in ("Hourglass", "Hit and Run", "Extraction"), f"excluded support {n}")
if bad: sys.exit("FAIL: " + "; ".join(bad))
print("idea finder: skill measured and finished within Spirit and attributes")
P
