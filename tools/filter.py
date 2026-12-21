#!/usr/bin/env python3
"""Build-layer item filters on top of NeverSink's filter.

  python3 tools/filter.py builds/<slug>/filter.json [--neversink FILE] [--outdir out/<slug>/filters]
  python3 tools/filter.py --rebase FILE.filter [FILE ...]   (new NeverSink base, build layer kept as is)

Writes three files you swap between as you progress (all contain the full NeverSink filter below
the build block):
  <Name> 1-Leveling.filter     campaign: build weapons and armour type shown, off-build normal/magic hidden
  <Name> 2-EarlyMaps.filter    maps at area level 65+: rares of build bases at a usable item level
  <Name> 3-Endgame.filter      only rares that can roll the tiers the gear check says matter
  <Name> 2b-Mapping-Strict.filter  (when filter.json has a "strict" block) mapping filter on NeverSink
                               VERY-STRICT: build upgrades loudest, sellable rares (unidentified tier cutoff),
                               PoB-picked crafting bases, everything else hidden. docs/filters.md "Strict mapping".

Inputs: the build's filter.json (format in docs/filters.md), the gear-check JSON it points to
(lua/gearcheck.lua --out), and out/bases.json (bin/lab lua/dumpbases.lua). The NeverSink file
is filters/neversink/*REGULAR*.filter by default (*VERY-STRICT* for the strict file); its VERSION line is
recorded in every output.
Every written file goes through tools/filtercheck.py; a name the game does not know is an error,
because the game refuses the whole filter at the first one (GOTCHAS #88).

--rebase swaps only the NeverSink part of already generated (or hand-made) filters, for when
NeverSink ships a fix but the build layer has not changed. No gear check or bases needed.

Sound tiers use built-in alert sounds that NeverSink Regular (1.0.0a-1.0.1a) does not use (it uses 1-6),
so a build drop never sounds like currency. See GOTCHAS.md before changing them.
"""
import argparse, datetime, glob, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import filtercheck  # noqa: E402

# Built-in alert sounds (id, volume). NeverSink Regular uses ids 1-6.
SOUNDS = {"A": (12, 300), "B": (13, 300), "C": (14, 250)}
STYLE = {
    # tier: (font, text RGBA, border RGBA, background RGBA, minimap, effect)
    "A": (45, "175 96 37 255", "255 0 255 255", "60 0 80 255", "0 Pink Star", "Pink"),
    "B": (42, "255 255 119 255", "200 0 255 255", "40 0 60 255", "1 Purple Diamond", "Purple Temp"),
    "C": (38, "255 255 119 255", "150 0 200 255", "25 0 40 230", "2 Purple Circle", None),
    "D": (35, None, "120 0 160 200", None, None, None),
}
CLASS_OF = {
    "Body Armour": ["Body Armours"], "Helmet": ["Helmets"], "Gloves": ["Gloves"], "Boots": ["Boots"],
    "Ring": ["Rings"], "Amulet": ["Amulets"], "Belt": ["Belts"], "Focus": ["Foci"], "Quiver": ["Quivers"],
    "Shield": ["Tower Shields", "Targes", "Crest Shields", "Bucklers"], "Talisman": ["Talismans"],
    "Crossbow": ["Crossbows"], "Bow": ["Bows"], "Spear": ["Spears"], "Sceptre": ["Sceptres"], "Wand": ["Wands"],
    "Dagger": ["Daggers"], "Claw": ["Claws"], "Flail": ["Flails"], "Trap": ["Traps"],
    "One Hand Mace": ["One Hand Maces"], "Two Hand Mace": ["Two Hand Maces"], "One Hand Sword": ["One Hand Swords"],
    "Two Hand Sword": ["Two Hand Swords"], "One Hand Axe": ["One Hand Axes"], "Two Hand Axe": ["Two Hand Axes"],
    "Staff": ["Quarterstaves", "Staves"], "Charm": ["Charms"],
}
WEAPON_CLASSES = ["Talismans", "Crossbows", "Bows", "Spears", "Sceptres", "Wands", "Daggers", "Claws", "Flails",
                  "Traps", "One Hand Maces", "Two Hand Maces", "One Hand Swords", "Two Hand Swords",
                  "Quarterstaves", "Staves", "One Hand Axes", "Two Hand Axes", "Foci", "Quivers",
                  "Tower Shields", "Targes", "Crest Shields", "Bucklers"]
