# Flame Breath Oracle: Complete Guide (PoE2 1.0, updated Dec 2026)

2026-12-22 · Numbers re-checked on Path of Building 0.27; one support swapped (Concentrated Area for Rapid Attacks II)

## At a glance

Flame Breath Oracle is a Druid that turns into a wyvern and channels a jet of fire. It levels with Rend until the Flame Breath gem unlocks at level 52, then scales hard with a good Talisman. Every number below is Path of Building (PoB v0.27.0), re-checked on 22 Dec 2026 unless it says otherwise, against one fixed test fight: a pinnacle boss with the endgame resistance penalty.

|  | Damage per second | Effective HP | Smallest hit that kills you | Life | Energy Shield |
|---|---|---|---|---|---|
| Top player's character (level 86) | 708,000 | 5,706 | 2,637 | 1,878 | 832 |
| **This guide's tree** (optimised) | **670,000** | **6,923** | **3,218** | 1,899 | 832 |
| This guide's tree on mid-tier rares (no Divines), estimate | 188,000 | 6,068 | 2,831 |  |  |

**Why the numbers went down.** It is not a nerf: Flame Breath's own numbers are the same in the game data. The old test counted Blazing Critical as always on. It is a Rend support that lasts 5 seconds after a Rend crit, so it only covers the start of a breath; it now counts as 0 (+8% during those seconds). The budget row is the old 72% drop applied to the new number, not a new test.

**Where it stands.** On 13 Dec it matched the lab's Arc and Plasma Blast Gemling tests on full gear, and on budget rares it beat every non-Gemling Mercenary tested. Those builds were not re-scored on PoB 0.27. It is niche: on poe.ninja, 20 of 1,099 Oracles use Flame Breath, and 3 of them are level 90+.

**What is not certain**

- **The damage is a model.** Flame Breath has a 6-second cooldown, but it starts when the channel **starts** (Ryan, in game), so after a 6 s+ channel it is ready at once: the real limit is refilling Rage. Stock PoB caps it at 6,198 DPS. The lab's fight simulator plays the whole bar with PoB's numbers: **95% uptime with Ferocious Roar** for full Rage between breaths, 84% with Rage II on Rend instead, 65% on Eternal Rage alone (see Boss rotation). The game data on poe2db matches the model when the channel is Empowered by a Power Charge. The finished build almost always is, but only once it has Forced Outcome and Voll's Protector (level 59). Without a charge, damage would be 12-15% lower. Ryan timed it at level ~52 with Rageforged I: about 7 s, 11 s Empowered. Rageforged spends 10 Rage when the breath starts, so it ran on 20: 4 + 20/6 and 4 + 20/3, matching the game data.
- **The budget gear is a guess.** The "mid-tier rares" were written by hand, and prices were not checked.
- **Crown of Eyes is a trap here.** Half of the Flame Breath Oracles on poe.ninja wear it, but on this tree it loses 7% of the overall score.

## How the build works

Flame Breath turns you into a wyvern that breathes fire while you hold the key. Rage keeps the channel going. The 6-second cooldown starts when you start breathing, so it is over by the time a full channel ends: refill Rage with Rend (Rage II) and breathe again. The build is about long, hot channels and refilling Rage fast between them.

- **Channel length.** The first 4 seconds cost no Rage (up to 1 s more from gem quality). After that it costs 6 Rage per second, or 3 while Empowered. Rageforged spends 10 Rage when the breath starts (II skips that 30% of the time). At the build's 42 max Rage that's about 17 seconds of breath per 23-second cycle (73.5% uptime).
- **Empowered.** Flame Breath consumes a Power Charge if you have one, which halves its Rage drain and adds extra Lightning damage. In the finished build, Forced Outcome (2nd trial) makes every hit a crit and **Voll's Protector** (level 59) gives a 25% chance for a Power Charge on crit, so you almost always have one. Before you have both, get charges from Devour, Lingering Illusion (pick up the Remnant a destroyed copy drops) or Wing Blast when it stuns (a chance), before each breath.
- **Damage.** Flame Breath converts all physical damage to fire, ignites hard, and hits 8 times as fast as your weapon's base attack speed. That's why the Talisman's damage and attack speed matter so much.
- **Skip Sigil of Power.** The top player carries a Chiming Staff, but Sigil of Power only gives more *spell* damage, and Flame Breath, Rend, Oil Barrage and Cross Slash are all attacks. In PoB, 4 Sigil stages change Flame Breath's DPS by 0%. The weapon set 2 staff is still needed: Freezing Mark only works with a staff equipped.
- **Herald of Ash** and **Eternal Rage** use Spirit. The Talisman's +30 Spirit rune pays for one of them.

