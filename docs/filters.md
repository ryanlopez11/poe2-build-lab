# Build-layer filters

NeverSink's filter stays the base (economy tiers, years of tuning, updated through the league).
`tools/filter.py` puts a build layer on top and writes three files to swap between:

| File | When | What the build layer does |
|---|---|---|
| `<Name> 1-Leveling.filter` | Campaign (area level < 65) | Rare build weapons big + sound; normal/magic build weapons outlined; rares on the build's armour type; rare jewellery. **Hides** normal/magic off-build weapons and armour of other armour types. |
| `<Name> 2-EarlyMaps.filter` | Maps, area level 65+ | Rares of each valuable slot's classes/bases at the item level that rolls the **second** tier of the mods the gear check found valuable. Top 3 slots get tier B. |
| `<Name> 3-Endgame.filter` | Tier 15+ maps | Same, but at the item level for the **top** tier; only the top 3 slots make a sound. Everything else falls through to NeverSink. |

All three always show build uniques and must-picks at tier A.

## Tiers and sounds

| Tier | Look | Sound | Used for |
|---|---|---|---|
| A | pink border, dark purple, pink star, pink beam | alert 12 | build uniques, unique build weapons, must-picks |
| B | purple border, purple diamond, temp beam | alert 13 | rare build weapons; top 3 slots by gear-check value |
| C | dim purple, purple circle | alert 14 (not in endgame) | other build rares |
| D | outline only | none | normal/magic build weapons while leveling |

NeverSink Regular 1.0.0a uses alert sounds 1-6, so 12-14 never collide with currency. See GOTCHAS #34.

## filter.json

```json
{
  "name": "Flame Breath Oracle",
  "gear": "out/flame-breath-oracle/gear.json",      // gearcheck.lua output (relative to repo root)
  "weaponClasses": ["Talismans"],                   // optional; else taken from the gear check
  "armourTags": ["str_int_armour"],                 // optional; else taken from worn armour
  "uniques": [ { "name": "Voll's Protector", "base": "Plated Vestments" } ],
  "mustPick": [ { "why": "Greater Glacial Rune for the body armour",
                  "match": { "BaseType": ["Greater Glacial Rune"] } } ]
}
```

`mustPick.match` keys are filter conditions; a list becomes `== "a" "b"`, a string is written as is
(e.g. `"ItemLevel": ">= 80"`).

## NeverSink version

The base file lives in `filters/neversink/NeverSink-<TYPE>-<VERSION>.filter`. Every generated file records
that version in its header with a link to the releases page. To update: download the new Regular filter,
put it in `filters/neversink/` (delete the old one), regenerate, and give Ryan the new files.