ARMOUR_TYPES = {"Body Armour", "Helmet", "Gloves", "Boots"}
ARMOUR_TAGS = {"str_armour", "dex_armour", "int_armour", "str_dex_armour", "str_int_armour", "dex_int_armour", "str_dex_int_armour"}


def q(names):
    return " ".join(f'"{n}"' for n in sorted(set(names)))


def block(tier, comment, conds, sound=True, show=True):
    font, text, border, bg, icon, effect = STYLE[tier]
    out = [f"# {comment}", "Show" if show else "Hide"] + [f"\t{c}" for c in conds]
    if not show:
        return "\n".join(out) + "\n"
    out.append(f"\tSetFontSize {font}")
    if text:
        out.append(f"\tSetTextColor {text}")
    if border:
        out.append(f"\tSetBorderColor {border}")
    if bg:
        out.append(f"\tSetBackgroundColor {bg}")
    if sound and tier in SOUNDS:
        out.append(f"\tPlayAlertSound {SOUNDS[tier][0]} {SOUNDS[tier][1]}")
    if effect:
        out.append(f"\tPlayEffect {effect}")
    if icon:
        out.append(f"\tMinimapIcon {icon}")
    return "\n".join(out) + "\n"


def neversink_body(path):
    text = open(path, encoding="utf-8").read()
    i = text.find("# NeverSink's Indepth Loot Filter")
    if i < 0:
        sys.exit(f"{path} does not look like a NeverSink filter")
    j = text.rfind("\n#====", 0, i)  # include the ==== line above the title
    if j < 0 and text.startswith("#===="):  # title block at the very top of NeverSink's file
        j = -1
        body = text
    else:
        body = text[j + 1:] if j >= 0 else text[i:]
    ver = re.search(r"# VERSION:\s*(\S+)", body)
    typ = re.search(r"# TYPE:\s*(\S+)", body)
    return body, (ver.group(1) if ver else "unknown"), (typ.group(1) if typ else "unknown")


def slot_info(gear):
    """Per slot: filter classes, value (sum of best 3 additions), item level to roll top/next tiers."""
    rows = []
    for s in gear.get("slots", []):
        classes = CLASS_OF.get(s.get("baseType"))
        if not classes:
            continue
        if s.get("baseType") == "Staff":  # PoB types both as "Staff"; quarterstaves carry the warstaff tag (GOTCHAS #43)
            classes = ["Quarterstaves"] if "warstaff" in s.get("tags", []) else ["Staves"]
        adds = [a for a in s.get("adds", []) if a["top"]["scorePct"] > 0][:3]
        value = sum(a["top"]["scorePct"] for a in adds)
        top_lvl = max([a["top"].get("level") or 0 for a in adds] or [0])
        next_lvl = max([(a.get("next") or a["top"]).get("level") or 0 for a in adds] or [0])
        existing = sum(max(0, e["scorePct"]) for e in s.get("existing", []))
        armour_tag = next((t for t in s.get("tags", []) if t in ARMOUR_TAGS), None)
        rows.append({"slot": s["slot"], "classes": classes, "value": value, "existing": existing,
                     "topLevel": top_lvl, "nextLevel": next_lvl, "armourTag": armour_tag,
                     "baseType": s.get("baseType"), "best": [a["top"]["mod"] for a in adds]})
    rows.sort(key=lambda r: r["value"], reverse=True)
    # one rule per class: Ring 1 and Ring 2 are the same drop
    seen, merged = set(), []
    for r in rows:
        key = (tuple(r["classes"]), r["armourTag"])
        if key in seen:
            continue
        seen.add(key)
        merged.append(r)
    return merged