## Leveling: Rend to level 52, then Flame Breath

You level as a Rend wyvern and switch your main button to Flame Breath at level 52, when the tier 13 gem can be cut. Rend uses the same Talisman and Power Charges, so nothing is wasted. Rend makes no Rage by itself; give it the **Rage I** support (3 Rage per hit, PoB) and it keeps you near 30 Rage, which is 30% more damage for every attack. Ferocious Roar (Raging Cry) adds a burst, Eternal Rage regenerates it from 58. 19 of the 20 Flame Breath Oracles on poe.ninja kept Rend.

| When | Skills (supports) | What to do |
|---|---|---|
| Levels 1-5 | Volcano, Contagion, Frost Bomb for bosses | Druid starts as a caster. Contagion an enemy, then Volcano |
| Level 6 | **Rend**, Wing Blast (Impact Shockwave), Pounce | Equip a **Talisman** (wyvern skills need one). Check vendors for a better one every level: physical damage and attack speed |
| End of Act 1 | **Herald of Ash** (Magnified Area I) | Paid for by King in the Mists' +30 Spirit |
| Level 14 | Rend: **Rage I + Concentrated Area**. Devour (Rapid Attacks I) | Best 2-support pair in PoB on a level 14 Druid: +71% over no supports, +21% over Rapid Attacks I + Fire Attunement (at 30 Rage; keep hitting). Drop Volcano and Contagion. Devour gives Power Charges and healing |
| ~14 | Passives: 2× Shapeshifted Damage, then **Bastion of the Forest** | +12% DPS after 3 points, +34% EHP after 5 |
| Act 2, ~22 | Trial of the Sekhemas: first 2 Oracle points | See Ascendancy |
| Level 22 | **Cross Slash** (Magnified Area II, Cooldown Recovery II), Ferocious Roar (Raging Cry) | Ferocious Roar gives instant Rage |
| Level 31 | **Oil Barrage** (Rapid Attacks I, Concentrated Area, then Elemental Armament II) | Your boss button until Flame Breath |
| Act 3 | Lingering Illusion | Kill Ignagduk for +30 Spirit to pay for it. Trial of Chaos around 36: next 2 Oracle points |
| Act 4 | Rend: Rage I, Concentrated Area, Rapid Attacks II | The old guide warns Tivakai's grappling hook is bugged in wyvern form: swap the Talisman off for it (not re-checked) |
| Level 52 | **Flame Breath** (Elemental Armament II, Burgeon II, Momentum, Rageforged II) | The switch. Rend with Rage I refills Rage between breaths; Ferocious Roar for a burst until Eternal Rage at 58 |
| Level 58 | **Eternal Rage** | More Rage, longer breaths |
| After the campaign (0.x had Interludes here) | Freezing Mark, Voltaic Mark (Prolonged Duration II, Charged Mark) | Third Oracle trial: The Unseen Path unlocks the Oracle-only tree nodes |

Skill gem tier to level: tier 3 = 6, 5 = 14, 7 = 22, 9 = 31, 13 = 52, 14 = 58. Support tiers (I to V) are shown in the gemcutting window. Each act lowers your resistances (Act 2 -10% down to -60% in the endgame). Cold is usually the gap, so fill it from open suffixes.

### What unlocks when

Some of this guide's tree, gear and Spirit can't be taken on a fresh character. Everything locked, and what opens it:

