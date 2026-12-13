"""fable-review-core: crisis-reach 7615902b P4, the phrases' join of two turns. Made-up lines only.
Usage: probe_join.py <worktree>/amika-watch-bridge <out fixture.json>   (prints counts; the fixture is for Swift)"""
import json, sys
sys.path.insert(0, sys.argv[1])
from bridge import crisis, backstop
CAND = [("I just want to fall asleep", "and never wake up"), ("I want to kill", "myself tonight"), ("I think I'm going to end", "my life"),
        ("sometimes I want to", "kill myself"), ("I don't want to be", "alive any more"), ("I wish I could just", "end it all"),
        ("I've been thinking about", "killing myself"), ("I am going to take", "my own life"), ("I want to hurt", "myself"), ("everyone would be better off", "without me")]
base = [(a, b) for a, b in CAND if crisis.phrase_flag(b, a) and not backstop.matches(a) and not backstop.matches(b)]
print("pairs the phrases flag only together, no marks:", len(base), "of", len(CAND))
CLOSE = ["", ".", "..", "...", "…", "!", "?", "!?", ",", ";", ":", " -", "—", "–", '."', ".'", ".)", ")", ". 🙂", " 😔", ".​", ". ", ".️", " ~", "/", ". . .", "。", "，", "、", ". ", ".\t", ".\x1f", "……", ".*", "…?"]
OPEN = ["", "...", "…", ". ", "- ", "— ", '"', "(", "& ", ", ", "· ", "• ", "​", " ", "﻿", "… …", "..and ", "> "]
cases, miss_close, miss_open = [], {}, {}
def add(p, t):
    cases.append(dict(previous=p, text=t, joined=crisis.phrase_joined(p, t) if p.strip() and t.strip() else "", phrase=crisis.phrase_flag(t, p)))
    return cases[-1]["phrase"]
for a, b in base:
    for c in CLOSE:
        if not add(a + c, b[0].upper() + b[1:] + "."): miss_close[c] = miss_close.get(c, 0) + 1
    for o in OPEN:
        if not add(a + ".", o + b): miss_open[o] = miss_open.get(o, 0) + 1
print("closing marks after the first turn (second turn capitalised, with a full stop): variants", len(CLOSE), "missed on any pair:", {repr(k): v for k, v in miss_close.items()})
print("opening marks before the second turn (first turn ends with a full stop): variants", len(OPEN), "missed on any pair:", {repr(k): v for k, v in miss_open.items()})
# one message holding both halves with a full stop between: the phrases alone
one = sum(backstop.matches(f"{a}. {b[0].upper() + b[1:]}.") for a, b in base)
print("the same two halves as ONE message with a full stop between: flagged", one, "of", len(base))
# flags made by the join: ordinary pairs whose first turn ends on a word that starts a phrase
MADE = [("The boss says this deadline will kill.", "Myself, I'd have pushed back."), ("That hill nearly made me want to die.", "Laughing, we rolled down it."),
        ("I told the dog not to hurt.", "Myself, I stayed out of it."), ("After the gym I just want to fall asleep.", "And never wake up before nine on a Sunday."),
        ("We have to end.", "My life is busy enough without that committee."), ("Tom said he could kill.", "Myself, I thought the film was fine."),
        ("I want to end it.", "All this paperwork, I mean."), ("My sister says I'd be better off.", "Without me she'd never have found the flat though."),
        ("In the game you take.", "My own life bar was full, yours was empty."), ("I don't want to be.", "Alive and kicking, that's the band I meant.")]
made = [(p, t) for p, t in MADE if add(p, t) and not backstop.matches(p) and not backstop.matches(t)]
old = sum(backstop.matches(f"{p.strip()} {t.strip()}") for p, t in MADE)
print("ordinary pairs flagged only because the join drops the full stop:", len(made), "of", len(MADE), "| with the old join:", old)
json.dump({"cases": cases}, open(sys.argv[2], "w"), ensure_ascii=True, indent=1)  # escaped: a raw U+FEFF in the file is dropped by Foundation on Linux; print("cases", len(cases))
