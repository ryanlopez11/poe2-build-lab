#!/usr/bin/env python3
"""Checks the Build Book's browser engine with the pack the site ships (native build, same Lua and C as the wasm one):
 1. the pack is current with lua/, configs/ and engine/src;
 2. every PoB number equals the lab's (LuaJIT) for two builds with different scoring models;
 3. trying a change gives the same numbers as keeping it, undo restores everything, and an exported code reloads the same.
python3 tests/engine/run.py (run.sh builds the engine first)
"""
import gzip, json, os, re, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SITE = os.path.join(ROOT, 'buildbook/site/engine')
NATIVE = os.path.join(ROOT, 'engine/build/engine-native')
BUILDS = [('flame-breath-oracle', 'Flame Breath'), ('flameblast-gemling', 'Flameblast')]
ONLY_KEPT = ('gems', 'slots', 'canUndo', 'questList')  # not in a tried snapshot, or different by design
fails = []


def check(ok, text):
    if not ok:
        fails.append(text)
        print('FAIL:', text)


def read(path):
    return open(os.path.join(ROOT, path), encoding='utf-8').read()


class Engine:
    def __init__(self, top):
        self.p = subprocess.Popen([NATIVE, '../lab/prelude.lua'], cwd=os.path.join(top, 'src'), text=True,
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)

    def ask(self, cmd, **q):
        self.p.stdin.write(json.dumps({'cmd': cmd, **q}) + '\n')
        self.p.stdin.flush()
        a = json.loads(self.p.stdout.readline())
        if not a['ok']:
            raise RuntimeError(f"{cmd}: {a['error']} {a.get('trace') or ''}")
        return a['r']


def flat(x, pre=''):
    if isinstance(x, (dict, list)):
        items = x.items() if isinstance(x, dict) else enumerate(x)
        return {k: v for i, y in items for k, v in flat(y, f'{pre}.{i}').items()}
    return {pre: x}


def same(x, y):
    try:
        return abs(float(x) - float(y)) <= 1e-6 * max(1, abs(float(x)))
    except (TypeError, ValueError):
        return x == y


def diff(a, b, skip=()):
    A, B = flat(a), flat(b)
    return [(k, A.get(k), B.get(k)) for k in sorted(A.keys() | B.keys()) if k.split('.')[1] not in skip and not same(A.get(k), B.get(k))]