| Locked | Opens with | Approx. when |
|---|---|---|
| **16 Oracle-only tree nodes**: Comradery and its 3 small nodes, Calculated Hunter and 3 Critical Damage nodes, Hidden Forms and Shapeshifted Elemental Damage, Everlasting Bloom and 5 duration nodes | Ascendancy notable **The Unseen Path** (3rd Oracle trial) | After level 60 (Grisst was 60 in Act 5 without it, in game; exact level not checked) |
| **Unforgiving** | **Entwined Realities** (4th trial). It has no path from the tree otherwise | Early maps |
| Weapon-set notables (marked WS in the route) | Weapon-set points, 2 per quest: Crowbell and Una's Lute (Act 1), Kabala and The Final Letter (Act 2), Mighty Silverfist and Blood Sacrifice (Act 3), Blind Beast and Hinekora (Act 4), Oswin, Clearing the Way, Abominable Yeti (Interludes), Siege of Oriath (Epilogue). 24 in total | Spread over the campaign |
| Spirit for Herald of Ash, Eternal Rage, Lingering Illusion | King in the Mists +30 (Act 1), Ignagduk +30 (Act 3), Gemcrust Skull +40 (optional Act 5 quest The Blighted; 1.0 has no Interludes, source). The endgame Talisman's +30 Spirit rune | Act 1 to Interludes |
| Empowered breaths without Devour or Wing Blast | **Voll's Protector**: "25% chance to gain a Power Charge on Critical Hit". Requires level 59 | Before it, get Power Charges from Devour or Wing Blast before each breath |
| The reference Talisman's base, Maji Talisman | Level 79, 100 Str, 67 Int | Use any Talisman you can wield until then |
| Other reference gear | Plated Vestments 59, Bulwark Greaves 65, Signet Cuffs 61, Jade Tiara 50, Prismatic Ring 35, Sapphire Ring 12, Ornate Belt 31, Chiming Staff 25, Bloodstone Amulet 18, Kaom's Heart 67 | Base level requirements (PoB). A rare's mods can raise its requirement |
| Gems | Cross Slash and Marks 22, Oil Barrage 31, Flame Breath 52, Eternal Rage 58 | Gem tiers |

## Ascendancy: four trials, in this order

Each trial gives 2 Oracle points. Two of the eight are plain Passive Points that you must take to reach the next notable. **Nothing in a later row can be taken early.**

| Trial | Around level | Points | What it does for you |
|---|---|---|---|
| 1. Trial of the Sekhemas | ~22 (Act 2) | Critical Damage Bonus on You, then **The Lesser Harm** | Enemy crits and hits against you are Unlucky. Defence |
| 2. Trial of Chaos | ~36 (Act 3) | Critical Hit Chance, then **Forced Outcome** | Inevitable Critical Hits. The largest single damage node (+17% score) |
| 3. Third trial | After level 60 (Grisst: 60 in Act 5 without it) | Passive Point, then **The Unseen Path** | Unlocks the 16 Oracle-only tree nodes, including Comradery |
| 4. Fourth trial | Early maps, ~60-75 | Passive Point, then **Entwined Realities** | Lets you take Unforgiving (+4 max Rage) near Unwavering Stance without a path |

The trial levels come from the old guide and are typical, not fixed. The order matters: The Unseen Path before Entwined Realities, because the 16 nodes it opens are worth far more than Unforgiving.

## Passive tree route (with unlocks)

The order the optimiser takes the final tree's notables in, valued at each step. Point numbers count every point, weapon-set points included. "Small" is how many plain nodes you take before it. **WS1/WS2** nodes are on weapon set 1 or 2 and are paid with weapon-set points from quests (see What unlocks when), not regular points.

**Locked nodes:** anything marked *The Unseen Path* cannot be allocated until you take that ascendancy node in the 3rd trial. Until then, spend those points further down the list and come back. Unforgiving needs Entwined Realities (4th trial).

