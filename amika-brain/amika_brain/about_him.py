"""A learned fact about someone else in his life, written as his ("He lives in Spokane." of his mum), filed under that
person or dropped: ollama.py `facts` sends each fact through `about_him` after the five are kept. Each step reads only his
words in that exchange (memory-long runs 47564293092 and 47579050144: 9 to 13 such facts a seed, F-phone-35/37).
AmikaCore MemoryLearnAboutHim.swift is the same, character for character; tools/memory_vectors.py records the shared cases
(learn.json). Made-up names only."""
from __future__ import annotations

import re

from .memory import straight

# His relation words: "my sister Nora", "my dog is called Biscuit".
REL1 = frozenset("mum mother dad father sister brother boss friend neighbour neighbor nephew niece son daughter wife husband "
                 "girlfriend boyfriend partner aunt uncle cousin colleague dog cat pet starter baby".split())
REL2 = (("team", "lead"), ("baby", "boy"), ("baby", "girl"))
SELF = frozenset("i i'm i've i'll i'd im ive me my we we're we've weve our us".split())
PRON = frozenset("he he's hes she she's shes it it's they they're theyre".split())
VERBS = frozenset("is was has had says said wants hates loves likes went gave made lives works plays slept flew asked seems "
                  "gardens snores hides".split())
TITLES = ("Mrs.", "Mr.", "Ms.", "Dr.")
STOP = frozenset("the a an and or but to of in on at for with his her he she is was are has have had that this be by from as it "
                 "its about when who which will would their".split())
AUX = frozenset("is are was were has have had does did will would can be being been also really often usually".split())
PREP = frozenset("from at of in with near".split())
KEEPS = ("owns", "has", "had", "keeps", "adopted", "got", "bought", "walks", "feeds")  # his own: "He owns a beagle."
_TOKEN = re.compile(r"[A-Za-z][A-Za-z.'-]*")
_SENTENCE = re.compile(r"(?<!Mrs\.)(?<!Mr\.)(?<!Ms\.)(?<!Dr\.)(?<=[.!?])\s+")
_NAMING = re.compile(r"^(He is named|He is called|His name is)\b(.*)$")
# His sentence saying the same of himself without saying what: "So do I.", "Me too.", "I do as well."
_ECHO = re.compile(r"^(?:(?:so|neither|nor) (?:do|does|did|am|is|was|have|can|will) (?:i|we)\b|(?:me|i|we)(?: do| did| am| have| can)? "
                   r"(?:too|as well|also)\b|same here\b|(?:me|us) neither\b)")


def fold(s: str) -> str:
    return "".join(chr(ord(c) + 32) if "A" <= c <= "Z" else c for c in s)


def _cap(w: str) -> bool:
    return "A" <= w[:1] <= "Z"


def _unpos(w: str) -> str:
    return w[:-2] if w.endswith("'s") else w


def _tokens(s: str) -> list[str]:
    return _TOKEN.findall(s)


def _stem(w: str) -> str:
    w = fold(w).strip(".'")
    for suffix in ("ing", "ed", "es", "s"):
        if len(w) > 4 and w.endswith(suffix):
            return w[:-len(suffix)]
    return w


def _rel_at(t: list[str], i: int) -> tuple[str | None, int]:
    if i + 1 < len(t) and (fold(t[i]), fold(t[i + 1])) in REL2:
        return fold(t[i]) + " " + fold(t[i + 1]), i + 2
    if i < len(t) and fold(_unpos(t[i])) in REL1:
        return fold(_unpos(t[i])), i + 1
    return None, i


def _name_at(t: list[str], i: int) -> tuple[str, int]:
    out = []
    while i < len(t) and _cap(t[i]) and fold(t[i]) not in SELF | PRON:
        out.append(t[i] if t[i] in TITLES else _unpos(t[i]).rstrip("."))
        i += 1
    return " ".join(out), i


def _his_own_name(low: list[str], i: int) -> bool:
    """"called" or "named" right after his own I'm, I am or me: the name is his ("I'm called Tobin by everyone."), not
    someone else's he brings in (round 17)."""
    return i > 0 and (low[i - 1] in ("i'm", "im", "me") or (i > 1 and low[i - 2:i] == ["i", "am"]))


def _sentences(said: str) -> list[str]:
    return [s.strip() for s in _SENTENCE.split(said) if s.strip()]


