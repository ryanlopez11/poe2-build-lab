#!/usr/bin/env python3
"""Draw a close-up of the passive tree around a few planned nodes, so a player can find them in game.
Taken nodes grey-gold, planned nodes numbered in order, notables labelled.
Usage: python3 tools/pathimage.py --tree out/x/tree.json --build char.xml --nodes 53123,54982,5862,22697 \
         --title "..." --out out/x/path.svg   (then: node tools/svg2png.js out/x/path.svg out/x/path.png)
tree.json comes from lua/treedump.lua; --build is the character's decoded PoB xml (its <Spec nodes=...> are the taken nodes)."""
import argparse, json, re, html
ap = argparse.ArgumentParser()
ap.add_argument('--tree'); ap.add_argument('--build'); ap.add_argument('--nodes'); ap.add_argument('--title', default='')
ap.add_argument('--subtitle', default=''); ap.add_argument('--out'); ap.add_argument('--radius', type=float, default=2600)
a = ap.parse_args()
T = {n['id']: n for n in json.load(open(a.tree))['nodes']}
x = open(a.build).read()
have = set(int(i) for i in re.search(r'<Spec [^>]*nodes="([^"]*)"', x).group(1).split(',') if i)
plan = [int(i) for i in a.nodes.split(',')]
cx = sum(T[i]['x'] for i in plan) / len(plan); cy = sum(T[i]['y'] for i in plan) / len(plan)
R = a.radius; W = 1400; s = W / (2 * R); H = W + 90
def P(n): return ((n['x'] - cx + R) * s, (n['y'] - cy + R) * s + 90)
inside = {i: n for i, n in T.items() if abs(n['x'] - cx) < R and abs(n['y'] - cy) < R}
o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="Inter,Arial,sans-serif">',
     f'<rect width="{W}" height="{H}" fill="#14110f"/>',
     f'<text x="24" y="40" fill="#f3e6c8" font-size="28" font-weight="700">{html.escape(a.title)}</text>',
     f'<text x="24" y="72" fill="#b8a98a" font-size="18">{html.escape(a.subtitle)}</text>']
seen = set()
for i, n in inside.items():
    for l in n.get('links', []):
        if l in inside and (l, i) not in seen:
            seen.add((i, l)); m = inside[l]
            both = (i in have or i in plan) and (l in have or l in plan)
            col = '#d9a441' if (i in have and l in have) else ('#ff7a45' if both else '#3a332c')
            (x1, y1), (x2, y2) = P(n), P(m)
            o.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" stroke-width="{5 if both else 2}"/>')
for i, n in inside.items():
    px, py = P(n); big = n.get('notable') or n.get('type') in ('Notable', 'Keystone')
    r = 13 if big else 8
    if i in plan:
        k = plan.index(i) + 1
        o.append(f'<circle cx="{px:.1f}" cy="{py:.1f}" r="20" fill="#ff7a45" stroke="#fff" stroke-width="3"/>')
        o.append(f'<text x="{px:.1f}" y="{py+7:.1f}" fill="#14110f" font-size="20" font-weight="800" text-anchor="middle">{k}</text>')
        o.append(f'<text x="{px+26:.1f}" y="{py+6:.1f}" fill="#ffd2bf" font-size="18" font-weight="700">{html.escape(n["name"])}</text>')
    else:
        fill = '#d9a441' if i in have else '#4a4138'
        o.append(f'<circle cx="{px:.1f}" cy="{py:.1f}" r="{r}" fill="{fill}"/>')
        if big or i in have and any(l in plan for l in n.get('links', [])):
            o.append(f'<text x="{px:.1f}" y="{py-r-6:.1f}" fill="{"#f3e6c8" if i in have else "#8c7f6c"}" font-size="15" text-anchor="middle">{html.escape(n["name"])}</text>')
o.append('</svg>')
open(a.out, 'w').write('\n'.join(o))
print(a.out)
