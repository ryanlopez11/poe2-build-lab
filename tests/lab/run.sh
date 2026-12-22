#!/usr/bin/env bash
# Regression for the PoB 0.27 changes (GOTCHAS #100-#102).
set -euo pipefail
cd "$(dirname "$0")/../.."
b=builds/flame-breath-oracle; g=builds/flameblast-gemling
bin/lab tests/lab/test.lua --fbo=$b/optimized-pob-code.txt --fboprofile=$b/profile.json --gem=$g/optimized-pob-code.txt --gemprofile=$g/profile.json 2>/dev/null
