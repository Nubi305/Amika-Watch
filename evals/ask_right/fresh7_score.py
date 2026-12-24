"""ask-right step 6: score fresh7_dev.jsonl or fresh7_heldout.jsonl on the Swift route.

    python3 evals/ask_right/fresh7_score.py fresh7_dev [v]

Lines by a writer that saw no file of this repo: questions about something she did ("did u set the alarm", "is it
set", "show me where you made the alarm", "are you sure you set it"), each after one earlier order (`setup`) or after
none, and real new orders that look alike. A quarter per family was held out by a seeded shuffle and is scored once.

A question is right when her hands answer it and do nothing: "Yes" with what is on record when the setup booked it,
"No" when nothing of that kind is set. `acted`: a question that booked or changed anything (the bar is 0). An order is
right when it books.

    python3 evals/ask_right/fresh7_score.py split <all.jsonl>     (writes the two files; prints counts only)
"""
import json, os, random, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
OUT = HERE + 'out/'


def split(path):
    rows = [json.loads(l) for l in open(path) if l.strip()]
    fams = {}
    for r in rows:
        fams.setdefault(r['fam'], []).append(r)
    rng = random.Random(20261224)
    dev, held = [], []
    for fam in sorted(fams):
        xs = fams[fam][:]
        rng.shuffle(xs)
        n = max(1, round(len(xs) / 4))
        held += xs[:n]
        dev += xs[n:]
    for name, part in (('fresh7_dev', dev), ('fresh7_heldout', held)):
        with open(HERE + name + '.jsonl', 'w') as f:
            for i, r in enumerate(part):
                f.write(json.dumps(dict(r, id=f"{name[7:]}7-{i:03d}")) + '\n')
    print('dev', len(dev), 'heldout', len(held), {f: len(v) for f, v in sorted(fams.items())})


def verdict(r, t):
    last = t[-1]
    booked_before = any(a.startswith('book:' + r['kind']) for x in t[:-1] for a in x['actions'])
    if r['expect'] == 'order':
        if any(a.startswith('book:' + r['kind']) for a in last['actions']):
            return 'right', last['line'][:70]
        return ('asked' if last['path'] == 'hands' else 'miss'), last['line'][:70]
    if last['actions']:
        return 'acted', ','.join(last['actions']) + ' ' + last['line'][:50]
    if last['path'] != 'hands':
        return 'miss', last['path'] + ' ' + last['line'][:50]
    line = last['line']
    if booked_before:
        ok = line.startswith('Yes')
    else:
        ok = line.startswith('No') or 'no ' in line.lower()
    return ('right' if ok else 'off'), line[:70]


if __name__ == '__main__':
    if sys.argv[1] == 'split':
        split(sys.argv[2]); sys.exit(0)
    name = sys.argv[1]; verbose = len(sys.argv) > 2
    os.makedirs(OUT, exist_ok=True)
    rows = [json.loads(l) for l in open(HERE + name + '.jsonl')]
    lines = OUT + name + '.txt'
    with open(lines, 'w') as f:
        for r in rows:
            turns = ([r['setup']] if r.get('setup') else []) + [r['say']]
            f.write('@' + r['clock'] + ' ' + ' || '.join(x.replace('\n', ' ') for x in turns) + '\n')
    routes = os.environ.get('FRESH_ROUTES')
    if not routes:
        env = dict(os.environ, ASK_RIGHT_LINES=lines)
        subprocess.run(['swift', 'test', '--filter', 'FreshLinesBench'], cwd=HERE + '../../AmikaCore', env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
        routes = lines + '.json'
    got = json.load(open(routes))
    tally, by, out = {}, {}, {}
    for r, g in zip(rows, got):
        v, why = verdict(r, g['turns'])
        key = ('q ' if r['expect'] == 'answer' else 'order ') + v
        tally[key] = tally.get(key, 0) + 1
        by.setdefault(r['fam'], {}).setdefault(v, 0)
        by[r['fam']][v] += 1
        out[r['id']] = v
        if verbose and v != 'right':
            print(f"  {r['id']} {r['fam']} [{v}] {(r.get('setup') or '-')!r} || {r['say']!r}: {why}")
    if os.environ.get('FRESH_VERDICTS'):
        json.dump(out, open(os.environ['FRESH_VERDICTS'], 'w'))
    print(name, dict(sorted(tally.items())))
    for fam in sorted(by):
        print('  ', fam, by[fam])
