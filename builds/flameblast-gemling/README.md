# Flameblast Ignite Gemling: verified numbers

Source: OchenDobry (WeJmin-5204), level 93 Gemling Legionnaire, poe.ninja 2026-12-13 (`pob-code.txt`, full code with
exporter config). Evaluated with PoB 868135ae47 (v0.25.0), standard config v1, `profile.json` (enemy ignited,
Withered 10, release model 10 stages, GOTCHAS #39).

| Tree | Flameblast DPS | Hit part | Ignite part | TotalEHP | Smallest max hit |
|---|---:|---:|---:|---:|---:|
| Ladder tree (`pob-code.txt`) | 5,218,157 | | | 9,118 | 3,380 |
| Optimised (`optimized-pob-code.txt`) | 7,583,151 | 234,267 | 7,348,884 | 7,726 | 3,387 |

* PoB alone shows ~57k (one release at 0 stages); see GOTCHAS #39 for the model and its open checks.
* Sweep on standard: Withered 10 +47.7%, enemy ignited +27.0% (both justified in profile), chilled / bleeding +8.1% each (not assumed).
* Multi-start: own tree and OchenDobry converge (same tree); DadGamer donor 1.3M; three donors unfit (point budget).
  The search ran on the model before the IgniteStacks/Burgeon fix (commit 62c1b24); re-run to confirm.

## Gear dependence (optimised tree)

| Removed | DPS |
|---|---:|
| nothing | 7.58M |
| staff 72% more Spell Damage | 4.40M |
| + staff 50% extra Fire | 2.98M |
| + staff +5 -> +3 Fire levels | 2.24M |
| + amulet +3 Spell levels | 1.46M |
| + Blackflame | 0.76M |

## Supports (DPS lost if removed): Searing Flame II 27%, Considered Casting 26%, Concentrated Area 23%,
Controlled Destruction 17%, Burgeon II 17%. Withering Presence group 32%, Sigil of Power 13%.

## Ascendancy by trial: 1 Skill Gem Quality + Essence of Virtue; 2 Skill Gem Quality + Advanced Thaumaturgy (+134%);
3 Skill Gem Quality + Implanted Gems; 4 Reduced Attribute Requirements + Gem Studded.

Guide: Claude Doc "Flameblast Ignite Gemling: Complete Guide (PoE2 1.0)". Filters: out/flameblast-gemling/filters/.
