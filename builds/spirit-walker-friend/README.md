# Ryan's friend's Minion Army Spirit Walker: level 33 road map (2026-12-14)

Plan: Maxroll "Minion Army Spirit Walker" by Helm Breaker (guide updated 2026-12-14), read from its public planner
profile `cm547b06` in the desktop browser pane. No ranking: the friend follows that guide, Ryan asked for a filter
(main ask) and a road map if the guide made sense. PoB 868135ae47 (v0.25.0), tree 1_0.

| File | What |
|---|---|
| `now.xml` | Friend's PoB code, decoded (character hash and item Unique IDs removed). Level 33, 44 nodes incl. class + ascendancy start |
| `maxroll-tree.py` | The guide's passive history in its own order (respec steps as add/remove), attribute choices |
| `maxroll-gems.json` | The guide's skill/support setups per stage (Maxroll gem ids, PoB names via `gameId`) |
| `late.xml` | `now.xml` with the guide's Late tree (133 nodes incl. 8 ascendancy), level 100 |
| `order.json` | Point order for `buildplanner.lua` = the guide's order (not `pointorder.lua`) |
| `planner.json`, `profile*.json`, `filter.json` | Planner plan, leveling view (Act 3), standard view for the gear check, filter spec |

| Item | Value |
|---|---|
| Tree vs guide | His 42 points = the guide's first 42, in order. Extra: none |
| Weapon-set points | None spent; the guide doesn't plan them |
| Leveling view (Act 3 monsters, Act 1-2 quests) | Wild Protector 3,228 DPS; life 607, ES 86; res f/c/l/ch 19/58/28/0; Spirit 71 free in the export (101 with quest choices) |
| Supports | Feeding Frenzy I in place of Minion Splash I: +30.6% single target (`supportcheck.lua`, tier 3). Splash is worth 0 in PoB (single target only) |
| Gear check (standard config) | Sceptre + minion levels top addition (+73% top tier, +47% next tier on score); Enfolding Dawn / Soul Mantle valued on EHP only (PoB doesn't count extra minions from Spirit) |
| Gem tiers | Skeletal Cleric tier 13 = level 52 (guide lists it at 50) |
| Name mismatch | 3rd-trial notable: PoB "The Mórrigan's Balance", Maxroll "The Catha's Balance" |

Filters: `out/spirit-walker-friend/gear-filter.json` = gear.json without the shield slot (the guide uses a second
sceptre in maps; a Shield slot would highlight every rare shield class).
