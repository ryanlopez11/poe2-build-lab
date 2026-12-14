# Ryan's friend's Flameblast Gemling: level 13 review (2026-12-13)

Source: `pob-code.txt` (PoB import, every skill group twice, GOTCHAS #49); `friend.xml` = copies removed.
Leveling view: `profile-leveling.json` (Act 1-2 monsters, level 15). PoB 868135ae47.

| Item | Value |
|---|---|
| Level / class | 13 Mercenary, no ascendancy |
| Tree | 12 points: planner points 1-10 of `Flameblast Ignite Gemling.build` + Grenade Damage, Grenade Cooldown (planner 115/127, WS2) |
| Weapon-set points | none spent (4 expected from Act 1 quests) |
| Res f/c/l/ch | 16/29/10/0, life 247, Str/Dex/Int 18/36/35 |
| Explosive Grenade | 40 DPS bare -> 55 CA -> 68 CA+EA I -> 75 FA+CA |
| Incendiary Shot (pellet model, GOTCHAS #63) | FA: 21 DPS at 3 pellets / 47 at 7; +EA I 25 / 55; +Rapid Attacks I 28 / 63. Ignite I about +1-3%. Multishot I halves single target |
| Fragmentation Rounds (EA I + CA) | 14 DPS at 3 pellets / 34 at 7 (ice-shard explosion on frozen not modelled) |
| Frost Bomb | Elemental Exposure, about +25% fire damage (GOTCHAS #61) |
| Next points (nextpoints.lua, main tree only) | Str + Fire x3 about +40% |

Road map (Claude Doc): https://claude.ai/artifact/GuPATKicQ6rnr5pceGR3eR . Ryan chose to keep the existing level-1 planner file (it matches his first 10 points).