def generate(spec, gear, bases, stage):
    name = spec["name"]
    slots = slot_info(gear) if gear else []
    weapon_classes = spec.get("weaponClasses") or sorted({c for r in slots if r["baseType"] not in ARMOUR_TYPES
                                                          and r["classes"][0] in WEAPON_CLASSES for c in r["classes"]})
    armour_tags = spec.get("armourTags") or sorted({r["armourTag"] for r in slots if r["armourTag"]})
    build_armour_bases = [b["name"] for b in bases if b["type"] in ARMOUR_TYPES and not b.get("hidden")
                          and any(t in armour_tags for t in b["tags"])]
    off_armour_bases = [b["name"] for b in bases if b["type"] in ARMOUR_TYPES and not b.get("hidden")
                        and any(t in ARMOUR_TAGS for t in b["tags"]) and not any(t in armour_tags for t in b["tags"])]
    off_armour_bases = sorted(set(off_armour_bases) - set(build_armour_bases))
    uniques = spec.get("uniques", [])
    out = []
    # 1. build uniques and must-picks: always tier A
    if uniques:
        out.append(block("A", "Build uniques (by base; other uniques on these bases also show): "
                         + ", ".join(u["name"] for u in uniques),
                         ["Rarity Unique", f"BaseType == {q(u['base'] for u in uniques)}"]))
    for mp in spec.get("mustPick", []):
        conds = [f"{k} == {q(v)}" if isinstance(v, list) else f"{k} {v}" for k, v in mp["match"].items()]
        out.append(block("A", "Must-pick: " + mp["why"], conds))
    if weapon_classes:
        out.append(block("A", "Unique build weapons", ["Rarity Unique", f"Class == {q(weapon_classes)}"]))

    if stage == "leveling":
        if weapon_classes:
            out.append(block("B", "Rare build weapons (the biggest upgrade while leveling)",
                             ["Rarity Rare", f"Class == {q(weapon_classes)}", "AreaLevel < 65"]))
            out.append(block("D", "Normal/magic build weapons while leveling",
                             ["Rarity Normal Magic", f"Class == {q(weapon_classes)}", "AreaLevel < 65"], sound=False))
        if build_armour_bases:
            out.append(block("C", f"Rare armour on build bases ({', '.join(armour_tags)})",
                             ["Rarity Rare", f"BaseType == {q(build_armour_bases)}", "AreaLevel < 65"]))
        out.append(block("C", "Rare rings, amulets, belts while leveling",
                         ["Rarity Rare", 'Class == "Rings" "Amulets" "Belts"', "AreaLevel < 65"]))
        off_weapons = [c for c in WEAPON_CLASSES if c not in weapon_classes]
        out.append(block("D", "Hide off-build normal/magic weapons while leveling (rares and uniques still show)",
                         ["Rarity Normal Magic", f"Class == {q(off_weapons)}", "AreaLevel < 65"], show=False))
        if off_armour_bases:
            out.append(block("D", "Hide normal/magic armour of other armour types while leveling",
                             ["Rarity Normal Magic", f"BaseType == {q(off_armour_bases)}", "AreaLevel < 65"], show=False))
    else:
        endgame = stage == "endgame"
        for i, r in enumerate(slots):
            lvl = r["topLevel"] if endgame else r["nextLevel"]
            if r["value"] <= 0 or lvl <= 0:
                continue
            tier = "B" if i < 3 else "C"
            conds = ["Rarity Rare", f"Class == {q(r['classes'])}", f"ItemLevel >= {lvl}"]
            if r["baseType"] in ARMOUR_TYPES and build_armour_bases:
                conds[1] = f"BaseType == {q([b for b in build_armour_bases if any(x['name'] == b and x['type'] == r['baseType'] for x in bases)])}"
            if not endgame:
                conds.append("AreaLevel >= 65")
            why = (f"{r['slot']}: gear check value {r['value']:.1f}% from {', '.join(r['best'])[:150]}; "
                   f"ilvl {lvl} rolls the {'top' if endgame else 'second'} tier")
            out.append(block(tier, why, conds, sound=(tier == "B" or not endgame)))
    return out, weapon_classes, armour_tags


