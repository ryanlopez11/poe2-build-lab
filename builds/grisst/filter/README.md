# Grisst mapping filter (strict)

`Flame Breath Oracle 2b-Mapping-Strict.filter` = `mapping-strict-layer.filter` + NeverSink **4-VERY-STRICT** 1.0.1a
with one Hide rule inserted above NeverSink section [[0800]]. Made 2026-12-19 (Ryan had been mapping with the Gemling filter).

Ryan's priority (2026-12-19): 1) rares Grisst can use, 2) rares that can sell, 3) currency and the rest.

| Priority | Shown | Source |
|---|---|---|
| 1 (pink star, beam, sound 12) | Rare Spiny / Cruel / Condemned / Ashbark / Wildwood talismans | PoB base ranking 2026-12-18 + Corpse Bane / Forbidden Remnant checks |
| 1 | Rare Sapphire / Topaz / Prismatic / Two-Stone rings | cold / lightning / all-res implicits (RePoE base_items) |
| 1 | All rare amulets and belts | his weak slots: amulet +22 life, belt 0 life (lvl 73 code) |
| 1b (purple, sound 13) | Rare Alpha / Fungal / Jade / Maji talismans | high base damage, NOT PoB-ranked |
| 2 | Rares with unidentified tier 3+ on NeverSink's T1/T2 bases and jewellery, tier 4-5 on any base | NeverSink section 0800 (its sell judgement, not trade-checked) |
| 3 | Currency, waystones, Baryas 60+, Ultimatums 75+, relics, uniques, exotic bases | NeverSink Very Strict |
| extra | Artificer's / Regal / Alchemy shards, Scrolls of Wisdom, gold 250+ | Very Strict hides them |

Hidden: every other normal, magic or rare item with unidentified tier 0-2 and no sockets/quality (GOTCHAS #94). Normal/magic added 2026-12-19 after Ryan's 3-map batch: Plate Belt, Cinquedea, magic Trarthan Cannon, magic Utility Belt all showed via NeverSink crafting-base rules and price at ~1 Exalted or less.

Regenerate on a new NeverSink: the python in this commit's history builds it (layer + NeverSink body with the Hide
inserted before the `#====` line above `# [[0800]] High Unidentified Mod Tier`), then run `python3 tools/filtercheck.py`.
Not wired into tools/filter.py (it takes the Regular base).
