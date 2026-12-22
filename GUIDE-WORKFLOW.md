# Guide workflow: "best <class>" → a finished guide in the Build Book

The recipe for every new build guide. It repeats what was done for the Flame Breath Oracle (Ryan's druid Grisst)
and the Flameblast Ignite Gemling (his friend's Mercenary), so every guide comes out the same. Commands live in
[README.md](README.md); traps live in [GOTCHAS.md](GOTCHAS.md). Read both first. This file says **what** to do
and **what each output must contain**.

## Ryan's standing decisions (2026-12-14)

| Question | Decision |
|---|---|
| Where the guide lives | **Build Book site only** (`buildbook/`). No Claude Doc copy: friends can't open private docs. |
| Which build | Rank the class, show Ryan the **top 3** with numbers, **he picks**. Never go straight to #1. |
| Personal road map | **Yes, automatically** whenever a character's PoB code is pasted (theirs or a friend's). |
| Style | Facts first, tables, say when a number is uncertain, no flattery. Beginner-clear: leave no questions. |
| Odd things in game | When Ryan reports an error or something not working, **scan our own guides and road maps first** for the explanation, then PoB data and outside sites (GOTCHAS #70). |
| Safety | Never touch Ryan's PC files or game folder. Never suggest anything that could flag an account. He places filters and .build files himself. |

## The request

Ryan says something like *"best Ranger"*, *"best Deadeye bow build, cheap"* or *"a guide for my friend, Monk, beginner"*.
Read from it: **class** (or ascendancy), **budget** (default: low budget path + full build), **who plays it**
(Ryan / a friend; beginner by default), and whether a **PoB code** of a current character came with it.
Ask only if the class is missing.

**Asked for an original build instead of a class?** Use `tools/ideas.py` (README 16) for steps 1-3: it ends in three rare builds
for Ryan to pick from, each with a short in-game test. Go on at step 4 only after the test held up.

## Steps

Keep a checklist in the thread with these steps. Commit `builds/<slug>/` and the snapshot as you go.

| # | Step | How (README section) | Done when |
|---|---|---|---|
| 0 | Setup | `./setup.sh` | Smoke test passes |
| 1 | Ladder snapshot | README 1. poe.ninja in the desktop browser pane on Ryan's linked PC (`&sort=dps`, level 90+). If his PC isn't linked, ask once. | Snapshot validated and committed |
| 2 | Rank | README 2, **standard config only** | `ranking.md`; top 3 per ascendancy noted |
| 3 | Ryan picks | Decision card: top 3 with DPS, EHP, how many players run it, rough cost, one-line playstyle each. Recommend one. | Ryan's choice |
| 4 | Profile + verified numbers | README 3-4. Every config toggle has a `why`. | `eval.json`; sweep read |
| 5 | Optimise tree | README 5, `--budget 540`, re-run until summary. Then once more with `--extra="--new-jewels=1"` to see what another jewel is worth | Guard violation 0; every keystone or jewel the summary added is explained in the guide |
| 6 | Gear + budget path | README 6. Price key items on the trade site / poe.ninja in the browser pane (date them). Run a "remove the expensive mods" table. | Budget DPS and full DPS both known |
| 7 | Gems + supports | `stagesupports.lua` (README 14) for **every damage skill at every stage** (gem tier allowed at that level, the stage's PoB code or profile): every support it could take, then every full set. Rage supports at two Rage levels (held and mixed). Save each `--json` to `out/<slug>/rank-<skill>-<level>.json`. Also `groups.lua` for the rest of the bar (GOTCHAS #64, #75) | The guide's pick per skill per stage is the top set, or the guide says why not (game-tested, PoB can't model it) |
| 7b | Fight simulation | README 14b: `fightsim.lua` for the boss bar at each stage where timing matters (cooldowns, channels, Rage, warcries, charges). Put every skill that gives a resource or fills time in `profile.fight.skills` | The guide's boss rotation is the simulator's best rotation, and every open assumption it prints is in "What's checked" with its in-game test |
| 7c | **Realistic stages** | README 14a: write `builds/<slug>/stages.json` with a `plan` and every stage of the guide, then `tools/stagecheck.py builds/<slug>` | 0 errors. Every WARN is fixed in the guide or explained in it (a drain gets a named fix, a weak stage is said out loud) |
| 8 | Lock check | GOTCHAS #44-48, #53: trial order, ascendancy-only nodes (`unlockConstraint`), attribute needs of off-class gems, gem tiers vs level, item level and base requirements, weapon-implicit skills, which weapon set each skill is used from (#70: in-game weapon rules can be missing from PoB/poe2db) | Every locked thing has a "Locked until" note |
| 9 | Point order + Build Planner file | README 7 and 9 (`pointorder.lua --unlock-at`, `buildplanner.lua`, `check_build.py`) | `.build` passes the checker |
| 10 | Numbered tree picture | README 10 (`treedump.lua`, `treeimage.py`, `svg2png.js`) from the `.build` file | PNG + `web-tree.webp`, numbers match the planner |
| 11 | Filters | README 8: 3 files on NeverSink Regular (leveling / early maps / endgame) **plus the strict mapping file** (`strict` block in `filter.json`, NeverSink Very Strict). For the strict file: rank bases per slot with `lua/basetest.lua` on the build's code (weapons with `--mods`, same roll on every base); upgrades = bases that can beat the worn item, craft bases = top bases the character can wear (no attribute shortfall); sell cutoff `hideTierMax` 2 until a trade check of real drops says otherwise. The leveling file is NOT strict | 4 `.filter` files; every UPGRADE / CRAFT BASE rule's `why` names its PoB number or reason |
| 12 | Shop search lines | 3 vendor regex lines (leveling / early maps / endgame) from the build's key mods | Lines under ~50 characters, `|` for OR |
| 13 | Write the guide | Sections below → `buildbook/src/guides/<id>.md` | Every section present |
| 14 | Play view entry | `characters` entry in `buildbook/src/library.js` (below) | Stages cover 1-100, no gaps |
| 15 | Personal road map (if a code was pasted) | "Leveling characters" in README + below | Road map guide + character entry |
| 15b | Gear upgrades card + Compare an item (if a code was pasted) | README 13 (`gearcheck` + `statweights` + `gearcard.py --weights`) | `buildbook/src/gear/<id>.json` |
| 15c | **Fact check (blocks publishing)** | README 14: `bin/lab lua/dumpgamedata.lua` once, then `python3 tools/guidecheck.py <guide.md> builds/<slug>/planner.json --ranking out/<slug>/rank-*.json`. Fix every ERROR. Each WARN gets a fix or a stated reason in the guide. Every NOTE (claim marked not checked) must also appear in the guide's "What's checked" table | 0 errors; the check's output pasted into the PR |
| 16 | Publish | `node buildbook/build.mjs`, test (below), PR. Ryan merges; the site deploys itself. | PR link sent |

## The guide page (`buildbook/src/guides/<id>.md`)

Copy the shape of `buildbook/src/guides/gemling.md`. Required sections, in this order:

1. **At a glance**: table of skill, ascendancy, budget DPS / full DPS, toughness, difficulty, what it's good and bad at.
2. **How the build works**: 3-5 plain sentences. No jargon without a one-line explanation.
3. **Gem plan by level**
   - *Which skill to use at each level* (table: levels, press this, why).
   - *Supports for every skill* on the bar, **in the order to add them**, per stage.
   - *Final setup* (supports in order, and what each adds in %).
   - *Other skills in the finished build* and *which gems to level first*.
   - The note that gem levels are approximate (the gem-tier / character-level explanation).
4. **Leveling: level 1 to maps**: stages table (levels, do this, passives, gear).
5. **Passive tree order**: notables in order with rough level and "Locked until" column; ascendancy by trial
   (which node first, then which); **weapon set points explained plainly** (see box below).
6. **Gear: budget path and the full version**: budget path first; "how damage grows with gear" table; upgrade order;
   the top player's items for reference. Prices dated.
7. **Shop search (vendor windows)**: the 3 lines with what each finds; say they are untested in game.
8. **How to play**: on a boss (a "Boss rotation (fight simulator)" part: the order the simulator found, with its uptime), in maps, staying alive.
9. **Loot filters and PoB codes**: which file is which, where Ryan puts them (he places them himself).
10. **Verified numbers and what is uncertain**: what was tested in PoB, what wasn't, what the lab models
    beyond stock PoB, the snapshot date and PoB version.
11. **Passive tree picture**: inline `web-tree.webp` + full-size PNG name (README 10).

**Weapon set points box** (every guide, because Ryan's friend spent them wrong):
> Weapon set points are 24 extra points from quests (2 per reward). They only go on nodes while the tree is
> switched to set 1 or set 2, and a node only works while that set is equipped. Points marked "weapon set 1" in
> this guide use them. Normal points can't take those nodes, and weapon set points shouldn't go on normal ones.

## The Play view entry (`characters` in `library.js`)

Copy the shape of the `friend` entry. Required keys: `id, name, who, asc, build, roadmap, guide, startLevel,
planner, filter, targets` (resistances, key attributes with `by` level and `why`), `shop` (the 3 lines with `to`
levels 51 / 79 / 100), `unlocks` (4 trials with node names, plus must-have items with price), `always`,
`stages` (from 1 to 100, no gaps; each with `do`, `press`, `supports` for **every** skill, `bar`, `passives`
with planner point numbers, `gear`). Add the guide and downloads to `guides` in `library.js` and `DL` in
`build.mjs`: `.build` first, leveling filter second, then other filters, PoB codes and the tree PNG
(name ends in "passive tree in order.png" so the Play view shows the tree card).

## Personal road map (when a PoB code is pasted)

1. Decode; strip doubled socket groups (GOTCHAS #49); check it isn't a known build code (GOTCHAS #59).
2. Leveling profile + `eval`, `supportcheck`, `nextpoints` (README "Leveling characters").
3. Compare with the plan: wrong nodes, **weapon set points on the wrong nodes** (the code's `<WeaponSet1 nodes=...>`
   lists them), skills without supports, missing resistances. Give fixes in order.
4. Planner file with `--current` and `--prefix` (README 9); tree picture shows owned points as grey ticks.
5. Road map guide (`src/guides/<char>.md`, shape of `friend.md`: You are here, Do these next, Road map,
   Gems by level, Passive points next, Gear now/later, Shop search, What's checked) and a `characters` entry.

## Every claim has a source (rule, 2026-12-16)

After three wrong claims in two days (Sigil of Power, Burgeon I on Oil Barrage, "Rend builds Rage") and a missed
best support (Rage I on Rend), every game-mechanic claim in a guide is one of:

| Tag | Meaning | Example |
|---|---|---|
| PoB | Measured or read from PoB game data in this lab, with the number | "Rage I: Rend +31% at 30 Rage (PoB)" |
| In game | Ryan or a friend saw it | "Burgeon I on Oil Barrage: much worse (Ryan, in game)" |
| Source | A dated link (poe2db, patch notes, a 1.0 guide) | |
| Not checked | Said so in the sentence AND listed in "What's checked" | "Tivakai's hook bug (old guide, not re-checked)" |

No other kind of claim ships. In particular:
- **Buffs:** toggle the buff in PoB on the guide's real skills and quote the change. A 0% change means it is out.
- **Resources (Rage, charges, Spirit):** name the gem or item that produces it and the PoB stat that does it.
- **Supports:** the pick is the PoB top set for that stage (`stagesupports.lua`), or the guide says why not.
  A support PoB scores at 0% is "not measured", never a recommendation, until it is tested in game.
- `guidecheck.py` checks the mechanical part of this. It does not replace reading the claim.

## Test and publish

- `node buildbook/build.mjs` (it fails if a download is missing).
- `cd buildbook/site && python3 -m http.server 8765`, then Playwright: the guide page renders with the picture,
  the Play view shows the new character with its tree card, gems, unlocks, shop lines, and no page errors.
- Commit with any new GOTCHAS rows. Open a PR; Ryan merges; Pages deploys on push to `main`.
- Send Ryan the PR link plus the files he places himself (filters, `.build`) attached from project files.
- Save the result (build, numbers, link) to project memory.
