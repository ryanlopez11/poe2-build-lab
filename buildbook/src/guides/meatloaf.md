# The Meatloaf Guide: Cyclone Duelist (Master at Arms, PoE2 1.0)

2026-12-22 · Re-checked on Path of Building 0.27: new support order, and a warning about Berserk

## At a glance

You hold one button and spin through monsters with a big two-handed sword. It is the simplest bar we found for a first ARPG character: from level 22 the whole build is **hold Cyclone**. Made for a brand-new player starting a fresh Duelist at level 1.

|  | Value | What it means |
|---|---|---|
| Skill | Cyclone (tier 7, so level 22: PoB) | Hold the button to spin. You can walk while spinning (PoB: "usable while moving") |
| Ascendancy | Master at Arms (Duelist) | 28,062 of the 1.0 ladder's Duelists are Master at Arms; Cyclone is the 8.2% using it as main skill (poe.ninja, 18 Dec) |
| Damage, budget rares | 47,579 DPS | All passives, rare gear only (PoB, standard boss test) |
| Damage, finished build | 355,009 DPS | Optimised tree, the top player's gear (PoB) |
| Toughness (EHP) | 6,385 budget / 39,720 finished | Armour build: physical hits hurt less, the finished build is very tanky (PoB) |
| Difficulty | Easy to play, one thing to watch | Mana (and later life) cost of spinning, see "Staying alive" |
| Good at | Packs, walking through maps, bosses that stand still | Big area, you move while hitting |
| Bad at | Nothing big; long boss fights drain your resource | See "Staying alive" |

**One honest note.** We first said "Elemental Cyclone". The ladder disagrees: the top Cyclone Masters at Arms do about **95% physical damage** (poe.ninja, 18 Dec), so this is a physical Cyclone. It still looks great on screen.

## How the build works

- **Cyclone** spins you in place or while walking, hitting everything around you many times a second (PoB: one hit every 0.25 s at level 22, 0.12 s finished).
- **Rage:** the **Rage I** support makes every Cyclone hit give 3 Rage (PoB). Rage makes your attacks stronger (PoB sweep: +130% at 33 Rage on the finished build, +164% at 44), and the Battle Trance notable raises the cap to 44 (PoB). Spinning keeps it full: average 43 of 44 in a boss fight (fight simulator).
- **Armour and life:** Strength nodes, Armour nodes and the Iron Reflexes keystone (all your evasion becomes armour) make physical hits small.
- **Master at Arms:** Manifold Master gives a free Weapon Mastery (we pick Conviction: your physical hits are Lucky, +12.4% damage in PoB). Pit Fighter, Abundance and Traditions of Combat are defence and sustain nodes PoB can't score (0% in PoB: not measured).

## Gem plan by level

You play two skills on the way up: **Bloodied Blade** from level 1, **Cyclone** from 22. Skill gems unlock by tier: a tier-N gem needs a level-N uncut skill gem, and the character level shown is the earliest you can use it (tier 3 = 6, tier 4 = 10, tier 5 = 14, tier 7 = 22, tier 14 = 58: PoB).

### Which skill to use at each level

| Your level | Press this | Why |
|---|---|---|
| 1–21 | **Bloodied Blade** (tier 1) for everything | Area sword strike. Moves you forward into the pack and swings twice (gem text). PoB counts one swing, 71 DPS at level 12; Engage and Sand Scour show 94 and Charged Slash 79, but Engage knocks enemies away and Sand Scour steps you backwards (gem text). If both swings land, Bloodied Blade is ahead (not checked in game) |
| 22–100 | **Hold Cyclone** (tier 7, level 22) | Your only damage button from here. Needs a **two-handed sword** (PoB: Cyclone "requires both hands"; this guide uses two-handed swords from level 1) |
| 10+ | **Herald of Blood** (tier 4, 30 Spirit) on the bar, always on | Ladder players use it for pack clear. PoB scores it 0% on a single boss: not measured for packs |
| 58+ | **Berserk** (tier 14, Spirit), **only once you leech or regenerate enough life** | +19% damage on budget gear, but it drains 4.3% of your life every second while you spin (PoB). Read "Staying alive" first |

You get Spirit from quests: +30 King in the Mists (Act 1), +30 Ignagduk (Act 3), +40 The Blighted (Act 5, optional quest in the Blighted Crypt). The first two: PoB quest data. The Act 5 one: our 1.0 campaign notes, not re-checked.

