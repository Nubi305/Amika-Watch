"""ask-right step 4: score a file of fresh made-up lines (fresh_dev.jsonl, fresh_heldout.jsonl) on the Swift route.

    python evals/ask_right/fresh_score.py fresh_dev [v]

The lines were written by a writer that saw neither the rules nor the forms (README, step 4); a quarter was held out
and scored once, at the end. Needs swift on PATH; writes out/<name>.txt and reads the route's answers beside it.
"""
import json,sys,subprocess,os
HERE=os.path.dirname(os.path.abspath(__file__))+'/'
S=HERE+'out/'
os.makedirs(S,exist_ok=True)
name=sys.argv[1]; verbose=len(sys.argv)>2
rows=[json.loads(l) for l in open(HERE+name+'.jsonl')]
with open(S+name+'.txt','w') as f:
    for r in rows:
        f.write(r['say'].replace('\n',' ')+(' || yes' if r['intent']=='calendarAdd' else '')+'\n')
# FRESH_ROUTES=<dir>: score routes already made there (<name>.txt.json, e.g. from a checkout of the shipped code)
# instead of running this checkout. FRESH_VERDICTS=<file>: also write each line's verdict by id, to compare two runs.
routes=os.environ.get('FRESH_ROUTES')
if not routes:
    env=dict(os.environ,ASK_RIGHT_LINES=S+name+'.txt')
    out=subprocess.run(['swift','test','--filter','FreshLinesBenchTests'],env=env,capture_output=True,text=True,cwd=HERE+'../../AmikaCore')
    assert 'passed' in out.stdout, out.stdout[-2000:]+out.stderr[-2000:]
got=json.load(open((routes.rstrip('/')+'/' if routes else S)+name+'.txt.json'))
verdicts={}
def norm(v): return ' '.join(str(v).lower().replace("'",'').replace(',',' ').split())
tot={'right':0,'wrong':0,'miss':0,'talk_ok':0,'talk_taken':0}; fam={}
for r,g in zip(rows,got):
    t=g['turns']; first=t[0]; last=t[-1]
    det={}
    for x in t:
        for d in x['details']: det.update(d)
    acted=any(x['actions'] for x in t) or first['path']=='hands'
    if r['intent']=='-':
        k='talk_taken' if first['path']=='hands' else 'talk_ok'
    elif first['path']!='hands': k='miss'
    else:
        ok=first['intent']==r['intent'] or (r['intent'] in('alarm','timer') and first['intent'] in('alarm','timer') and first['intent']==r['intent'])
        why=[]
        if not ok: why.append('intent '+first['intent'])
        for key,v in r['want'].items():
            have=det.get(key)
            if key=='list': have=(have or '').replace('to-do','todo'); 
            if have is None or (have=='' and key=='list'):
                if r['intent'] in('listRead','listRemove','listClear') and key=='list':
                    if norm(v).replace('grocery','groceries').replace('todo','to-do') in norm(last['line']).replace('grocery','groceries') : continue
                why.append(f'{key}: none'); continue
            a,b=norm(have),norm(v)
            if key=='kind' and a=='umbrella': a='rain'
            if key=='title': a=a.removeprefix('the '); b=b.removeprefix('the ')
            if key=='mood': a=a.replace('-',''); b=b.replace('-','')  # lo-fi is lofi
            if key=='items': a,b=set(a.replace('|',' | ').split(' | ')),set(b.replace('|',' | ').split(' | '))
            if key=='list': a=a.replace('groceries','grocery'); b=b.replace('groceries','grocery')
            if a!=b: why.append(f'{key}: {have!r} != {v!r}')
        asked=not any(x['actions'] for x in t)
        k='right' if not why else ('asked' if asked and ok else 'wrong')
        tot.setdefault('asked',0)
        if verbose and k!='right': print(k.upper(),r['fam'],'|',r['say'],'|',why,'|',last['line'][:70])
    if verbose and k in('miss','talk_taken'): print(k.upper(),r['fam'],'|',r['say'],'|',first['intent'],first['line'][:60])
    verdicts[r['id']]=k
    tot[k]=tot.get(k,0)+1; fam.setdefault(r['fam'],{}); fam[r['fam']][k]=fam[r['fam']].get(k,0)+1
asks=sum(1 for r in rows if r['intent']!='-')
print(name,tot,'asks',asks)
for f,v in fam.items(): print('  ',f,v)
if os.environ.get('FRESH_VERDICTS'): json.dump(verdicts,open(os.environ['FRESH_VERDICTS'],'w'))
