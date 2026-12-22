#!/usr/bin/env bash
# Regression for the PoB 0.27 changes (GOTCHAS #100-#102), plus a short optimiser run that must keep every quest reward.
set -euo pipefail
cd "$(dirname "$0")/../.."
b=builds/flame-breath-oracle; g=builds/flameblast-gemling; o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
bin/lab tests/lab/test.lua --fbo=$b/optimized-pob-code.txt --fboprofile=$b/profile.json --gem=$g/optimized-pob-code.txt --gemprofile=$g/profile.json 2>/dev/null
bin/lab lua/optimize.lua --build=$b/pob-code.txt --profile=$b/profile.json --out="$o/t" --iters=1 --cands=1 --kmax=1 >"$o/log" 2>&1 || { tail "$o/log"; exit 1; }
python3 - "$o/t.xml" <<'P'
import re, sys
nodes = set(re.search(r'<Spec [^>]*\bnodes="([^"]*)"', open(sys.argv[1]).read()).group(1).split(","))
want = {"34570", "46213", "17386", "22820", "49308", "14354", "52660", "49123", "9654", "61963", "30762", "61559", "7855", "64768", "48343", "55625"}
if want - nodes: sys.exit(f"FAIL: optimiser dropped quest rewards {sorted(want - nodes)}")
print("lab regression: optimiser keeps every quest reward")
P
