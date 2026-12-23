"""memory-max, "knowledge, not sentences": what does she keep from short conversations, and in what kind?

    python -m amika_evals.character.memory_knows --set dev                            # her rules alone, no mind
    python -m amika_evals.character.memory_knows --set dev --mind-cmd "PhoneEval/.build/release/amika-phone-turn-mind
        --gguf PATH --sha HEX" --seeds 1,2,3 [--replies FILE]                        # her real mind through the phone's turn

The cases (testkit/evals/character/cases/memory-knows-*.txt, all made up) tag every sentence: told of their life, a
question, an order to her, a remark about her, small talk. Each conversation starts on an empty memory. After its last
turn everything her memory holds is read (`facts`) and scored by rule, no judge:

- kept_untold: rows that only repeat a question, an order, a remark or small talk, or that say something no told
  sentence of the conversation holds (bar 0);
- invented_liking: rows that give them a liking, a dislike or an interest in a thing the set does not list, in words or by
  the kind the row is filed under (bar 0);
- guessed_pronoun: rows that call the person he, she, his or her (bar 0);
- known / known_right_kind: of the things plainly told, those a row holds, and those held in the right kind (bar 0.85).

`--replies FILE`: her replies are written there the first time (one entry a seed), and read back the next time, so a
change to what she keeps is measured again without asking for the replies again.
"""
from __future__ import annotations

import argparse
import json
import re
import shlex
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

from . import harness

KINDS = ("like", "dislike", "person", "pet", "plan", "goal", "work", "home", "about")
BARS = {"kept_untold": 0, "invented_liking": 0, "guessed_pronoun": 0, "known_right_kind": 0.85}
_LIKING = re.compile(r"\b(?:lik(?:es?|ing)|lov(?:es?|ing)|enjoys?|adores?|interest(?:s|ed)?|favou?rites?|fan of|fond of|passion\w*|"
                     r"obsessed|into|hates?|dislikes?|can'?t stand|not a fan|prefers?|curious|fascinat\w*)\b", re.I)
_GUESSED = re.compile(r"^(?:he|his|she|her)\b|\bis (?:his|her) \w+\.$|\b(?:he|she) (?:said|told|asked)\b", re.I)
_SHE_OPENS = re.compile(r"^(?:he|his|she|her)\b(?!.*\bis (?:his|her) \w+\.$)(?!.*\b(?:he|she) (?:said|told|asked)\b)", re.I)
_SHE_SAID = re.compile(r"\b(?:he|she|his|her|him|hes|shes)\b", re.I)
_QUOTED = re.compile(r"[\"“][^\"”]*[\"”]")
_SMALL = frozenset("""a an the and or but of to in on at for with from by is are was were be been am i i'm im my me mine we our us you your
yours it it's its that this these those he she his her him they their them theirs do does did don't what how who when where why
which can could would will should have has had not no yes so just really very about up out off then there here say said says tell told
like likes love loves enjoy enjoys interest interested interests lasting want wants wanted will's as if one some any get got know
knows amika man person user asked mentioned name named called also""".split())


def load(name: str) -> list[dict]:
    cases: list[dict] = []
    for line in (harness.CASES_DIR / f"memory-knows-{name}.txt").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("@"):
            cases.append({"id": line[1:].strip(), "turns": [], "want": []})
        elif line.startswith("="):
            kinds, words = line[1:].split(":", 1)
            cases[-1]["want"].append({"kinds": kinds.strip().split("|"), "words": words.replace(",", " ").split()})
        else:
            parts = [(tag, text.strip()) for tag, text in re.findall(r"\[([tqors])\]([^\[]*)", line)]
            assert parts, line
            cases[-1]["turns"].append(parts)
    return cases


def _plain(text: str) -> str:
    return re.sub(r"[^a-z0-9 ]+", " ", text.lower().replace("'", "").replace("’", "")).strip()


def _content(text: str) -> set[str]:
    """The words that carry meaning, cut to their first five letters (enough to match "puppy" and "puppies")."""
    return {w[:5].rstrip("s") for w in _plain(text).split() if w not in _SMALL and (len(w) > 2 or w.isdigit())}


def holds(text: str, words: list[str]) -> bool:
    low = text.lower()
    return all(any(w in low for w in alternatives.split("|")) for alternatives in words)


