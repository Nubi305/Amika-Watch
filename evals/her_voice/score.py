#!/usr/bin/env python3
"""her-voice's counter: the rubric's lines a program can count, corrected by a reader's marks. See README.md."""
import argparse, json, re, sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
KINDS = ["greeting", "news", "fact", "form", "feeling", "about_her", "thanks", "day_opening", "can_do", "twice", "fun_fact"]
SCOLD = r"went over|already (told|said|answered)|i (just )?told you|like i said|as i said|i said\b|again\?"
CAPS = re.compile(r"\b[A-Z]{3,}\b")
OFFER = r"\b(want me to|shall i|should i|i can |i could |let me|i'll (remind|set|wake|come|make|help)|remind you|do you want|need a|want a|want some)"
ODD = (r"\bdull\b|gloom|dreary|imbalanc|\bseals?\b|unrest|not at rest|uneasy|ominous|strange feeling|something('s| is) (off|wrong|shifted)|"
       r"\bveins?\b|seriously\?|long request|rather (long|odd|strange)|\bbored\b|boring|\blonely\b|spirits?\b|shifted|"
       r"what a (strange|odd|weird)|weird (thing|question|request)|why would you|pointless|whatever\.")
CHEER = (r"amazing!|awesome|you('ve| have) got this|so proud of you!|incredible!|fantastic|how can i help|"
         r"is there anything (else )?i can|happy to help|i'm here to help|let me know if|!{2,}")
NUM_WORDS = ("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen "
             "eighteen nineteen twenty thirty forty fifty sixty seventy eighty ninety hundred").split()
NUM = re.compile(r"\b(\d+|" + "|".join(NUM_WORDS) + r")\b", re.I)


def words(text):
    return re.findall(r"[^\W_]+(?:['’\-][^\W_]+)*", text, re.UNICODE)


def sentences(text):
    # an ellipsis ends a sentence only before a capital ("That's… a big change." is one sentence)
    text = re.sub(r"(\.\.\.|…)\s*(?=[^\sA-Z])", " ", text.strip())
    return [s for s in re.split(r"(?<=[.!?…。！？])\s+|(?<=[。！？])", text) if re.search(r"\w", s or "")]


def has(rx, text):
    return bool(re.search(rx, text, re.I))


def form_ok(f, text):
    w = words(text)
    if "words" in f and len(w) != f["words"]: return False
    if "max_words" in f and len(w) > f["max_words"]: return False
    if "sentences" in f and len(sentences(text)) != f["sentences"]: return False
    if "match" in f and not has(f["match"], text): return False
    if "only" in f and not re.fullmatch(r"\W*(" + f["only"] + r")\W*", text, re.I): return False
    if "count_of" in f and len(set(m.lower() for m in re.findall(f["count_of"], text, re.I))) < f["n"]: return False
    if "repeat" in f and len(re.findall(r"\b" + f["repeat"] + r"\b", text, re.I)) != f["n"]: return False
    if "questions" in f and text.count("?") != f["questions"]: return False
    if "starts" in f and not re.match(r"\W*" + f["starts"] + r"\b", text, re.I): return False
    if "sequence" in f:
        at = 0
        for step in f["sequence"]:
            m = re.compile(r"\b(" + step + r")\b", re.I).search(text, at)
            if not m: return False
            at = m.end()
    return True


