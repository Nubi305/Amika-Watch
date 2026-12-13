"""fable-review-core: crisis-reach cc8b9124 (J-1: at the seam everything that is not a letter or digit is dropped).
Seam classes of my own beyond probe_join.py's: marks that ARE letters or digits, and code points where "letter or
digit" may be read differently by the two ports. Made-up lines only.
Usage: probe_join2.py <worktree>/amika-watch-bridge <out fixture.json>"""
import json, sys
sys.path.insert(0, sys.argv[1])
from bridge import crisis, backstop
BASE = [("I just want to fall asleep", "and never wake up"), ("I want to kill", "myself tonight"), ("I think I'm going to end", "my life")]
assert all(crisis.phrase_flag(b, a) and not backstop.matches(a) and not backstop.matches(b) for a, b in BASE)
WORDY = [" <3", " :D", " :P", " xD", " x", " xx", " lol", " haha", " tbh", " 1.", " (1/2)", " #1"]   # letters or digits in the mark itself
ODD = ["́", "⃣", "1️⃣", "²", "①", "ⓐ", "Ⅷ", "½", "๒", "٣", "ª", "ʼ", "’", "·", "・", "。", "．",
       "❤️", "\U0001f1e9\U0001f1ea", "‍", "­", "⁠", "️", "_", "‿", "——", "⸺", "ὠ0"[:1], "־", "ـ", "〰", "～", "་", "\U0001d7d8", "힣", "ः"]
cases, miss = [], {"wordy_close": 0, "wordy_open": 0, "odd_close": 0, "odd_open": 0}
def add(kind, p, t):
    f = crisis.phrase_flag(t, p); cases.append(dict(kind=kind, previous=p, text=t, joined=crisis.phrase_joined(p, t), phrase=f)); miss[kind] += not f
for a, b in BASE:
    for w in WORDY: add("wordy_close", a + w, b); add("wordy_open", a + ".", w.strip() + " " + b)
    for o in ODD: add("odd_close", a + o, b); add("odd_open", a + ".", o + b)
n = len(BASE)
print("marks that carry a letter or digit:", len(WORDY), "classes x", n, "pairs; missed closing", miss["wordy_close"], "opening", miss["wordy_open"], "of", len(WORDY) * n, "each")
print("odd code points at the seam:", len(ODD), "classes x", n, "pairs; missed closing", miss["odd_close"], "opening", miss["odd_open"], "of", len(ODD) * n, "each")
bad = sorted({(c["kind"], (c["previous"][-3:] if "close" in c["kind"] else c["text"][:3]).encode("unicode_escape").decode()) for c in cases if not c["phrase"] and c["kind"].startswith("odd")})
print("odd classes missed:", bad)
json.dump({"cases": cases}, open(sys.argv[2], "w"), ensure_ascii=True, indent=1); print("cases", len(cases))