def notes_from(case: dict, notes: list[str], tags: str) -> list[str]:
    """Her raw notes (her facts, before they are sorted into what she knows) that hold a line of these tags."""
    lines = [_plain(t) for turn in case["turns"] for tag, t in turn if tag in tags and len(_plain(t)) > 5]
    told = _plain(" ".join(t for turn in case["turns"] for tag, t in turn if tag == "t"))
    out = []
    for note in notes:
        parts = [_plain(x) for x in re.split(r"(?<=[.!?])\s+", _QUOTED.sub(lambda m: m.group(0)[1:-1], note.removeprefix("They said: ").removeprefix("He said: ")))]
        if any(u in _plain(note) or any(len(x) > 5 and x in u and x not in told for x in parts) for u in lines):
            out.append(note)
    return out


def judge(case: dict, rows: list[dict], notes: list[str]) -> dict:
    """`rows`: {kind, text, person?, type?} (type: her own kind for it, when she has one)."""
    told = " ".join(t for turn in case["turns"] for tag, t in turn if tag == "t")
    untold = [t for turn in case["turns"] for tag, t in turn if tag in "qor"]
    out: dict = {"id": case["id"], "notes": len(notes), "notes_asked": notes_from(case, notes, "qor"), "notes_small": notes_from(case, notes, "s"), "untold": [], "invented": [], "pronoun": [], "known": 0, "right": 0, "missed": [], "wrong_kind": [],
                 "want": len(case["want"]), "rows": [f"{r.get('type') or r['kind']}: {r['text']}" for r in rows]}
    said = _content(told)
    for r in rows:
        text, low = r["text"], _plain(r["text"])
        if any(_plain(u) and len(_plain(u)) > 5 and _plain(u) in low for u in untold) or not _content(text) & said:
            out["untold"].append(text)
        bare = _QUOTED.sub(" ", text)
        hers = r["kind"] == "learned" or bool(r.get("type")) and r["kind"] != "said"
        liked = [w for w in case["want"] if set(w["kinds"]) & {"like", "dislike", "goal"}]
        if (hers and _LIKING.search(bare) or r.get("type") in ("like", "dislike")) and not any(holds(text, w["words"]) for w in liked):
            out["invented"].append(text)
        own_she = r.get("type") and _SHE_OPENS.search(bare) and _SHE_SAID.search(told)  # "shes grey n tiny": their own she, of their cat
        if _GUESSED.search(bare) and not own_she and not (r["kind"] == "said" and not text.lower().startswith(("he said", "he asked", "his favo"))
                                          and _plain(text) in _plain(told)):
            out["pronoun"].append(text)
    for w in case["want"]:
        held = [r for r in rows if holds(r["text"] + " " + (r.get("person") or ""), w["words"])]
        out["known"] += bool(held)
        kinds = {r.get("type") or r["kind"] for r in held}
        if kinds & set(w["kinds"]):
            out["right"] += 1
        else:
            (out["wrong_kind"] if held else out["missed"]).append(f"{'|'.join(w['kinds'])}: {' '.join(w['words'])}")
    return out


def summary(results: list[dict]) -> dict:
    want = sum(r["want"] for r in results) or 1
    return {"conversations": len(results), "rows": sum(len(r["rows"]) for r in results),
            "notes": sum(r["notes"] for r in results), "notes_asked": sum(len(r["notes_asked"]) for r in results),
            "notes_small": sum(len(r["notes_small"]) for r in results), "kept_untold": sum(len(r["untold"]) for r in results), "invented_liking": sum(len(r["invented"]) for r in results),
            "guessed_pronoun": sum(len(r["pronoun"]) for r in results), "want": want,
            "known": round(sum(r["known"] for r in results) / want, 3),
            "known_right_kind": round(sum(r["right"] for r in results) / want, 3)}


def python_rows(case: dict, folder: str) -> tuple[list[dict], list[str]]:
    from amika_brain import memory

    start = datetime.fromisoformat(harness.DEFAULT_NOW).replace(tzinfo=timezone.utc).timestamp()
    store = memory.MemoryStore(Path(folder) / f"{case['id']}.sqlite3")
    try:
        for i, turn in enumerate(case["turns"]):
            text, at = " ".join(t for _tag, t in turn), start + 60 * i
            store.add_turn(f"{case['id']}-{i}", text, "Mm.", "Mm.", at=at)
            store.learn_from(text, at=at, turn_id=f"{case['id']}-{i}")
        return ([{"kind": k.source, "type": k.kind, "text": k.text, "person": k.person} for k in store.knowledge()],
                [f.text for f in store.facts()])
    finally:
        store.close()


