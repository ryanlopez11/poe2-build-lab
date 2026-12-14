#!/usr/bin/env python3
"""treeimage.py: draw a numbered passive-tree picture from a Build Planner .build file.

Usage: python3 tools/treeimage.py --tree out/x/tree.json --build "X.build" --title "..." --out x.svg
tree.json comes from `bin/lab lua/treedump.lua --build=<final PoB code>`. Point numbers and levels are read from
the .build file's additional_text ("Point N, about level L"), so the picture matches the in-game planner exactly.
Render the SVG to PNG with tools/svg2png.js.
"""
import argparse, json, math, re, html

ap = argparse.ArgumentParser()
ap.add_argument('--tree'); ap.add_argument('--build'); ap.add_argument('--title'); ap.add_argument('--subtitle', default='')
ap.add_argument('--out'); ap.add_argument('--scale', type=float, default=0.30)
A = ap.parse_args()

T = json.load(open(A.tree))['nodes']
byid = {n['id']: n for n in T}
bysid = {n['sid']: n for n in T if n.get('sid')}
B = json.load(open(A.build))

pts, asc, have = [], [], []
for p in B['passives']:
    n = bysid[p['id']]
    txt = re.sub(r'<[^>]*>|[{}]', '', p.get('additional_text', ''))
    if n.get('asc'):
        asc.append((n, txt)); continue
    if 'already have' in txt:
        have.append(n); continue
    lk = re.search(r'Locked until ([^.(]+?)\s*\(trial (\d)\)', txt)
    m = re.search(r'Point (\d+)', txt); lv = re.search(r'about level (\d+)', txt)
    pts.append(dict(n=n, num=int(m.group(1)) if m else len(pts) + 1, lvl=int(lv.group(1)) if lv else p['level_interval'][0],
                    ws=p.get('weapon_set'), lock=(lk.group(1).strip(), lk.group(2)) if lk else None))
alloc = {p['n']['id']: p for p in pts}
for n in have: alloc[n['id']] = dict(n=n, num=0, have=True)
LOCK = '#ff7a3d'

S, PAD = A.scale, 260
xs = [p['n']['x'] for p in alloc.values()]; ys = [p['n']['y'] for p in alloc.values()]
# include the class start nearest the first point so the path visibly starts somewhere
starts = [n for n in T if n['type'] == 'ClassStart']
first = (have or [min(pts, key=lambda p: p['num'])['n']])[0]
start = min(starts, key=lambda s: math.dist((s['x'], s['y']), (first['x'], first['y'])))
xs.append(start['x']); ys.append(start['y'])
x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
W = (x1 - x0) * S + 2 * PAD; H = (y1 - y0) * S + 2 * PAD
PANEL = 1500
TOP = 170
X = lambda x: (x - x0) * S + PAD
Y = lambda y: (y - y0) * S + PAD + TOP

def band(l):
    return '#7fb069' if l <= 20 else '#e9c46a' if l <= 40 else '#f4a259' if l <= 60 else '#e76f51'
BANDS = [('Levels 1-20', '#7fb069'), ('21-40', '#e9c46a'), ('41-60', '#f4a259'), ('61+', '#e76f51')]
WSC = {1: '#4cc9f0', 2: '#c77dff'}

vis = [n for n in T if not n.get('asc') and n['type'] not in ('OnlyImage', 'AscendClassStart')
       and x0 - 900 <= n['x'] <= x1 + 900 and y0 - 900 <= n['y'] <= y1 + 900]
visid = {n['id'] for n in vis}
out = []
w = out.append
TW, TH = W + PANEL, H + TOP
w(f'<svg xmlns="http://www.w3.org/2000/svg" width="{TW:.0f}" height="{TH:.0f}" viewBox="0 0 {TW:.0f} {TH:.0f}" '
  f'font-family="Inter, Segoe UI, Arial, sans-serif">')
w(f'<rect width="100%" height="100%" fill="#120f0d"/>')
w(f'<text x="{PAD}" y="80" font-size="56" font-weight="700" fill="#f1e3c8">{html.escape(A.title)}</text>')
w(f'<text x="{PAD}" y="128" font-size="28" fill="#b8a98f">{html.escape(A.subtitle)}</text>')
# faint tree
seen = set()
for n in vis:
    for o in n['links']:
        if o in visid and (o, n['id']) not in seen:
            seen.add((n['id'], o)); m = byid[o]
            on = (n['id'] in alloc or n['id'] == start['id']) and (o in alloc or o == start['id'])
            if on: continue
            w(f'<line x1="{X(n["x"]):.1f}" y1="{Y(n["y"]):.1f}" x2="{X(m["x"]):.1f}" y2="{Y(m["y"]):.1f}" stroke="#3a322b" stroke-width="2"/>')
