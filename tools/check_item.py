#!/usr/bin/env python3
"""Exact Path of Building check of one item pasted from the game (any slot, weapons included).

  python3 tools/check_item.py --char grisst --item item.txt [--md out.md]

Uses the character's last refreshed code and profile (builds/<dir>/now-lvl.xml, profile-now.json, written by
tools/refresh_gear.py). Prints a short markdown verdict. Used by .github/workflows/lab-button.yml.
"""
import argparse, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SLOTS = {'rings': ['Ring 1', 'Ring 2'], 'amulets': ['Amulet'], 'belts': ['Belt'], 'helmets': ['Helmet'], 'gloves': ['Gloves'],
         'boots': ['Boots'], 'body armours': ['Body Armour'], 'shields': ['Weapon 2'], 'bucklers': ['Weapon 2'],
         'foci': ['Weapon 2'], 'quivers': ['Weapon 2']}
RES = [('fire', 'Fire'), ('cold', 'Cold'), ('lightning', 'Lightning'), ('chaos', 'Chaos')]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--char', required=True); ap.add_argument('--item', required=True); ap.add_argument('--md')
    A = ap.parse_args()
    cfg = json.load(open(os.path.join(ROOT, 'buildbook/src/refresh.json')))
    if A.char not in cfg or A.char.startswith('_'): sys.exit(f'Unknown character "{A.char}"')
    d = cfg[A.char]['dir']
    if not os.path.exists(os.path.join(ROOT, d, 'profile-now.json')): sys.exit('Refresh this character once first (Refresh my numbers).')
    text = open(A.item).read().replace('\r', '')
    cls = (re.search(r'^Item Class:\s*(.+)$', text, re.M) or [None, ''])[1].strip().lower()
    if not cls or not re.search(r'^Rarity:', text, re.M): sys.exit("That isn't item text from the game. Hover the item, press Ctrl+C, paste.")
    if re.search(r'^Unidentified$', text, re.M): sys.exit('The item is unidentified. Identify it first, then copy it again.')
    slots = SLOTS.get(cls, ['Weapon 1'])
    out = os.path.join(ROOT, 'out', A.char); os.makedirs(out, exist_ok=True)
    item = os.path.join(out, 'item.txt'); open(item, 'w').write(text)
    r = subprocess.run(['bin/lab', 'lua/itemtest.lua', f'--build={d}/now-lvl.xml', f'--profile={d}/profile-now.json',
                        f'--item={item}', '--slots=' + ','.join(slots), f'--out={out}/item.json'], cwd=ROOT, text=True, capture_output=True)
    if r.returncode: sys.stderr.write(r.stderr[-2000:]); sys.exit('Path of Building could not run the check.')
    R = json.load(open(os.path.join(out, 'item.json')))
    if not R.get('ok') or not R.get('slots'): sys.exit("Path of Building couldn't read that item.")
    B = R['base']
    lvl = (re.search(r'<Build [^>]*\blevel="(\d+)"', open(os.path.join(ROOT, d, 'now-lvl.xml')).read()) or [0, '?'])[1]
    best = max(R['slots'], key=lambda s: s['score'])
    word = 'Upgrade' if best['score'] >= 1 else 'Downgrade' if best['score'] <= -1 else 'About the same'
    L = [f"## {word}: {best['score']:+.1f}% overall", '',
         f"**{R['name']}** in place of your **{best['slot']}** ({best.get('worn') or 'empty'}). "
         f"Exact Path of Building numbers on your level {lvl} code.", '',
         '| | Now | With this item | Change |', '|---|---|---|---|',
         f"| Damage ({', '.join(json.load(open(os.path.join(ROOT, d, 'profile-now.json')))['skills'])}) | {B['dps']:,.0f} | {B['dps'] * (1 + best['dmg'] / 100):,.0f} | {best['dmg']:+.1f}% |",
         f"| Toughness (EHP) | {B['ehp']:,.0f} | {B['ehp'] * (1 + best['tough'] / 100):,.0f} | {best['tough']:+.1f}% |",
         f"| Life | {B['life']:,.0f} | {best['life']:,.0f} | {best['life'] - B['life']:+,.0f} |"]
    for k, n in RES:
        a, b = B['res'].get(k) or 0, best['res'].get(k) or 0
        if a != b: L.append(f"| {n} resistance | {a:.0f}% | {b:.0f}% | {b - a:+.0f} |")
    if (best.get('spirit') or 0) != (B.get('spirit') or 0):
        L.append(f"| Spirit left | {B.get('spirit') or 0:.0f} | {best.get('spirit') or 0:.0f} | {(best.get('spirit') or 0) - (B.get('spirit') or 0):+.0f} |")
    L.append('')
    if len(R['slots']) > 1:
        o = [s for s in R['slots'] if s is not best][0]
        L.append(f"Against your {o['slot']} ({o.get('worn') or 'empty'}): {o['score']:+.1f}% overall.")
    if best.get('attr', 0) > B.get('attr', 0):
        L.append(f"**You can't use it yet:** short {best['attr'] - B.get('attr', 0):.0f} attribute points for its requirements.")
    if (best.get('spirit') or 0) < 0: L.append('**Not enough Spirit** with this item: a buff or minion would switch off.')
    if any((best['res'].get(k) or 0) < 75 <= (B['res'].get(k) or 0) for k, _ in RES[:3]):
        L.append('**Careful:** a resistance drops below 75%.')
    L.append('Overall = damage x toughness^0.25, the same weighting as the Build Book. Item level and level requirement: check in game.')
    md = '\n'.join(L)
    if A.md: open(A.md, 'w').write(md)
    print(md)


if __name__ == '__main__':
    main()
