#!/bin/sh
# Regression test for lua/fight.lua against what Ryan measured in game on Grisst (level 56 code, 30 Rage,
# Rageforged I, quality 5): Flame Breath lasts ~11 s Empowered and ~7 s without a Power Charge, and the best
# boss rotation is Ferocious Roar for full Rage, then breathe (GOTCHAS #82, #84, #85).
cd "$(dirname "$0")/../.." || exit 1
B=$PWD/builds/grisst/lvl56/grisst.xml
P=$PWD/builds/grisst/profile-53boss.json
run() { bin/lab "$PWD/lua/fightsim.lua" --build="$B" --profile="$P" "$@" 2>/dev/null; }
fail=0
check() { echo "$1" | grep -q "$2" || { echo "MISSED: $3"; fail=1; }; }
a=$(run --skills="Flame Breath,Rend,Ferocious Roar")
check "$a" "Flame Breath ends (1[01]\.[0-9]s)" "Empowered breath 10-11.9 s (Ryan: ~11 s)"
check "$a" "builders, in order: Ferocious Roar" "Roar chosen as Rage builder (Ryan: Roar for full Rage)"
b=$(run --skills="Flame Breath,Rend,Ferocious Roar" --assume="empowered=false")
check "$b" "Flame Breath ends (7\.[0-9]s)" "breath without Power Charge 7-7.9 s (Ryan: ~7 s)"
c=$(run --skills="Flame Breath,Rend")
check "$c" "filler: Rend" "without Roar, Rend (Rage II) refills"
[ $fail = 0 ] && echo "fightsim regression: matches in-game timings"
exit $fail
