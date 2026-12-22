# Flameblast Ignite Gemling: verified numbers

Source: OchenDobry (WeJmin-5204), level 93 Gemling Legionnaire, poe.ninja 2026-12-13 (`pob-code.txt`, full code with
exporter config). Re-run 2026-12-22 with PoB fe64d19f40 (v0.27.0), standard config v2, `profile.json` (enemy ignited,
Withered 10, release model GOTCHAS #39 and #102). The sweep, multi-start and ascendancy numbers are still from 2026-12-13 (0.25).

| Tree | Flameblast DPS | Hit part | Ignite part | TotalEHP | Smallest max hit |
|---|---:|---:|---:|---:|---:|
| Ladder tree (`pob-code.txt`) | 5,978,226 | | | 9,118 | 3,380 |
| Optimised (`optimized-pob-code.txt`) | 8,690,856 | | | 7,726 | 3,387 |

* PoB alone shows ~57k (one release at 0 stages); see GOTCHAS #39 for the model and its open checks.
* Sweep on standard: Withered 10 +47.7%, enemy ignited +27.0% (both justified in profile), chilled / bleeding +8.1% each (not assumed).
* Multi-start: own tree and OchenDobry converge (same tree); DadGamer donor 1.3M; three donors unfit (point budget).
  The search ran on the model before the IgniteStacks/Burgeon fix (commit 62c1b24); re-run to confirm.

## Gear dependence (optimised tree)

| Removed | DPS |
|---|---:|
| nothing | 8.69M |
| staff 72% more Spell Damage | 5.05M |
| + staff 50% extra Fire | 3.42M |
| + staff +5 -> +3 Fire levels | 2.56M |
| + amulet +3 Spell levels | 1.66M |
| + Blackflame | 1.01M |

## Supports (DPS lost if removed): Searing Flame II 27%, Considered Casting 20%, Concentrated Area 23%,
Controlled Destruction 17%, Burgeon II 29% (17% without Doedre's gloves, which lengthen the channel). Withering Presence group 32%, Sigil of Power 13%.

## Ascendancy by trial: 1 Skill Gem Quality + Essence of Virtue; 2 Skill Gem Quality + Advanced Thaumaturgy (+134%);
3 Skill Gem Quality + Implanted Gems; 4 Reduced Attribute Requirements + Gem Studded.

Guide: Claude Doc "Flameblast Ignite Gemling: Complete Guide (PoE2 1.0)". Filters: out/flameblast-gemling/filters/.