| Point | Notable | Main effect | Small before | Locked until |
|---|---|---|---|---|
| 5 | **Guardian of the Wilds** | Gain 5% of Damage as Extra Damage of a random Element | 4 | - |
| 8 | **Harbinger of Disaster** | 10% increased Damage | 2 | - |
| 12 | **Primal Spirit** (WS1) | 15% increased Physical Damage while Shapeshifted | 3 | - |
| 18 | **Focused Channel** | 50% increased Stun Threshold while Channelling | 5 | - |
| 31 | **Spirit of the Wolf** (WS1) | Damage Penetrates 12% of Enemy Elemental Resistances while Shapeshifted | 12 | - |
| 35 | **Ancient Aegis** | 60% increased Armour from Equipped Body Armour | 3 | - |
| 36 | **Jewel Socket** |  | 0 | - |
| 38 | **Frozen Claw** (WS1) | Gain 8% of Damage as Extra Cold Damage while Shapeshifted | 1 | - |
| 44 | **Spirit of the Wyvern** (WS1) | 20% increased Accuracy Rating while Shapeshifted | 5 | - |
| 48 | **Stormcharged** | Damage Penetrates 8% of Enemy Elemental Resistances | 3 | - |
| 50 | **All Natural** | +5% to all Elemental Resistances | 1 | - |
| 51 | **Electrified Claw** (WS1) | Gain 8% of Damage as Extra Lightning Damage while Shapeshifted | 0 | - |
| 58 | **Mind Over Matter** | All Damage is taken from Mana before Life | 6 | - |
| 61 | **Bastion of the Forest** | 15% increased Armour | 2 | - |
| 65 | **Comradery** | 30% increased Damage | 3 | The Unseen Path |
| 74 | **Calculated Hunter** | 5% reduced Skill Speed | 8 | The Unseen Path |
| 80 | **Piercing Claw** | Damage Penetrates 15% of Enemy Elemental Resistances while Shapeshifted | 5 | - |
| 82 | **Swift Claw** | 8% increased Skill Speed while Shapeshifted | 1 | - |
| 84 | **Hidden Forms** | Gain 8% of Damage as Extra Damage of a random Element while Shapeshifted | 1 | The Unseen Path |
| 88 | **Barbaric Strength** | 35% increased Critical Damage Bonus | 3 | - |
| 91 | **Impact Force** (WS1) | 20% increased Stun Buildup | 2 | - |
| 93 | **Scales of the Wyvern** (WS1) | 20% faster start of Energy Shield Recharge while Shapeshifted | 1 | - |
| 100 | **Everlasting Bloom** (WS2) | 30% increased Skill Effect Duration | 6 | The Unseen Path |
| 112 | **Crushing Verdict** (WS1) | 5% reduced Attack Speed | 11 | - |
| 116 | **Overwhelming Strike** (WS1) | 25% increased Critical Damage Bonus for Attack Damage | 3 | - |
| 119 | **Unwavering Stance** | Cannot be Light Stunned | 2 | - |
| 120 | **Unforgiving** | +4 to Maximum Rage | 0 | Entwined Realities (4th trial) |
| 125 | **Blessing of the Moon** (WS2) | 8% increased Skill Effect Duration per Enemy you've Frozen in the past 8 seconds, up to 40% | 4 | - |
| 129 | **Grounded in the Earth** (WS2) | 16% increased Stun Threshold | 3 | - |
| 131 | **Tides of Change** (WS2) | 25% increased Skill Effect Duration | 1 | - |
| 132 | **Protraction** (WS2) | 20% increased Skill Effect Duration | 0 | - |

This is the order with the final gear. While leveling, Grisst's own review put **Bastion of the Forest** and **All Natural** much earlier (cold resistance is the weak point), which is fine: those nodes are on the route either way.

## Gems: final setup

Flame Breath carries the damage. Eternal Rage regenerates Rage between channels (Rend makes none), and the weapon-swap staff is there for Freezing Mark. This is the top player's level 86 setup, minus Sigil of Power (spell-only buff, no effect on this build), with the Flame Breath supports ranked by us.