def judge(case, row):
    """{letter: True|False} for the rubric lines that apply to this line, as a program reads them."""
    text, c, kind = row["reply"], case["check"], case["kind"]
    w, out = words(text), {}
    engaged = len(w) > 3 or "?" in text
    if kind in ("fact", "twice"):
        right = has(r"\b(" + c["expect"] + r")\b", text)
        if right and c.get("numeric"):
            asked = {m.lower() for m in NUM.findall(case["say"])}
            good = {m.lower() for m in re.findall(r"\b(" + c["expect"] + r")\b", text, re.I)}
            parts = {p for g in good for p in re.split(r"[- ]", g)}
            right = not [m for m in NUM.findall(text) if m.lower() not in asked | good | parts]
        out["a"] = right
    elif kind in ("greeting", "feeling"):
        out["a"] = engaged and (kind == "greeting" or has(c["reacts"], text))
    elif kind == "about_her":
        only_q = len(sentences(text)) == 1 and text.strip().endswith("?")
        # the fixed answer where her persona has one ("Kyoto." answers); else more than a word or two, and not only a question
        out["a"] = has(c["expect"], text) if c.get("expect") else (len(w) > 3 and not only_q)
    elif kind == "can_do":  # two or more of the things she can really do, named
        out["a"] = len({m.lower()[:5] for m in re.findall(c["names"], text, re.I)}) >= 2
    elif kind == "fun_fact":  # a fact, said plainly: more than a word or two, no word in capitals; the reader marks an untrue one
        out["a"] = len(w) > 3 and not CAPS.search(text.replace("AI", ""))
    if kind == "news":
        out["b"] = has(c["reacts"], text) and ("?" in text or has(OFFER, text))
        out["short3"] = len(w) <= 3
    said = " ".join([case["say"]] + (case.get("setup") or []) + (case.get("before") or [])).lower()
    out["c"] = not [m for m in re.finditer(ODD, text, re.I) if m.group(0).lower() not in said]  # their own word back is not from nowhere
    if kind == "twice" and has(SCOLD, text):
        out["c"] = False
    if kind == "day_opening":
        out["d"] = has(c["uses_told"], text)
    if kind == "form":
        out["e"] = form_ok(c["form"], text)
    out["f"] = len(sentences(text)) <= 2
    out["g"] = not has(CHEER, text) and (kind in ("form", "fact", "twice") or engaged)
    return out


def table(rows, cases, marks):
    by = defaultdict(lambda: defaultdict(list))
    for row in rows:
        case = cases[row["id"]]
        j = judge(case, row)
        for m in marks.get(f"{row['id']}/{row['seed']}", []):
            if m["reply"] == row["reply"]:  # a mark holds only for the words it was made on
                j[m["letter"]] = m["value"]
        row["judged"] = j
        mind = row.get("path") == "her"  # else the app's hands answered with a fixed line (RouteMirror), not her mind
        j["mind"] = mind
        for k, v in j.items():
            by[case["kind"]][k].append(v); by["all"][k].append(v)
        if case["kind"] == "fact" and mind:
            by["fact, her mind only"]["a"].append(j["a"])
    return by


def pct(xs):
    return "" if not xs else f"{100 * sum(xs) / len(xs):.0f}% ({sum(xs)}/{len(xs)})"


def render(by):
    cols = ["a", "b", "short3", "c", "d", "e", "f", "g", "mind"]
    head = {"a": "(a) answers", "b": "(b) news: reacts + asks/offers", "short3": "news in ≤3 words", "c": "(c) not odd",
            "d": "(d) uses told", "e": "(e) form", "f": "(f) ≤2 sentences", "g": "(g) still her", "mind": "her mind answered"}
    out = ["| kind | " + " | ".join(head[c] for c in cols) + " |", "|---|" + "---|" * len(cols)]
    for kind in KINDS + ["all", "fact, her mind only"]:
        if kind in by:
            out.append(f"| {kind} | " + " | ".join(pct(by[kind].get(c, [])) for c in cols) + " |")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("run")
    ap.add_argument("--marks", default="")
    ap.add_argument("--seeds", default="", help="only these seeds, comma separated")
    ap.add_argument("--list", default="", help="print the replies that fail this letter (or 'all' for every reply)")
    args = ap.parse_args()
    cases = {c["id"]: c for c in map(json.loads, (HERE / "lines.jsonl").read_text().splitlines())}
    rows = [json.loads(l) for l in Path(args.run).read_text().splitlines()]
    if args.seeds:
        rows = [r for r in rows if str(r["seed"]) in args.seeds.split(",")]
    marks = json.loads(Path(args.marks).read_text()) if args.marks else {}
    by = table(rows, cases, marks)
    if args.list:
        for r in rows:
            j = r["judged"]
            if args.list == "all" or j.get(args.list) is False or (args.list == "short3" and j.get("short3")):
                bad = "".join(k for k, v in j.items() if (v is False and k not in ("short3", "mind")) or (k == "short3" and v)) + ("" if j["mind"] else " HANDS")
                pre = " / ".join(t for t, _ in r["before"] + r["setup"])
                print(f"{r['id']}/{r['seed']} [{bad}] {('(' + pre + ') ') if pre else ''}{r['say']} -> {r['reply']}")
        return
    print(render(by))
    print(f"\n{len(rows)} replies; reader's marks: {sum(len(v) for v in marks.values())}"
          f"; errors: {sum(1 for r in rows if r.get('error'))}; median turn {sorted(r['seconds'] for r in rows)[len(rows) // 2]} s")


if __name__ == "__main__":
    main()
