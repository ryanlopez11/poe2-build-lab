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
| 40 | **New (2026-12-13):** fetching poe.ninja's character JSON API from inside the page (fetch/XHR) is refused by the session's auto-mode safety check. | No bulk download. | check: navigate to each character page in the browser pane and run the extractor there (one page per character). |
| 41 | **New (2026-12-13):** long codes must be shortened to move them out of the browser pane. Removing gem `quality`, `variantId` (transfigured gems), `skillId` (item-granted skills) or a non-default `enableGlobal2` breaks the build in PoB (`s_format` nil error, see #37). | Wrong or no numbers. | check: slim only Config, Notes, PlayerStat, Calcs, Import, TreeView, Party, ModRange, TimelessData, `Unique ID:` lines and default-valued attributes. A slimmed code has no exporter Config, so `EXPORTED` = PoB defaults and `--sweep` is empty: re-fetch the full code for sweeps. |
| 42 | **New (2026-12-13):** hand-copied codes pick up transcription errors (`invalid code lengths set`). | Decode fails. | check: compare SHA-1 of each 400-char chunk (browser vs container) and re-copy only the chunk that differs. |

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
| 37 | **New (2026-12-13):** PoB catches errors raised during `OnFrame` and stores them in `launch.promptMsg`. The only visible symptom is `CalcsTab.lua: attempt to index field 'miscCalculator' (a nil value)` later. | Crash with a misleading message. | handled: `lab.load` raises the stored PoB error. |
| 38 | **New (2026-12-13):** minion and command skills (Tactician Supporting Fire, Skeletal/Wolf summons) have player `CombinedDPS` = 0; the damage is in `output.Minion`. poe.ninja shows 0 DPS for these characters. | Minion builds ranked last. Supporting Fire 0 → 182,610 (gerfz_merel). | handled: `lab.dpsOf` falls back to `Minion.CombinedDPS` (cooldown-limited by PoB). |
| 39 | **New (2026-12-13):** Flameblast is a channel-and-release skill shown as *average damage per release* (`showAverage`), and PoB 0.25 has no config input for its stage count, so `Multiplier:FlameblastStage` = 0. `CombinedDPS` is then one 0-stage release, and `TotalDPS` multiplies it by the per-stage speed. | OchenDobry: 57,505 "DPS" (0 stages, no ignite) vs 2,713,926 with the release model (10 stages; 2.59 M of it is Ignite). | handled: `lab.RELEASE` injects the stage multiplier (profile `mechanics.releaseStages`, default max 10) and scores hit / (channel time + 0.6 s end animation) + DoT. PoB also sizes Ignite from the per-stage hit rate (~16 hits per ignite duration): it takes a 94% roll and assumes one of those hits crits, which made dropping Controlled Destruction look like +33% DPS. The model sets the enemy `Multiplier:IgniteStacks` = 1 (one release per duration) and scales Ignite by duration/cycle if shorter. It also sets `Condition:Channelling` and `Multiplier:ChannellingTime` = channel time so Burgeon counts (it was 0). **Check**: Ignite magnitude per stage and the 0.6 s end animation against the in-game tooltip. Add other channel-release skills to `lab.RELEASE` as they appear. |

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
| 44 | **New (2026-12-13):** ascendancy points come 2 per trial and notables sit behind small nodes; "take the highest-value notable first" can name a node that is not reachable yet (Gemling: Advanced Thaumaturgy is behind Skill Gem Quality + Essence of Virtue + Skill Gem Quality, so it is trial 2, not trial 1). | Guide tells the player to take something they cannot. | handled: `pointorder.lua` prints ASCENDANCY BY TRIAL (path nodes included, 2 per trial) and writes `ascendancyByTrial`. Use that list in guides. |
| 45 | **New (2026-12-13):** 213 main-tree nodes have an `unlockConstraint` in the tree data (197 need the Oracle ascendancy, e.g. Comradery; 16 others). They cannot be allocated before that unlock. | The Oracle guide sent Ryan to Comradery before ascending. | handled: `pointorder.lua` warns for every final-tree node with an `unlockConstraint`; the guide must place it after the unlock. |
| 46 | **New (2026-12-13):** off-class gems need attributes the class does not start with. Skill gem attribute requirement = round((5 + (level req - 3) x 1.7) x (multi/100)^0.9) + 4 (PoB `calcLib.getGemStatRequirement`). A Mercenary (7 Int at start) needs about 92 Int for Flameblast at gem level 13 (level 52) and 46 for a Chiming Staff. | Player reaches the switch level and cannot use the main skill. | check: for every gem/base switch in the leveling route, state the attribute needed and where it comes from (attribute nodes, gear). |
| 47 | **New (2026-12-13):** skills granted by a weapon's implicit belong to that base only (Sigil of Power = Chiming Staff, level 25, 46 Int; Solar Orb = another staff base). | "Any staff" loses a skill the build uses. | check: name the base in the guide whenever the build uses an implicit-granted skill. |
| 48 | **New (2026-12-13):** guide combos from memory can be wrong: Gas Grenade's cloud is exploded by Detonator skills (Explosive Grenade), not by ignite. | Wrong leveling advice. | check: quote skill descriptions from PoB `Data/Skills` before describing a combo. |

## Filters

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 33 | First matching rule wins. Build rules sit above NeverSink, so the leveling file's Hide rules beat NeverSink's Show rules for those items. | Off-build normal/magic weapons and armour are hidden under area level 65. | intended; rares/uniques are never hidden. |
| 34 | Alert sounds 12, 13, 14 are used so build drops never sound like NeverSink's currency (1-6). Not yet confirmed in PoE2 1.0 that every id plays a distinct sound. | Possibly silent or duplicate sounds. | **check** in game once; change `SOUNDS` in `tools/filter.py` if needed and note it here. |
| 35 | NeverSink updates through the league. The bundled base is 1.0.0a; a newer release could not be checked from the cloud session. | Stale economy tiers. | check: every filter header records the version and links the releases page; replace `filters/neversink/` and regenerate. |
| 36 | Rares drop unidentified, so mod-based rules cannot help with fresh drops. | — | handled: rare rules use base + item level needed for the tiers the gear check found valuable. |
| 43 | **New (2026-12-13):** PoB gives staves and quarterstaves the same item type `Staff`; only quarterstaves have the `warstaff` tag. | A staff caster's filter also highlighted rare quarterstaves. | handled: `filter.py` splits them by the tag. |

## Leveling characters (added 2026-12-13, Grisst review)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 49 | A PoB code made after importing the same character twice holds every socket group twice. | Spirit reservation doubles (Grisst: Spirit −30 instead of 0), attribute deficit appears, the eval picks group 1 but the sweep and support checks see two of everything. | check: count socket groups / look for repeated first gems before evaluating; strip the copies (`builds/grisst/grisst.xml`). |
| 50 | The standard config (level-82 pinnacle boss, endgame −60% res, every quest done) makes a low-level character look broken: Grisst's Rend 58 DPS standard vs 326 in an Act 1 view; accuracy and Dex dominate the gear check because pinnacle evasion is huge. | Wrong advice for leveling characters. | check: use a leveling profile (enemy not boss, enemy level near the character, Act res penalty, later quests off) alongside standard. README "Leveling characters". |
| 51 | PoB's `Tier` field is 0 for 474 gems (lineage supports, Bleed I-III, Shred, Rend, Pounce...). | 0 means "unknown", not "tier 1". A support check can recommend a gem the player cannot cut yet. | check: confirm availability in game before recommending a Tier-0 gem. `supportcheck.lua` says so. Real case: Bleed I (Tier 0) was recommended for Grisst; the 1.0 gemcutting list has no such gem and no support that grants bleed chance (Open Wound, Gouge, Deep Cuts etc. all need bleeding from elsewhere). Treat Tier-0 supports as unavailable unless seen in game. |
| 52 | `gearcheck.lua` defaults to `--ilvl=82`. | For a campaign character it recommends mods that cannot drop yet. | check: pass `--ilvl` near the current area level. |
| 53 | Some tree nodes carry `unlockConstraint = {ascendancy="Oracle", nodes={5571}}`: they can only be allocated after that ascendancy node (5571 = The Unseen Path, the Oracle's 3rd trial). Others are reachable only through an ascendancy effect (Unforgiving via Entwined Realities, 4th trial). PoB evaluates a finished tree happily and never flags this. | A point order or leveling route tells the player to take nodes they are locked out of (real case: the FBO guide put Comradery at point 17; it needs The Unseen Path). | check: `pointorder.lua --unlock-at=<point>` skips constrained nodes before that point and labels them `[needs X]`; for any guide, test which nodes drop when each ascendancy notable is removed. |

## Build Planner files (added 2026-12-13)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 54 | PoB's `data.gems` keys are not game ids for supports (`SkillGemRapidAttacksSupport` vs the game's `SupportGemMartialTempo`). About 486 game ids really are singular `Metadata/Items/Gem/...` (GGG's own example uses two of them). | A .build file with the wrong id shows nothing for that gem. | handled: `buildplanner.lua` uses `gemData.gameId`, as PoB's own exporter does; all 11 gem ids in GGG's example match PoB `gameId` exactly. |
| 55 | PoB tags warcries, Pounce and others `meta = true`. Real meta gems (Cast on X, invocations), which the .build format does not support, are the ones whose `grantedEffectId` starts with `Meta`. | Pounce and Ferocious Roar were rejected as meta gems. | handled in `buildplanner.lua`. |
| 56 | Ascendancy node names repeat (Gemling has three "Skill Gem Quality"); `pointorder.lua` lists the trial plan by name. | Picking the wrong copy left Advanced Thaumaturgy unconnected. | handled: `buildplanner.lua` resolves each name to the copy next to earlier picks that leads to the next pick, and fails if any pick is unconnected. |
| 57 | PoB's level estimate (`Build.lua EstimatePlayerProgress`) subtracts ExtraPoints (Oracle "Passive Point" ascendancy nodes) from point 1. | Early levels look 2 lower than they are. | handled: `buildplanner.lua` counts them only from their trial's level. |
| 58 | `pointorder.lua` values points with endgame gear, so for a character mid-campaign its first points differ from `nextpoints.lua` (Grisst: Bastion of the Forest is point 5 by nextpoints, 61 by pointorder). | A planner file for an existing character would not match its road map. | handled: pass `--current` (nodes already taken) and `--prefix` (nextpoints output) to `buildplanner.lua`. |

## Leveling characters, part 2 (added 2026-12-13, friend's Gemling)

| # | Gotcha | Effect | Status / where |
|---|---|---|---|
| 59 | A "current character" code can be a known build code passed back by mistake (Ryan's first paste was `builds/flameblast-gemling/optimized-pob-code.txt` re-saved in PoB: level 93, 0 tree differences). | A road map written for a level 93 endgame character that doesn't exist. | check: diff level, tree nodes and items against the build's own codes before treating it as the player's state. |
| 60 | PoB 0.25 shows crossbow ammo skills (Incendiary Shot, Permafrost Bolts, Fragmentation Rounds) as two active-skill entries: entry 1 includes reload per bolt but its hit ignores weapon damage (Incendiary Shot 7.5 DPS, 1 physical stored hit); entry 2 ("Load ...") uses weapon damage but no reload (78 DPS). Neither is right. | Absolute DPS for ammo skills is unreliable; `lab.evaluator` uses entry 1. | **resolved by #63:** entry 1 is right per pellet (Incendiary Shot gem level 4 = 15% of weapon damage per pellet, 80% converted to fire); entry 2 is the ammo-load action scored as a full bolt - ignore it. |
| 61 | An enabled Frost Bomb group makes PoB apply its Elemental Exposure to every skill (Explosive Grenade 68 vs 53.7 without it). Real in game only while the enemy is in its pulses. | Removing an "off-theme" skill can drop DPS; keeping it can overstate DPS. | check: say "on enemies in the pulses" when recommending it. |
| 62 | `pointorder`/planner node `stringId`s don't describe the node (`fire_penetration25` = Smoke Inhalation, `fire39` = Incendiary). | Wrong node names in a guide. | check: print `dn` and `sd` from tree data before naming planner points. |
| 63 | **New (2026-12-13):** crossbow pellet skills (Incendiary Shot, Fragmentation Rounds, Permafrost Bolts: 10 pellets, `projectiles_can_shotgun`) can hit one target with several pellets. PoB 0.25 has no config for it on these skills and counts 1. Fragments "can Merge" (1.0), which PoB doesn't model either. | Ammo skills look 3-7x weaker than they are; support choices are fine (all scale together). | handled (approx.): profile `mechanics.pellets = {"Incendiary Shot": N}` adds PoB's own skill `DPS` MORE multiplier (hits x N, ailment stacks x N before the 1-ignite cap). N is a guess until measured in game (3 mid range, ~7 point blank). Merge still unmodelled. |
| 64 | **New (2026-12-13):** guides listed supports only for the main skill of each stage; secondary skills (Explosive/Gas Grenade after 13) had none, and the player left them empty. | Big leveling damage loss (Explosive Grenade 40 vs 99 DPS with three supports). | check: every skill on the bar at every stage gets an ordered support list; `lua/supportorder.lua --skill=X` gives a greedy order (exclude conditional supports like Hit and Run, Ambrosia, Deliberation for beginners). |
| 65 | **New (2026-12-14):** players put weapon set points on normal nodes (Ryan's friend used one on planner point 11, so none was left for Incendiary at 15; the game says "requirement not met"). The PoB code shows which nodes use weapon set points: `<WeaponSet1 nodes="...">` / `<WeaponSet2 ...>` inside `<Spec>`. | A guide that only says "weapon set point" leaves beginners guessing. | Every guide has the weapon set box (GUIDE-WORKFLOW.md); road-map reviews compare `WeaponSet1/2` with the planner's `weapon_set`. |
| 66 | **New (2026-12-14):** a PoB code made with only "Items and Skills" imported has no tree: PoB shows a level 1 character of its default class (Ranger) with 1 node, while the skills and gear are real. | Gear values, resistances and the class check are all wrong. | Check `<Spec nodes=...>` has more than one node and `<Build level>` > 1 before evaluating; the Build Book warns on import. Ask for a re-import with Passive Tree and Jewels. |
| 67 | **New (2026-12-14):** `gearcheck.lua` counted the two lines of a hybrid mod ("20% increased Physical Damage" + "+29 to Accuracy Rating") as two affixes, and a "no open slot" addition was shown at its full value. | Grisst's weapon showed "+17%" for a prefix that really nets ~+11% once it replaces the weakest prefix. | Hybrids are now paired from the mod table and counted once; worn mods carry `kind` and `hybrid`; `gearcard.py` nets each "no free slot" addition against the weakest worn affix of the same type. |
| 68 | **New (2026-12-14):** some main-tree notables are unlocked by other main-tree nodes, not by an ascendancy: The Hollowkeeper's `unlockConstraint` is `{nodes={59657, 49356}}` (First Teachings of the Keeper + First Principle of the Hollow), with no `ascendancy` key. `buildplanner.lua` assumed every constraint was an ascendancy trial and refused the file. | No planner file for builds that take such nodes. | handled: `buildplanner.lua` checks those nodes come earlier in the order and adds "Needs X and Y first". `pointorder.lua --unlock-at` still treats every constraint as an ascendancy one: check. |
| 69 | **New (2026-12-14):** Compare-an-item estimates. On armour pieces "+# to Armour" / "#% increased Evasion" etc. are LOCAL (already in the item's displayed Armour/Evasion/ES); on jewellery they are global. Valuing them per point would count armour pieces' defences twice. Also: skill-level lines ("+1 to Level of all Minion Skills") don't roll on armour/jewellery affix tables, so the first weight set had none and a helmet's +1 minion levels showed as worth 0. | `statweights.lua` weighs flat Armour/Evasion/ES as global lines on a jewellery host, the app skips local defence lines on armour types and uses the displayed defences instead, and skill-level lines are added by hand. Weapons are not estimated (base damage changes); the card points to PoB's Create custom. Accuracy on 144 random variants (3 characters): median ~0 / ~0.3 points, p90 <=1.9 points, max ~11 points (crossing a resistance cap). |
