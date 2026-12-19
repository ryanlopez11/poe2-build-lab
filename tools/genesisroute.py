#!/usr/bin/env python3
"""genesisroute.py: check Genesis Tree routes against the 1.0 layout and draw one picture per womb.

Usage: python3 tools/genesisroute.py [routes.json] [outdir]
  routes.json  default builds/grisst/genesis/routes.json
  outdir       default out/genesis  (writes <womb>.svg; render with node tools/svg2png.js)
Checks: every route node exists, sits in that womb, and links to the womb or an earlier route node
(so the numbers are a legal allocation order). Exit 1 on any error.
"""
import json, math, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAYOUT = os.path.join(ROOT, "snapshots", "genesis-tree", "layout-1.0.txt")
WOMB = {"amulet": "A", "ring": "R", "belt": "B", "currency": "C"}

def load_layout():
    nodes, edges, sec = {}, [], None
    for line in open(LAYOUT):
        line = line.strip()
        if not line or line.startswith("#"): continue
        if line in ("NODES", "EDGES"): sec = line; continue
        for part in line.split(";"):
            if not part: continue
            if sec == "NODES":
                s, x, y, w, f = part.split(",")
                nodes[int(s)] = {"x": int(x), "y": int(y), "w": w, "f": f}
            else:
                a, b = part.split("-"); edges.append((int(a), int(b)))
    adj = {k: set() for k in nodes}
    for a, b in edges: adj[a].add(b); adj[b].add(a)
    return nodes, edges, adj

def check(name, r, nodes, adj):
    errs, have = [], {r["womb"]}
    for i, (s, label, _) in enumerate(r["route"], 1):
        if s not in nodes: errs.append(f"{name} #{i} {label}: node {s} not in layout"); continue
        if nodes[s]["w"] != WOMB[name]: errs.append(f"{name} #{i} {label}: node {s} is in womb {nodes[s]['w']}")
        if not adj[s] & have: errs.append(f"{name} #{i} {label}: not linked to the womb or an earlier step")
        have.add(s)
    for s, label, _ in r.get("avoid", []):
        if s in have: errs.append(f"{name}: avoid-node {label} is on the route")
    return errs

def svg(name, r, nodes, edges):
    w = WOMB[name]; ids = [k for k, v in nodes.items() if v["w"] == w]
    xs = [nodes[k]["x"] for k in ids]; ys = [nodes[k]["y"] for k in ids]
    pad, W = 170, 1100
    sc = (W - 2 * pad) / max(1, max(xs) - min(xs)); TH = int((max(ys) - min(ys)) * sc + 2 * pad + 60)
    nl = len(r["route"]) + len(r.get("avoid", [])); H = TH + 22 * nl + 30
    P = lambda k: (pad + (nodes[k]["x"] - min(xs)) * sc, 60 + pad + (nodes[k]["y"] - min(ys)) * sc)
    step = {s: i for i, (s, _, _) in enumerate(r["route"], 1)}
    bad = {s for s, _, _ in r.get("avoid", [])}
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" font-family="Segoe UI,Arial,sans-serif">',
         f'<rect width="{W}" height="{H}" fill="#120f0d"/>',
         f'<text x="24" y="40" fill="#f0d9a8" font-size="26" font-weight="600">{r["title"]}: Grisst route</text>',
         '<text x="24" y="66" fill="#bba98a" font-size="15">Gold numbers = order to take. Red X = never take. Layout from poe2db 1.0 data; the game may show it rotated.</text>']
    for a, b in edges:
        if nodes[a]["w"] != w or nodes[b]["w"] != w: continue
        (x1, y1), (x2, y2) = P(a), P(b)
        on = (a in step or a == r["womb"]) and (b in step or b == r["womb"])
        o.append(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="{"#e0a83c" if on else "#4a4038"}" stroke-width="{6 if on else 2}"/>')
    for k in ids:
        x, y = P(k); f = nodes[k]["f"]
        rad = 20 if "K" in f else 13 if "N" in f else 8
        fill = "#e0a83c" if k in step else "#7a2a22" if k in bad else "#2c2520"
        if k == r["womb"]: fill = "#8a5bd0"
        o.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rad}" fill="{fill}" stroke="#a08b6c" stroke-width="1.5"/>')
        if k in step:
            o.append(f'<text x="{x:.0f}" y="{y+5:.0f}" text-anchor="middle" font-size="14" font-weight="700" fill="#120f0d">{step[k]}</text>')
        if k in bad:
            o.append(f'<text x="{x:.0f}" y="{y+5:.0f}" text-anchor="middle" font-size="15" font-weight="700" fill="#ffb0a0">X</text>')
    wx, wy = P(r["womb"]); o.append(f'<text x="{wx:.0f}" y="{wy+40:.0f}" text-anchor="middle" font-size="15" fill="#c9a8ff">Womb</text>')
    # legend
    ly = TH + 10
    o.append(f'<rect x="14" y="{ly-26}" width="{W-28}" height="{H-ly+14}" fill="#1c1714" rx="8"/>')
    for i, (s, label, what) in enumerate(r["route"], 1):
        o.append(f'<text x="30" y="{ly + 22*(i-1)}" font-size="16" fill="#f0d9a8"><tspan font-weight="700">{i}.</tspan> {label} <tspan fill="#bba98a">({what})</tspan></text>')
    n = len(r["route"])
    for j, (s, label, what) in enumerate(r.get("avoid", [])):
        o.append(f'<text x="30" y="{ly + 22*(n+j)}" font-size="16" fill="#ff9a88">X {label} <tspan fill="#bba98a">({what})</tspan></text>')
    o.append("</svg>")
    return "\n".join(o)

def main():
    rp = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "builds", "grisst", "genesis", "routes.json")
    od = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "out", "genesis")
    nodes, edges, adj = load_layout(); R = json.load(open(rp))["wombs"]; os.makedirs(od, exist_ok=True)
    errs = []
    for name, r in R.items():
        e = check(name, r, nodes, adj); errs += e
        open(os.path.join(od, name + ".svg"), "w").write(svg(name, r, nodes, edges))
        print(f"{name}: {len(r['route'])} points, {'OK' if not e else 'ERRORS'}")
    for e in errs: print("ERROR", e)
    sys.exit(1 if errs else 0)
if __name__ == "__main__": main()
