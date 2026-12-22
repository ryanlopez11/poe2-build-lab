#!/usr/bin/env python3
"""stagebuild.py: make a leveling-stage PoB XML from a finished build, for support ranking and fight
simulation at that stage (GUIDE-WORKFLOW steps 7 and 7b).

    python3 tools/stagebuild.py --final builds/x/final.xml --planner "builds/x/X.build" \
        --stages builds/x/stages.json --stage 22 --out out/x/stage-22.xml

What it changes, from the finished build:
  * character level = the stage level;
  * passives: only those the .build planner file places at or below that level (same order and level
    estimates as the in-game planner and the numbered tree picture), ascendancy nodes by trial level;
  * items: every slot emptied, then the stage's items (raw item text, as PoB shows it) equipped;
    jewel sockets emptied unless the stage lists them;
  * skills: replaced by the stage's socket groups; each gem's level = the highest level whose level
    requirement the character meets (support gems are level 1, as PoE2 supports have no levels).

stages.json: { "<level>": { "items": { "Weapon 1": "Rarity: MAGIC\\n...", ... },
                            "skills": [ ["Cyclone", "Rage I", ...], ... ], "main": "Cyclone" } }
Nothing is guessed silently: an unknown gem, slot or passive id stops the script.
"""
import argparse, json, re, sys
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
POB = ROOT / "vendor/PathOfBuilding-PoE2/src"


def load_gems():
    s = (POB / "Data/Gems.lua").read_text()
    gems = {}
    for m in re.finditer(r'\["(Metadata/Items/Gems?/[^"]+)"\] = \{(.*?)\n\t\},', s, re.S):
        b = m.group(2)
        name = re.search(r'\bname = "([^"]+)"', b).group(1)
        ge = re.search(r'grantedEffectId = "([^"]+)"', b)
        gid = re.search(r'gameId = "([^"]+)"', b)  # the id PoB's XML uses; the table key can differ (Rend)
        var = re.search(r'variantId = "([^"]+)"', b)
        if name in gems and not m.group(1).startswith("Metadata/Items/Gems/"):
            continue
        gems[name] = {"id": gid.group(1) if gid else m.group(1), "skillId": ge and ge.group(1), "variantId": var and var.group(1),
                      "support": "Support" in m.group(1)}
    return gems


def load_level_reqs():
    """grantedEffectId -> list of (gem level, level requirement)."""
    reqs = {}
    for f in sorted((POB / "Data/Skills").glob("*.lua")):
        s = f.read_text()
        for m in re.finditer(r'skills\["([^"]+)"\] = \{(.*?)\n\}', s, re.S):
            lv = re.search(r'\n\tlevels = \{(.*?)\n\t\},', m.group(2), re.S)
            if not lv:
                continue
            rows = re.findall(r'\[(\d+)\] = \{[^\n]*?levelRequirement = (\d+)', lv.group(1))
            reqs[m.group(1)] = [(int(a), int(b)) for a, b in rows]
    return reqs