| Skill | Supports | Role |
|---|---|---|
| **Flame Breath** | Concentrated Area, Rageforged II, Elemental Armament II, Burgeon II, then Momentum if you keep walking while you breathe, or Deliberation if you stand still | Main damage, a channel that ignites. See the note below |
| **Rend** | **Rage II**, Rapid Attacks II, Elemental Armament II, Blazing Critical | Pack clear and the backup Rage refill: 5 Rage per hit. On bosses Ferocious Roar refills faster (see Boss rotation) |
| **Ferocious Roar** | Raging Cry | Full Rage between breaths on bosses: 95% Flame Breath uptime vs 65% without (fight simulator). Not on the ladder player's bar |
| **Oil Barrage** | Rapid Attacks II, Elemental Armament II, Burgeon II, Retreat III, Ricochet II | Ranged clear |
| **Cross Slash** | Elemental Armament II, Magnified Area II, Cooldown Recovery II, Close Combat II, Heavy Swing | Stun and burst |
| **Wing Blast** | Concentrated Area, Impact Shockwave | Knockback when swarmed |
| **Freezing Mark** | Charged Mark, Eternal Mark, Prolonged Duration II | Mark the boss |
| **Voltaic Mark** | Prolonged Duration II, Mark for Death II, Eternal Mark | Second mark |
| **Herald of Ash** | Magnified Area I | Spirit buff, fire spreads on kill |
| **Eternal Rage** |  | Spirit buff, Rage |
| **Pounce** |  | Movement |

**Flame Breath's supports (changed 22 Dec).** The top player runs Rapid Attacks II. Concentrated Area in its place is +16% damage (PoB 0.27, boss rotation included), for half the area. PoB can't count two of the others, so these are gem-text numbers, not PoB: Burgeon II adds 20% per second of breath up to 40%, about +36% over a 16-second breath; Momentum adds 40% once you have moved 2 metres during the breath. Deliberation is +20% (PoB) but slows you while you breathe, so don't pair it with Momentum. Close Combat II instead of Rageforged II is another +6% (PoB), but only right next to the boss: the bonus is full at 1 metre and gone at 3.5. Elemental Focus and Immolate score well in PoB, but both stop Flame Breath from igniting, and the test assumes something keeps the boss burning.

Support tiers (PoB): Deliberation 3, Rage I 1, Burgeon II 4, Momentum 2, Rageforged II 5, Elemental Armament II 2, Rapid Attacks II 4, Close Combat II 5, Blazing Critical 4, Retreat III 5, Ricochet II 4, Magnified Area II 3, Cooldown Recovery II 4, Heavy Swing 4, Concentrated Area 1, Impact Shockwave 1, Charged Mark 5, Eternal Mark 3, Prolonged Duration II 3, Mark for Death II 4.

## Gear

Spend on the Talisman first. A mid-tier rare Talisman halves the build's damage, and no other slot comes close. With 0 Divines, all five main slots on mid-tier rares cost **72% of the damage** with only 12% less EHP (13 Dec test on PoB 0.25).

**Budget kit to aim for** (hand-written mid-tier rares; prices not checked)

| Slot | Look for | Notes |
|---|---|---|
| Talisman (any you can wield; Maji needs level 79, 100 Str, 67 Int) | % increased Physical Damage, Adds Physical, **Adds Fire**, Attack Speed. Socket a **+30 Spirit** rune | The biggest upgrade in the build. Flame Breath and Rend need a Talisman |
| Weapon swap | **Any staff** | Only for Freezing Mark, which needs a staff equipped. A plain white one works. Its Sigil of Power (Chiming Staff) does nothing for attacks |
| Amulet | Life, all resistances, % Elemental Damage | Yoke of Suffering is +24% DPS when affordable |
| Gloves | Life, Attack Speed, Adds Physical to Attacks, Critical Hit Chance | Second damage slot after the weapon |
| Helmet | Life, Accuracy, Critical Hit Chance, a resistance |  |
| Body, boots, belt, rings | Life, ES or Armour, resistances, chaos resistance | Pure defence. Fill resistance gaps here |

