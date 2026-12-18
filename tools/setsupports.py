#!/usr/bin/env python3
"""setsupports.py: replace one skill's supports in a PoB XML (e.g. to apply a stagesupports.lua best set).
    python3 tools/setsupports.py IN.xml OUT.xml --skill Cyclone --supports "Rage I,Heft,..."
Supports are written at level 1 (PoE2 supports have no levels); unknown names stop the script."""
import argparse, re, sys
from xml.sax.saxutils import escape
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from stagebuild import load_gems

ap = argparse.ArgumentParser()
ap.add_argument('inp'); ap.add_argument('out'); ap.add_argument('--skill', required=True); ap.add_argument('--supports', required=True)
a = ap.parse_args()
x = open(a.inp).read()
gems = load_gems()
def gem(name):
    g = gems.get(name) or sys.exit(f'unknown gem {name!r}')
    return ('<Gem count="1" enableGlobal1="true" enableGlobal2="true" enabled="true" gemId="%s" level="1" nameSpec="%s" '
            'quality="0" skillId="%s" variantId="%s"/>' % (g['id'], escape(name, {'"': '&quot;'}), g['skillId'], g['variantId'] or ''))
done = False
def sub(m):
    global done
    body = m.group(2)
    first = re.search(r'<Gem [^>]*nameSpec="([^"]+)"', body)
    if done or not first or first.group(1) != a.skill:
        return m.group(0)
    done = True
    active = re.search(r'\s*<Gem [^>]*/>', body).group(0)
    return m.group(1) + active + ''.join('\n\t\t\t\t' + gem(n.strip()) for n in a.supports.split(',')) + '\n\t\t\t' + m.group(3)
x = re.sub(r'(<Skill [^>]*>)(.*?)(</Skill>)', sub, x, flags=re.S)
if not done: sys.exit(f'no skill group starting with {a.skill}')
open(a.out, 'w').write(x)
print(f'wrote {a.out}')