STRICT_HIDE_CLASSES = ["Amulets", "Belts", "Body Armours", "Boots", "Bows", "Bucklers", "Crest Shields", "Crossbows",
                       "Daggers", "Foci", "Gloves", "Helmets", "One Hand Maces", "One Hand Swords", "Quarterstaves",
                       "Quivers", "Rings", "Sceptres", "Spears", "Staves", "Talismans", "Traps", "Two Hand Maces",
                       "Two Hand Swords", "Wands"]
STRICT_MARKER = "# BUILD STRICT HIDE (inserted into NeverSink by tools/filter.py)"


def conds_of(match):
    return [f"{k} == {q(v)}" if isinstance(v, list) else f"{k} {v}" for k, v in match.items()]


def generate_strict(spec, body):
    """Strict mapping filter (Ryan's order, 2026-12-19): 1) build upgrades, 2) sellable rares, 3) currency etc.
    Returns (layer, body with the hide rule inserted)."""
    st = spec["strict"]
    out = []
    uniques = spec.get("uniques", [])
    if uniques:
        out.append(block("A", "Build uniques (by base): " + ", ".join(u["name"] for u in uniques),
                         ["Rarity Unique", f"BaseType == {q(u['base'] for u in uniques)}"]))
    if spec.get("weaponClasses"):
        out.append(block("A", "Unique build weapons", ["Rarity Unique", f"Class == {q(spec['weaponClasses'])}"]))
    for u in st.get("upgrades", []):   # 1) rares the build can use; no unidentified-tier guard (they always win)
        conds = ["Rarity Rare"] + conds_of(u["match"]) + ["AreaLevel >= 65"]
        out.append(block(u.get("tier", "A"), "UPGRADE: " + u["why"], conds, sound=u.get("sound", True)))
    for c in st.get("craftBases", []):  # crafting bases PoB picked for the build (lua/basetest.lua)
        conds = ["Rarity Normal Magic", f"BaseType == {q(c['bases'])}", f"ItemLevel >= {c.get('minItemLevel', 70)}",
                 "AreaLevel >= 65"]
        out.append(block("D", "CRAFT BASE: " + c["why"], conds, sound=False))
    if st.get("extras", True):
        out.append("# Shards and scrolls NeverSink Very Strict hides: small, no sound\nShow\n"
                   '\tClass == "Stackable Currency"\n'
                   '\tBaseType == "Artificer\'s Shard" "Regal Shard" "Alchemy Shard" "Scroll of Wisdom"\n'
                   "\tAreaLevel >= 65\n\tSetFontSize 32\n\tSetTextColor 170 158 130 255\n")
        out.append("# Gold piles 250+ (Very Strict hides piles under 650 in maps): small, no sound\nShow\n"
                   '\tBaseType == "Gold"\n\tStackSize >= 250\n\tAreaLevel >= 65\n\tSetFontSize 32\n')
    tmax = st.get("hideTierMax", 2)
    hide = (f"#{'=' * 78}\n{STRICT_MARKER}\n"
            f"# Hides every other normal/magic/rare gear item with unidentified tier 0-{tmax}.\n"
            "# Above it: NeverSink's exotic bases and overquality / extra-socket items still show.\n"
            f"# Below it: NeverSink section 0800 shows tier {tmax + 1}+ on its valuable bases and 4-5 on any base (sellable).\n"
            "# Why: Very Strict alone still shows all rares on its T1 bases and normal/magic crafting bases (GOTCHAS #94).\n"
            "Hide\n\tRarity Normal Magic Rare\n"
            f"\tClass == {q(STRICT_HIDE_CLASSES)}\n\tUnidentifiedItemTier <= {tmax}\n"
            "\tSockets 0\n\tQuality 0\n\tAreaLevel >= 65\n\tSetFontSize 18\n\n")
    i = body.find("# [[0800]] High Unidentified Mod Tier\n#====")
    if i < 0:
        sys.exit("NeverSink strict base has no section [[0800]] High Unidentified Mod Tier; check the new version")
    j = body.rfind("\n#====", 0, i) + 1
    body = body[:j] + hide + body[j:]
    if st.get("hideLowUniques", True):
        body = hide_low_uniques(body, {u["base"] for u in uniques} | set(st.get("keepUniqueBases", [])))
    if st.get("salvageStyle", True):
        body = style_salvage(body)
    return out, body