### Supports for every skill (add them in this order)

Every skill gem starts with 2 support sockets. A Lesser Jeweller's Orb adds a 3rd, a Greater Jeweller's Orb a 4th. Put supports in from the top of each list: the first is worth the most. You can use the same support in more than one skill; each copy needs its own uncut support gem.

**Why your levels won't match exactly.** A tier-3 or tier-4 support needs an uncut support gem of that level, and those drop at random. So the "from" level is roughly when to *start looking*. Until you find one, keep the lower one you have. The order never changes.

| Skill | From | 1st | 2nd | 3rd | 4th | 5th |
|---|---|---|---|---|---|---|
| **Bloodied Blade** | 1 | Rage I (tier 1) | Brutality I (tier 1), then Brutality II (tier 2) |  |  |  |
| **Cyclone** | 22 | Rage I (tier 1) | Brutality II (tier 2) | Heavy Swing (tier 4); Chaos Attunement (tier 3) until you find one |  |  |
| **Cyclone** | 40 | Rage I | Brutality II | Heavy Swing | Heft (tier 5) |  |
| **Cyclone** | 62 | Rage I | Brutality II | Heavy Swing | Heft | Close Combat II (tier 5) |
| **Cyclone** | 80 | Rage I | Brutality II | Heavy Swing | Heft | **Rageforged II** (tier 5) instead of Close Combat II |
| **Herald of Blood**, **Berserk** | — | None |  |  |  |  |

You only ever add to this list; the one swap is Rageforged II at 80. **Don't upgrade Brutality II to Pure Brutality:** it removes all fire, cold, lightning and chaos damage from the skill (gem text), and it scored lower at every stage in PoB.

**Keeps running out of mana? Use Mana Leech (tier 2).** With gear a new player really finds, Cyclone empties its mana in 10 to 16 seconds at every level (PoB). **Mana Leech** in place of your last support fixes it for about a fifth of the damage:

| Level | Without Mana Leech | With Mana Leech |
|---|---|---|
| 22 (2 sockets) | Rage I, Brutality II: 431 DPS, empty in 10 s | Rage I, Mana Leech: 338 DPS, empty in 70 s |
| 40 (3 sockets) | + Heavy Swing: 1,923 DPS, empty in 14 s | Rage I, Brutality II, Mana Leech: 1,540 DPS, never empty |
| 62 (4 sockets) | + Heft: 10,312 DPS, empty in 16 s | Rage I, Brutality II, Heavy Swing, Mana Leech: 8,234 DPS, never empty |

This counts one mana regeneration mod on a ring and no flask, against a boss (PoB, realistic-gear check, 22 Dec; not checked in game). Swap it back out when your mana holds without it.

**Bosses only: Concentrated Area (tier 1).** It gives 30% more damage and 50% less area (gem text). Swapped in for Heavy Swing at 22 and 80, Heft at 40 or Close Combat II at 62, it adds 6 to 11% damage (PoB). We left it out because you clear packs by walking through them and half the area hurts that. Fine if you want to swap it in for a hard boss.

**How these were picked (PoB 0.27, 22 Dec).** For each skill and stage, every support you can cut at that level was tried alone, then every set from the best ones (`stagesupports.lua`), on a level 12, 22, 40 and 62 version of this build with rare gear for that level.

| Stage | Best set in PoB | DPS | Unsupported |
|---|---|---|---|
| Bloodied Blade, level 12 | Rage I, Brutality II | 71 (Brutality I: 68; the old Fire Attunement: 66) | 41 |
| Cyclone, level 22 | Rage I, Brutality II, Heavy Swing | 443 (Chaos Attunement instead of Heavy Swing: 414; with Concentrated Area: 471) | 195 |
| Cyclone, level 40 | Rage I, Brutality II, Heavy Swing, Heft | 2,691 (with Concentrated Area: 2,865) | 844 |
| Cyclone, level 62 | + Close Combat II | 12,197 (with Concentrated Area: 13,520) | 2,644 |
| Cyclone, finished | Rage I, Brutality II, Heavy Swing, Heft, Rageforged II | 355,009 (with Concentrated Area for Heavy Swing: 382,732) | 111,350 |

**What changed on 22 Dec.** The list used to be Rage I, Pure Brutality, Heft, Close Combat II. The game's gems are the same; Path of Building 0.27 now counts three supports it used to score wrong (Brutality II and Concentrated Area as 0%, Heavy Swing as a loss) and no longer lets Pure Brutality keep elemental damage. On 0.27 the old list does 14 to 30% less damage than the new one, depending on the stage.

