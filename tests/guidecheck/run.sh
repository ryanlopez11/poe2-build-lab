#!/bin/sh
# Regression test for tools/guidecheck.py: every known past error must still be caught.
cd "$(dirname "$0")/../.." || exit 1
out=$(python3 tools/guidecheck.py tests/guidecheck/known-errors.md tests/guidecheck/known-planner.json tests/guidecheck/known-bad.filter --ranking tests/guidecheck/rank-oil.json)
fail=0
for want in "SOURCE.*Rend" "BUFF.*Sigil of Power" "RANK.*Burgeon I" "TIER.*Oil Barrage tier 7" "UNLOCK.*tier 9 = 30" "ITEM.*Voll's Protector" "SUPPORT.*Rage I cannot support Herald of Ash" "QUEST.*Ignagduk" "SOCKETS.*Rend" "ROTATION.*Flame Breath" "FILTER.*Crimson Copper" "FILTER.*Not A Class"; do
  echo "$out" | grep -q "$want" || { echo "MISSED: $want"; fail=1; }
done
[ $fail = 0 ] && echo "guidecheck regression: all known errors caught"
exit $fail