**Traps and swaps**

- **Crown of Eyes: don't.** -7.4% score on this tree (-0.4% DPS, -22.7% EHP), even though half of the ladder's Flame Breath Oracles wear it.
- **Kaom's Heart instead of Voll's Protector:** +13.4% score, all from +24% EHP.
- **Astramentis:** -18.1% score. Avoid.
- Chaos resistance is the smallest max hit, so +chaos resistance is a top addition on most slots.

## Item filter

Three filters, each NeverSink Regular 1.0.1a with a Flame Breath Oracle layer on top. They are in the project files under filters/flame-breath-oracle/.

**"Failed to load Item Filter ... Crimson Copper"?** Your copy is from before 17 Dec 2026. A game patch renamed some currencies and the old NeverSink base still named them. Download the filters again from this page (1.0.1a, fixed) and pick them again in Options. Every filter here is now checked against the game's item names before it is published.

| File | Use from | What the build layer does |
|---|---|---|
| Flame Breath Oracle 1-Leveling.filter | Level 1 to the end of the campaign | Highlights Talismans and the build's uniques (Voll's Protector, Yoke of Suffering). Hides normal and magic off-build weapons and armour under area level 65 |
| Flame Breath Oracle 2-EarlyMaps.filter | First maps | Rares on the bases the gear check values, with the item level they need |
| Flame Breath Oracle 3-Endgame.filter | Once geared | Fewer, stricter highlights |

1. Copy the three files into Documents\My Games\Path of Exile 2\.
2. In game: Options > Game > Item Filter, pick the stage you're at.
3. Switch to the next file when you reach that stage. No restart needed.

The build's drop sounds use alert sound ids 12 to 14, so they never sound like currency. That they play distinct sounds in 1.0 has not been checked in game yet.

## Shop search (vendor windows)

Loot filters only change items on the ground; vendor windows ignore them. Instead, type into the **search box at the bottom of the vendor window**: matching items stay lit and everything else dims. Paste one of these lines, quotes included. The `|` means "or".

- **Leveling (to level 52):** `"talisman|resistance|to attacks|attack speed"`: Talismans, any resistance, added damage to attacks, attack speed
- **Early maps:** `"talisman|resistance|maximum life|crit"`: Talismans, resistances (cap them at 75%), life, crit chance for helmet and gloves
- **Endgame:** `"talisman|melee skills|chaos res|maximum life"`: Talismans, +levels to melee skills, chaos resistance (your smallest max hit), life

Not tested in game yet. If nothing lights up, try one word at a time. The box may have a character limit, so each line is kept short.

## How to play

Mark the boss, then Ferocious Roar (Raging Cry) for full Rage, channel Flame Breath until Rage runs out, Roar, breathe again (Ryan found it in game at 56; the fight simulator picks the same order).

### Boss rotation (fight simulator)

From `lua/fightsim.lua` on the ladder build plus Ferocious Roar (Raging Cry): 60 s boss fight, every skill's numbers from PoB, best of ~250 rotations.

1. **Ferocious Roar** (0.6 s): a boss counts as 20 enemy Power, so Roar plus Raging Cry gives 56 Rage, more than your 42.
2. **Flame Breath** until Rage runs out: about **16.7 s** (5 s free with 20% quality, then 35 Rage at 3/s; Rageforged II spends 7 on average at the start).
3. Roar again (its 8 s cooldown ran out mid-breath), breathe again. The breath's 6 s cooldown is also over.

| Bar | Flame Breath uptime |
|---|---|
| **Roar + Flame Breath** | **95%** |
| Rend with Rage II as the refill, no Roar | 84% |
| The ladder player's bar (Eternal Rage only) | 65% |