Not ranked, because PoB can't judge them fairly: Hit and Run, Ambrosia, Living Lightning, Deliberation (conditions PoB can't see), and Rage II/III (they change how Rage is gained, which the fight simulator covers with Rage I).

### Your finished Cyclone (add supports in this order)

| Order | Support | Tier | Damage lost if you take it out (PoB) | What it does |
|---|---|---|---|---|
| 1 | Rage I | 1 | 18.0% | 3 Rage per hit; keeps Rage full |
| 2 | Brutality II | 2 | 22.7% | Extra physical damage, less elemental damage |
| 3 | Heavy Swing | 4 | 17.8% | More physical damage, 10% slower hits |
| 4 | Heft | 5 | 18.8% | Higher maximum physical damage |
| 5 | Rageforged II | 5 | 26.4% | Spends Rage for more damage. Rage I refills it (not checked in game, see the last section) |

### Which gems to level first

Only skill gems gain levels. Keep **Cyclone** at the highest level you can, then Herald of Blood, then Berserk if you use it. Quality on Cyclone helps too.

## Leveling: level 1 to maps

| Stage | Level (about) | Do this |
|---|---|---|
| Start | 1 | Make a **Duelist**. Socket **Bloodied Blade**, add Rage I then Brutality I as you find support gems. Equip any sword; switch to a **two-handed sword** as soon as one drops (the leveling filter highlights them). |
| Act 1 | 10 | **Herald of Blood** (tier 4) once King in the Mists gives you 30 Spirit. |
| Act 1–2 | 12–20 | Points 1–24 on the tree. First weapon set points arrive in Act 1 (see the box under Passive tree order): spend them on the next numbers too. |
| 1st trial | ~22 | **Trial of the Sekhemas or Trial of Chaos**: pick **Master at Arms**. Take Armour and Evasion, then **Pit Fighter**. |
| Cyclone | 22 | Cut a level-22 uncut skill gem into **Cyclone**. Supports: Rage I, Brutality II, Heavy Swing (Chaos Attunement until found). Drop Bloodied Blade. From now on: **hold Cyclone**. |
| 2nd trial | ~36 | Passive Points, then **Manifold Master**. It asks you to pick a Weapon Mastery: **Conviction**. |
| Tier 5 supports | ~40 | Add **Heft** as the 4th Cyclone support. |
| Blood Price | 51+ | Optional: **Blood Price** helmet (~9 Chaos, level 51). Spinning then costs life instead of mana. Read "Staying alive" first. |
| Berserk | 58+ | **Berserk** (tier 14) only when your life stays up while you spin. On cheap gear leave it off ("Staying alive"). |
| 5th socket | ~62 | Add Close Combat II as the 5th Cyclone support. |
| 3rd trial | ~65 (after 60 in 1.0) | Armour and Evasion, then **Abundance**. |
| 4th trial | ~75 | Attack Damage, then **Traditions of Combat** → pick **Karui Artefacts**. |
| Rageforged II | 80 | Swap Close Combat II for Rageforged II. |

Resistances are the most common reason new players die late in the campaign. Check them after every act: aim for 75% fire, cold and lightning before maps.

## Passive tree order

Take the notables in this order; the small nodes between them are the path. The numbers match the in-game Build Planner and the tree picture at the bottom. None of these nodes is locked behind an ascendancy (PoB: no unlock constraint on any node in this tree).

