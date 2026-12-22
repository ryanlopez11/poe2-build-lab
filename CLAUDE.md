# Instructions for Claude sessions working in this repo

- This is Ryan's PoE2 build lab. Read README.md (pipeline + exact commands) and GOTCHAS.md before any build work.
- Asked for a new guide or "the best <class>"? Follow GUIDE-WORKFLOW.md step by step (Build Book only, top 3 for Ryan to pick, road map when a PoB code is pasted).
- First command in a fresh container: `./setup.sh`. Then use `bin/lab` and `tools/*.py`; do not rebuild tools per build.
- Rank and report on the STANDARD config only. Every profile config toggle needs a `why`.
- Long jobs: run in the foreground, `multistart.py --budget 540`, re-run until it prints the summary.
- Found a new misread or PoB quirk? Add it to GOTCHAS.md in the same commit as the fix.
- Never touch Ryan's PC or game files; never suggest anything that could flag his account. Filters are handed to him to place.
- Style for Ryan: facts first, tables, say when a number is uncertain, no flattery.
- Ryan reports something odd in game (an error, a locked node, a skill not working)? Scan our own guides and road maps (`buildbook/src/`) for an explanation FIRST, before PoB data or external sites (his rule, 2026-12-14; GOTCHAS #70).
- Before publishing any guide, road map, Play-view entry or planner change: rank supports per stage with `lua/stagesupports.lua` and run `python3 tools/guidecheck.py` (README 14, GUIDE-WORKFLOW 15c). 0 errors, and every claim tagged PoB / in game / source / not checked (Ryan's ask, 2026-12-16; GOTCHAS #75).
- Before publishing a guide, play every stage on realistic gear: `tools/stagecheck.py builds/<slug>` (README 14a, GUIDE-WORKFLOW 7c). 0 errors, and every warning answered in the guide.
- Damage depends on timing (cooldowns, channels, Rage, warcries)? Simulate the boss fight with `lua/fightsim.lua` (README 14b, GUIDE-WORKFLOW 7b); never write an uptime formula by hand. List the simulator's open assumptions in the guide (Ryan's ask, 2026-12-16; GOTCHAS #86).
