import json,sys,re
import xml.etree.ElementTree as ET
def load(f):
    d=json.load(open(f)); t=d[0]['text'] if isinstance(d,list) else d
    return json.loads(t)['data']['xml']
def inline(el):
    out=''
    for c in el:
        if c.tag=='text':
            s=''.join(c.itertext()) if len(c)==0 else None
            if s is None:
                # child formatting
                sub=c[0]; txt=''.join(sub.itertext()); s=txt
                tags=[]; n=sub
                while True:
                    tags.append(n.tag)
                    if len(n)==0: break
                    n=n[0]
                for tg in reversed(tags):
                    if tg=='bold': s=f'**{s}**'
                    elif tg=='italic': s=f'*{s}*'
                    elif tg=='link': s=f'[{s}]({n.get("href") if n.tag=="link" else sub.get("href")})'
                for tg in tags:
                    pass
                # link may be outer
                if sub.tag=='link': s=f'[{"".join(sub.itertext())}]({sub.get("href")})' if 'bold' not in tags else s
            out+=s
        elif c.tag=='date': out+=c.get('value')
        elif c.tag=='mention': pass
    return out.replace('**** ','').replace('****','')
def para(p): return inline(p).strip()
def block(el,lines,depth=0):
    if el.tag=='paragraph':
        h=el.get('heading'); t=para(el)
        if not t: return
        if h: lines.append('#'*int(h)+' '+t)
        else: lines.append(t)
        lines.append('')
    elif el.tag=='list':
        ordered=el.get('kind')=='ordered'; i=0
        for li in el:
            i+=1; first=True
            for sub in li:
                if sub.tag=='paragraph':
                    pre=('  '*depth)+(f'{i}. ' if ordered else '- ') if first else '  '*(depth+1)
                    lines.append(pre+para(sub)); first=False
                elif sub.tag=='list':
                    sl=[]; block(sub,sl,depth+1); lines.extend([x for x in sl if x])
        lines.append('')
    elif el.tag=='table':
        rows=[]
        for r in el:
            rows.append([' '.join(para(p) for p in c if p.tag=='paragraph').replace('|','/') for c in r])
        n=max(len(r) for r in rows)
        for k,r in enumerate(rows):
            r+=['']*(n-len(r)); lines.append('| '+' | '.join(r)+' |')
            if k==0: lines.append('|'+'---|'*n)
        lines.append('')
def conv(x):
    root=ET.fromstring(x); lines=[]
    for el in root: block(el,lines)
    md='\n'.join(lines)
    md=re.sub(r'\n{3,}','\n\n',md)
    return md
if __name__=='__main__':
    print(conv(load(sys.argv[1])))
