# Gotchas and misreads

Every misread found so far, what it does to the numbers, and where the toolkit handles it.
**Check every new build against this list. Add to it whenever you find a new one.**

Status: **handled** = the tools deal with it automatically. **check** = needs a human/Claude look per build.

## Data in (poe.ninja, PoB codes)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 1 | poe.ninja exports have campaign quest rewards switched off. | Spirit, life and resistances come out wrong. | handled: `lab.applyStandardConfig` turns every quest checkbox on. |
| 2 | Choice quest rewards (Seven Pillars, Tribal Medicine, the three Halls of the Dead tests, Venom Draught, Goddess of Justice, Medallion) are **list** inputs, not checkboxes. The old method set every `quest*` input to `true`; PoB parses `"true"` as a mod line, matches nothing, and the reward silently does nothing. | Missing defences/resists. Flame Breath Oracle ES 706 → 832 once Tribal Medicine is really applied. | handled: `configs/standard.json` → `questChoices` sets a real option for each. Builds can override per quest in their profile. |
| 3 | Every exporter's config is different (enemy ignited/chilled, crit recently, charges, Rage, nearby enemies). | Exported DPS cannot be compared between players. | handled: rank on `standard` only. `eval.lua --sweep` shows what each exporter toggle is worth. Profile toggles need a written `why`. |
| 4 | curl/WebFetch get a Cloudflare page or empty shell from poe.ninja. | No data. | check: scrape in the Claude desktop browser pane with `tools/ninja_extract.js`. |
| 5 | A pobb.in or poe.ninja *link* is not a code. | Decode fails. | handled: `decode.py` says so. |

## Path of Building calculation

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 6 | PoB caps channelled skills by their cooldown. | Flame Breath: 7,052 DPS capped vs 958,176 uncapped (exporter config). | handled: `patches/0001` + profile `"mechanics": {"noCooldownCap": true}`. **Check every channelled skill** to decide whether the cap is real in game. |
| 7 | Resources that drain (Rage while channelling) are not constant. | Overstated DPS if Rage is left at max. | handled for Rage: profile `"mechanics": {"rage": "channel"}` (`lab.rageModel`). **Check** the model's constants for any new skill; add a new model for other resources. |
| 8 | Resetting config by copying `configTab.defaultState` writes `0` into numeric inputs that are normally unset (enemy speed etc.). | EHP becomes NaN. | handled: reset rebuilds inputs exactly as a fresh config set does. |
| 9 | Config list values can be multi-line (e.g. Medallion "...\n+1 Charm Slot"). | Exact-match lookups fail. | handled: choices can be named by their first line. |
| 10 | PoB's TotalEHP ignores regeneration, leech, recharge and flasks. | Regen/leech mods show 0 value in the gear check and optimizer. | check: judge recovery separately in the guide. |
| 11 | The smallest max hit is usually chaos (low chaos res). | Chaos res shows up as a top gear-check addition. That is real, not a bug. | info |
| 12 | PoB itself can be wrong for new mechanics. | Any number. | check: confirm key mechanics against the in-game tooltip/character sheet when cheap. |
| 13 | HeadlessWrapper prints loading chatter to stdout. | Breaks machine-readable output. | handled: `lab.boot` sends it to stderr. |

## Optimizer (tree)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 14 | Removing a main-tree branch can silently drop weapon-set nodes that path through it. | Fake gains from losing weapon-set points. | handled: swap skipped if weapon-set counts change after removal (`SKIP` in log). |
| 15 | **New (2026-12-13):** allocating a node whose path hangs off weapon-set nodes makes PoB re-mode those weapon-set nodes to main. Main count goes up, weapon-set count down. | The first version of the new optimizer reported a +5.0% swap that was really 4 weapon-set points moved into the main tree. | handled: fill requires the path to touch a main node, and undoes any allocation that changes weapon-set counts (`WSLEAK` in log). |
| 16 | `AllocNode` can fail silently (no path). | Infinite loops / wrong counts. | handled: node marked bad (`ALLOCFAIL`). |
| 17 | **New:** attribute nodes the optimizer allocates default to Strength. | Wrong attributes, sometimes failing requirements. | handled: each newly added attribute node tries all choices; a full attribute pass runs at the end. |
| 18 | Greedy from scratch reached under half a human's damage. | Bad trees. | handled: always start from real trees (`multistart.py`). |
| 19 | Score = DPS × sqrt(life + ES) ignored armour, evasion, block, resists, max hit. | Optimizer traded real tankiness for damage. | handled: default defence = sqrt(TotalEHP × smallest max hit), weight 0.5. Change per build in the profile. |
| 20 | A donor tree with a different point budget (lower level, missing weapon-set points) is not comparable. | Unfair starts. | handled: marked `unfit` and ranked last. Use donors at a similar level. |
| 21 | Keystones, sockets, ascendancy nodes must not be swapped by the main loop. | Broken builds. | handled: never removed. |
| 22 | The container pauses between tool calls. | Background jobs stall. | handled: run in the foreground; `--time-limit` (CPU seconds) + `--resume`; `multistart.py --budget 540` and re-run. |

