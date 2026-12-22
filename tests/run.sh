#!/usr/bin/env bash
# Every lab test, side by side. Needs ./setup.sh first. Exit 1 if any fails.
cd "$(dirname "$0")/.." || exit 1
bin/lab lua/dumpgamedata.lua >/dev/null 2>&1 || { echo "FAIL dumpgamedata"; exit 1; }
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
pids=()
for t in tests/*/run.sh; do n=$(basename "$(dirname "$t")"); bash "$t" >"$o/$n" 2>&1 & pids+=("$!:$n"); done
fail=0
for p in "${pids[@]}"; do
  if wait "${p%%:*}"; then echo "PASS ${p#*:}"; else echo "FAIL ${p#*:}"; cat "$o/${p#*:}"; fail=1; fi
done
exit $fail
