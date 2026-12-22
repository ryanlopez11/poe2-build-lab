# Meatloaf: Cyclone Duelist (Master at Arms)

Beginner guide for Ryan's friend (fresh Duelist, new to ARPGs). Build Book page: `buildbook/src/guides/meatloaf.md`.

Source: poe.ninja 1.0 ladder 18 Dec 2026 (`snapshots/2026-12-18-conquerorsofwraeclast-masteratarms-cyclone.json`), base character DuelPenetration (level 96).
Re-run 2026-12-22 on PoB 0.27.0 (fe64d19f40), standard config v2, profile `profile.json` (Cyclone, Rage from Rage I via the fight simulator).

| Build | DPS | EHP | Notes |
|---|---|---|---|
| Ladder Macdonc_X (PoB 0.25) | 199,713 | 11,476 | Eviscerate main; too fragile |
| Ladder DuelPenetration (PoB 0.25) | 167,974 | 39,998 | Base |
| Ladder cCraBbina (PoB 0.25) | 148,759 |  |  |
| Multistart tree (PoB 0.25) | 240,334 | 39,720 | `optimized-pob-code.txt` |
| + Conviction, best supports (`meatloaf-final.xml`) | 355,009 | 39,720 | `final-pob-code.txt` |
| Budget rares, all passives | 47,579 | 6,385 | `budget-pob-code.txt` |
| + Blood Price / +3 weapon / +3 amulet | 52,866 / 60,986 / 67,747 | 7,067 |  |

Stages (`stages.json`, `tools/stagebuild.py`): 12 Bloodied Blade 71, 22 Cyclone 443, 40 Cyclone 2,691, 62 Cyclone 12,197 (supports re-ranked; Heavy Swing and Brutality II became good in 0.27, GOTCHAS #103).
Fight simulator: hold Cyclone at every stage; finished fight DPS 356,149, Rage 43.3/44. Berserk drains 4.3% of life per second at full Rage (GOTCHAS #104).

Open: mana/life sustain while spinning (PoB: budget can't sustain), Rageforged on a mana channel, ascendancy notables 0% in PoB.

Regenerate: `bin/lab lua/buildplanner.lua --build=builds/meatloaf-cyclone/meatloaf-final.xml --plan=builds/meatloaf-cyclone/planner.json --order=out/meatloaf-cyclone/order.json --out="builds/meatloaf-cyclone/Meatloaf Cyclone Duelist.build"`; filters `python3 tools/filter.py builds/meatloaf-cyclone/filter.json` (needs `out/meatloaf-cyclone/gear.json` from gearcheck).