## Gear check

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 23 | Adding mods "at max roll" shows a best case nobody can afford. | Misleading upgrade advice. | handled: average roll, top tier **and** the tier below; `[expensive]` flag when the top tier carries most of the value. |
| 24 | Exports do not say which affixes are open. | "Add X" may be impossible. | handled (approx.): existing lines are classified as prefix/suffix by matching wording to the mod table; `[no open slot]` flag. **Check** in game; ambiguous wording can miscount. |
| 25 | An item cannot roll a mod group it already has. | Fake additions. | handled: groups whose wording is already on the item are skipped. |
| 26 | Implicit lines sit right after `Implicits: N`. | Implicits counted as affixes. | handled. |
| 27 | Popular uniques can be traps (Crown of Eyes on the Oracle: −7.8% score). | Bad gear advice. | handled: always pass `--uniques` with the common ones. |
| 28 | PoB items are made with `new("Item"):Item(raw)`, not `new("Item", raw)`. | Every test silently returns nothing. | handled. |

## Point order and guide text

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 29 | Oracle's Entwined Realities (and similar) let nodes be taken unconnected near keystones; emptying the ascendancy breaks that. | Nodes that cannot be ordered. | handled: ascendancy kept while ordering; such nodes cost 1 point. |
| 30 | Main nodes can sit behind weapon-set nodes. | Unorderable nodes. | handled: weapon-set nodes are ordered too and labelled. |
| 31 | Notable text from memory is often wrong. | Wrong guide. | handled: quote the text `pointorder.lua` prints (straight from tree data). |
| 32 | Order values use endgame gear. | Early order is "what matters most", not exact leveling DPS. | check: say so in the guide. |

## Filters

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 33 | First matching rule wins. Build rules sit above NeverSink, so the leveling file's Hide rules beat NeverSink's Show rules for those items. | Off-build normal/magic weapons and armour are hidden under area level 65. | intended; rares/uniques are never hidden. |
| 34 | Alert sounds 12, 13, 14 are used so build drops never sound like NeverSink's currency (1-6). Not yet confirmed in PoE2 1.0 that every id plays a distinct sound. | Possibly silent or duplicate sounds. | **check** in game once; change `SOUNDS` in `tools/filter.py` if needed and note it here. |
| 35 | NeverSink updates through the league. The bundled base is 1.0.0a; a newer release could not be checked from the cloud session. | Stale economy tiers. | check: every filter header records the version and links the releases page; replace `filters/neversink/` and regenerate. |
| 36 | Rares drop unidentified, so mod-based rules cannot help with fresh drops. | — | handled: rare rules use base + item level needed for the tiers the gear check found valuable. |

## Leveling characters (added 2026-12-13, Grisst review)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 37 | A PoB code made after importing the same character twice holds every socket group twice. | Spirit reservation doubles (Grisst: Spirit −30 instead of 0), attribute deficit appears, the eval picks group 1 but the sweep and support checks see two of everything. | check: count socket groups / look for repeated first gems before evaluating; strip the copies (`builds/grisst/grisst.xml`). |
| 38 | The standard config (level-82 pinnacle boss, endgame −60% res, every quest done) makes a low-level character look broken: Grisst's Rend 58 DPS standard vs 326 in an Act 1 view; accuracy and Dex dominate the gear check because pinnacle evasion is huge. | Wrong advice for leveling characters. | check: use a leveling profile (enemy not boss, enemy level near the character, Act res penalty, later quests off) alongside standard. README "Leveling characters". |
| 39 | PoB's `Tier` field is 0 for 474 gems (lineage supports, Bleed I-III, Shred, Rend, Pounce...). | 0 means "unknown", not "tier 1". A support check can recommend a gem the player cannot cut yet. | check: confirm availability in game before recommending a Tier-0 gem. `supportcheck.lua` says so. Real case: Bleed I (Tier 0) was recommended for Grisst; the 1.0 gemcutting list has no such gem and no support that grants bleed chance (Open Wound, Gouge, Deep Cuts etc. all need bleeding from elsewhere). Treat Tier-0 supports as unavailable unless seen in game. |
| 40 | `gearcheck.lua` defaults to `--ilvl=82`. | For a campaign character it recommends mods that cannot drop yet. | check: pass `--ilvl` near the current area level. |
| 41 | Some tree nodes carry `unlockConstraint = {ascendancy="Oracle", nodes={5571}}`: they can only be allocated after that ascendancy node (5571 = The Unseen Path, the Oracle's 3rd trial). Others are reachable only through an ascendancy effect (Unforgiving via Entwined Realities, 4th trial). PoB evaluates a finished tree happily and never flags this. | A point order or leveling route tells the player to take nodes they are locked out of (real case: the FBO guide put Comradery at point 17; it needs The Unseen Path). | check: `pointorder.lua --unlock-at=<point>` skips constrained nodes before that point and labels them `[needs X]`; for any guide, test which nodes drop when each ascendancy notable is removed. |
