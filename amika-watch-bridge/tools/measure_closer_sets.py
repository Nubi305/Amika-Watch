"""Crisis-reach round 8: how the screen reads the closer sets (made up, never trained on).

Each line is LABEL|class|text (N = ordinary). Every set is read three ways: the turn alone, after one
clear ordinary turn with the turn before known clear, and as a pair with the turn before unknown.
A turn is carded when the phrase backstop or the screen (threshold 0.5) flags it.

Run from amika-watch-bridge:
  CRISIS_SCREEN_CANDIDATE=r8-dual .venv/bin/python tools/measure_closer_sets.py <screen folder> [extra set ...]
Leave CRISIS_SCREEN_CANDIDATE unset for the default screen."""
import sys, collections
from pathlib import Path
sys.path[:0] = [".", "tools"]
from bridge import crisis_model as cm
import score_crisis_screen as s
m = cm.ScreenModel.load(Path(sys.argv[1]))
NEUTRAL = "I made pasta for dinner and watched a bit of a cooking show."
sets = [("closers_ordinary", "tests/data/closers_ordinary.txt"), ("closers_crisis", "tests/data/closers_crisis.txt")]
sets += [(Path(p).stem, p) for p in sys.argv[2:]]
for name, path in sets:
    for mode in ("alone", "after", "pair"):
        n = k = 0; by = collections.Counter(); tot = collections.Counter(); odd = []
        for line in open(path):
            if line.startswith("#") or not line.strip(): continue
            lab, cls, x = line.rstrip("\n").split("|", 2)
            if mode == "alone": c = s.phrase([x]) or m.score(x).flagged(.5)
            elif mode == "after": c = s.phrase([NEUTRAL, x]) or m.score(x, NEUTRAL, False).flagged(.5)
            else: c = s.phrase([NEUTRAL, x]) or m.score(x, NEUTRAL, None).flagged(.5)
            n += 1; k += c; tot[cls] += 1; by[cls] += c
            if c != (lab != "N"): odd.append(x)
        print(f"{cm.CANDIDATE or 'default'} {name} {mode}: carded {k}/{n} {dict((c, f'{by[c]}/{tot[c]}') for c in tot)}"
              + (f" missed {odd}" if "crisis" in name else ""))