| Point | Notable | What it gives (PoB) | Level (about) |
|---|---|---|---|
| 5 | Guts and Glory | 15% attack damage, 10% damage if you killed recently | 6 |
| 11 | Armed to the Teeth | 15% melee damage | 12 |
| 21 | Overwhelm | 25% damage with two-handed weapons | 18 |
| 22 | Curved Weapon | Accuracy, Dexterity | 19 |
| 27 | Cruel Methods | 15% physical damage, armour break | 24 |
| 30 | Backup Plan | Armour and evasion | 27 |
| 40 | Battle Trance | +8 maximum Rage | 33 |
| 44 | Mass Hysteria | 6% attack speed | 36 |
| 47 | Blazing Arms | 16% attack damage | 39 |
| 58 | Greatsword | Critical damage, reach with two-handed weapons | 46 |
| 64 | Tempered Defences | 25% armour, armour also vs elemental hits | 51 |
| 73 | Crushing Verdict | 50% attack damage, 5% less attack speed | 57 |
| 76 | Colossal Weapon | 12% attack area | 60 |
| 79 | Perpetual Motion | Channelling skills cost 25% less mana, less stun while spinning | 63 |
| 81 | Battle Dance | 35% attack damage while moving | 64 |
| 100 | Giantslayer | 30% damage against rares and bosses | 76 |
| 107 | Quick Sand | 20% physical damage | 83 |
| 109 | Sand in the Eyes | 9% attack speed | 85 |
| 112 | Passthrough Rounds | 20% physical damage | 88 |
| 113 | Iron Reflexes (keystone) | All evasion becomes armour | 89 |
| 116 | Voracious | 15% attack speed while leeching | 92 |
| 120 | Crushing Judgement | 25% attack area damage | 96 |

Jewel sockets at points 28, 89 and 121.

**Ascendancy, by trial**

| Trial | Take | Notes |
|---|---|---|
| 1st (~22) | Armour and Evasion, then **Pit Fighter** | Grants the Blood of the Arena skill (PoB). Not measured in PoB |
| 2nd (~36) | Passive Points, then **Manifold Master** + free Weapon Mastery: **Conviction** | Conviction: physical hits are Lucky, +12.4% damage (PoB). Manifold Master also turns 6 normal points into weapon set points (PoB node text) |
| 3rd (~65) | Armour and Evasion, then **Abundance** | Life leech can overflow your maximum life (PoB node text; not measured) |
| 4th (~75) | Attack Damage, then **Traditions of Combat → Karui Artefacts** | +200 life, attacks gain physical damage from their life cost (ladder item and node text; not measured) |

> **Weapon set points (read this once).** Weapon set points are 24 extra points from quests (2 per reward). They only go on nodes while the tree is switched to set 1 or set 2, and a node only works while that set is equipped. Points marked "weapon set 1" in other guides use them. Normal points can't take those nodes, and weapon set points shouldn't go on normal ones.
>
> **For Meatloaf it's simpler:** you only ever hold one weapon, in **weapon set 1**. So weapon set points are just extra points. When you get some, switch the passive tree to **set 1** (the arrow at the left of the tree), and spend them on the **next numbers** in the plan, exactly like normal points. Maxroll says the same: until you use two sets, use them "as extra Passives" (source: maxroll.gg PoE 2 Passive Tree and Weapon Specialisation, read 18 Dec). **If your damage ever drops suddenly, you pressed weapon swap: press it again to get back to set 1.** Manifold Master gives a third weapon set; leave it empty.

## Gear: budget path and the full version

### Budget path

| Slot | What to get | Approx. cost (poe.ninja, 18 Dec) |
|---|---|---|
| Weapon | Two-handed sword with high physical damage and attack speed. Later **+3 to Level of all Melee Skills** | cheap → the biggest upgrade |
| Amulet | **+3 to Level of all Melee Skills** when you can afford it; life and resistances before that | varies |
| Helmet | **Blood Price** (unique, level 51): +life, spinning costs life instead of mana, attacks gain physical damage from the life cost (ladder item text) | ~9 Chaos |
| Rings | Life, resistances; one ring with **life leech** if you wear Blood Price, **mana leech** if you don't | cheap |
| Gloves, boots, body, belt | Life, armour, resistances to 75%, Strength and Dexterity (you need about 157 Str and 86 Dex for the finished gear: PoB) | cheap |

### How damage grows with gear (PoB, all passives, standard boss test)

| Gear | DPS | EHP |
|---|---|---|
| All rares (budget) | 47,579 (39,894 without Berserk) | 6,385 |
| + Blood Price helmet | 52,866 | 7,067 |
| + weapon with +3 melee skill levels | 60,986 | 7,067 |
| + amulet with +3 melee skill levels | 67,747 | 7,067 |
| Top player's full gear | 355,009 | 39,720 |

### Upgrade order once you have currency

Swapping each top-gear item for its budget version, one at a time (PoB): weapon −67.9% damage, amulet −21.1%, gloves −14.1% (and −32.7% toughness), helmet −10.0%, belt (Mageblood) −6.4% damage and −41.6% toughness, body (Morior Invictus) −5.3% damage and −40.4% toughness, boots 0% damage and −22.9% toughness, rings about −3% each. So: **weapon, amulet, gloves, then the defensive uniques.**

