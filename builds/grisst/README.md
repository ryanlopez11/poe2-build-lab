# Grisst: level 14 Druid review (2026-12-13)

Ryan's own character, heading for Flame Breath Oracle. Source: `pob-code.txt` (PoB import, every socket group
was duplicated, GOTCHAS #37); `grisst.xml` is the same build with the copies removed. PoB 868135ae47.

| View | Rend DPS | TotalEHP | Smallest max hit | Life |
|---|---:|---:|---:|---:|
| Exported config | 58 | 334 | 255 | 401 |
| Standard (pinnacle boss, endgame res) | 58 | 357 | 273 | 401 |
| Leveling view (`profile-leveling.json`, Act 1 monsters lvl 16) | 326 | 714 | 382 | 382 |

Rend support swaps (leveling view, level 1 supports): see `out/` runs in the thread summary; best found:
Bleed I + Fire Attunement (+55.6%), with a third socket + Concentrated Area (+103%). Lightning Attunement is
−4.7% (removing it gains DPS). Bleed works because Blistering Bond lets fire damage add to Bleeding.

Next points toward the FBO optimised tree: `bin/lab lua/nextpoints.lua --build=builds/grisst/grisst.xml
--target=builds/flame-breath-oracle/optimized-pob-code.txt --profile=builds/grisst/profile-leveling.json --points=20`.
