# poe2-build-lab

A repeatable lab for Path of Exile 2 builds: ladder data in, verified numbers, an optimised
tree, gear advice, a passive order and item filters out. Path of Building (PoE2) does every
calculation, run headless at a pinned commit so results can be reproduced later.

**Before working on any build, read [GOTCHAS.md](GOTCHAS.md).** Making a new guide ("best <class>")? Follow
[GUIDE-WORKFLOW.md](GUIDE-WORKFLOW.md): steps, required guide sections and Ryan's standing decisions.

```
poe.ninja (browser pane)                       this repo (cloud container or Linux/WSL)
  list page ──┐
  char pages ─┴─> snapshot.json ──> snapshot.py rank ──> ranking.md   (standard config)
                                         │
              pick build + write profile.json
                                         │
                eval.lua ──> verified numbers (exported / standard / toggle sweep)
                multistart.py (optimize.lua × N real trees) ──> best.xml + best-code.txt
                gearcheck.lua ──> gear.json  ──┐
                pointorder.lua ──> order.json  │──> guide (Claude Doc)
                filter.py <────────────────────┘──> 3 filters (leveling / early maps / endgame)
```

## Setup (once per machine or container)

```bash
git clone https://github.com/ryanlopez11/poe2-build-lab && cd poe2-build-lab
./setup.sh            # needs git, make, gcc; ~1 minute; safe to re-run
```

`setup.sh` builds the LuaJIT commit PoB's own Dockerfile pins (stock luajit fails on `+=` and `?.`),
builds luautf8 0.1.6, checks out Path of Building at the commit in [versions.lock](versions.lock),
applies [patches/](patches/), and runs a smoke test. Everything goes in `vendor/` (git-ignored).

Run any lab script with `bin/lab <script.lua> --key=value ...`. Relative paths are fine.

## The pipeline, step by step

Paths below use the Flame Breath Oracle example in `builds/flame-breath-oracle/`.

### 1. Ladder snapshot

Scrape in the Claude desktop browser pane (curl/WebFetch are blocked by Cloudflare):
open `https://poe.ninja/poe2/builds/<league>?class=<Ascendancy>[&skills=<Skill>]`, wait ~2.5 s, run
snippet 1 of [tools/ninja_extract.js](tools/ninja_extract.js) for the count and links, then snippet 2 on each
character page. Save the entries as a JSON list, then:

```bash
python3 tools/snapshot.py new snapshots/2026-12-13-conquerorsofwraeclast-tactician.json \
    --league conquerorsofwraeclast --class Tactician --found 4120
python3 tools/snapshot.py import snapshots/2026-12-13-conquerorsofwraeclast-tactician.json chars.json
python3 tools/snapshot.py validate snapshots/2026-12-13-conquerorsofwraeclast-tactician.json
```

Format: [docs/snapshot-format.md](docs/snapshot-format.md). Commit snapshots.

### 2. Rank under one standard config

```bash
python3 tools/snapshot.py rank snapshots/<file>.json --top 20 [--profile builds/x/profile.json]
```

Every character is re-evaluated under [configs/standard.json](configs/standard.json) (PoB defaults: pinnacle
boss, endgame res penalty, no conditions/charges/buffs; campaign quest rewards taken, with a fixed pick for each choice). Without
a profile each character is scored on its own main skill. The table also shows the exporter's own
number so you can see how much config inflated it. Writes `out/<snapshot>/ranking.md`.

### 3. Build profile

`builds/<slug>/profile.json` says what to score and which fight assumptions the build can justify:

```json
{
  "name": "Flame Breath Oracle",
  "skills": ["Flame Breath"],                 // first gem name or group label; several = geometric mean
  "mechanics": { "noCooldownCap": true,       // patches/0001: channelled skills not capped by cooldown
                 "rage": "channel" },         // Rage channel: uptime + Rage from the fight simulator (README 14b)
  "fight": { "skills": ["Flame Breath", "Rend", "Ferocious Roar"], "channel": "Flame Breath", "seconds": 60,
             "assume": { "empowered": true } },   // fight bar for lua/fight.lua; skills the build lacks are skipped
  "defense": { "metric": "blend", "weight": 0.5 },   // blend | ehp | maxhit | lifees
  "uptime": 1.0,
  // "mechanics": { "pellets": { "Incendiary Shot": 3 } }  shotgun pellets hitting one target (GOTCHAS #63)                               // extra multiplier for skills not used 100% of the time
  "config": { "conditionEnemyIgnited": { "value": true, "why": "Flame Breath ignites on hit" } },
  "quests": { "Gemcrust Skull": { "value": false, "why": "level 33: not reached" } }  // optional; or "from code" to keep what the code has
}
```

