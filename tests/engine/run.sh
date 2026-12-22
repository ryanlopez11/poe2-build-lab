#!/usr/bin/env bash
# The Build Book's browser engine gives the lab's numbers (README "Live numbers").
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -x engine/build/engine-native ] || engine/build.sh --native >/dev/null
python3 tests/engine/run.py
