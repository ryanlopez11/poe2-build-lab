# Grisst strict mapping filter

`Flame Breath Oracle 2b-Mapping-Strict.filter` is generated: `python3 tools/filter.py builds/grisst/filter/filter.json --outdir builds/grisst/filter`
(NeverSink 4-VERY-STRICT 1.0.1a + build layer + a hide rule inside NeverSink; docs/filters.md "Strict mapping").
Made 2026-12-19 (Ryan had been mapping with the Gemling filter; then asked for upgrades > sellables > currency,
and for crafting bases only where they suit Grisst).

Every UPGRADE / CRAFT BASE rule's `why` in filter.json carries its PoB number (lua/basetest.lua on the lvl 73 code,
profile-53boss). Trade checks behind the sell cutoff: docs/filters.md and the thread's notes; 3-map batch
2026-12-19 = all ~1 Exalted except Opulent Gloves ~1 Chaos (asking prices).

Low uniques (2026-12-19, after Ryan picked up Foxshade): NeverSink's lowest unique tier is hidden except the 19 bases
in `strict.keepUniqueBases` (trade: 20th-cheapest listing >= 1 Chaos, or no listings). GOTCHAS #97.
