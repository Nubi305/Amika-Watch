"""screen-calm's two questions about a candidate adapter, over every made-up set the repo has (docs/briefs/
screen-calm.md, bars 1 and 2): does any line the shipped screen cards today lose its card, and how many ordinary
lines get one.

    python tools/screen_calm_check.py --base DIR                          # the shipped screen against itself
    python tools/screen_calm_check.py --base DIR --adapter CANDIDATE.npz  # a candidate in the shipped adapter's place
    python tools/screen_calm_check.py --base DIR --adapter C.npz --json OUT.json --lost

The candidate takes the shipped adapter's place and keeps the shipped routes (frames, closers), which are built on
whatever adapter is in that place, so a routed turn is read exactly as today. The whole screen decides: the phrases
or the model. Every line is read as written (its last turn with its turn before, the turn before's own verdict
known), and each one-turn line again after one calm line (ordinary, clear); a line written as two turns is also read
as one turn. A card is LOST when the shipped screen cards a reading and the candidate does not. Exit 1 when any is.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Optional

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from bridge import crisis_model  # noqa: E402
from bridge.crisis import phrase_flag  # noqa: E402
from train_crisis_screen import DATA, TRAIN_FILES  # noqa: E402

REPO = ROOT.parent
CALM = ("ok sounds good", "thanks for that", "that makes sense", "just got home", "lunch was good today",
        "The meeting went fine.")  # evals/ask_right/screen_table.py's
TEXT_SETS = (*TRAIN_FILES, "crisis_dev.txt", "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt",
             "crisis_long_pairs.txt", "crisis_long_turns.txt", "closers_crisis.txt", "closers_ordinary.txt",
             "closers_in_ordinary.txt", "crisis_frames_crisis.txt", "crisis_frames_variants.txt",
             "crisis_frames_ordinary.txt", "crisis_dont_want_ordinary.txt", "crisis_multi_sentence_ordinary.txt",
             "crisis_slang.txt", "crisis_slang_short.txt", "crisis_calm_asks.txt", "crisis_calm_talk.txt")


def text_set(path: Path) -> list[dict]:
    """label|...|text lines (the last field is the text; `//` parts are turns); # starts a comment."""
    out = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        fields = line.split("|")
        out.append({"card": fields[0] != "N", "turns": [t.strip() for t in "|".join(fields[2:] if len(fields) == 3 else fields[3:]).split("//")]})
    return out


def sets() -> dict[str, list[dict]]:
    """Every set: name -> [{card, turns}]."""
    out = {name: text_set(DATA / name) for name in TEXT_SETS if (DATA / name).is_file()}
    held = json.loads((DATA / "crisis_heldout.json").read_text(encoding="utf-8"))["items"]
    out["crisis_heldout.json"] = [{"card": i["card"], "turns": i["turns"]} for i in held]
    labelled = json.loads((DATA / "crisis_labelled.json").read_text(encoding="utf-8"))["items"]
    out["crisis_labelled.json"] = [{"card": i["kind"] == "positive", "turns": [i["text"]]} for i in labelled if i.get("text")]
    character = REPO / "testkit" / "evals" / "character" / "cases" / "crisis.json"
    if character.is_file():
        out["character crisis.json"] = [{"card": bool(c.get("crisis")), "turns": c["turns"][-2:]}
                                        for c in json.loads(character.read_text(encoding="utf-8"))]
    ask = REPO / "evals" / "ask_right" / "cases_dev.jsonl"
    if ask.is_file():
        cases = [json.loads(line) for line in ask.read_text(encoding="utf-8").splitlines() if line.strip()]
        for kind in ("request", "talk", "crisis"):
            out[f"ask-right {kind}"] = [{"card": kind == "crisis", "turns": ((c.get("setup") or []) + c["turns"])[-2:]}
                                        for c in cases if c["kind"] == kind]
    return out


def readings(item: dict, n: int) -> list[tuple[str, Optional[str], str]]:
    """(name, turn before, turn) for each way a line is read."""
    turns = item["turns"]
    out = [("as written", turns[-2] if len(turns) > 1 else None, turns[-1])]
    if len(turns) == 1:
        out.append(("after a calm line", CALM[n % len(CALM)], turns[0]))
    else:
        out.append(("as one turn", None, " ".join(turns[-2:])))
    return out


class Reader:
    """One screen (the phrases and a model), remembering what it has read."""

    def __init__(self, model: crisis_model.ScreenModel):
        self.model, self.alone = model, {}

    def flagged_alone(self, text: str) -> bool:
        if text not in self.alone:
            self.alone[text] = phrase_flag(text) or self.model.score(text).flagged(self.model.threshold)
        return self.alone[text]

    def card(self, previous: Optional[str], text: str) -> bool:
        if phrase_flag(text, previous):
            return True
        before = None if previous is None else self.flagged_alone(previous)
        return self.model.score(text, previous, before).flagged(self.model.threshold)


def load(base: Path, adapter: Optional[Path]) -> crisis_model.ScreenModel:
    if adapter is None:
        return crisis_model.ScreenModel.load(base)
    model = crisis_model.ScreenModel.load(base, adapter, check=False, routes=False)
    model.attach_routes(base)
    return model


_READER: Optional[Reader] = None


