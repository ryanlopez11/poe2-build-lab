# Grisst: level 14 Druid review (2026-12-13)

Ryan's own character, heading for Flame Breath Oracle. Source: `pob-code.txt` (PoB import, every socket group
was duplicated, GOTCHAS #49); `grisst.xml` is the same build with the copies removed. PoB 868135ae47.

| View | Rend DPS | TotalEHP | Smallest max hit | Life |
|---|---:|---:|---:|---:|
| Exported config | 58 | 334 | 255 | 401 |
| Standard (pinnacle boss, endgame res) | 58 | 357 | 273 | 401 |
| Leveling view (`profile-leveling.json`, Act 1 monsters lvl 16) | 326 | 714 | 382 | 382 |

Rend support swaps (leveling view, level 1 supports): see `out/` runs in the thread summary; best found:
Rapid Attacks I + Fire Attunement (+30.6%). Bleed I (+55.6% in PoB) is NOT in the 1.0 gemcutting list (GOTCHAS #51). Lightning Attunement is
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

## Update 2026-12-14 (level 31 Oracle, Act 2 boss, `act2/`)

`act2/pob-code.txt` + `act2/grisst.xml` (not double-imported this time). Profile `profile-act2.json`: boss, enemy level 33
(approx), Act 1-2 quests on, no res penalty. Rend 734 DPS, life 776, res f/c/l/ch 88/80/55/0 (uncapped).
Concentrated Area instead of Fire Attunement on Rend: 883 DPS (+20.3%). Amulet with +40 life / +25% lightning res
instead of the current one: lightning max hit 1,804 -> 3,401, Rend -1.5%.
Oil Barrage (gem level 9, `act2/with-oil.xml`, Act 2 boss view): 1,758 DPS with Burgeon I + Rapid Attacks I.
Removing Rapid Attacks I -12.1%; Burgeon I 0% (PoB does not model channel ramp). Replacing Burgeon I:
Concentrated Area +31.4%, Elemental Armament II +15.1%, Living Lightning I +15.0%, Ambrosia I +14.9%, Elemental Armament I +12.0%.
2026-12-15: Ryan tested Burgeon I on Oil Barrage in game: "real bad". Concentrated Area is the only pick.

## Support ranking per stage (2026-12-16, `lua/stagesupports.lua`)

Every compatible support of the allowed tiers, then every 3-support set from the best 8-9. Hit and Run, Ambrosia
and Living Lightning excluded (PoB can't judge them fairly). Rage I scored at the Rage held (`--rage`).

| Code | Skill | Tiers | Rage held | Best set | vs guide's set |
|---|---|---|---|---|---|
| grisst.xml (lvl 14, leveling profile) | Rend, 2 slots | 1 | 30 | Rage I + Concentrated Area: 514 | Rapid Attacks I + Fire Attunement 426 (-17%) |
| act2/with-oil.xml (lvl 31, Act 2 boss) | Rend | 1-2 | 30 / 15 | Rage I + Concentrated Area + Elemental Armament II: 1,315 / 1,158 | Rapid Attacks I + Fire Attunement 828 |
| act2/with-oil.xml | Oil Barrage | 1-2 | - | Concentrated Area + Elemental Armament II + Rapid Attacks I: 2,655 | Burgeon I + Rapid Attacks I 1,758 (-34%) |
| now-lvl.xml (lvl 48, profile-48boss) | Rend | 1-4 | 30 | Rage I + Concentrated Area + Rapid Attacks II: 5,368 (Oil Barrage 17,804) | current 4,099 (Oil Barrage 13,599) |
| now-lvl.xml | Rend | 1-4 | 15 | Concentrated Area + Rapid Attacks II + Cold Attunement 4,746; with Rage I 4,732 but Oil Barrage 15,695 | |
| now-lvl.xml | Oil Barrage | 1-4 | - | Concentrated Area + Cold Attunement + Rapid Attacks II: 14,578 | current 13,599 (-6.7%) |
| lvl60/grisst.xml (lvl 60, profile-53boss, enemy ignited by Flame Breath) | Rend, 3 sockets (4th at 64), Rage II kept (`--keep`), Rageforged and Hourglass excluded | 1-5 | 30 | Rage II + Concentrated Area + Immolate 6,408; 4 sockets + Close Combat II 7,565 | current Rage II + Conc + Rapid Attacks II 6,218 |
| lvl60/grisst.xml | Oil Barrage, 4 sockets | 1-5 | - | Concentrated Area + Immolate + Elemental Armament II + Elemental Focus 26,924 (Close Combat II ties, but only up close) | current Rapid Attacks I + Conc + EA II 20,778 (-23%) |

Fire Attunement is only +4% on Rend with Glyph Howl (cold and physical added damage). PoB doesn't count Ferocious
Roar's Rage without Raging Cry, so the "no Rage support" rows assume 0 Rage. Flame Breath (52+) not ranked yet: no
code with it; Rageforged, Burgeon and Momentum can't be measured in PoB.
