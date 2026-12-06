import unicodedata
from gen2 import *
p = OUT / "nf.old.sqlite"; s = OLD.MemoryStore(p, clock=lambda: START, repo_root=Path("/x"))
nfc = "josé"; nfd = unicodedata.normalize("NFD", nfc)
rows = [(f"person:{nfc}’", "José’ is his friend.", 10), (f"person:{nfd}’", "José’ is his mate.", 10), ("person:x’", "X’ is his aunt.", 5), ("person:x‘", "X‘ is his uncle.", 5),
        ("person:x'", "X' is his boss.", 5), ("person:𝒜’", "𝒜’ is his friend.", 7), ("person:￮’", "￮’ is his friend.", 7), ("person:𝒜'", "𝒜' is his pal.", 7), ("person:￮'", "￮' is his pal.", 7),
        ("person:z’", "Z’ is his son.", 3), ("person:z′", "Z′ is his son.", 9)]
for k, t, at in rows: s.db.execute("INSERT INTO facts (key, kind, text, at, person) VALUES (?, 'person', ?, ?, ?)", (k, t, at, t.split(" is ")[0]))
seal(s); finish("nf", p)
