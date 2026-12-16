#!/usr/bin/env bash
# Regression for GOTCHAS #87: the old Grisst planner listed Calculated Hunter (3rd trial) before open nodes.
cd "$(dirname "$0")/../.."
out=$(python3 tools/check_build.py tests/check_build/locked-before-open.build)
echo "$out" | grep -q "comes after trial-locked oracle_slow_crits1" || { echo "FAIL: locked-before-open not caught"; echo "$out" | head; exit 1; }
for f in builds/*/*.build; do python3 tools/check_build.py "$f" >/dev/null || { echo "FAIL: $f"; exit 1; }; done
echo "PASS check_build (locked nodes last; every shipped .build OK)"
