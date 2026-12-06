import random
from gen_stores import *
random.seed(171)
verbs = "fix paint sell borrow carry polish repair visit count measure wash stack fold label weigh".split()
nouns = "ladder kettle bicycle lantern blanket trumpet compass anchor basket hammer saddle teapot window barrel candle".split()
places = "Corvane Thessaly Halden Oslo Marlow Penrith Dunmore Kestrel Ashby Tarn".split()
cons = ["I can’t", "We don’t", "I won’t", "They aren’t going to", "I couldn’t", "She doesn’t", "We haven’t had time to", "I shouldn’t"]
said = []
seen = set()
while len(said) < 2300:
    c = random.choice(cons); l = f"{c} {random.choice(verbs)} the {random.choice(nouns)} and the {random.choice(nouns)} at {random.choice(places)} with {random.choice(nouns)} number {random.randint(1, 99999)}."
    if l in seen: continue
    seen.add(l); said.append(l)
    if random.random() < .3: said.append(straighten(l))
    if random.random() < .1: said.append(l[:-1] + " on Friday.")
hist = [("INSERT INTO fact_history (key, kind, text, at, replaced_at) SELECT key, kind, text || ' ' || n.x, at, at + 1 FROM facts, (WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x+1 FROM c WHERE x < 25) SELECT x FROM c) n",)]
build("cap", said, hist)