Every `config` entry must have a `why`. Use the sweep (next step) to decide.

### 4. Verified numbers

```bash
bin/lab lua/eval.lua --build=builds/flame-breath-oracle/pob-code.txt \
    --profile=builds/flame-breath-oracle/profile.json --sweep --out=out/flame-breath-oracle/eval.json
```

Prints EXPORTED (exporter's config), STANDARD (use this) and SWEEP (each exporter toggle alone on top of
standard, with DPS/EHP/score change). `--build` takes a PoB XML file or a file containing a code.

### 5. Optimise the tree (multi-start)

```bash
python3 tools/multistart.py --base builds/flame-breath-oracle/pob-code.txt \
    --profile builds/flame-breath-oracle/profile.json --out out/flame-breath-oracle/ms \
    --snapshot snapshots/<file>.json --top 5          # and/or --donor other.xml (repeatable)
```

The base build's gear and gems stay fixed; its own tree is start 0 and the top N same-ascendancy trees from
the snapshot are the other starts. Starts run side by side, one per CPU core, and each runs twice with a different
order of moves. Each run is `lua/optimize.lua` with two moves: **SWAP** (remove the cheapest branch, refill greedily)
and **REACH** (walk to a far keystone, jewel socket or notable first, then trim the cheapest points elsewhere). It
keeps a move only if the score goes up, and tries every failed move again on the finished tree. **It stops after
`--budget` seconds (default 540) - re-run the same command until it prints the summary.** Output: `best.xml`,
`best-code.txt` (import into PoB), `summary.md` (with the passives, keystones and jewels that changed).

- Keystones: `configs/keystones.json` lists the ones PoB judges fully. The rest (stun immunity, Vaal Pact...) are never
  added or removed; override per build with `"optimize": { "add": [], "drop": [], "keep": [], "why": "..." }` in the profile.
- Jewels: the base's jewels move freely between sockets. `--extra="--new-jewels=1"` also prices in one more rare jewel
  (3 mods, average rolls) and names its mods. Compare it with a run without, because it is gear the player has to find.

Score = DPS × uptime × D^weight, D = sqrt(TotalEHP × smallest max hit) by default. A finished tree must have
guard violation 0 (resists not below the base tree's, Spirit ≥ 0, attribute requirements met, healing and mana
no worse than the base up to what a flask covers).

Single start by hand: `bin/lab lua/optimize.lua --build=B --profile=P --out=out/x/s0 [--tree-from=D] [--new-jewels=1] [--resume]`.

### 6. Gear check

```bash
bin/lab lua/gearcheck.lua --build=out/flame-breath-oracle/ms/best.xml \
    --profile=builds/flame-breath-oracle/profile.json --out=out/flame-breath-oracle/gear.json \
    --uniques="Crown of Eyes,Kaom's Heart"
```

Per slot: the value of each existing mod, the best additions at the top tier and the tier below (average
rolls, `[expensive]` and `[no open slot]` flags), and each listed unique in every slot it fits.

### 7. Passive order for the guide

```bash
bin/lab lua/pointorder.lua --build=out/flame-breath-oracle/ms/best.xml \
    --profile=builds/flame-breath-oracle/profile.json --out=out/flame-breath-oracle/order.json
```

Order of notables/keystones with their exact tree text, ascendancy by value, weapon-set nodes.

### Leveling characters (review someone's current character)