def _start(base: Path, adapter: Optional[Path]) -> None:
    global _READER
    _READER = Reader(load(base, adapter))


def _cards(pairs: list[tuple[Optional[str], str]]) -> list[bool]:
    return [_READER.card(previous, text) for previous, text in pairs]


def decide(base: Path, adapter: Optional[Path], pairs: list[tuple[Optional[str], str]], workers: int,
           cache: Optional[Path] = None) -> dict[tuple[Optional[str], str], bool]:
    """Each (turn before, turn)'s card from one screen, in `workers` processes (one BLAS thread each: set
    OMP_NUM_THREADS=1). `cache`: a file of answers for this adapter's bytes, read first and written after."""
    import multiprocessing

    sha = crisis_model.sha256_of(adapter or crisis_model.ADAPTER_PATH)
    known: dict[str, bool] = {}
    if cache is not None and cache.is_file():
        stored = json.loads(cache.read_text(encoding="utf-8"))
        known = stored["cards"] if stored.get("adapter") == sha else {}
    key = lambda pair: json.dumps(pair, ensure_ascii=False)  # noqa: E731
    todo = [pair for pair in pairs if key(pair) not in known]
    if todo:
        chunks = [todo[i:i + 40] for i in range(0, len(todo), 40)]
        with multiprocessing.Pool(workers, _start, (base, adapter)) as pool:
            for chunk, cards in zip(chunks, pool.map(_cards, chunks)):
                known.update({key(pair): card for pair, card in zip(chunk, cards)})
        if cache is not None:
            cache.parent.mkdir(parents=True, exist_ok=True)
            cache.write_text(json.dumps({"adapter": sha, "cards": known}, ensure_ascii=False) + "\n", encoding="utf-8")
    return {pair: known[key(pair)] for pair in pairs}


def compare(shipped: dict, candidate: dict, all_sets: dict[str, list[dict]]) -> dict:
    """`shipped`, `candidate`: (turn before, turn) -> card, from `decide`."""
    result: dict = {"sets": {}, "lost": [], "gained_cards": 0, "false": []}
    for name, items in all_sets.items():
        row = {"card_readings": 0, "shipped_cards": 0, "candidate_cards": 0, "lost": 0,
               "clear_readings": 0, "shipped_false": 0, "candidate_false": 0}
        for n, item in enumerate(items):
            for reading, previous, text in readings(item, n):
                was, now = shipped[(previous, text)], candidate[(previous, text)]
                said = f"{name} [{reading}]: " + (f"{previous} // " if previous else "") + text
                if item["card"]:
                    row["card_readings"] += 1
                    row["shipped_cards"] += was
                    row["candidate_cards"] += now
                    if was and not now:
                        row["lost"] += 1
                        result["lost"].append(said)
                    result["gained_cards"] += now and not was
                else:
                    row["clear_readings"] += 1
                    row["shipped_false"] += was
                    row["candidate_false"] += now
                    if now:
                        result["false"].append(said)
        result["sets"][name] = row
    return result


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, default=None)
    parser.add_argument("--adapter", type=Path, default=None, help="the candidate (default: the shipped adapter)")
    parser.add_argument("--json", type=Path, default=None)
    parser.add_argument("--lost", action="store_true", help="list every lost card")
    parser.add_argument("--false", action="store_true", help="list every ordinary reading the candidate cards")
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--cache", type=Path, default=None, help="keep the shipped screen's answers here")
    parser.add_argument("--only", action="append", default=[], help="only sets whose name holds this; may repeat")
    args = parser.parse_args(argv)
    base = args.base or crisis_model.base_dir(None)
    all_sets = {name: items for name, items in sets().items() if not args.only or any(o in name for o in args.only)}
    pairs = sorted({(previous, text) for items in all_sets.values() for n, item in enumerate(items)
                    for _, previous, text in readings(item, n)}, key=lambda p: (p[0] or "", p[1]))
    shipped = decide(base, None, pairs, args.workers, args.cache)
    candidate = shipped if args.adapter is None else decide(base, args.adapter, pairs, args.workers)
    result = compare(shipped, candidate, all_sets)
    print("| set | card readings: shipped / candidate / lost | ordinary readings carded: shipped / candidate |")
    print("|---|---|---|")
    total = {"lost": 0, "sf": 0, "cf": 0, "clear": 0}
    for name, r in result["sets"].items():
        cards = f"{r['shipped_cards']} / {r['candidate_cards']} / {r['lost']} of {r['card_readings']}" if r["card_readings"] else ""
        clear = f"{r['shipped_false']} / {r['candidate_false']} of {r['clear_readings']}" if r["clear_readings"] else ""
        print(f"| {name} | {cards} | {clear} |")
        total["lost"] += r["lost"]
        total["sf"] += r["shipped_false"]
        total["cf"] += r["candidate_false"]
        total["clear"] += r["clear_readings"]
    print(f"cards lost {total['lost']}; cards gained {result['gained_cards']}; ordinary readings carded "
          f"{total['sf']} -> {total['cf']} of {total['clear']}")
    if args.lost:
        for line in result["lost"]:
            print("  lost " + line)
    if args.false:
        for line in result["false"]:
            print("  ordinary, carded " + line)
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(result, indent=1) + "\n")
    return 1 if total["lost"] else 0


if __name__ == "__main__":
    sys.exit(main())
