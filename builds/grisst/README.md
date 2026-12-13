# Grisst: level 14 Druid review (2026-12-13)

Ryan's own character, heading for Flame Breath Oracle. Source: `pob-code.txt` (PoB import, every socket group
was duplicated, GOTCHAS #37); `grisst.xml` is the same build with the copies removed. PoB 868135ae47.

| View | Rend DPS | TotalEHP | Smallest max hit | Life |
|---|---:|---:|---:|---:|
| Exported config | 58 | 334 | 255 | 401 |
| Standard (pinnacle boss, endgame res) | 58 | 357 | 273 | 401 |
| Leveling view (`profile-leveling.json`, Act 1 monsters lvl 16) | 326 | 714 | 382 | 382 |

Rend support swaps (leveling view, level 1 supports): see `out/` runs in the thread summary; best found:
Rapid Attacks I + Fire Attunement (+30.6%). Bleed I (+55.6% in PoB) is NOT in the 1.0 gemcutting list (GOTCHAS #39). Lightning Attunement is
−4.7% (removing it gains DPS).

Next points toward the FBO optimised tree: `bin/lab lua/nextpoints.lua --build=builds/grisst/grisst.xml
--target=builds/flame-breath-oracle/optimized-pob-code.txt --profile=builds/grisst/profile-leveling.json --points=20`.

## Update 2026-12-13 (second code, `now/`)

Ryan applied the Rend change (Rapid Attacks I + Fire Attunement). Same tree and gear. Leveling view: Rend 426 DPS
(+30.7%, as predicted). Code was double-imported again; `now/grisst.xml` keeps the first 10 groups.
Next 50 points: `out/grisst/next50.json` (not committed). Personal road-map guide:
https://claude.ai/artifact/4J1B1yqpJY3GeQdiyfgqSm
Flame Breath support removal (optimised tree, standard): Elemental Armament II -20%, Rapid Attacks II -11.2%,
Burgeon II / Momentum / Rageforged II 0% (PoB does not model channel length or Rage spent).