# One look for "salvage this, don't sell or equip" (Ryan, 2026-12-21): black text on a slate-grey "scrap metal"
# background, grey cross on the minimap. No other rule in the strict file uses that background or icon (checked on the
# 1.0.1a base). Not orange: orange/brown is NeverSink's unique colour. Not blue/teal: magic items and sellable rares.
SALVAGE_STYLE = ["SetFontSize 36", "SetTextColor 0 0 0 255", "SetBorderColor 0 0 0 255",
                 "SetBackgroundColor 120 130 140 255", "MinimapIcon 2 Grey Cross"]


def style_salvage(body):
    """Give every active NeverSink salvage rule ($type->...->salvagable: quality armour, flasks, charms) the
    SALVAGE_STYLE look, so salvage drops can't be mistaken for upgrades or sellable rares."""
    def fix(m):
        lines = [l for l in m.group(0).rstrip("\n").split("\n")
                 if not re.match(r"\t(SetFontSize|SetTextColor|SetBorderColor|SetBackgroundColor|MinimapIcon)\b", l)]
        return "\n".join(lines + ["\t" + s_ for s_ in SALVAGE_STYLE]) + "\n"
    body, n = re.subn(r"^Show [^\n]*\$type->[a-z]+->salvagable[^\n]*\n(?:\t[^\n]*\n)*", fix, body, flags=re.M)
    if not n:
        sys.exit("NeverSink strict base has no salvagable rules; check the new version")
    return body


def hide_low_uniques(body, keep):
    """Hide NeverSink's lowest unique tier ($tier->hideable) in maps (Ryan, 2026-12-19: Foxshade showed; trade floor 1 Ex).
    Inserted right above that rule, so NeverSink's exceptions above it (corrupted + enchanted, extra sockets,
    over-quality, multi-unique bases, T1-T3) still show. Build uniques show from the layer at the top;
    strict.keepUniqueBases lists low-tier bases whose unique still sells (trade-checked)."""
    k = body.find("$tier->hideable !uniques_c")
    if k < 0:
        sys.exit("NeverSink strict base has no $tier->hideable unique rule; check the new version")
    k = body.rfind("\n", 0, k) + 1
    m = re.search(r'\n\tBaseType == (.*)\n', body[k:])
    bases = [b for b in re.findall(r'"([^"]+)"', m.group(1)) if b not in keep]
    rule = ("# BUILD STRICT HIDE: NeverSink's lowest unique tier (trade floor ~1 Exalted; build uniques kept above)\n"
            "Hide\n\tRarity Unique\n\tCorrupted False\n\tSockets 0\n\tQuality 0\n"
            f"\tBaseType == {q(bases)}\n\tAreaLevel >= 65\n\tSetFontSize 18\n\n")
    return body[:k] + rule + body[k:]