The standard config is a level-82 pinnacle boss, which makes a low-level character's numbers meaningless.
For a character still in the campaign, also write a leveling profile (example:
[builds/grisst/profile-leveling.json](builds/grisst/profile-leveling.json): enemy not a boss, enemy level near the
character's, Act resistance penalty, quests not yet reached switched off, each with a `why`). Then:

```bash
bin/lab lua/eval.lua --build=B --profile=builds/x/profile-leveling.json --sweep --out=out/x/eval-lvl.json
bin/lab lua/gearcheck.lua --build=B --profile=builds/x/profile-leveling.json --ilvl=20 --out=out/x/gear-lvl.json
bin/lab lua/supportcheck.lua --build=B --profile=builds/x/profile-leveling.json --group=1 --tier=2
bin/lab lua/nextpoints.lua --build=B --target=builds/<target>/optimized-pob-code.txt \
    --profile=builds/x/profile-leveling.json --points=20 --out=out/x/next.json
```

`nextpoints.lua` values the character's current nodes (flags ones not in the target tree) and lists the next
points toward a target build's tree, valued with the character's own gear. Check the code for duplicated
socket groups first (GOTCHAS #49).

### Leveling stages for a fresh-character guide (no PoB code to start from)

```bash
python3 tools/stagebuild.py --final FINAL.xml --planner "<file>.build" --stages builds/<slug>/stages.json --stage 22 --out out/<slug>/stage-22.xml
python3 tools/setsupports.py IN.xml OUT.xml --skill Cyclone --supports "Rage I,Heft"
```

`stagebuild.py` makes a stage character from the final build: passives the planner gives by that level (or `--all-passives`
for budget-gear checks), that level, the stage's raw item texts and skill groups from `stages.json` (gem levels from PoB's
level requirements). Rank its supports with `stagesupports.lua`, apply the best set with `setsupports.py`, then run the
fight simulator on it. One-weapon builds: set `"singleWeaponSet": true` in planner.json (GOTCHAS #91).

### 8. Filters

```bash
bin/lab lua/dumpbases.lua --out=out/bases.json        # once per PoB pin
python3 tools/filter.py builds/flame-breath-oracle/filter.json
```

Three files in `out/<slug>/filters/`: 1-Leveling, 2-EarlyMaps, 3-Endgame, each = build layer + NeverSink
Regular. Every file is checked for item names the game doesn't know (`tools/filtercheck.py`, GOTCHAS #88);
a new NeverSink release only needs `python3 tools/filter.py --rebase <files>`. Details and the
`filter.json` format: [docs/filters.md](docs/filters.md).

**Strict mapping filter (4th file, standard since 2026-12-19, Ryan's ask):** add a `strict` block to `filter.json`
and the tool also writes `<Name> 2b-Mapping-Strict.filter` on NeverSink VERY-STRICT: build upgrades loudest, sellable
rares next (unidentified-tier cutoff), currency etc., PoB-picked crafting bases, everything else hidden. Pick the
upgrade and crafting bases with PoB, per slot, on the build's code:

```bash
bin/lab lua/basetest.lua --build=<code.xml> --profile=<profile.json> --type=Ring --slot="Ring 2" --out=out/bases/ring.json
bin/lab lua/basetest.lua ... --type=Talisman --slot="Weapon 1" --mods=out/bases/talmods.txt   # weapons: same good roll on every base
```

The leveling file stays as it is (campaign drops are upgrades by themselves; strict hiding is for maps).
Rebase does not work on the strict file (a hide rule sits inside NeverSink's part): regenerate it. docs/filters.md.

### 9. In-game Build Planner file (.build)

PoE2's official Build Planner (PC, since patch 0.5) shows a plan on the passive tree, gems and gear slots. Format:
GGG's developer docs, "Build Planner" (version 1, experimental). `lua/buildplanner.lua` writes one file per build,
staged by character level, from the final tree, the point order and a per-build `builds/<slug>/planner.json`.

```bash
bin/lab lua/pointorder.lua --build=builds/x/final.txt --profile=builds/x/profile.json \
    --unlock-at=70 --out=out/x/order.json                     # --unlock-at: see GOTCHAS #53
bin/lab lua/buildplanner.lua --build=builds/x/final.txt --plan=builds/x/planner.json \
    --order=out/x/order.json --out="out/x/<Build Name>.build"
python3 tools/check_build.py "out/x/<Build Name>.build"      # schema + every id against PoB's game data
```

For a character already in progress add `--current=<their build>` (nodes they have, listed first) and
`--prefix=<nextpoints.lua --out json>` (their next points, valued on their own gear). Example: `builds/grisst/planner.json`.

What it does: passives in point order, each with `level_interval [L, 100]` (L = PoB's own level estimate for that
many points; ascendancy-locked nodes, and nodes reachable only through them, come after every open node and never before their trial; `check_build.py` fails a file that breaks this, GOTCHAS #87; regression `tests/check_build/run.sh`) and hover text "Point N, about level L"; ascendancy
nodes at `trialLevels`; skills and supports from `planner.json` with level ranges (`finalSupportsFrom` adds the final
build's supports); gear notes per slot plus the final build's items as endgame targets (`finalItemsFrom`). Ids come
from PoB data the way PoB's own exporter (`src/Modules/BuildExportPoE2.lua`) does it (GOTCHAS #54). It refuses to write
a file if any id is unknown, a passive is disconnected from earlier ones, a skill starts before its gem tier
allows, or a meta gem is listed (the format does not support them).

`planner.json` keys: `name`, `author`, `description`, `link`, `trialLevels` (4 levels), `currentLevel` (optional),
`skills` [{`gem`, `levels`, `text`, `supports` [name or {`gem`, `levels`, `text`}], `finalSupportsFrom`}], `skipSkills`,
`items` [{`slot` (PoB slot name), `levels`, `unique`, `text`}], `finalItemsFrom`, `finalItemLevels` {slot: level},
`skipFinalSlots`. Markup in `text`: `<b>{...}`, `<red>{...}`, `<rgb(r,g,b)>{...}` (see the GGG docs).

Not verified in game (as of 2026-12-13): how the planner treats `level_interval` (we assume "show from level L"),
several entries for one gear slot, and Sigil of Power / ascendancy-granted skills (left out). Ryan places the file in
`Documents\My Games\Path of Exile 2\BuildPlanner\` himself.

### 10. Numbered passive tree picture
Draws the tree with every point numbered in the order of a `.build` file (same numbers as the in-game Build Planner).
```
bin/lab lua/treedump.lua --build=<pob-code.txt or .xml> --out=out/<slug>/tree.json
python3 tools/treeimage.py --tree out/<slug>/tree.json --build "<file>.build" --title "..." --subtitle "..." --out out/<slug>/tree.svg
node tools/svg2png.js out/<slug>/tree.svg out/<slug>/tree.png
```

Planner entries saying "already have" draw as grey ticks; "Locked until X (trial N)" adds an orange dot. Put the PNG in `buildbook/site/files/<slug>/` (name it "... passive tree in order.png" so the Play view picks it up), plus a half-size `web-tree.webp` in the same folder; plus a half-size webp for the inline guide image (`![caption](files/...)`, only `files/` paths render).

Player asks "where is node X?": `bin/lab lua/resnodes.lua ... --paths --json=...` (or any node ids) then
`python3 tools/pathimage.py --tree out/<slug>/tree.json --build <char>.xml --nodes id1,id2,... --radius 650 --out x.svg`
draws a close-up with the taken nodes in gold and the planned ones numbered (use `--radius 2600` for a wider "where" view).

Free Spirit? `bin/lab lua/spiritrank.lua --build=<char>.xml --profile=P.json --free=40 [--addspirit=40]
[--only="War Banner,..."] [--set="bannerPlanted=true"]` adds each Spirit skill that fits, alone, and ranks it through the
evaluator (fight simulator included). `--addspirit` covers Spirit PoB's quest list misses (GOTCHAS #99): without it PoB
over-reserves and every row reads 0%. PoB 0.27 knows the Gemcrust Skull's +40, so use it only for Spirit no quest node gives. Buffs that need a config condition (banners: `bannerPlanted`) show 0% until it is set;
Attrition and Berserk read 0% in PoB 0.25.0 (not modelled; not re-checked on 0.27).

Genesis Tree (Breach) routes: `python3 tools/genesisroute.py [builds/<slug>/genesis/routes.json] [out/genesis]` checks each route step links to the womb or an earlier step (layout from poe2db 1.0, `snapshots/genesis-tree/layout-1.0.txt`) and draws one SVG per womb; render with `node tools/svg2png.js` (GOTCHAS #96).

### 11. Deliverables per build

Put in `builds/<slug>/`: `profile.json`, `filter.json`, `planner.json`, the `.build` file, the final `pob-code.txt`, and a `README.md` with the
verified numbers (copy the shape of [builds/flame-breath-oracle/README.md](builds/flame-breath-oracle/README.md)).
The guide itself is a Build Book page (GUIDE-WORKFLOW.md lists its required sections; no Claude Doc copy since 2026-12-14). Filters go to Ryan to place himself.

### 12. Add it to the Build Book

Every finished guide or road map goes into the Build Book (public site + installable app Ryan shares with friends):
add it under `buildbook/src/`, `node buildbook/build.mjs`, commit, deploy. Steps and picture method: [buildbook/README.md](buildbook/README.md).

### 13. Gear upgrades card (Play view)
From a character's current PoB code: what each worn mod is worth and the best additions per slot, in % damage and
% toughness (EHP), shown on the Play view. Use a leveling profile that scores the skills the player presses at that stage.
```
bin/lab lua/gearcheck.lua --build=builds/x/now.xml --profile=builds/x/profile-now.json --ilvl=<level+2> --out=out/x/gear.json
bin/lab lua/statweights.lua --build=builds/x/now.xml --profile=builds/x/profile-now.json --level=<L> --out=out/x/weights.json
python3 tools/gearcard.py --gear out/x/gear.json --char <characters id> --level <L> --skills "A,B" --out buildbook/src/gear/<id>.json \
    --weights out/x/weights.json --bases-out buildbook/src/gear/bases.json
node buildbook/build.mjs
```
`gearcard.py` also saves per-stat weights (% per point, from the same run). When the player imports a newer code in the
app, items that changed are valued with those weights: linear estimates, median error ~2%, 90% within ~11% on the
friend's level-18 gear (2026-12-14). They drift after a new weapon or ~10 levels; refresh from a new code then.
`statweights.lua` + `--weights` give the per-line values in the **Your gear** card (Play view): a slot board of the worn
items (tap one to see what each line is worth) and, for a pasted item, the worn and new item side by side. Checked with
`lua/cmptest.lua` (exact PoB swaps): GOTCHAS #69. The verdict itself comes from Live numbers (13c). Only without a
character code, or when the browser engine can't start, the card shows its own estimate (armour and jewellery only; same
weighting as the lab score: damage x toughness^0.25; amber when a resistance would drop below 75%).

### 13b. The one paste box, and "Measure again"
**There is one place to paste, the "Paste here" card on the Play view (`takePaste` in `buildbook/site/index.html`).** It takes a
character code or an item copied in game and works out which; Ctrl+V anywhere on the page does the same. A code becomes that
character for the whole page (it switches character when needed) and starts Live numbers; an item is tried in Live numbers
and the answer shows under the box. An item pasted before any code is held and checked once the code arrives. Don't add a
second paste field to another card: hand the text to `takePaste`. Test: `tests/paste/run.sh` (needs Playwright, else skipped).

**Measure again** (Your gear card) redoes the upgrade ideas and line values: it opens a prefilled GitHub issue
`Refresh gear: <character id>` with the stored code. `.github/workflows/lab-button.yml` runs `tools/refresh_gear.py` (code ->
now-lvl.xml + a leveling profile made from the code's level -> steps 13's gearcheck / statweights / gearcard -> build.mjs,
commit to main, then publishes the site). Which skills are scored at which level: `buildbook/src/refresh.json`.
Who may press it: the repo owner for every character, plus the GitHub logins in that character's `users` list in
`refresh.json` (a friend gets only their own character; anyone else gets a "not on the list" reply). To add a friend,
put their login in `users` and merge. The app then polls the public issues API (no token, 20 s interval, stops after
12 min) and says when the numbers are ready. The automatic profile's quest levels are typical values, not checked per
character. The same workflow still answers an issue `Check item: <character id>` with an exact swap (`tools/check_item.py`,
`lua/itemtest.lua`); the app no longer opens those, since Live numbers does it in the browser. Locally:
```
python3 tools/refresh_gear.py --char grisst --code code.txt
python3 tools/check_item.py --char grisst --item item.txt
```

### 13c. Live numbers (Path of Building inside the Build Book)
The Play view's **Live numbers** card runs PoB itself in the browser: its Lua files plus this repo's `lua/lab.lua`,
`lua/fight.lua` and `configs/standard.json`, on Lua compiled to WebAssembly, in a background worker. No server, no key.
Players paste a code once, then change items, gem levels, supports, passives, level and quest rewards, undo, and copy the
code out. Numbers are the lab's own (`tests/engine/run.sh` compares every one of them with LuaJIT).

| Piece | What it is |
|---|---|
| `engine/src/host.c`, `prelude.lua`, `api.lua` | C host, LuaJIT look-alike, and the questions the page can ask (load, tryChange, apply, undo, measure, ...) |
| `engine/patches/`, `engine/versions.lock` | pinned Lua fork + the LuaJIT syntax PoB uses |
| `buildbook/site/engine/` | the built files the site serves; `bbengine.js` is the page's API (documented at its top) |
| `buildbook/site/live.js` | the card; fires `bb:snapshot` on `document` with `{before, after, notes, problems, itemSlot, verdict}` |
| `buildbook/site/stats.js` | the pictures in that card (hit slider + life globe, resistances, damage, healing, gem levels), drawn from the before/after snapshots |
| `buildbook/src/engine.json` | which lab profile scores each character |

Two fights: damage against the standard pinnacle boss, toughness and resistances against an ordinary boss of the
character's level (area level 80 from level 65). Below 65 the act resistance penalty isn't modelled.
**After changing `lua/lab.lua`, `lua/fight.lua`, `configs/standard.json`, `engine/src/` or PoB: `engine/build.sh`, commit
`buildbook/site/engine/`** (the test fails otherwise). `engine/build.sh --wasm` is only needed when host.c, the patches or
the Lua pin change. The service worker keeps the 5 MB pack across site updates until its version changes.

## Updating Path of Building

1. Change `POB_COMMIT` (and `POB_VERSION`) in `versions.lock`.
2. `./setup.sh` - if a patch no longer applies, fix the patch.
3. `tests/run.sh`. It runs every regression from a clean `out/`; GitHub runs the same on each pull request (`.github/workflows/tests.yml`).
4. Run step 4 on every `builds/*/` code on the old and the new pin (keep the old checkout next to this one) and trace
   each change to a gem, a mod or a config box before believing it (GOTCHAS #101-#103). Read eval's "off, but this build reacts to them" line.
5. Re-run `lua/stagesupports.lua` for every guide and stage: the best supports can change when the gem data did not (GOTCHAS #103).
   List changed **advice** apart from changed numbers.
6. `bin/lab lua/dumpbases.lua` and `lua/dumpgamedata.lua` again, then `python3 tools/guidecheck.py`.
7. `engine/build.sh`, then commit `buildbook/site/engine/` (13c).

## Layout

```
setup.sh, versions.lock, patches/   pinned, patched PoB headless
bin/lab                             runs a lab script under the pinned LuaJIT
lua/lab.lua                         shared: load, standard config, mechanics, evaluator, score
lua/eval.lua optimize.lua gearcheck.lua pointorder.lua groups.lua groupsprofile.lua nextpoints.lua supportcheck.lua supportorder.lua combos.lua buildplanner.lua dumpbases.lua selftest.lua stagesupports.lua grouptoggle.lua dumpgamedata.lua resview.lua resquests.lua resnodes.lua fight.lua fightsim.lua ideas.lua crossfight.lua
tools/decode.py snapshot.py multistart.py filter.py check_build.py pathimage.py ninja_extract.js ideas.py
configs/standard.json               the standard fight
builds/<slug>/                      per-build profile, filter spec, code, verified numbers
snapshots/                          committed ladder snapshots
filters/neversink/                  NeverSink base filter (version in file name)
engine/                             Path of Building for the browser (13c)
buildbook/                          Build Book site source: guides by class, level-by-level road maps
out/                                generated (git-ignored)
```

Never edit or add game files. Filters are the only thing that goes into the game folder, and Ryan places them.

## 14a. Can a normal player play every stage? (`stagecheck.py`)

```bash
python3 tools/stagecheck.py builds/<slug>            # typical self-found gear; report in out/<slug>/stages-typical.md
python3 tools/stagecheck.py builds/<slug> --gear thin --only 22,40
bin/lab lua/stagecheck.lua --build=CODE.txt --profile=P.json --skills="Rend" --gear=own   # a real character's code
tests/stagecheck/run.sh
```

Every stage of `builds/<slug>/stages.json` is rebuilt at its level, dressed by `lua/stagegear.lua` in rares a player
would have found by then (3 useful mods, one tier below the best, average rolls), limited to the sockets and support
tiers real characters had (`configs/player.json`), and put against that act's boss with only the quest rewards of
finished acts (`lab.stageView`). It reports damage, toughness, healing, mana, attributes, Spirit and resistances, plays the
old skill at the new level where the main skill changes (SWITCH), and compares with Grisst at the same level.

`stages.json` needs a `"plan"` (final code, planner file, profile, gear kinds; see `--help`). Write one for every new guide.
Gear fit on 11 real codes (22 Dec 2026, `tests/stagecheck/gearfit.lua`): median damage 1.2x, life 1.13x, EHP 1.11x the real
character. Unique-dependent stages read low unless the unique is in `"items"`. No flasks, charms or runes are counted.

## 14. Guide fact check and per-stage support ranking

Run before publishing any guide, road map, Play-view entry or planner file (GUIDE-WORKFLOW step 15c).

```bash
bin/lab lua/dumpgamedata.lua                      # once per PoB pin -> out/gamedata.json
# rank every support a skill could take at a stage (Rage I scored at the Rage you hold)
bin/lab lua/stagesupports.lua --build=$PWD/builds/x/stage.xml --profile=$PWD/builds/x/profile-boss.json \
    --skill="Rend" --tier=4 --slots=3 --top=9 --rage=30 --baserage=0 \
    --exclude="Hit and Run,Ambrosia I,Ambrosia II,Living Lightning I,Living Lightning II" \
    --json=$PWD/out/x/rank-rend-48.json
python3 tools/guidecheck.py buildbook/src/guides/x.md builds/x/planner.json buildbook/src/library.js \
    --ranking out/x/rank-rend-48.json
```

`guidecheck.py` checks: gem names exist; tier claims; tier-to-level unlocks (tier 3 = 6, 4 = 10, 5 = 14, 7 = 22,
8 = 26, 9 = 31, 11 = 41, 13 = 52, 14 = 58); every support listed for a skill can support it (PoB's own type rules,
including a gem's extra effects and minion types); spell-only buffs in an attack guide; "X gives Rage / Power
Charges" needs a PoB stat on X (or on a support named with it); quest Spirit amounts; base and unique level and
attribute requirements; "not checked" claims are listed and a "What's checked" section exists. With `--ranking`,
a support the guide picks that PoB scores at 0% or outside the top 25 is a warning. Exit code 1 on any error.
Known limits: it reads text patterns, so a claim worded unusually can slip past; totem, meta and companion skills
use another skill's types, so those support checks are warnings, not errors.

`stagesupports.lua` strips the skill's supports, scores each compatible support gem of tier 1..`--tier` alone, keeps
the `--top` best and tries every `--slots`-sized set. It prints every profile skill, because Rage (and other global
effects) raise all attacks. Tier-0 gems are skipped (GOTCHAS #51). `--exclude` is for supports PoB can't judge fairly
(usage conditions, flask charges, triggered bolts): name them in the guide as not measured. `--keep="Rage II"` holds a support in every set for a reason single-skill DPS can't see (Rage II on Rend refills Flame Breath's Rage, fight simulator); exclude Rageforged there, since it spends the Rage Flame Breath needs.

### 14b. Fight simulator (rotation, uptime, Rage)

For any build whose damage depends on timing (cooldowns, channels, Rage, warcries), simulate the boss fight instead
of writing an uptime formula (GOTCHAS #84, #85):

```bash
bin/lab lua/fightsim.lua --build=$PWD/builds/x/stage.xml --profile=$PWD/builds/x/profile-boss.json \
    [--skills="Flame Breath,Rend,Ferocious Roar"] [--assume="empowered=false"] [--seconds=60] [--json=out/x/fight.json]
tests/fightsim/run.sh                              # regression: matches Ryan's in-game Flame Breath timings
```

`lua/fight.lua` reads every bar skill's numbers from PoB (DPS at 0 and max Rage, cooldown, stored uses, attack or
warcry use time, Rage per hit from Rage supports, warcry Rage per enemy Power (boss = 20), Rage channel cost, free and
minimum channel time, Empowered cost change, Rageforged spend and skip chance, "cannot gain Rage during use", Rage
regeneration, inherent Rage loss), plays a fight in 0.05 s steps and searches rotations: channel start Rage, Rage
builders in priority order, filler attack. It prints the best rotation, its damage share, the first events and the
**open assumptions** (rules not in the data, `fight.ASSUMPTIONS`, each with the in-game test that settles it). The
guide's "How to play" boss rotation comes from this output, and its "What's checked" table lists the open assumptions.

With `"mechanics": { "rage": "channel" }`, `lab.evaluator` and `lab.applyRage` (eval, optimize, gearcheck,
stagesupports, ...) take channel uptime and average Rage from the simulator's best rotation on `profile.fight.skills`.
PoB numbers per skill are cached by that skill's gems, gem levels and max Rage, so a support swap recalculates one
skill; tree or gear changes that alter attack speed without changing max Rage are not picked up until `fight.reset()`.

Skills that do no damage themselves (buffs, curses, marks, Pain Offering) score -100% there (GOTCHAS #79). Measure the
skill itself with `bin/lab lua/grouptoggle.lua --build=B --profile=P` (disables each group alone, prints score and
per-skill change), and put every damage group from `groupsprofile.lua` in the profile first.

## 16. Find an original build (`ideas.py`)

Looks for skills that are strong in PoB and that almost nobody plays. About two hours on 4 cores; every step can be run
again to continue.

```bash
U=snapshots/<date>-<league>-skill-usage.json          # poe.ninja skill percentages, read in the browser pane
python3 tools/ideas.py screen --out out/ideas --usage $U   # every rare skill alone, same gear budget, best 5 supports
python3 tools/ideas.py short  --out out/ideas --usage $U   # drops what PoB can't judge (triggers, minions, corpses)
python3 tools/ideas.py ascend --out out/ideas              # every ascendancy
python3 tools/ideas.py tree   --out out/ideas              # grows a 100-point tree (optimize.lua --points)
python3 tools/ideas.py finish --out out/ideas --only "A,B,Ice Shot"   # supports, Spirit buffs, attributes; mana and healing count
python3 tools/ideas.py finish --out out/ideas --gear strong --only "A,B,Ice Shot"   # again with six top-tier mods per item (needs the first finish)
python3 tools/ideas.py report --out out/ideas --usage $U
tests/ideas/run.sh
```

It measures gems, basic attacks, and skills that come with a weapon base, a unique or an ascendancy passive (`lua/grants.lua`;
`screen --kind granted` for only those). A granted skill is measured with its source: the item is worn, or the passive is taken and only
that ascendancy is tried. Not covered: minion armies, triggers, uniques that change a skill without granting one, two-skill
combinations, charges and curses. The rows it can't judge stay in `shortlist.md` with the reason.

`finish` halves a build's score for every 3 s of mana short of 10 s, every 1% of life lost per second and every 15
attribute points missing, so it gives up damage for a build that can be played. Always finish a few played skills the same way.

Crossbow build? `lua/crossfight.lua` plays a boss fight bolt by bolt (clips, reloads, one charged shot, Fresh Clip) with dodge
pauses, because PoB assumes you never stop firing:

```bash
bin/lab lua/crossfight.lua --build=$PWD/A.xml --profile=$PWD/P.json --clip="Galvanic Rounds" --shot="Plasma Blast" --clip-from=$PWD/B.xml
```

Before showing a candidate to Ryan: read the skill's description and PoB's hit count (GOTCHAS #114-117), search the web for
a published version, and write the shortest in-game test that would prove the number wrong. A pick then goes through
GUIDE-WORKFLOW steps 4-15 like any other build; the trees here are first drafts.
