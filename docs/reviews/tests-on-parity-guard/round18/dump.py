from run import *
import re
src = open("probe.py").read() + open("probe2.py").read()
import probe  # noqa
import probe2  # noqa
lines = S.TALK + [l for _, l, _ in S.NAMES] + S.CAPS + probe.rep + probe2.ls
learn = S.NOFRAME + S.FRAMED + S.OTHERS + S.ECHO
json.dump({"name": [[l, *name(M, l)] for l in lines], "learn": [[a, b, learned(a, b)] for a, b in learn]}, open("both.json", "w"), ensure_ascii=False)
print(len(lines), len(learn))