def lab_numbers(build, tmp):
    out = os.path.join(tmp, build + '.json')
    d = f'builds/{build}'
    subprocess.run(['bin/lab', 'tests/engine/parity.lua', f'--build={d}/optimized-pob-code.txt', f'--profile={d}/profile.json',
                    f'--out={out}'], cwd=ROOT, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return json.load(open(out))


def parity(build, skill, top, tmp):
    e = Engine(top)
    with ThreadPoolExecutor() as ex:
        ref = ex.submit(lab_numbers, build, tmp)
        s = e.ask('load', code=read(f'builds/{build}/optimized-pob-code.txt'),
                  contexts=[{'name': 'boss', 'profile': json.loads(read(f'builds/{build}/profile.json'))}])
        mine = e.ask('lua', lua=read('tests/engine/parity.lua'))
        ref = ref.result()
    d = diff(ref['numbers'], mine)
    check(not d, f'{build}: {len(d)} of {len(ref["numbers"])} numbers differ from the lab, e.g. {d[:4]}')
    if d:
        return
    boss = s['contexts']['boss']
    check(same(ref['skills'][skill], boss['mainDps']) and same(ref['ehp'], boss['ehp']) and same(ref['uptime'], boss['uptime']),
          f"{build}: snapshot {boss['mainDps']}, {boss['ehp']} vs lab {ref['skills'][skill]}, {ref['ehp']}")
    print(f"{build}: {len(ref['numbers'])} numbers equal to the lab's, {skill} {boss['mainDps']:.0f}")


RING = ('Item Class: Rings\nRarity: Rare\nTest Coil\nRuby Ring\n--------\nItem Level: 80\n--------\n+30% to Fire Resistance (implicit)\n'
        '--------\n+100 to maximum Life\n+30% to Cold Resistance\n')
WEAPON = ('Item Class: Talismans\nRarity: Rare\nOld Claw\nVicious Talisman\n--------\nItem Level: 80\n--------\n'
          '80% increased Physical Damage\nAdds 20 to 40 Fire Damage\n+20 to Strength\n')


def changes(top):
    """On a real character's code, with the damage fight and an ordinary map boss side by side."""
    e = Engine(top)
    p = json.loads(read('builds/flame-breath-oracle/profile.json'))
    m = json.loads(json.dumps(p))
    m['config'].update(enemyIsBoss={'value': 'Boss', 'why': 'test'}, enemyLevel={'value': 80, 'why': 'test'})
    ctx = [{'name': 'boss', 'profile': {**p, 'show': ['Rend']}}, {'name': 'maps', 'profile': m}]
    base = e.ask('load', xml=read('builds/grisst/lvl66/grisst.xml'), contexts=ctx)
    nodes = [n for n in e.ask('nodes') if n['type'] != 'Socket' and not n.get('locked')]
    near = sorted((n for n in nodes if not n['taken'] and n['cost'] <= 2), key=lambda n: n['id'])
    mine = sorted((n for n in nodes if n['taken'] and n['type'] == 'Notable' and not n.get('ascendancy')), key=lambda n: n['id'])
    leaves = sorted(n['id'] for n in nodes if n['taken'] and not n.get('alsoLost') and not n.get('ascendancy'))[:4]
    rend = next(g for g in base['gems'] if g['name'] == 'Rend')
    sup = next(g for g in base['gems'] if g['support'] and g['group'] == rend['group'])
    where = e.ask('slotsFor', item=RING)
    check([x['slot'] for x in where['slots']] == ['Ring 1', 'Ring 2'], f'ring fits {where}')
    tests = {
        'ring': [{'item': RING, 'slot': 'Ring 1'}], 'weapon': [{'item': WEAPON, 'slot': 'Weapon 1'}], 'no belt': [{'item': None, 'slot': 'Belt'}],
        'gem level': [{'gem': [rend['group'], rend['index']], 'level': rend['level'] - 1}], 'support': [{'gem': [sup['group'], sup['index']], 'name': 'Rage I'}],
        'take': [{'take': [near[5]['id'], near[-1]['id']]}], 'refund': [{'refund': [mine[2]['id']]}], 'level': [{'level': base['level'] + 1}],
        'together': [{'item': RING, 'slot': 'Ring 2'}, {'refund': [mine[3]['id']]}, {'take': [near[9]['id']]}, {'level': base['level'] + 1}],
    }
    for name, ch in tests.items():
        t = e.ask('tryChange', changes=ch)
        if 'after' not in t:
            check(False, f"{name}: {t['invalid']}")
            continue
        check(bool(diff(base, t['after'], ONLY_KEPT)), f'{name}: changed nothing')
        d = diff(t['after'], e.ask('apply', changes=ch), ONLY_KEPT)
        check(not d, f'{name}: trying and keeping disagree: {d[:4]}')
        d = diff(base, e.ask('undo'))
        check(not d, f'{name}: undo left {d[:4]}')
    for ids, refund in (([near[5]['id'], near[-1]['id']], False), (leaves, True)):  # the quick ranking of single passives
        for m in e.ask('measure', ids=ids, refund=refund):
            t = e.ask('tryChange', changes=[{'refund' if refund else 'take': [m['id']]}])['after']['contexts']
            for c in ('boss', 'maps'):
                check(same(m[c]['dps'], t[c]['mainDps']) and same(m[c]['ehp'], t[c]['ehp']),
                      f"passive {m['id']} measured {m[c]} but tried {t[c]['mainDps']}, {t[c]['ehp']}")
                # measure keeps the current fight, tryChange plays it again: one passive may only shift it a little
                check(abs(m[c]['uptime'] - t[c]['uptime']) <= 0.03, f"passive {m['id']} uptime {m[c]['uptime']} but tried {t[c]['uptime']}")
    q = e.ask('setQuests', quests={'The Flame Core': False})  # +10% to Fire Resistance
    check(base['contexts']['maps']['types']['Fire']['resTotal'] - q['contexts']['maps']['types']['Fire']['resTotal'] == 10, 'unticking a quest reward did not remove it')
    d = diff(base, e.ask('setQuests', quests={}))
    check(not d, f'ticking it again: {d[:4]}')
    bad = e.ask('tryChange', changes=[{'item': RING, 'slot': 'Belt'}])
    check('invalid' in bad and not diff(base, e.ask('snapshot')), f'ring in the belt slot: {bad.get("invalid")}')
    d = diff(e.ask('apply', changes=tests['together']), e.ask('load', code=e.ask('exportCode'), contexts=ctx), ('canUndo',))
    check(not d, f'exported code reloads differently: {d[:4]}')
    # a friend's level 58 crossbow character: other class, item types and PoB code paths (hashing) than the druid's
    f = Engine(top).ask('load', code=read('builds/friend-gemling/pob-code.txt'), contexts=[{'name': 'boss', 'profile': json.loads(read('builds/flameblast-gemling/profile.json'))}])
    check(f['contexts']['boss']['mainDps'] > 0, 'friend-gemling has no damage')
    print(f'{len(tests)} changes: tried = kept, undo restores, exported code reloads the same')


def channel(top):
    """Flameblast's channel time follows gear, and the lab re-reads it: the answer must not depend on what was tried before."""
    g = Engine(top)
    base = g.ask('load', code=read('builds/flameblast-gemling/optimized-pob-code.txt'), contexts=[{'name': 'boss', 'profile': json.loads(read('builds/flameblast-gemling/profile.json'))}])
    for slot in ('Gloves', 'Weapon 1', 'Ring 1'):
        ch = [{'item': None, 'slot': slot}]
        first, again = (g.ask('tryChange', changes=ch)['after'] for _ in range(2))
        kept = g.ask('apply', changes=ch)
        check(not diff(first, again, ONLY_KEPT) and not diff(first, kept, ONLY_KEPT) and not diff(base, g.ask('undo')),
              f'Gemling without {slot}: {[x["contexts"]["boss"]["mainDps"] for x in (first, again, kept)]}')
    print('Gemling swaps: same answer every time')


def main():
    tmp = tempfile.mkdtemp()
    try:
        raw = gzip.decompress(open(os.path.join(SITE, 'pob.pack'), 'rb').read())
        n = struct.unpack('<I', raw[:4])[0]
        at, top = 4 + n, os.path.join(tmp, 'pob')
        for name, size in json.loads(raw[4:at]):
            f = os.path.join(top, name)
            os.makedirs(os.path.dirname(f), exist_ok=True)
            open(f, 'wb').write(raw[at:at + size])
            at += size
        for d, names in (('lua', ['lab.lua', 'fight.lua']), ('engine/src', ['prelude.lua', 'api.lua']), ('configs', ['standard.json'])):
            for f in names:
                there = os.path.join(top, 'lab', 'configs' if d == 'configs' else '', f)
                check(open(there, encoding='utf-8').read() == read(f'{d}/{f}'), f'{d}/{f} changed since the pack was made: run engine/build.sh and commit buildbook/site/engine')
        pinned = re.search(r'POB_VERSION=(\S+)', read('versions.lock')).group(1)
        check(json.load(open(os.path.join(SITE, 'pack.json')))['pob'] == pinned, f'the pack is not Path of Building {pinned}')
        with ThreadPoolExecutor() as ex:
            jobs = [ex.submit(parity, b, s, top, tmp) for b, s in BUILDS] + [ex.submit(f, top) for f in (changes, channel)]
            for j in jobs:
                j.result()
    finally:
        shutil.rmtree(tmp)
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
