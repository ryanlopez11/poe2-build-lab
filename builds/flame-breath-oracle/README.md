# Flame Breath Oracle: verified numbers (toolkit validation build)

Source: `pob-code.txt` (the 1.0 Flame Breath Oracle code from the earlier project). Evaluated 2026-12-13 with
PoB 868135ae47 (v0.25.0), LuaJIT 2460b3ff, standard config v1, `profile.json`. These numbers are the regression
check when PoB is updated (README "Updating Path of Building").

**2026-12-22, PoB fe64d19f40 (v0.27.0), standard config v2.** Current regression numbers. Tables further down marked
2026-12-13 are from 0.25 unless listed here.

| View | Flame Breath DPS | TotalEHP | Smallest max hit |
|---|---:|---:|---:|
| Ladder tree (`pob-code.txt`) | 707,994 | 5,706 | |
| Optimised (`optimized-pob-code.txt`) | 670,047 | 6,923 | 3,218 |

The drop from 747,923 is Blazing Critical (GOTCHAS #101), not a nerf: 0.27 gave it its own checkbox and it lasts 5 s after a
Rend crit. Gear re-tested: Kaom's Heart +13.4% score, Crown of Eyes -7.4%, Astramentis -18.1%, Yoke to rare amulet -24% DPS.
Uptime 0.653 on the ladder bar. Budget kit not re-run (its hand-written items were never saved): the guide's 188k is 670k x 0.28.

Flame Breath supports (uptime included, PoB counts Burgeon II's ramp and Momentum as 0; the ignited boss is assumed):

| Set | DPS |
|---|---:|
| Ladder: Burgeon II, Momentum, Rageforged II, Elemental Armament II, Rapid Attacks II | 437,764 |
| Same with Concentrated Area for Rapid Attacks II | 506,998 |
| Concentrated Area, Rageforged II, Elemental Armament II, Deliberation, Burgeon II | 607,835 |
| ... Rapid Attacks II for Burgeon II | 684,228 |
| ... Immolate / Elemental Focus for Burgeon II (both stop its own ignite) | 704,352 / 757,948 |

## Evaluation (`lua/eval.lua --sweep`), 2026-12-13, PoB 0.25

| View | Flame Breath DPS | TotalEHP | Smallest max hit | Life | ES |
|---|---:|---:|---:|---:|---:|
| Exported config, cooldown cap ON (PoB stock) | 7,052 | 5,323 | 2,564 | 1,878 | 706 |
| Exported config, cooldown cap OFF | 958,176 | 5,323 | 2,564 | 1,878 | 706 |
| **Standard config + profile** | **815,602** | **5,706** | **2,637** | 1,878 | 832 |

* 958,176 matches the CombinedDPS stored in the code itself exactly, so the pipeline reproduces the earlier result.
* ES 706 → 832: the Tribal Medicine choice reward was never applied before (GOTCHAS #2).
* Sweep on top of standard: enemy chilled +13.8% (not assumed: nothing in the build chills bosses reliably),
  nearby enemies +1.6%, everything else 0.

## Optimizer (`tools/multistart.py`, defence = sqrt(EHP × smallest max hit), weight 0.5)

| Tree | DPS | TotalEHP | Smallest max hit | Score |
|---|---:|---:|---:|---:|
| Player tree | 815,602 (789,940 with Rageforged's Rage cost, 2026-12-16) | 5,706 | 2,637 | 3.861e7 |
| Optimised (`optimized-pob-code.txt`) | 772,313 (−5.3%; 747,923 with Rageforged's Rage cost) | 6,923 (+21%) | 3,218 (+22%) | 4.032e7 (+4.4%) |

4 swaps, all guards met, weapon-set points unchanged (24:22). With the old life+ES metric the optimizer would
not have seen most of this defence gain. Whether −5% damage for +21% EHP is the right trade is a judgement
call; raise `defense.weight` or lower it in the profile to move it.

Only one real tree was available, so multi-start was validated with the optimised tree as a second start
(converges to the same result) and with deliberately mismatched donors (rejected as unfit). It has not yet
been run on several different ladder trees.

## Gear check highlights (`lua/gearcheck.lua`)

| Test | Score | DPS | EHP |
|---|---:|---:|---:|
| Kaom's Heart instead of Voll's Protector | +15.6% | 0 | +30.3% |
| Crown of Eyes in helmet | −7.8% | −1.4% | −19.2% |
| Astramentis in amulet | −19.6% | −21.8% | +5.4% |
| Weapon: best addition (Adds Lightning, top tier) | +35.0% | | |

Chaos resistance is the smallest max hit, so +chaos res is a top addition on most slots.

## Worth-it check (2026-12-13, for Ryan's Grisst)

Ladder (poe.ninja, Conquerors of Wraeclast, latest snapshot): **20 of 1,099 Oracles** use Flame Breath (1.8%);
3 are level 90+ (91, 90, 90). 19 of 20 also use Rend; 90% use a rare Talisman; 50% wear Crown of Eyes (a trap
per the gear check above). poe.ninja's own DPS column for them tops out at 373k (their configs, not comparable).

Gear dependence (optimised tree, standard config). One slot emptied / replaced at a time:

| Change | DPS | EHP |
|---|---:|---:|
| Weapon → mid-tier rare Maji Talisman (55% phys, 12-22 phys, 55-95 fire, 14% AS, keeps +30 Spirit rune) | −49% | 0 |
| Yoke of Suffering → rare amulet (life, res, 12% ele) | −24% | +1% |
| Voll's Protector → rare body | 0 | −14% |
| Weapon swap (Chiming Staff) removed | −47% | 0 |

The swap's value is Sigil of Power, which is the Chiming Staff **base implicit**, so any Chiming Staff gives it.
Budget kit (talisman, amulet, body, helmet, gloves all mid-tier rares, cumulative): **216k DPS (−72%)**, EHP 6,068 (−12%).
Items were written by hand as "mid-tier" guesses; prices were not checked.

Model dependence: stock PoB caps Flame Breath by its 6 s cooldown → **6,198 DPS** standard. The lab number assumes
the channel is not capped (patch 0001) and takes channel uptime and Rage from the fight simulator (`lua/fight.lua`, README 14b), which plays the bar with PoB's numbers (GOTCHAS #84-#86). Uptime: 0.621 on the ladder bar (Eternal Rage only), 0.835 with Rage II on Rend in place of Close Combat II, **0.954 with Ferocious Roar + Raging Cry** added (56 Rage from a boss's 20 Power; Eternal Rage then adds nothing on bosses). Before 2026-12-16 a hand formula put the cooldown after the channel (0.735).
PoB lists Rage cost 360/min (6/s); if the channel is extended at R/6 s instead, uptime drops ~10-12%. Not verified in game.

Game data check (poe2db, 2026-12-13, https://poe2db.tw/us/Flame_Breath): Rage cost ignored for the first 4 s (+0-1 s
from quality), then 6 Rage/s, 50% less while Empowered (consumes a Power Charge), cooldown 6 s, minimum channel 3 s.
At 42 max Rage: Empowered + 20% quality = 4+1+42/3 = 19 s = the fight simulator's breath length exactly (16.7 s with Rageforged II's average 7); not Empowered = 11-12 s (-12 to -15%).

**In game (Ryan, Grisst level ~52, 2026-12-16, quality 5%, Rageforged I on Flame Breath):** about **7 s** without a Power Charge and **11 s** Empowered. Explained by Rageforged I spending 10 of his 30 Rage at the start: 4 + 20/6 = 7.3 s, 4 + 20/3 = 10.7 s. Game data confirmed; the model subtracts the Rageforged spend (I = 10, II = 7 average; now read from the support's stats by `lua/fight.lua`). Endgame DPS 815,602 -> 789,940 (-3.1%), optimised 772,313 -> 747,923 (-3.2%), uptime 0.760 -> 0.735 (GOTCHAS #82).
The build gets Power Charges from "25% chance to gain a Power Charge on Critical Hit" + Forced Outcome (all hits crit).
Updated guide (Claude Doc): https://claude.ai/artifact/RkvE28pTVdgW4hGFDmVHKL