With Roar, Eternal Rage adds nothing in a boss fight (the simulator's result is the same with it off), so its 100 Spirit could go elsewhere; not ranked yet. Keep Rage II on Rend for packs where Roar has too little to count.

**Bosses**

1. Swap to the staff, cast **Freezing Mark** on the boss (it needs a staff equipped in game), swap back.
2. Apply **Freezing Mark** and **Voltaic Mark**.
3. Channel **Flame Breath** with full Rage. You can move while channelling. The first 4 s cost no Rage, then it drains (half as fast while Empowered by a Power Charge).
4. Between breaths: Ferocious Roar for full Rage, then breathe again (Rend with Rage II if Roar isn't ready). Cross Slash up close when the boss is Primed for Stun (both gouges on the marked boss activate the Mark), Wing Blast if adds crowd you.

**Mapping**

- Oil Barrage and Rend clear most packs. Herald of Ash spreads fire on kill.
- Save Flame Breath for rares, dense packs and bosses.
- Pounce in and out. Wing Blast if you get swarmed.

**Endgame priorities**

1. A better Talisman, by far the biggest upgrade (see Gear).
2. Resistances capped at 75% and chaos resistance up. Chaos is the smallest max hit on this build.
3. Yoke of Suffering once affordable (+24% damage).

## How I checked

All numbers come from Path of Building v0.27.0 (commit fe64d19f40), run headless in the build lab (ryanlopez11/poe2-build-lab). Tree, gems and gear start from a real level 86 ladder character.

| Check | Result |
|---|---|
| One standard fight for every build | Pinnacle boss, endgame -60% resistances, every campaign quest done, no buffs or conditions except two with a stated reason: enemy ignited (Flame Breath ignites on hit) and crit recently (it crits several times a second) |
| Quest choice rewards actually applied | ES 706 → 832. The old guide never applied Tribal Medicine |
| Tree optimiser | 4 swaps from the player's tree: DPS -5.4%, EHP +21%, score +5.2% (search run on PoB 0.25, both trees re-scored on 0.27). Weapon-set points unchanged (24 and 22) |
| Cooldown cap and uptime | Stock PoB: 6,198 DPS. The cooldown starts when the channel starts (Ryan, in game), so Rage refill is the limit. The fight simulator (`lua/fight.lua`) plays the bar: 95% uptime with Ferocious Roar, 84% with Rage II on Rend only, 65% on Eternal Rage alone. It matches Ryan's timed breaths at level 56 (11.0 s Empowered, 7.6 s not) |
| Fight simulator assumptions not tested in game | You can't use other skills while channelling. Flame Breath is Empowered every breath. Every Rend hits. Inherent Rage loss doesn't apply during a channel. Each is a quick test in game |
| Model vs game data | poe2db: Rage cost ignored for the first 4 s (+up to 1 s from quality), then 6 Rage/s, 50% less while Empowered, 6 s cooldown. Empowered with quality matches the model. Not Empowered would be 12-15% lower. The finished build crits every hit (Forced Outcome, 2nd trial) and Voll's Protector (level 59) gives a 25% Power Charge chance on crit, so it should almost always be Empowered |
| Gear check | Each mod removed, the best addable mods at two tiers, popular uniques tested. Crown of Eyes -7.4%, Kaom's Heart instead of Voll's Protector +13.4% (all from EHP). Those three uniques were re-tested on PoB 0.27, the rest on 0.25 |
| Ladder | poe.ninja, Conquerors of Wraeclast, 13 Dec 2026: 20 of 1,099 Oracles use Flame Breath, 3 at level 90+ |

**Timed in game (Ryan, 16 Dec, level ~52, Rageforged I, quality 5%):** about 7 s without a Power Charge, 11 s Empowered. Rageforged I spends 10 of his 30 Rage at the start, so the breath runs on 20: 4 s + 20 ÷ 6 = 7.3 s and 4 s + 20 ÷ 3 = 10.7 s. The game data holds; the lab model now subtracts Rageforged's cost.

**Sources:** [poe2db: Flame Breath](https://poe2db.tw/us/Flame_Breath) · [poe.ninja Flame Breath Oracles](https://poe.ninja/poe2/builds/conquerorsofwraeclast?class=Oracle&skills=Flame+Breath) · [forum: Flame Breath and Oil Barrage](https://fr.pathofexile.com/forum/view-thread/3892369)