def tree_ids():
    s = (POB / "TreeData/1_0/tree.lua").read_text()
    ids = {}
    for m in re.finditer(r'\n\t\t\[(\d+)\]=\{(.*?)\n\t\t\}', s, re.S):
        sid = re.search(r'stringId="([^"]+)"', m.group(2))
        if sid:
            ids[sid.group(1)] = m.group(1)
    return ids


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--final", required=True)
    ap.add_argument("--planner", required=True)
    ap.add_argument("--stages", required=True)
    ap.add_argument("--stage", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--all-passives", action="store_true", help="keep the whole tree (gear variants of the finished build)")
    a = ap.parse_args()
    stage = json.loads(Path(a.stages).read_text())[a.stage]
    level = int(stage.get("level", a.stage))
    x = Path(a.final).read_text()
    plan = json.loads(Path(a.planner).read_text())
    sid2id = tree_ids()

    # passives the planner places at or below this level
    keep = set()
    for p in plan["passives"]:
        if a.all_passives or p["level_interval"][0] <= level:
            if p["id"] not in sid2id:
                sys.exit(f"unknown passive id {p['id']}")
            keep.add(sid2id[p["id"]])
    m = re.search(r'(<Spec [^>]*\bnodes=")([^"]*)(")', x)
    old = m.group(2).split(",")
    start = [n for n in old if n not in sid2id.values()]  # class/ascendancy start nodes have no stringId
    new = [n for n in old if n in keep] + start
    x = x[:m.start(2)] + ",".join(new) + x[m.end(2):]
    for ws in ("WeaponSet1", "WeaponSet2", "WeaponSet3"):
        x = re.sub(r'(<%s nodes=")([^"]*)(")' % ws,
                   lambda mm: mm.group(1) + ",".join(n for n in mm.group(2).split(",") if n in keep) + mm.group(3), x)
    x = re.sub(r'\s*<URL>.*?</URL>', '', x, flags=re.S)
    x = re.sub(r'\s*<VariantOverride [^>]*nodeId="(\d+)"/>',
               lambda mm: mm.group(0) if mm.group(1) in keep else "", x)
    if not stage.get("keepJewels"):
        x = re.sub(r'\s*<Socket itemId="\d+" nodeId="\d+"/>', '', x)
    # character level
    x = re.sub(r'(<Build [^>]*\blevel=")\d+(")', lambda mm: mm.group(1) + str(level) + mm.group(2), x)

    # items
    items = stage.get("items", {})
    x = re.sub(r'\s*<Item id="\d+".*?</Item>', '', x, flags=re.S)
    blocks, slots = [], {}
    for i, (slot, raw) in enumerate(items.items(), start=1):
        blocks.append('\t\t<Item id="%d">\n%s\n\t\t</Item>' % (i, escape(raw)))
        slots[slot] = i
    x = x.replace('<Items ', '<Items ', 1)
    x = re.sub(r'(<Items [^>]*>)', lambda mm: mm.group(1) + "\n" + "\n".join(blocks), x, count=1)
    def slot_sub(mm):
        name = mm.group(3)
        return mm.group(1) + str(slots.get(name, 0)) + mm.group(2) + name + mm.group(4)
    x = re.sub(r'(<Slot (?:active="true" )?itemId=")\d+(" itemPbURL="" name=")([^"]+)(")', slot_sub, x)
    unknown = set(slots) - set(re.findall(r'<Slot [^>]*name="([^"]+)"', x))
    if unknown:
        sys.exit(f"unknown item slots: {unknown}")

    # skills
    gems, reqs = load_gems(), load_level_reqs()
    groups = []
    main_idx = 1
    for gi, group in enumerate(stage["skills"], start=1):
        gl = []
        for k, name in enumerate(group):
            g = gems.get(name)
            if not g:
                sys.exit(f"unknown gem {name!r}")
            lvl = 1
            if not g["support"]:
                ok = [gl_ for gl_, req in reqs.get(g["skillId"], []) if req <= level and gl_ <= 20]
                lvl = max(ok) if ok else 1
            gl.append('<Gem count="1" enableGlobal1="true" enableGlobal2="true" enabled="true" gemId="%s" level="%d" '
                      'nameSpec="%s" quality="0" skillId="%s" variantId="%s"/>'
                      % (g["id"], lvl, escape(name, {'"': "&quot;"}), g["skillId"], g["variantId"] or ""))
        if group[0] == stage.get("main"):
            main_idx = gi
        groups.append('\t\t\t<Skill enabled="true" includeInFullDPS="false" label="" mainActiveSkill="1" '
                      'mainActiveSkillCalcs="1" set1="true" set2="true" set3="true">\n\t\t\t\t'
                      + "\n\t\t\t\t".join(gl) + "\n\t\t\t</Skill>")
    x = re.sub(r'(<SkillSet id="1"[^>]*>).*?(</SkillSet>)', lambda mm: mm.group(1) + "\n" + "\n".join(groups) + "\n\t\t" + mm.group(2),
               x, count=1, flags=re.S)
    x = re.sub(r'(<Build [^>]*\bmainSocketGroup=")\d+(")', lambda mm: mm.group(1) + str(main_idx) + mm.group(2), x)
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    Path(a.out).write_text(x)
    print(f"wrote {a.out}: level {level}, {len(new)} tree nodes, {len(slots)} items, {len(groups)} skill groups")


if __name__ == "__main__":
    main()
