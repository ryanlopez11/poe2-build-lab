#!/usr/bin/env bash
# Tree optimiser: two short runs that must keep every rule (GOTCHAS #14-22, #108).
# 1. Meatloaf (three jewels, Iron Reflexes): one round of moves. 2. A donor tree: the base's jewel must follow it.
set -euo pipefail
cd "$(dirname "$0")/../.."
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
m=builds/meatloaf-cyclone; f=builds/flame-breath-oracle
bin/lab lua/optimize.lua --build=$m/final-pob-code.txt --profile=$m/profile.json --out="$o/a" --iters=1 --cands=2 --reach=5 >"$o/a.out" 2>&1 & p1=$!
bin/lab lua/optimize.lua --build=$f/optimized-pob-code.txt --tree-from=$f/pob-code.txt --profile=$f/profile.json --out="$o/b" --iters=1 --cands=1 --reach=3 >"$o/b.out" 2>&1 & p2=$!
wait $p1 || { tail "$o/a.out"; exit 1; }
wait $p2 || { tail "$o/b.out"; exit 1; }
python3 - "$o" <<'P'
import json, re, sys
o, bad = sys.argv[1], []
def check(ok, msg):
    if not ok: bad.append(msg)
def nodes(x): return set(re.search(r'<Spec [^>]*\bnodes="([^"]*)"', open(f"{o}/{x}.xml").read()).group(1).split(","))
quests = {"34570", "46213", "17386", "22820", "49308", "14354", "52660", "49123", "9654", "61963", "30762", "61559", "7855", "64768", "48343", "55625"}
rules = json.load(open("configs/keystones.json"))["keystones"]
for x, jewels in (("a", 3), ("b", 1)):
    s = json.load(open(f"{o}/{x}.state.json")); g = s["guards"]
    out = open(f"{o}/{x}.out").read()
    first = float(re.search(r"^start\s+J=(\S+)", out, re.M).group(1))
    check(not quests - nodes(x), f"{x}: dropped quest rewards {quests - nodes(x)}")
    check(s["objective"] >= first * 0.999, f"{x}: result {s['objective']} is worse than the start {first}")
    check(s["violation"] == 0, f"{x}: guard violation {s['violation']}")
    last = re.findall(r"main=(\d+) ws=(\S+)", out)[-1]
    check(int(last[0]) == g["main"] and last[1] == g["ws"], f"{x}: point counts moved: {last} vs {g['main']} {g['ws']}")
    check(len(s["seated"]) == jewels, f"{x}: {len(s['seated'])} jewels in use, want {jewels}")
    check(len({j["jewel"] for j in s["seated"]}) == len(s["seated"]), f"{x}: a jewel is used twice")
    for k in g["notables"]:
        if k in rules and not rules[k]["drop"]: check(k in s["notables"], f"{x}: dropped keystone {k}")
    for k in s["notables"]:
        if k in rules and not rules[k]["add"]: check(k in g["notables"], f"{x}: added keystone {k}")
if bad: sys.exit("FAIL: " + "; ".join(bad))
print("optimise regression: points, quests, jewels and keystones kept, result not worse")
P
