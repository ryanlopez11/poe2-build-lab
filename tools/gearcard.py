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
A = ap.parse_args()
G = json.load(open(A.gear))

NUM = re.compile(r'[+-]?\d+(?:\.\d+)?')
def pattern(mod):
    return NUM.sub('#', mod.strip().lower()).replace('+#', '#')
def magnitude(mod):
    n = [abs(float(x)) for x in NUM.findall(mod)]
    if not n: return 0
    if re.match(r'(?i)adds [\d.]+ to [\d.]+', mod) and len(n) >= 2: return (n[0] + n[1]) / 2
    return n[0]

weights, samples = {}, {}
def learn(mod, dps, ehp):
    if ' / ' in mod: return                     # hybrid mods: can't split the value between parts
    m = magnitude(mod)
    if m <= 0: return
    samples.setdefault(pattern(mod), []).append((dps / m, ehp / m))

slots = []
for s in G['slots']:
    existing = [dict(mod=e['mod'], dmg=round(e['dpsPct'], 1), tough=round(e['ehpPct'], 1)) for e in s['existing']]
    for e in s['existing']: learn(e['mod'], e['dpsPct'], e['ehpPct'])
    adds = []
    for a in s['adds']:
        t = a['top']
        learn(t['mod'], t['dpsPct'], t['ehpPct'])
        if a.get('next'): learn(a['next']['mod'], a['next']['dpsPct'], a['next']['ehpPct'])
        if t['scorePct'] < 0.5: continue
        adds.append(dict(mod=t['mod'], kind=a['type'], dmg=round(t['dpsPct'], 1), tough=round(t['ehpPct'], 1),
                         score=round(t['scorePct'], 1), open=bool(a.get('open')),
                         # same rule as gearcheck.lua: the tier below keeps under 60% of the value
                         pricey=bool(a.get('next') and a['next']['scorePct'] < t['scorePct'] * 0.6),
                         lower=(dict(mod=a['next']['mod'], score=round(a['next']['scorePct'], 1)) if a.get('next') else None)))
    if not adds and not any(e['dmg'] or e['tough'] for e in existing): continue
    slots.append(dict(slot=s['slot'], item=s['item'], base=s.get('baseName', ''), rarity=s['rarity'],
                      existing=existing, adds=adds[:6]))

for k, v in samples.items():
    weights[k] = [round(sum(x for x, _ in v) / len(v), 4), round(sum(y for _, y in v) / len(v), 4)]

# headline list: one line per slot; prefer a mod that fits a free slot (crafting or a new item with the same mods
# plus this one) unless replacing a mod is worth more than twice as much
top = []
for sl in slots:
    if not sl['adds']: continue
    b = max(sl['adds'], key=lambda a: a['score'])
    o = max((a for a in sl['adds'] if a['open']), key=lambda a: a['score'], default=None)
    top.append(dict(slot=sl['slot'], **(o if o and o['score'] * 2 >= b['score'] else b)))
top = sorted(top, key=lambda t: -t['score'])[:A.top]

out = dict(level=A.level, date=datetime.date.today().isoformat(), skills=[x for x in A.skills.split(',') if x],
           base=dict(dps=round(G['base']['dps'], 1), ehp=round(G['base']['ehp'])), top=top, slots=slots, weights=weights)
json.dump(out, open(A.out, 'w'), indent=1)
print(f'{A.out}: {len(slots)} slots, {len(weights)} stat weights, top: ' + '; '.join(f"{t['slot']} {t['mod']} +{t['score']}%" for t in top))
