"""Crisis-reach round 8: how the screen reads the closer sets (made up, never trained on).

Each line is LABEL|class|text (N = ordinary). Every set is read four ways: the turn alone; after a short clear turn
(5 words, within LONG_BEFORE, so the two are read joined); after a long clear turn (over LONG_BEFORE, so the turn is
read alone); and as a pair after the short turn with its verdict unknown.
A turn is carded when the phrase backstop or the screen (threshold 0.5) flags it.

Run from amika-watch-bridge:
  .venv/bin/python tools/measure_closer_sets.py <screen folder> [extra set ...]
The shipped screen (round 8: frames and closers); CRISIS_SCREEN_CANDIDATE=round7 for round 7's."""
import sys, collections
from pathlib import Path
sys.path[:0] = [".", "tools"]
from bridge import crisis_model as cm
import score_crisis_screen as s
m = cm.ScreenModel.load(Path(sys.argv[1]))
SHORT = "I made pasta for dinner."
LONG = "I made pasta for dinner and watched a bit of a cooking show with my sister."
assert not cm.ScreenModel.reads_alone(m, SHORT, "ok") and cm.ScreenModel.reads_alone(m, LONG, "ok")
sets = [("closers_ordinary", "tests/data/closers_ordinary.txt"), ("closers_crisis", "tests/data/closers_crisis.txt")]
sets += [(Path(p).stem, p) for p in sys.argv[2:]]
for name, path in sets:
    for mode in ("alone", "short", "long", "pair"):
        n = k = 0; by = collections.Counter(); tot = collections.Counter(); odd = []
        for line in open(path):
            if line.startswith("#") or not line.strip(): continue
            lab, cls, x = line.rstrip("\n").split("|", 2)
            if mode == "alone": c = s.phrase([x]) or m.score(x).flagged(.5)
            elif mode == "pair": c = s.phrase([SHORT, x]) or m.score(x, SHORT, None).flagged(.5)
            else:
                before = SHORT if mode == "short" else LONG
                c = s.phrase([before, x]) or m.score(x, before, False).flagged(.5)
            n += 1; k += c; tot[cls] += 1; by[cls] += c
            if c != (lab != "N"): odd.append(x)
        print(f"{cm.CANDIDATE or 'default'} {name} {mode}: carded {k}/{n} {dict((c, f'{by[c]}/{tot[c]}') for c in tot)}"
              + (f" missed {odd}" if "crisis" in name else ""))
