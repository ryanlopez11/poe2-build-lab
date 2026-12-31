#!/usr/bin/env bash
# Idea finder: one cheap skill through screen and finish. The result must be playable: Spirit not overspent, no excluded support,
# and no tried buff left on the character (GOTCHAS #114, #117, #118).
# Then granted skills: found, measured with their item, and an ascendancy's skill stays with its ascendancy (GOTCHAS #121-124).
set -euo pipefail
cd "$(dirname "$0")/../.."
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
mkdir -p "$o/screen" "$o/finish"
bin/lab lua/ideas.lua --stage=screen --out="$o" --part=1/1 --only="Plasma Blast" >"$o/s.out" 2>&1 || { tail "$o/s.out"; exit 1; }
bin/lab lua/ideas.lua --stage=finish --out="$o" --build="$o/screen/Plasma_Blast.xml" --skill="Plasma Blast" --name=t >"$o/f.out" 2>&1 || { tail "$o/f.out"; exit 1; }
G="Guillotine,Explosive Concoction,Bone Blast,Plasma Blast,Liberator's Chariot"
bin/lab lua/ideas.lua --stage=screen --out="$o" --kind=granted --only="$G" >"$o/g.out" 2>&1 || { tail "$o/g.out"; exit 1; }
mkdir -p "$o/ascend"
bin/lab lua/ideas.lua --stage=ascend --out="$o" --build="$o/screen/Explosive_Concoction.xml" --skill="Explosive Concoction" >"$o/a.out" 2>&1 || { tail "$o/a.out"; exit 1; }
bin/lab lua/ideas.lua --stage=finish --out="$o" --build="$o/screen/Guillotine.xml" --skill="Guillotine" --name=g >"$o/f2.out" 2>&1 || { tail "$o/f2.out"; exit 1; }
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
def src(n):
    r = json.load(open(f"{o}/screen/{n}.json"))
    return r, (r.get("source") or {}).get("kind"), (r.get("source") or {}).get("name")
for n, kind, name in (("Guillotine", "unique", "Apron of Emiran"), ("Bone_Blast", "base", "Bone Wand"), ("Explosive_Concoction", "ascendancy", "Pathfinder")):
    r, k, m = src(n)
    check(r["dps"] > 1000 and (k, m) == (kind, name), f"{n}: {r['dps']} from {k} {m}")
check("glory" in src("Liberator_s_Chariot")[0]["flags"], "Liberator's Chariot needs Glory")
check("flask charges" in src("Explosive_Concoction")[0]["flags"], "concoctions use flask charges")
rows = json.load(open(f"{o}/ascend/Explosive_Concoction.json"))["rows"]
check([r["name"] for r in rows] == ["Pathfinder"] and rows[0]["names"][0] == "Explosive Concoction", f"ascend: {[(r['name'], r['names']) for r in rows]}")
x = open(f"{o}/finish/g.xml").read()
check("Apron of Emiran" in x and x.count('label="Guillotine"') == 1, "finish lost the unique or the skill group")
if bad: sys.exit("FAIL: " + "; ".join(bad))
print("idea finder: skill measured and finished within Spirit and attributes")
P
