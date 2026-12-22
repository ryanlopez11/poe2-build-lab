#!/usr/bin/env bash
# The Build Book's one paste box, in a real browser. Skipped where Playwright isn't installed (the GitHub runner).
set -euo pipefail
cd "$(dirname "$0")"
node -e "require('playwright')" 2>/dev/null || { echo "skipped: no Playwright"; exit 0; }
node paste.js