def _analyse(said: str) -> list[tuple[str, str | None, list[str]]]:
    """Each sentence of his words: (sentence, who it is about as a fact's subject, or None; the names it brings in)."""
    out: list[tuple[str, str | None, list[str]]] = []
    last = None
    for s in _sentences(said):
        t = _tokens(s)
        low = [fold(w) for w in t]
        names: list[str] = []
        label = None
        for i, w in enumerate(low):
            if w in ("called", "named") and i + 1 < len(t) and _cap(t[i + 1]) and not _his_own_name(low, i):
                names.append(_name_at(t, i + 1)[0])
            if w == "my":
                r, j = _rel_at(t, i + 1)
                while r and j < len(t) and low[j] in ("there", "is", "was", "called", "named"):
                    j += 1
                if r and j < len(t) and _cap(t[j]) and low[j] not in SELF | PRON | {"from"}:
                    names.append(_name_at(t, j)[0])
        if low and low[0] == "my":
            r, j = _rel_at(t, 1)
            if r:
                n = _name_at(t, j)[0] if j < len(t) and _cap(t[j]) else ""
                label = "His " + r + (" " + n if n else "")
        elif low and _unpos(low[0]) in ("mum", "dad"):
            label = "His " + _unpos(low[0])
        elif low and low[0] in PRON:
            label = last
        elif t and _cap(t[0]) and low[0] not in SELF:
            n, j = _name_at(t, 0)
            if t[0] in TITLES or t[0].endswith("'s") or (j < len(low) and low[j] in VERBS):
                label = n
                names.insert(0, n)
        if any(w in SELF for k, w in enumerate(low) if not (k == 0 and w == "my" and label)):
            label = None  # "I", "me", "we" in it: what it says may be his own
        out.append((s, label, names))
        last = names[-1] if names else (label or last)
    return out


def _relation_of(said: str, name: str) -> str | None:
    m = re.search(r"\b[Mm]y (team lead|baby boy|[a-z]+)(?: there)?(?: is| was)?(?: called| named)? " + re.escape(name) + r"\b",
                  said)
    return m.group(1) if m and (m.group(1) in REL1 or m.group(1) == "team lead") else None


def _main_of(fact: str) -> tuple[str | None, str | None]:
    t = [fold(w).strip(".'") for w in _tokens(fact)][1:]
    i = 0
    while i < len(t) and t[i] in AUX:
        i += 1
    verb = t[i] if i < len(t) else None
    obj = next((w for w in t[i + 1:] if w not in STOP and len(w) > 2), None)
    return verb, obj


def _predicate(sentence: str) -> set[str]:
    """His sentence's words after its subject, as stems: "My friend Jake from college plays guitar" -> plays guitar ..."""
    t = _tokens(sentence)
    low = [fold(w) for w in t]
    i = 0
    if low and low[0] == "my":
        _r, i = _rel_at(t, 1)
        while i < len(t) and low[i] in ("there", "called", "named"):
            i += 1
        if i < len(t) and _cap(t[i]):
            i = _name_at(t, i)[1]
    elif low and low[0] in PRON:
        i = 1
    elif t and _cap(t[0]):
        i = _name_at(t, 0)[1]
    if i < len(low) and low[i] in PREP:  # "Jake from college": a phrase on the subject, not what he does
        i += 1
        while i < len(low) and low[i] in ("the", "a", "an", "my", "his", "her"):
            i += 1
        i += 1
    return {_stem(w) for w in t[i:]}


def _same(a: str, b: str) -> bool:
    """Two stems of one word: "lik" (likes) and "like", "play" and "plays"."""
    if a == b:
        return True
    short, long_ = sorted((a, b), key=len)
    return len(short) >= 3 and long_.startswith(short) and len(long_) - len(short) <= 2


def _his_own(sentence: str, verb: str | None, obj: str | None) -> bool:
    """A sentence of his with I, me or we in it that says the fact of himself: "I like it too.", "So do I." """
    low = [fold(w).rstrip(".") for w in _tokens(sentence)]  # "So do I." ends in "I."
    if not any(w in SELF for w in low):
        return False
    if _ECHO.match(fold(sentence)):
        return True
    words = {_stem(w) for w in low if w not in STOP and w not in SELF and w not in PRON}
    keys = [_stem(k) for k in (verb, obj) if k and k not in STOP and len(k) > 2]
    return any(_same(k, w) for k in keys for w in sorted(words))


