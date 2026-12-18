# Meatloaf: Cyclone Duelist (Master at Arms)

Beginner guide for Ryan's friend (fresh Duelist, new to ARPGs). Build Book page: `buildbook/src/guides/meatloaf.md`.

Source: poe.ninja 1.0 ladder 18 Dec 2026 (`snapshots/2026-12-18-conquerorsofwraeclast-masteratarms-cyclone.json`), base character DuelPenetration (level 96).
PoB 0.25.0 (868135ae47), standard config, profile `profile.json` (Cyclone, Rage from Rage I via the fight simulator).

| Build | DPS | EHP | Notes |
|---|---|---|---|
| Ladder Macdonc_X | 199,713 | 11,476 | Eviscerate main; too fragile |
| Ladder DuelPenetration | 167,974 | 39,998 | Base |
| Ladder cCraBbina | 148,759 |  |  |
| Multistart tree | 240,334 | 39,720 | `optimized-pob-code.txt` |
| + Conviction, best supports (`meatloaf-final.xml`) | 300,693 | 39,720 | `final-pob-code.txt` |
| Budget rares, all passives | 39,951 | 6,385 | `budget-pob-code.txt` |
| + Blood Price / +3 weapon / +3 amulet | 44,390 / 51,354 / 57,153 | 7,067 |  |

Stages (`stages.json`, `tools/stagebuild.py`): 12 Bloodied Blade 74 (ranked set), 22 Cyclone 313, 40 Cyclone 2,200, 62 Cyclone 10,334.
Fight simulator: hold Cyclone at every stage; finished fight DPS 302,129, Rage 43.4/44.

Open: mana/life sustain while spinning (PoB: budget can't sustain), Rageforged on a mana channel, ascendancy notables 0% in PoB.

Regenerate: `bin/lab lua/buildplanner.lua --build=builds/meatloaf-cyclone/meatloaf-final.xml --plan=builds/meatloaf-cyclone/planner.json --order=out/meatloaf-cyclone/order.json --out="builds/meatloaf-cyclone/Meatloaf Cyclone Duelist.build"`; filters `python3 tools/filter.py builds/meatloaf-cyclone/filter.json` (needs `out/meatloaf-cyclone/gear.json` from gearcheck).
