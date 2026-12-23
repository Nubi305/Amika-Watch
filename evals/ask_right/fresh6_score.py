"""ask-right step 5, second part: score fresh6_dev.jsonl or fresh6_heldout.jsonl on the Swift route.

    python3 evals/ask_right/fresh6_score.py fresh6_dev [v]

Lines by a writer that saw no file of this repo, of the kinds the lead's messages of 2026-12-23 17:50 and 18:00 named:
a bare hour (asked about when its nearest reading is in the night), two timers in one turn, a follow-on add, an errand
with no time, and look-alike talk. Each line carries the clock it is said at (a Tuesday). A quarter per family was
held out by a seeded shuffle (split below) and is scored once. FRESH_ROUTES / FRESH_VERDICTS as fresh_score.py.

    python3 evals/ask_right/fresh6_score.py split <all.jsonl>     (writes the two files; prints counts only)
"""
import json, os, random, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)) + '/'
OUT = HERE + 'out/'


def split(path):
    rows = [json.loads(l) for l in open(path) if l.strip()]
    fams = {}
    for r in rows:
        fams.setdefault(r['fam'], []).append(r)
    rng = random.Random(20261223)
    dev, held = [], []
    for fam in sorted(fams):
        xs = fams[fam][:]
        rng.shuffle(xs)
        n = max(1, round(len(xs) / 4))
        held += xs[:n]
        dev += xs[n:]
    for name, part in (('fresh6_dev', dev), ('fresh6_heldout', held)):
        with open(HERE + name + '.jsonl', 'w') as f:
            for i, r in enumerate(part):
                f.write(json.dumps(dict(r, id=f"{name[7:]}6-{i:03d}")) + '\n')
    print('dev', len(dev), 'heldout', len(held), {f: len(v) for f, v in sorted(fams.items())})


def verdict(r, t):
    first, last = t[0], t[-1]
    if r['intent'] == '-':
        return ('talk_taken' if first['path'] == 'hands' else 'talk_ok'), ''
    if first['path'] != 'hands':
        return 'miss', first['line'][:60]
    acts = [a for x in t for a in x['actions']]
    if r['expect'] == 'ask':
        if acts:
            return 'wrong', 'acted: ' + last['line'][:60]
        return ('right' if '?' in first['line'] else 'miss'), first['line'][:60]
    if not acts:
        return 'asked', last['line'][:60]
    det = [d for x in t for d in x['details']]
    want, why = r.get('want', {}), []
    if 'hour' in want:
        hours = [int(d['at'][11:13]) for d in det if d.get('at')]
        booked = [a for a in acts if a.startswith('book')]
        if not hours or hours[-1] != want['hour'] or len(booked) - sum(a.startswith('cancel') for a in acts) > 1:
            why.append(f"hour {hours} != {want['hour']}")
    if 'count' in want:
        secs = [int(float(d['secs'])) for d in det if d.get('secs')]
        if len(secs) != want['count'] or sorted(secs) != sorted(want['secs']):
            why.append(f"secs {secs} != {want['secs']}")
    if 'item' in want and not t[-1]['actions']:
        return 'miss', 'the follow-on turn was left as talk'
    if 'item' in want:
        items = ' | '.join(str(d.get('items', '')) for d in t[-1]['details']).lower()
        if items.strip() != want['item'].lower().strip():
            why.append(f"items {items!r} != {want['item']!r}")
    if first['intent'] != r['intent'] and not why and r['intent'] not in ('reminder',):
        why.append('intent ' + first['intent'])
    return ('wrong' if why else 'right'), '; '.join(why) + ' | ' + last['line'][:60]


if __name__ == '__main__':
    if sys.argv[1] == 'split':
        split(sys.argv[2]); sys.exit(0)
    name = sys.argv[1]; verbose = len(sys.argv) > 2
    os.makedirs(OUT, exist_ok=True)
    rows = [json.loads(l) for l in open(HERE + name + '.jsonl')]
    with open(OUT + name + '.txt', 'w') as f:
        for r in rows:
            f.write('@' + r['clock'] + ' ' + r['say'].replace('\n', ' ') + '\n')
    routes = os.environ.get('FRESH_ROUTES')
    if not routes:
        out = subprocess.run(['swift', 'test', '--filter', 'FreshLinesBenchTests'], env=dict(os.environ, ASK_RIGHT_LINES=OUT + name + '.txt'),
                             capture_output=True, text=True, cwd=HERE + '../../AmikaCore')
        assert 'passed' in out.stdout, out.stdout[-2000:] + out.stderr[-2000:]
    got = json.load(open((routes.rstrip('/') + '/' if routes else OUT) + name + '.txt.json'))
    tot, fam, verdicts = {}, {}, {}
    for r, g in zip(rows, got):
        k, why = verdict(r, g['turns'])
        verdicts[r['id']] = k
        tot[k] = tot.get(k, 0) + 1
        fam.setdefault(r['fam'], {}); fam[r['fam']][k] = fam[r['fam']].get(k, 0) + 1
        if verbose and k not in ('right', 'talk_ok'):
            print(k.upper(), r['fam'], '|', r['clock'], r['say'], '|', why)
    print(name, tot, 'asks', sum(r['intent'] != '-' for r in rows))
    for f, v in sorted(fam.items()):
        print('  ', f, v)
    if os.environ.get('FRESH_VERDICTS'):
        json.dump(verdicts, open(os.environ['FRESH_VERDICTS'], 'w'))
