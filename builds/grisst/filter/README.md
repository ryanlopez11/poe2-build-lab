# Grisst mapping filter (strict)

`Flame Breath Oracle 2b-Mapping-Strict.filter` = `mapping-strict-layer.filter` + NeverSink **4-VERY-STRICT** 1.0.1a.
Made 2026-12-19 because Ryan found most map drops worthless (he had been running the Gemling filter by mistake).

| Shown by the build layer | Why |
|---|---|
| Rare Spiny / Cruel / Condemned / Ashbark / Wildwood talismans (tier B) | PoB base ranking 2026-12-18 (same mods) and the Corpse Bane / Forbidden Remnant checks |
| Rare Alpha / Fungal / Jade / Maji talismans (tier C, no sound) | high base damage, **not** PoB-ranked |
| Rare Sapphire / Topaz / Prismatic / Two-Stone rings (tier B) | cold / lightning / all-res implicits (RePoE base_items) |
| All rare amulets and belts (tier C, no sound) | his amulet (+22 life) and belt (0 life) are the weak slots (lvl 73 code) |
| Artificer's / Regal / Alchemy shards, Scrolls of Wisdom, gold 250+ | Very Strict hides them |

Every gear rule has `UnidentifiedItemTier <= 3`, so tier 4-5 rares fall through to NeverSink's louder high-tier rules.
A Hide rule inserted above NeverSink section [[0800]] hides every other rare with unidentified tier 0-3 (no sockets, no quality); Very Strict alone still showed its T1 bases (GOTCHAS #94). The layer file holds only the top part; the Hide lives in the full .filter.
Everything else (currency, waystones, Baryas 60+, Ultimatums 75+, relics, uniques, high unid-tier rares) is NeverSink's.

Regenerate on a new NeverSink: clone NeverSink-Filter-for-PoE2 (docs/filters.md), then
`cat mapping-strict-layer.filter "NeverSink's filter 2 - 4-VERY-STRICT.filter"` (CRLF line ends) and run
`python3 tools/filtercheck.py` on the result. Not wired into tools/filter.py (it takes the Regular base).