def verify(paths):
    """Run filtercheck on written files; exit non-zero if the game would refuse any of them."""
    names, removed, ver = filtercheck.load_names()
    bad = 0
    for fn in paths:
        for ln, kind, v, why in filtercheck.check_text(open(fn, encoding="utf-8").read(), names, removed):
            print(f"ERROR {fn}:{ln}: {kind} \"{v}\": {why}", file=sys.stderr)
            bad += 1
    if bad:
        sys.exit(f"{bad} unknown item name(s): the game will refuse these filters. Get a fixed NeverSink base "
                 f"or fix the build spec, then regenerate. (game data {ver}; see GOTCHAS #88)")
    print(f"filtercheck: {len(paths)} file(s), all BaseType/Class names known (game data {ver} + overrides)")


def rebase(paths, ns):
    body, ver, typ = neversink_body(ns)
    for fn in paths:
        text = open(fn, encoding="utf-8-sig").read().replace("\r\n", "\n")
        if STRICT_MARKER in text or "GRISST LAYER" in text:
            sys.exit(f"{fn} is a strict mapping filter (a hide rule sits inside NeverSink's part): regenerate it "
                     "from its filter.json instead of --rebase")
        i = text.find("# NeverSink's Indepth Loot Filter")
        if i < 0:
            sys.exit(f"{fn}: no NeverSink part found")
        lines = text[:i].split("\n")[:-1]  # lines above the title
        if len(lines) >= 2 and lines[-1].startswith("#====") and lines[-2].strip() == "":
            lines = lines[:-1]  # NeverSink's own top rule line sits right above its title
        layer = "\n".join(lines) + "\n"
        layer = re.sub(r"(# Base filter: NeverSink \S+ VERSION )[0-9][0-9A-Za-z.]*[0-9A-Za-z]", lambda m: m.group(1) + ver, layer)
        open(fn, "w", encoding="utf-8", newline="\r\n").write(layer + body)
        print(f"rebased {fn} on NeverSink {typ} {ver}")
    verify(paths)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("spec", nargs="?")
    p.add_argument("--rebase", nargs="+", metavar="FILTER")
    p.add_argument("--neversink")
    p.add_argument("--bases", default=os.path.join(ROOT, "out", "bases.json"))
    p.add_argument("--outdir")
    a = p.parse_args()
    ns = a.neversink or (sorted(glob.glob(os.path.join(ROOT, "filters", "neversink", "*REGULAR*.filter"))) or [None])[-1]
    ns_strict = (sorted(glob.glob(os.path.join(ROOT, "filters", "neversink", "*VERY-STRICT*.filter"))) or [None])[-1]
    if not ns:
        sys.exit("no NeverSink filter found; put one in filters/neversink/ or pass --neversink")
    if a.rebase:
        return rebase(a.rebase, ns)
    if not a.spec:
        p.error("give a filter.json spec, or --rebase FILES")
    spec_dir = os.path.dirname(os.path.abspath(a.spec))
    spec = json.load(open(a.spec, encoding="utf-8"))
    body, ver, typ = neversink_body(ns)
    stages = spec.get("stages", ["leveling", "earlymaps", "endgame"])
    bases = []
    if any(s_ != "strict" for s_ in stages):
        if not os.path.exists(a.bases):
            sys.exit(f"{a.bases} missing: run  bin/lab lua/dumpbases.lua --out={a.bases}")
        bases = json.load(open(a.bases, encoding="utf-8"))["bases"]
    gear = None
    if spec.get("gear"):
        gp = os.path.join(ROOT, spec["gear"]) if not os.path.isabs(spec["gear"]) else spec["gear"]
        if os.path.exists(gp):
            gear = json.load(open(gp, encoding="utf-8"))
        else:
            print(f"WARNING: gear check {gp} not found; rare rules will be class-only", file=sys.stderr)
    outdir = a.outdir or os.path.join(ROOT, "out", os.path.basename(spec_dir), "filters")
    os.makedirs(outdir, exist_ok=True)
    today = datetime.date.today().isoformat()
    written = []
    for n, (stage, label) in enumerate([("leveling", "Leveling"), ("earlymaps", "EarlyMaps"), ("endgame", "Endgame")], 1):
        if stage not in stages:
            continue
        blocks, wc, at = generate(spec, gear, bases, stage)
        head = [
            "#" + "=" * 78,
            f"# {spec['name'].upper()} - build layer, stage {n}/3: {label}",
            f"# Generated {today} by poe2-build-lab tools/filter.py from {os.path.relpath(a.spec, ROOT)}",
            f"# Base filter: NeverSink {typ} VERSION {ver}. Check https://github.com/NeverSinkDev/NeverSink-Filter-for-PoE2/releases",
            "#   for a newer version and regenerate if there is one (economy tiers change during the league).",
            f"# Build weapons: {', '.join(wc) or 'none'}; armour type: {', '.join(at) or 'any'}.",
            f"# Sounds: build drops use alert sounds {', '.join(str(v[0]) for v in SOUNDS.values())}; NeverSink uses 1-6.",
            "# Swap to the next stage file when you reach maps (area level 65) and again at tier 15+ maps.",
            "#" + "=" * 78, "",
        ]
        foot = ["#" + "=" * 78, f"# END OF {spec['name'].upper()} BUILD LAYER - NeverSink's filter starts below", "#" + "=" * 78, "", ""]
        text = "\n".join(head) + "\n".join(blocks) + "\n" + "\n".join(foot) + body
        fn = os.path.join(outdir, f"{spec['name']} {n}-{label}.filter")
        open(fn, "w", encoding="utf-8", newline="\r\n").write(text)
        print(f"wrote {fn}  ({len(blocks)} build rules, NeverSink {ver})")
        written.append(fn)
    if spec.get("strict") and "strict" in stages + (["strict"] if "stages" not in spec else []):
        if not ns_strict:
            sys.exit("strict block needs filters/neversink/NeverSink-4-VERY-STRICT-<version>.filter")
        sbody, sver, styp = neversink_body(ns_strict)
        blocks, sbody = generate_strict(spec, sbody)
        st = spec["strict"]
        head = [
            "#" + "=" * 78,
            f"# {spec['name'].upper()} - STRICT MAPPING filter (maps, area level 65+)",
            f"# Generated {today} by poe2-build-lab tools/filter.py from {os.path.relpath(a.spec, ROOT)}",
            f"# Base filter: NeverSink {styp} VERSION {sver}. Check https://github.com/NeverSinkDev/NeverSink-Filter-for-PoE2/releases",
            "# Priority: 1) rares the build can use (UPGRADE, loudest)  2) rares that can sell (NeverSink unidentified-tier",
            f"#   rules, tier {st.get('hideTierMax', 2) + 1}+ on its valuable bases)  3) currency, waystones, keys, relics, uniques (NeverSink).",
            "#   CRAFT BASE = normal/magic bases PoB picked for crafting this build. Everything else is hidden.",
            "# Rares drop unidentified, so a filter can't see their mods; it only picks the bases worth identifying.",
            f"# Sounds: build drops use alert sounds {', '.join(str(v[0]) for v in SOUNDS.values())}; NeverSink uses 1-6.",
            "#" + "=" * 78, "",
        ]
        foot = ["#" + "=" * 78, f"# END OF {spec['name'].upper()} STRICT BUILD LAYER - NeverSink's filter starts below", "#" + "=" * 78, "", ""]
        fn = os.path.join(outdir, st.get("file", f"{spec['name']} 2b-Mapping-Strict.filter"))
        open(fn, "w", encoding="utf-8", newline="\r\n").write("\n".join(head) + "\n".join(blocks) + "\n" + "\n".join(foot) + sbody)
        print(f"wrote {fn}  ({len(blocks)} build rules, NeverSink {styp} {sver})")
        written.append(fn)
    verify(written)


if __name__ == "__main__":
    main()