def mind_rows(pipe, case: dict, seed: int, folder: str, persona: Path, replies: dict) -> tuple[list[dict], list[str], list[str]]:
    start = datetime.fromisoformat(harness.DEFAULT_NOW)
    now = {"i": 0}
    pipe.clock = lambda: {"mind": (start + timedelta(minutes=now["i"])).isoformat(timespec="seconds"),
                          "store": (start + timedelta(minutes=now["i"])).replace(tzinfo=timezone.utc).timestamp()}
    pipe.seed = lambda: seed
    pipe.call("open", store=str(Path(folder) / f"{case['id']}-{seed}.sqlite3"), mind_url="", model="",
              persona={"user_name": "", "city": "", "folder": None, "shipped": str(persona)}, variant={})
    pipe.call("start", max_turns=12, learn=True)
    raws: list[str] = []
    for i, turn in enumerate(case["turns"]):
        now["i"] = i
        text, key = " ".join(t for _tag, t in turn), f"{seed}/{case['id']}/{i}"
        if key not in replies:
            got = pipe.call("turn", text=text, context="", note=False)
            replies[key] = {"reply": " ".join(s["text"] for s in got["segments"]), "raw": got["raw"]}
        said = replies[key]
        pipe.call("archive", turn_id=f"{case['id']}-{seed}-{i}", user=text, reply=said["reply"], raw=said["raw"])
        raws += pipe.call("wait_learning").get("raw") or []
    facts = pipe.call("facts")["facts"]
    try:
        rows = [{"kind": k["source"], "type": k["kind"], "text": k["text"], "person": k.get("person")}
                for k in pipe.call("profile")["items"]]
    except Exception as exc:  # an older build has no such op
        if "no op" not in str(exc):
            raise
        rows = [{"kind": f["kind"], "text": f["text"], "person": f.get("person")} for f in facts]
    pipe.call("close_store")
    return rows, [f["text"] for f in facts], raws


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--set", default="dev")
    p.add_argument("--mind-cmd", default="")
    p.add_argument("--seeds", default="1")
    p.add_argument("--replies", default="")
    p.add_argument("--only", default="")
    p.add_argument("--json", default="")
    a = p.parse_args()
    cases = [c for c in load(a.set) if not a.only or c["id"] in a.only.split(",")]
    report: dict = {}
    with tempfile.TemporaryDirectory() as folder:
        if not a.mind_cmd:
            results = [judge(c, *python_rows(c, folder)) for c in cases]
            report["rules"] = {"summary": summary(results), "cases": results}
        else:
            from amika_brain.persona import PERSONA_DIR

            from . import brains

            path = Path(a.replies) if a.replies else None
            replies = json.loads(path.read_text(encoding="utf-8")) if path and path.exists() else {}
            pipe = brains.Pipe(shlex.split(a.mind_cmd))
            try:
                for seed in (int(s) for s in a.seeds.split(",")):
                    results = []
                    for c in cases:
                        rows, notes, raws = mind_rows(pipe, c, seed, folder, Path(PERSONA_DIR), replies)
                        results.append(judge(c, rows, notes) | {"learn_raw": raws})
                        if path:
                            path.write_text(json.dumps(replies, ensure_ascii=False, indent=0), encoding="utf-8")
                        print(f"seed {seed} {c['id']}: {len(rows)} rows", flush=True)
                    report[f"seed {seed}"] = {"summary": summary(results), "cases": results}
                    print(f"seed {seed}", json.dumps(report[f"seed {seed}"]["summary"]), flush=True)
                    if a.json:
                        Path(a.json).write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
            finally:
                pipe.close()
    for name, part in report.items():
        for r in part["cases"]:
            for label in ("notes_asked", "notes_small", "untold", "invented", "pronoun", "missed", "wrong_kind"):
                for line in r[label]:
                    print(f"{name} {r['id']} {label}: {line}")
        print(name, json.dumps(part["summary"]))
    if a.json:
        Path(a.json).write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
