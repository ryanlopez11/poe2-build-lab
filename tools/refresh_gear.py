#!/usr/bin/env python3
"""One-button gear refresh: a character's PoB code -> fresh Gear upgrades + Compare gear numbers in the Build Book.

  python3 tools/refresh_gear.py --char grisst --code code.txt [--no-build]

Writes builds/<dir>/pob-code.txt, now-lvl.xml and profile-now.json (leveling view made from the code's level),
runs gearcheck.lua + statweights.lua + gearcard.py, then node buildbook/build.mjs. Prints one summary line.
Used by .github/workflows/refresh-gear.yml (README step 13b). Quest levels below are typical, not exact.
"""
import argparse, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from decode import decode  # noqa: E402

# campaign quests a leveling character has usually NOT done below this level (rewards: res, life, Spirit)
QUESTS = [("Sisters of Garukhan", 28), ("Gemrot Skull", 38),
          ("The Flame Core", 40), ("Eye of Hinekora", 50),
          ("Mysterious Vial", 57), ("Gemcrust Skull", 60)]

# tree node ids of the campaign rewards every finished campaign has some of (PoB 0.27 TreeData, isQuestReward)
QUEST_NODES = {"34570", "46213", "17386", "49308", "14354", "49123", "9654", "48343", "55625"}


def run(cmd, cwd=ROOT):
    print('$', ' '.join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=cwd, text=True, capture_output=True)
    sys.stdout.write(r.stdout[-3000:]); sys.stderr.write(r.stderr[-3000:])
    if r.returncode: sys.exit(f'FAILED: {cmd[0]} {cmd[1] if len(cmd) > 1 else ""} (exit {r.returncode})')
    return r.stdout


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--char', required=True); ap.add_argument('--code', required=True)
    ap.add_argument('--no-build', action='store_true')
    A = ap.parse_args()
    cfg = json.load(open(os.path.join(ROOT, 'buildbook/src/refresh.json')))
    if A.char not in cfg or A.char.startswith('_'):
        sys.exit(f'Unknown character "{A.char}". Known: {", ".join(k for k in cfg if not k.startswith("_"))}')
    C = cfg[A.char]; d = os.path.join(ROOT, C['dir'])
    code = ''.join(open(A.code).read().split())
    if not code: sys.exit('No PoB code arrived: the box on the GitHub page was empty when Create was pressed. Press Refresh numbers again in the app.')
    try: xml = decode(code)
    except Exception: sys.exit('That code could not be read. Copy it again from Path of Building (Import/Export Build > Generate > Copy).')
    m = re.search(r'<Build [^>]*\blevel="(\d+)"', xml)
    if not m: sys.exit('No character level in the code.')
    level = int(m.group(1))
    spec = re.search(r'<Spec [^>]*\bnodes="([^"]*)"', xml)
    if level <= 1 or not spec or spec.group(1).count(',') < 1:
        sys.exit('This code has no passive tree (level 1, one node). In Path of Building, import the character with '
                 '"Passive Tree and Jewels" ticked, then export again (GOTCHAS #66).')
    has_quests = bool(QUEST_NODES & set(spec.group(1).split(',')))
    gems = set(re.findall(r'nameSpec="([^"]+)"', xml))
    want = next(s['use'] for s in C['skills'] if level <= s['to'])
    skills = [s for s in want if s in gems]
    if not skills:  # fall back to the code's main skill
        msg = int((re.search(r'mainSocketGroup="(\d+)"', xml) or [0, 1])[1])
        groups = re.findall(r'<Skill [^>]*>(.*?)</Skill>', xml, re.S)
        g = groups[msg - 1] if 0 < msg <= len(groups) else (groups[0] if groups else '')
        skills = [n for gid, n in re.findall(r'gemId="([^"]+)"[^>]*nameSpec="([^"]+)"', g) if 'SupportGem' not in gid][:1]
    if not skills: sys.exit('Could not find a damage skill to score in the code.')
    profile = {
        "name": f"{A.char} level {level} view (gear card, made by tools/refresh_gear.py)",
        "skills": skills, "defense": {"metric": "blend", "weight": 0.5},
        # PoB 0.27+ codes list the quest rewards the character really has; older codes don't, so guess by level
        "quests": "from code" if has_quests else {
            q: {"value": False, "why": f"level {level}: quest usually done around level {lv} (typical, not checked)"}
            for q, lv in QUESTS if level < lv},
        "config": {
            "enemyIsBoss": {"value": "None", "why": "leveling view: normal monsters near the character's level"},
            "enemyLevel": {"value": min(level + 2, 83), "why": f"level {level} character, monsters around level {min(level + 2, 83)}"},
            **({"resistancePenalty": {"value": 0, "why": "campaign: penalty not modelled; resistances are tracked on the Stats card"}} if level < 65 else {}),
        },
        "notes": "Not a ranking config. Made automatically from the code's level for the Build Book gear numbers.",
    }
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, 'pob-code.txt'), 'w').write(code + '\n')
    open(os.path.join(d, 'now-lvl.xml'), 'w').write(xml)
    json.dump(profile, open(os.path.join(d, 'profile-now.json'), 'w'), indent=1)
    out = os.path.join('out', A.char); os.makedirs(os.path.join(ROOT, out), exist_ok=True)
    rel = os.path.relpath(d, ROOT)
    run(['bin/lab', 'lua/gearcheck.lua', f'--build={rel}/now-lvl.xml', f'--profile={rel}/profile-now.json', f'--ilvl={level + 2}', f'--out={out}/gear.json'])
    run(['bin/lab', 'lua/statweights.lua', f'--build={rel}/now-lvl.xml', f'--profile={rel}/profile-now.json', f'--level={level}', f'--out={out}/weights.json'])
    s = run(['python3', 'tools/gearcard.py', '--gear', f'{out}/gear.json', '--char', A.char, '--level', str(level), '--skills', ','.join(skills),
             '--out', f'buildbook/src/gear/{A.char}.json', '--weights', f'{out}/weights.json', '--bases-out', 'buildbook/src/gear/bases.json'])
    if not A.no_build: run(['node', 'build.mjs'], cwd=os.path.join(ROOT, 'buildbook'))
    g = json.load(open(os.path.join(ROOT, f'buildbook/src/gear/{A.char}.json')))
    top = '; '.join(f"{t['slot']}: {t['mod']} (+{t['score']}%)" for t in g['top'][:3])
    print(f'SUMMARY level {level} · scored {", ".join(skills)} · {g["base"]["dps"]:.0f} DPS, {g["base"]["ehp"]:.0f} EHP · top: {top}')


if __name__ == '__main__':
    main()
