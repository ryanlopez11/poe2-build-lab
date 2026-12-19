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
Faster when only NeverSink changed: `python3 tools/filter.py --rebase <files>` swaps the NeverSink part of
existing files and keeps each build layer byte for byte (also works on the hand-made Tactician file).
Get the file with `git clone --depth 30 https://github.com/NeverSinkDev/NeverSink-Filter-for-PoE2` (the
GitHub API is not allowed for that repo from the cloud session; plain git is) and read CHANGELOG.md.

## Item names are checked (GOTCHAS #88)

The game refuses the whole filter at the first BaseType or Class name it doesn't know. A patch on
2026-12-17 renamed three currencies (Crimson Copper / Leather / Silver -> Sanguar Oil / Resin / Thread) and
every filter we had stopped loading. Now:

- `tools/filtercheck.py FILE...` checks every rule line against `filters/gamedata/names.json` (RePoE
  snapshot of the game files) plus `filters/gamedata/overrides.json` (renames newer than the snapshot, each
  with a source). `==` is exact but case-insensitive; a bare `BaseType "X"` must be part of some name.
- `tools/filter.py` runs it on every file it writes and exits with an error if a name is unknown.
- `tools/guidecheck.py` takes `.filter` files too (rule FILTER), and the Pages workflow checks every filter
  in `buildbook/site/files/` before publishing.
- Refresh the name list after a patch: `git clone --depth 1 https://github.com/repoe-fork/poe2`, then
  `python3 tools/filtercheck.py --update-from poe2/data --version <game version> --date <YYYY-MM-DD>`,
  and drop overrides the new snapshot already covers. RePoE lags patches by hours to a day.

## Strict mapping (4th file, standard since 2026-12-19)

Ryan's order for maps: **1) rares the build can use, loudest; 2) rares that can sell; 3) currency and the rest.**
Everything else is hidden, including normal/magic crafting bases that don't suit the build. Made first for Grisst
(builds/grisst/filter/) after he found most map drops worthless. The leveling file is not strict.

| Layer | Rule | Source |
|---|---|---|
| UPGRADE (tier A, sound 12) | `strict.upgrades[]`: rare bases/classes that can beat the worn item | `lua/basetest.lua` per slot + the worn item's weak points |
| CRAFT BASE (tier D, no sound) | `strict.craftBases[]`: normal/magic bases worth crafting on, `ItemLevel >= minItemLevel` (70) | `lua/basetest.lua`, no attribute shortfall |
| extras | Artificer's / Regal / Alchemy shards, Scrolls of Wisdom, gold 250+ | Very Strict hides them |
| hide (inside NeverSink, above [[0800]]) | every other normal/magic/rare gear with `UnidentifiedItemTier <= hideTierMax`, no sockets, no quality | GOTCHAS #94 |
| sellable (NeverSink [[0800]]) | tier `hideTierMax+1`+ on NeverSink's valuable bases, 4-5 on any base | NeverSink's judgement; check real drops on trade |
| low uniques hide (above NeverSink's `$tier->hideable` rule) | NeverSink's lowest unique tier, except build uniques and `keepUniqueBases`; corrupted / socketed / quality uniques still show | GOTCHAS #96; trade check per base |
| rest | currency, waystones, Baryas, Ultimatums, relics, uniques T1-T3, exotic bases | NeverSink Very Strict |

```json
"stages": ["strict"],            // optional; default = the 3 stage files, plus strict when a strict block exists
"strict": {
  "hideTierMax": 2,
  "upgrades":   [ { "why": "...PoB number...", "match": { "BaseType": ["Vitalic Ring"] }, "tier": "A" } ],
  "craftBases": [ { "why": "...", "bases": ["Plate Belt"], "minItemLevel": 70 } ],
  "extras": true,
  "hideLowUniques": true,      // default true
  "keepUniqueBases": ["Assassin Garb"],  // low-tier bases whose unique still sells (trade-checked)
  "file": "optional output name"
}
```

`lua/basetest.lua` puts each BARE base (implicits at mid roll) in the slot. Resistance implicits show 0% when the
character's resistances are capped: their value is the suffix they free, so keep the res bases the slot needs by
reason, not by PoB number. Weapon bases must be compared with `--mods` (the same good roll on every base), because %
damage mods scale with base damage (GOTCHAS #95).

Sell cutoff: unidentified rares are almost never listed on trade (trade2 has an `unidentified_tier` filter, but
there is nothing to price), so price a batch of identified drops and move `hideTierMax` if the tier-3 ones are junk.
Low uniques: NeverSink's lowest unique tier mixes junk (Foxshade: 1,203 listed at 1 Exalted) with a few that sell
(Cospri's Will, 5-10 Chaos). Price every base of that tier on trade (search `type` + rarity unique, sorted by price)
and list the ones whose 20th-cheapest listing asks >= 1 Chaos, or that have no listings, in `keepUniqueBases`.
Re-check after a NeverSink update (GOTCHAS #96).

The base needs `filters/neversink/NeverSink-4-VERY-STRICT-<version>.filter` next to the Regular one.
