"""score.py A.json B.json [C.json]: the week's know/stale checks against what she was GIVEN (her recall block), per run."""
import json, re, sys
runs=[json.load(open(p)) for p in sys.argv[1:]]
def sc(run):
    rows=[]
    for t in run['turns']:
        c=t.get('checks') or {}
        if t.get('path') not in (None,'her') or t.get('skipped'): continue
        r=(t.get('recall') or '').lower()
        for w in c.get('know',[]): rows.append((t['date'][-2:],t['at'],t['say'],'know',w,bool(re.search(w.lower(), r))))
        for w in c.get('stale',[]): rows.append((t['date'][-2:],t['at'],t['say'],'stale',w,not re.search(w.lower(), r)))
    return rows
R=[sc(r) for r in runs]
for i,rows in enumerate(R):
    k=[x for x in rows if x[3]=='know']; s=[x for x in rows if x[3]=='stale']
    print(sys.argv[1+i],'know given',sum(x[5] for x in k),'/',len(k),'; stale kept out',sum(x[5] for x in s),'/',len(s))
for xs in zip(*R):
    x=xs[0]; print(('= ' if len({y[5] for y in xs})==1 else '! '), x[0],x[1],x[2][:60],'|',x[3],repr(x[4]),'|',' '.join('ok' if y[5] else 'NO' for y in xs))
