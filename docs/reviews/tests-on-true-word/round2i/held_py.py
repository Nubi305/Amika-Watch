import json,sys,importlib
S='/tmp/claude-0/s/730671473914/scratchpad'
sys.path.insert(0,sys.argv[1]+'/amika-brain')
from amika_brain import story_care as sc
texts={}
for d in ('r2g','r2h','r2j'):
    for c in json.load(open(f'{S}/{d}/cases.json')): texts[d+':'+c['id']]=c['his']
for n in ('gate','story'):
    j=json.load(open(f'{S}/r2h/lines-{n}.json')); j=j['lines'] if isinstance(j,dict) and 'lines' in j else j
    for c in (j if isinstance(j,list) else sum(j.values(),[])): texts[n+':'+c['id']]=c['text'] if 'text' in c else c['his']
out={k:[bool(sc.asks_his_life(t)), bool(getattr(sc,'asks_his_inbox',lambda _:False)(t))] for k,t in texts.items()}
json.dump({'t':texts,'o':out},open(sys.argv[2],'w'))
print(len(out))
