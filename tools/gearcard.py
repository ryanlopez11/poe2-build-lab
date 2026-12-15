#!/usr/bin/env python3
"""Turn gearcheck.lua output into the Build Book's Gear upgrades card data.

Usage:
  python3 tools/gearcard.py --gear out/x/gear.json --char friend --level 18 \
      --skills "Explosive Grenade,Incendiary Shot" --out buildbook/src/gear/friend.json

Writes, per slot: the current item, what each of its mods is worth (% damage, % toughness), and the best
additions (average roll) with flags. Also writes per-stat weights (% per point) so the app can estimate the
value of items from a newer Path of Building import. Estimates are linear: fine for small changes, they
drift as gear changes a lot (the card says so).
"""
import argparse, datetime, json, re

ap = argparse.ArgumentParser()
ap.add_argument('--gear', required=True); ap.add_argument('--char', required=True)
ap.add_argument('--level', type=int, required=True); ap.add_argument('--skills', default='')
ap.add_argument('--out', required=True); ap.add_argument('--top', type=int, default=5)
ap.add_argument('--weights', help='statweights.lua output: adds the Compare-an-item data (armour and jewellery)')
ap.add_argument('--bases-out', help='write the armour base -> defences table here (shared by all characters)')
A = ap.parse_args()
G = json.load(open(A.gear))

NUM = re.compile(r'[+-]?\d+(?:\.\d+)?')
def pattern(mod):
    return NUM.sub('#', mod.strip().lower()).replace('+#', '#')
def magnitude(mod):
    n = [float(x) for x in NUM.findall(mod)]   # keep the sign: "-14% to Cold Resistance" (GOTCHAS #71)
    if not n: return 0
    if re.match(r'(?i)adds [\d.]+ to [\d.]+', mod) and len(n) >= 2: return (abs(n[0]) + abs(n[1])) / 2
    return n[0]

weights, samples = {}, {}
def learn(mod, dps, ehp):
    if ' / ' in mod: return                     # hybrid mods: can't split the value between parts
    m = magnitude(mod)
    if m == 0: return
    samples.setdefault(pattern(mod), []).append((dps / m, ehp / m))

slots = []
for s in G['slots']:
    existing = [dict(mod=e['mod'], dmg=round(e['dpsPct'], 1), tough=round(e['ehpPct'], 1), kind=e.get('kind')) for e in s['existing']]
    # weakest worn mod of each affix type: what a "no open slot" addition most likely pushes out
    # one entry per affix: a hybrid's two lines count as one mod worth their sum
    affixes = {}
    for e in s['existing']:
        k = e.get('kind')
        if not k: continue
        key = ('h', e['hybrid']) if e.get('hybrid') else ('m', e['mod'])
        cur = affixes.setdefault(key, dict(kind=k, mod=[], scorePct=0, dpsPct=0, ehpPct=0))
        cur['mod'].append(e['mod'])
        for f in ('scorePct', 'dpsPct', 'ehpPct'): cur[f] += e[f]
    weakest = {}
    for e in affixes.values():
        e['mod'] = ' / '.join(e['mod'])
        k = e['kind']
        if k not in weakest or e['scorePct'] < weakest[k]['scorePct']: weakest[k] = e
    for e in s['existing']: learn(e['mod'], e['dpsPct'], e['ehpPct'])
    adds = []
    for a in s['adds']:
        t = a['top']
        learn(t['mod'], t['dpsPct'], t['ehpPct'])
        if a.get('next'): learn(a['next']['mod'], a['next']['dpsPct'], a['next']['ehpPct'])
        if t['scorePct'] < 0.5: continue
        w = None if a.get('open') else weakest.get(a['type'])
        net = dict(score=round(t['scorePct'] - w['scorePct'], 1), dmg=round(t['dpsPct'] - w['dpsPct'], 1),
                   tough=round(t['ehpPct'] - w['ehpPct'], 1), out=w['mod']) if w else None
        if not a.get('open') and net and net['score'] <= 0.2: continue      # not an upgrade once it pushes a mod out
        adds.append(dict(mod=t['mod'], kind=a['type'], dmg=round(t['dpsPct'], 1), tough=round(t['ehpPct'], 1),
                         score=round(t['scorePct'], 1), open=bool(a.get('open')), net=net,
                         # same rule as gearcheck.lua: the tier below keeps under 60% of the value
                         pricey=bool(a.get('next') and a['next']['scorePct'] < t['scorePct'] * 0.6),
                         lower=(dict(mod=a['next']['mod'], score=round(a['next']['scorePct'], 1)) if a.get('next') else None)))
    if not adds and not any(e['dmg'] or e['tough'] for e in existing): continue
    slots.append(dict(slot=s['slot'], item=s['item'], base=s.get('baseName', ''), rarity=s['rarity'],
                      existing=existing, adds=sorted(adds, key=lambda a: -(a['net']['score'] if a.get('net') else a['score']))[:6]))

for k, v in samples.items():
    weights[k] = [round(sum(x for x, _ in v) / len(v), 4), round(sum(y for _, y in v) / len(v), 4)]

# headline list: one line per slot; prefer a mod that fits a free slot (crafting or a new item with the same mods
# plus this one) unless replacing a mod is worth more than twice as much
top = []
for sl in slots:
    if not sl['adds']: continue
    val = lambda a: a['net']['score'] if a.get('net') else a['score']
    b = max(sl['adds'], key=val)
    o = max((a for a in sl['adds'] if a['open']), key=lambda a: a['score'], default=None)
    top.append(dict(slot=sl['slot'], **(o if o and o['score'] * 2 >= val(b) else b)))
top = sorted(top, key=lambda t: -(t['net']['score'] if t.get('net') else t['score']))[:A.top]

out = dict(level=A.level, date=datetime.date.today().isoformat(), skills=[x for x in A.skills.split(',') if x],
           base=dict(dps=round(G['base']['dps'], 1), ehp=round(G['base']['ehp'])), top=top, slots=slots, weights=weights)
if A.weights:
    W = json.load(open(A.weights))
    cw = {}
    for w in W['weights']:
        k = pattern(w['line'])
        if k not in cw: cw[k] = [round(w['dmg'], 4), round(w['tough'], 4)]
    out['cmp'] = dict(level=W['level'], w=cw, defence={k: [round(v[0], 5), round(v[1], 5)] for k, v in W['defence'].items()},
                      worn={x['slot']: dict(name=x['name'], base=x['base'], type=x['type'], ar=x['armour'], ev=x['evasion'],
                                            es=x['es'], mods=x['mods']) for x in W['worn']})
    if A.bases_out:
        json.dump({k: v for k, v in sorted(W['bases'].items())}, open(A.bases_out, 'w'), separators=(',', ':'))
json.dump(out, open(A.out, 'w'), indent=1)
print(f'{A.out}: {len(slots)} slots, {len(weights)} stat weights, top: ' + '; '.join(f"{t['slot']} {t['mod']} +{t['score']}%" + (f" (net +{t['net']['score']}% replacing {t['net']['out']})" if t.get('net') else '') for t in top))