for n in vis:
    if n['id'] in alloc: continue
    r = 9 if n['type'] == 'Keystone' else 7 if n.get('notable') or n['type'] == 'Socket' else 4
    w(f'<circle cx="{X(n["x"]):.1f}" cy="{Y(n["y"]):.1f}" r="{r}" fill="#2b2420" stroke="#4a4038" stroke-width="1.5"/>')
# taken path
for n in list(alloc.values()):
    nn = n['n']
    for o in nn['links']:
        if (o in alloc and o > nn['id']) or o == start['id']:
            m = byid[o]
            w(f'<line x1="{X(nn["x"]):.1f}" y1="{Y(nn["y"]):.1f}" x2="{X(m["x"]):.1f}" y2="{Y(m["y"]):.1f}" stroke="#d9a441" stroke-width="6" stroke-linecap="round"/>')
w(f'<rect x="{X(start["x"]) - 56:.1f}" y="{Y(start["y"]) - 22:.1f}" width="112" height="44" rx="22" fill="#d9a441"/>'
  f'<text x="{X(start["x"]):.1f}" y="{Y(start["y"]) + 8:.1f}" text-anchor="middle" font-size="22" font-weight="800" fill="#120f0d">START</text>')
for n in have:
    cx, cy = X(n['x']), Y(n['y'])
    w(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="15" fill="#8a8177" stroke="#120f0d" stroke-width="2.5"/>'
      f'<path d="M{cx-7:.1f},{cy:.1f} l5,5 l9,-10" fill="none" stroke="#120f0d" stroke-width="3.5" stroke-linecap="round"/>')
