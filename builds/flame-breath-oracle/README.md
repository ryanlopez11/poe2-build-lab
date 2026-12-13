# Flame Breath Oracle: verified numbers (toolkit validation build)

Source: `pob-code.txt` (the 1.0 Flame Breath Oracle code from the earlier project). Evaluated 2026-12-13 with
PoB 868135ae47 (v0.25.0), LuaJIT 2460b3ff, standard config v1, `profile.json`. These numbers are the regression
check when PoB is updated (README "Updating Path of Building").

## Evaluation (`lua/eval.lua --sweep`)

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
| Player tree | 815,602 | 5,706 | 2,637 | 3.861e7 |
| Optimised (`optimized-pob-code.txt`) | 772,313 (−5.3%) | 6,923 (+21%) | 3,218 (+22%) | 4.032e7 (+4.4%) |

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