### The top player's items, for reference

| Slot | Item |
|---|---|
| Weapon | Holy Longsword (rare two-handed sword) |
| Helmet | Blood Price (~9 Chaos) |
| Body | Morior Invictus (~3.0 Divine) |
| Belt | Mageblood (~384 Divine: a far-future item) |
| Amulet, gloves, boots, rings | Rares |

## Shop search (vendor windows)

Loot filters only change items on the ground; vendor windows ignore them. Type into the **search box at the bottom of the vendor window**: matching items stay lit, everything else dims. Paste one line, quotes included. `|` means "or".

- **Leveling (to level 51):** `"two hand|physical dam|resist"`: two-handed swords, physical damage, resistances
- **Early maps:** `"melee skills|physical dam|resist|maximum life"`: +melee skill levels (weapon, amulet), physical damage, resistances, life
- **Endgame:** `"melee skills|attack speed|chaos res|maximum life"`: +melee levels, attack speed, chaos resistance, life

Not tested in game yet. If nothing lights up, try one word at a time.

## How to play

### Boss rotation (fight simulator)

The fight simulator (`lua/fightsim.lua`, 60 s boss fight, every skill's numbers from PoB) tried every order of your bar skills. At every stage (22, 40, 62, finished) the best rotation is the same: **hold Cyclone, nothing else.** Rage stays full from Rage I (finished build: average 43.3 of 44 Rage, fight DPS 356,149; level 40: 2,693; level 62: 12,216).

1. Walk up to the boss holding Cyclone.
2. Keep holding. Walk out of big ground effects while spinning; you keep hitting.
3. When the boss winds up a big slam, let go and dodge-roll, then spin again.

### In maps

Hold Cyclone and walk through packs. Herald of Blood helps clear (ladder players run it; not measured in PoB).

### Staying alive

- **Mana while leveling (PoB).** Spinning costs mana faster than you regenerate it: at level 22, 18 mana per second against 5 regenerated (132 mana = about 10 s of spinning); at level 62, 61 against 12. Spin in bursts between packs, keep a **mana flask** on 1 and press it, and pick mana leech or mana regeneration on rings. Still empty on bosses? Put the **Mana Leech** support in your last Cyclone socket (table under the gem plan). Perpetual Motion (point 79) makes channelling 25% cheaper.
- **Berserk (from 58) drains your life while you spin** (corrected 22 Dec; this guide used to say "always on"). It takes 0.1% of maximum life per Rage every second while you aren't losing Rage (gem text), and Cyclone never lets Rage drop. At full Rage that is 4.3% per second: 58 of 1,357 life at level 62, 102 of 2,375 on budget gear at 100 (PoB). With no leech or regeneration, nonstop spinning kills you in about 23 seconds. It is worth +17% damage at 62 and +19% on budget gear (PoB), which is not worth dying for. **Leave it off until your life stays level while you hold Cyclone on a rare or boss.** Life leech on a ring and life regeneration are what fix it.
- **Blood Price (from 51) moves the mana cost to life** (76 life per second on budget gear: PoB). PoB shows budget leech at 34 to 40 per second, short of that, so on budget gear life drains while you spin: about 42 per second without Berserk, 143 with it. **Never use Blood Price and Berserk together on budget gear.** The finished build sustains both (leech up to 259 per second against 145 cost and 45 net drain: PoB). Wear Blood Price once you have a life leech ring, and watch your life bar the first time. If it drains, go back to a normal helmet. **Not checked in game.**
- Keep fire, cold and lightning resistance at 75%.
- Armour makes physical hits small, not elemental ones. Tempered Defences (point 64) helps against elemental hits.

## Loot filters and PoB codes

Three loot filters, each the full NeverSink Regular filter (1.0.1a) with a build layer on top. Use one at a time and switch as you progress.

| File | Use from | What it highlights |
|---|---|---|
| Meatloaf Cyclone 1-Leveling.filter | Level 1 | Two-handed swords, Strength armour, build uniques |
| Meatloaf Cyclone 2-EarlyMaps.filter | Maps (area level 65) | Rare two-handed swords, rings, amulets, belts at useful item levels |
| Meatloaf Cyclone 3-Endgame.filter | Tier 15+ maps | Same, at top item levels |

Build uniques (Blood Price, Morior Invictus, Mageblood) show with a pink beam and star. Build drops use alert sounds 12–14.

**To install:** put the .filter files in Documents/My Games/Path of Exile 2/, then pick one under Options → Game → Item Filter.

**In-game Build Planner:** put Meatloaf Cyclone Duelist.build in Documents/My Games/Path of Exile 2/BuildPlanner/ (make the folder if it isn't there). In game: P for the tree, the blue Build Planner icon at the top left, pick the build. Hover a node to see its point number and rough level.

**PoB codes** (Path of Building → Import/Export → Import from code):

- meatloaf-pob-code (finished build, top gear).txt: optimised tree and the top player's gear, 355,009 DPS / 39,720 EHP (Berserk on).
- meatloaf-pob-code (budget rares).txt: same tree, rare gear only, 47,579 DPS / 6,385 EHP (Berserk on; 39,894 with it off).

## What's checked and what isn't

All numbers come from Path of Building 0.27.0 (22 Dec) run headless on a standard boss test (pinnacle boss, quest rewards on, no buffs). Ladder snapshot from poe.ninja, 18 Dec 2026 (Conquerors of Wraeclast, 2,297 Cyclone Masters at Arms seen; three top characters re-scored). The build profile assumes only that Cyclone is held (Rage from Rage I comes from the fight simulator).

| Check | Result |
|---|---|
| Ladder re-score (standard config) | Base character DuelPenetration (level 96), the toughest of the top three: 274,309 DPS on PoB 0.27 (167,974 on 0.25, which scored Medved's Felling and area damage too low), 39,998 EHP. The other two were not re-scored on 0.27 |
| Tree | Optimised from that character (multistart, on PoB 0.25): 326,286 DPS on 0.27, same toughness; + Conviction mastery and best supports: 355,009. The tree search was not re-run on 0.27 |
| Supports | Every stage ranked in PoB (tables above) |
| Fight simulator | Hold Cyclone at every stage; finished fight DPS 356,149 |
| Realistic gear | Levels 12, 22, 40 and 62 re-played in self-found rares with the sockets a real player has (`tools/stagecheck.py`): damage is 20 to 45% of what Ryan's Druid had at those levels, and mana is the weak spot (fix above) |
| Lock checks | Cyclone tier 7 (22), two-handed sword; supports tier 1–5; Herald of Blood tier 4 (10); Berserk tier 14 (58); Blood Price level 51; trials 22 / 36 / after 60 / ~75; no ascendancy-locked tree nodes (all PoB) |

**Not yet checked in game:**

- Fight simulator assumptions: Rageforged II's Rage spend is not simulated on Cyclone (a mana channel played as fast attacks); we assume Rage I keeps the bar near full. Test: spin on a boss for 10 s with Rageforged II and Rage I, the Rage bar should stay near full. Also assumed: every Cyclone hit lands on the boss. Other simulator rules (channel blocking other skills, Empowered breaths, Rage loss during a Rage channel) don't apply to Cyclone.
- Mana and life sustain while spinning: PoB says budget gear can't sustain it (Staying alive). How fast it drains in practice isn't measured.
- Herald of Blood, Blood of the Arena, Pit Fighter, Abundance and Karui Artefacts: PoB scores 0% on a single boss. Kept because nearly every ladder player takes them (poe.ninja: Pit Fighter 97%, Manifold Master 98%, Traditions of Combat 91–93%), not because we measured them.
- Bloodied Blade in PoB doesn't model its channel, so the level 1–21 number may be off. Which weapon a new Duelist starts with isn't checked.
- Spirit from The Blighted (Act 5): our 1.0 campaign notes, not re-checked here. Weapon set point quests after Act 4 may differ from PoB's list (PoB 0.27 has quest rewards on the tree, but not these).
- Shop search lines: not tested.
- Prices: poe.ninja, 18 Dec; they move during the league.

Source character: DuelPenetration on poe.ninja (1.0 ladder, Master at Arms, Cyclone). Tools and snapshot: repository poe2-build-lab, builds/meatloaf-cyclone.

## Passive tree picture

Every passive point numbered in the order to take it, from START to the last point; the same numbers the in-game Build Planner shows when you hover a node. Colour shows roughly when you take it (green early, red late). Weapon set points have no special mark here: for Meatloaf they go on the next numbers like normal points. The right side lists the notables in order and the four ascendancy trials.

![Meatloaf passive tree, numbered in order](files/meatloaf/web-tree.webp)

Full-size picture to download and zoom: Meatloaf passive tree in order.png