labels = []
for p in sorted(pts, key=lambda p: p['num']):
    n = p['n']; cx, cy = X(n['x']), Y(n['y'])
    big = n['type'] in ('Notable', 'Keystone') or n.get('notable') or n['type'] == 'Socket'
    r = 22 if big else 16
    if p['ws']:
        w(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r + 6}" fill="none" stroke="{WSC[p["ws"]]}" stroke-width="5"/>')
    w(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" fill="{band(p["lvl"])}" stroke="#120f0d" stroke-width="2.5"/>')
    fs = 17 if p['num'] < 100 else 14
    if big: fs += 3
    w(f'<text x="{cx:.1f}" y="{cy + fs * 0.36:.1f}" text-anchor="middle" font-size="{fs}" font-weight="800" fill="#120f0d">{p["num"]}</text>')
    if p['lock']:
        w(f'<circle cx="{cx + r * 0.8:.1f}" cy="{cy - r * 0.8:.1f}" r="9" fill="{LOCK}" stroke="#120f0d" stroke-width="2"/>')
    if big:
        labels.append((cx, cy, r, n['name']))
placed = []
centers = [(X(p['n']['x']), Y(p['n']['y'])) for p in pts]
def cost(bx0, by0, bx1, by1):
    c = 0
    for (x, y) in centers:
        if bx0 - 24 <= x <= bx1 + 24 and by0 - 24 <= y <= by1 + 24: c += 3
    for (a0, b0, a1, b1) in placed:
        if not (bx1 < a0 or bx0 > a1 or by1 < b0 or by0 > b1): c += 5
    return c
for cx, cy, r, name in labels:
    tw, th = len(name) * 11.5, 24
    opts = [(cx - tw / 2, cy + r + 8), (cx - tw / 2, cy - r - 8 - th), (cx + r + 10, cy - th / 2), (cx - r - 10 - tw, cy - th / 2),
            (cx + r + 6, cy + r + 2), (cx - r - 6 - tw, cy + r + 2), (cx + r + 6, cy - r - 2 - th), (cx - r - 6 - tw, cy - r - 2 - th)]
    best = min(opts, key=lambda o: cost(o[0], o[1], o[0] + tw, o[1] + th))
    placed.append((best[0], best[1], best[0] + tw, best[1] + th))
    w(f'<text x="{best[0]:.1f}" y="{best[1] + th - 5:.1f}" font-size="21" font-weight="700" fill="#f1e3c8" '
      f'stroke="#120f0d" stroke-width="6" paint-order="stroke">{html.escape(name)}</text>')
# side panel
px = W + 20
w(f'<rect x="{px}" y="{TOP - 20}" width="{PANEL - 60}" height="{TH - TOP - 20}" rx="28" fill="#1c1714" stroke="#3a322b" stroke-width="3"/>')
w(f'<g transform="translate({px},{TOP - 20}) scale(1.5) translate({-px},{-(TOP - 20)})">')
yy = TOP + 40
w(f'<text x="{px + 40}" y="{yy}" font-size="34" font-weight="700" fill="#f1e3c8">How to read it</text>'); yy += 50
for t in ['Take the numbered nodes in order, 1 first.', 'Gold lines are your path from START.',
          'Colour = roughly when you take it:']:
    w(f'<text x="{px + 40}" y="{yy}" font-size="25" fill="#d8ccb6">{html.escape(t)}</text>'); yy += 38
for name, col in BANDS:
    w(f'<circle cx="{px + 62}" cy="{yy - 9}" r="14" fill="{col}"/><text x="{px + 90}" y="{yy}" font-size="25" fill="#d8ccb6">{name}</text>'); yy += 40
for k, col in WSC.items():
    w(f'<circle cx="{px + 62}" cy="{yy - 9}" r="15" fill="none" stroke="{col}" stroke-width="5"/>'
      f'<text x="{px + 90}" y="{yy}" font-size="25" fill="#d8ccb6">Ring: weapon set {k} point (from quests)</text>'); yy += 42
if have:
    w(f'<circle cx="{px + 62}" cy="{yy - 9}" r="14" fill="#8a8177"/><text x="{px + 90}" y="{yy}" font-size="25" fill="#d8ccb6">Grey tick: you already have it</text>'); yy += 40
locks = sorted({p['lock'] for p in pts if p['lock']}, key=lambda l: l[1])
for nm, tr in locks:
    w(f'<circle cx="{px + 62}" cy="{yy - 9}" r="9" fill="{LOCK}"/><text x="{px + 90}" y="{yy}" font-size="25" fill="#d8ccb6">Orange dot: locked until {html.escape(nm)} (trial {tr})</text>'); yy += 40
yy += 20
w(f'<text x="{px + 40}" y="{yy}" font-size="34" font-weight="700" fill="#f1e3c8">Notables, in order</text>'); yy += 46
for p in sorted(pts, key=lambda p: p['num']):
    n = p['n']
    if not (n['type'] in ('Notable', 'Keystone') or n.get('notable') or n['type'] == 'Socket'): continue
    tag = (f'  WS{p["ws"]}' if p['ws'] else '') + (f'  · after trial {p["lock"][1]}' if p['lock'] else '')
    w(f'<circle cx="{px + 62}" cy="{yy - 9}" r="15" fill="{band(p["lvl"])}"/>'
      f'<text x="{px + 62}" y="{yy - 2}" text-anchor="middle" font-size="15" font-weight="800" fill="#120f0d">{p["num"]}</text>'
      f'<text x="{px + 92}" y="{yy}" font-size="25" fill="#f1e3c8">{html.escape(n["name"])}<tspan fill="#9d907b" font-size="21">  · level ~{p["lvl"]}{tag}</tspan></text>')
    yy += 38
yy += 24
w(f'<text x="{px + 40}" y="{yy}" font-size="34" font-weight="700" fill="#f1e3c8">Ascendancy</text>'); yy += 44
seenT = set()
for n, txt in asc:
    if 'Ascendancy trial' not in txt or txt in seenT: continue
    seenT.add(txt)
    t = txt.strip()
    head, _, rest = t.partition('(')
    w(f'<text x="{px + 40}" y="{yy}" font-size="24" font-weight="700" fill="#d9a441">{html.escape(head.strip())}</text>'); yy += 32
    words, line = ('(' + rest).split(), ''
    for wd in words:
        if len(line) + len(wd) > 62:
            w(f'<text x="{px + 40}" y="{yy}" font-size="22" fill="#d8ccb6">{html.escape(line)}</text>'); yy += 30; line = ''
        line += wd + ' '
    if line: w(f'<text x="{px + 40}" y="{yy}" font-size="22" fill="#d8ccb6">{html.escape(line)}</text>'); yy += 40
w('</g></svg>')
open(A.out, 'w').write('\n'.join(out))
print(f'{A.out}: {TW:.0f}x{TH:.0f}, {len(pts)} points, {len(asc)} ascendancy, panel ends y={yy}')