# Where he lives, who he lives with, his spouse: kept only when his own words say it (F-phone-48005; memory-long kept
# "He lives with Nora." of her visit, "He lives in Spokane." of "I'm driving up to Spokane" and "He is helping his wife
# after surgery." of his mum). Folded text; the same patterns in MemoryLearnAboutHim.swift.
_HOME = re.compile(r"^he (?:still |now |currently |also )?(?:lives|is living|resides|has moved|moved|is moving)\b"
                   r"|^his (?:home|house|flat|apartment|hometown|address)\b")
_SPOUSE = re.compile(r"\bhis (?:wife|husband|spouse|fianc)|^he (?:is|got|was|has been) (?:married|engaged)\b")
_HOME_SAID = re.compile(r"\b(?:i|we)(?:'?m| am| are|'?ve| have)? (?:just |still |now )?"
                        r"(?:live|living|lived|moved|moving|stay|staying|grew up)\b"
                        r"|\bmy (?:place|home|house|flat|apartment|hometown|neighbourhood|neighborhood|roommate|flatmate)\b"
                        r"|\bour (?:place|home|house|flat|apartment)\b")
_SPOUSE_SAID = re.compile(r"\bmy (?:wife|husband|spouse|fianc)|\bi(?:'?m| am| got) (?:married|engaged)\b|\bour wedding\b")
_HOMES = ("flat", "house", "apartment")  # "The flat feels quiet.": his, when the fact names that same flat


def _said_by_him(fact: str, said: str) -> bool:
    """A fact of where he lives or of his spouse needs his own words for it; any other fact passes."""
    f, s = fold(fact), fold(said)
    if _HOME.search(f) and not _HOME_SAID.search(s):
        if not any(re.search(r"\b" + n + r"\b", f) and re.search(r"\b(?:the|our|my) " + n + r"\b", s) for n in _HOMES):
            return False
    if _SPOUSE.search(f) and not _SPOUSE_SAID.search(s):
        return False
    return True


def about_him(fact: str, said: str) -> str | None:
    """The fact as his, or None to drop it. Each step is from his words in that exchange alone, read with their
    apostrophe marks straightened (memory.straight: "He’s eight months old." is a pronoun's sentence as "He's" is); the
    fact kept gives back each word as he or the fact wrote it (round 15)."""
    f, s = straight(fact), straight(said)
    his = _filed(f, s)
    return _as_written(None if his == f and not _said_by_him(f, s) else his, fact, said)


def _as_written(his: str | None, fact: str, said: str) -> str | None:
    """`his`, read on straightened words, with each word as he or the fact wrote it (each mark is one character)."""
    if his is None or his == straight(fact):
        return None if his is None else fact
    written: dict[str, str] = {}
    for text in (said, fact):
        for m in _TOKEN.finditer(straight(text)):
            written[m.group(0)] = text[m.start():m.end()]
    return _TOKEN.sub(lambda m: written.get(m.group(0), m.group(0)), his)


def _filed(fact: str, said: str) -> str | None:
    """The fact as his, filed under another person of his words, or None."""
    analysed = _analyse(said)
    names = {n for _s, _l, ns in analysed for n in ns if n}
    m = _NAMING.match(fact)
    if m:  # "His name is Nora." of his sister: his relation's name, or nothing
        hit = sorted(n for n in names if re.search(r"\b" + re.escape(n) + r"\b", m.group(2)))
        if hit:
            relation = _relation_of(said, hit[0])
            return f"His {relation} is named {hit[0]}." if relation else None
        return fact
    if re.match(r"^He\b", fact) and not re.match(r"^He (?:" + "|".join(KEEPS) + r")\b", fact):
        if any(re.search(r"\b" + re.escape(n) + r"\b", fact) for n in names):
            return fact
        if any(fold(_unpos(w)).strip(".") in REL1 for w in _tokens(fact)[1:]):
            return fact
        verb, obj = _main_of(fact)
        # he says it of himself too ("My sister Nora likes hiking. I like it too."): his, and no second fact for her
        if any(label is None and _his_own(sentence, verb, obj) for sentence, label, _ns in analysed):
            return fact
        for sentence, label, _ns in analysed:
            if label:
                pred = _predicate(sentence)
                if (verb and _stem(verb) in pred) or (obj and _stem(obj) in pred):
                    return label + fact[2:]  # "He lives in Spokane." -> "His mum Linda lives in Spokane."
    return fact
