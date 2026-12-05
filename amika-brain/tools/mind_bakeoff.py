"""The fast-mind bake-off's speed side (docs/briefs/fast-mind.md): each model against the baseline, on one runner.

    python tools/mind_bakeoff.py DIR --baseline gemma3:4b --summary FILE --json FILE

DIR holds what the Intel job wrote for each model (SLUG is the model's tag with every character that is not a lower
case letter, a digit or '-' made '-': gemma3:4b -> gemma3-4b):
  measure-SLUG.json        python -m amika_brain.measure --no-speech: load time, memory, writing speed, format kept
  first-sound-SLUG-N.json  tools/first_sound.py, block N (the models' blocks in turn, so a slow stretch of the runner
                           falls on both)
  gaps-SLUG.json           tools/voice_gaps.py --ways old: the gaps between her sentences as shipped

Her first sound is "ears + first sound" (his clip heard, then her model and her voice until her first sentence
sounds), the median over every Talk of every block, per way of reading ahead: none, before (reading ahead finished:
as shipped when he pauses), during. The bar (the brief's): the candidate's median at least 30% lower than the
baseline's in the same run, for `before` and `none` alike. Tokens/s, gaps, load and memory are reported, not judged.
Every number is for the runner it ran on, not the user's Mac.
"""
from __future__ import annotations

import argparse
import json
import re
import statistics
import sys
from pathlib import Path
from typing import Any, Optional

BAR = 0.30  # at least 30% lower
WAYS = ("none", "before", "during")


def slug(model: str) -> str:
    return re.sub(r"[^a-z0-9-]", "-", model)


def _med(values) -> Optional[float]:
    got = [v for v in values if v is not None]
    return round(statistics.median(got), 2) if got else None


def _load(path: Path) -> Optional[dict]:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def model_numbers(folder: Path, model: str) -> dict[str, Any]:
    """One model's numbers from its files in `folder`; a missing file leaves its numbers None ("not measured")."""
    s = slug(model)
    rows: list[dict] = []
    blocks = 0
    for path in sorted(folder.glob(f"first-sound-{s}-*.json")):
        got = _load(path)
        if got and got.get("model") == model:
            blocks += 1
            rows += [r for r in got.get("rows") or [] if r.get("way") in WAYS]
    out: dict[str, Any] = {"model": model, "blocks": blocks, "talks": len(rows)}
    for way in WAYS:
        mine = [r for r in rows if r["way"] == way]
        out[f"first_sound_{way}_s"] = _med(r["stt_s"] + r["first_sound_s"] for r in mine
                                           if r.get("first_sound_s") is not None and r.get("stt_s") is not None)
        out[f"talks_{way}"] = len(mine)
    out["decode_tps"] = _med(r.get("decode_tps") for r in rows)
    measured = _load(folder / f"measure-{s}.json") or {}
    row = next((m for m in measured.get("models") or [] if m.get("model") == model), None) or {}
    summary = row.get("summary") or {}
    out.update({"load_s": _round(row.get("load_s")), "memory_gb": row.get("loaded_gb"),
                "tokens_per_s": _round(summary.get("tokens_per_s")), "format_ok": summary.get("format_ok"),
                "persona_read_s": _round(summary.get("persona_read_s")), "measure_note": row.get("error") or row.get("note")})
    gaps = (_load(folder / f"gaps-{s}.json") or {}) if (folder / f"gaps-{s}.json").exists() else {}
    old = ((gaps.get("judged") or {}).get("old") or {}) if gaps.get("model") == model else {}
    out.update({"gap_talks": old.get("talks"), "talks_with_gap": old.get("talks_with_gap"),
                "gap_worst_s": old.get("gap_worst_s"), "gap_s": old.get("gap_s"), "dead_s": old.get("dead_s"),
                "gaps_tokens_per_s": old.get("tokens_per_s")})
    return out


def _round(v: Any) -> Optional[float]:
    return round(v, 2) if isinstance(v, (int, float)) else None


def judge(base: dict[str, Any], cand: dict[str, Any]) -> dict[str, Any]:
    """The speed bar for `cand` against `base`: first sound at least 30% lower, before and none. None: not measured."""
    out: dict[str, Any] = {}
    for way in ("before", "none"):
        b, c = base.get(f"first_sound_{way}_s"), cand.get(f"first_sound_{way}_s")
        out[f"{way}_lower"] = None if not b or c is None else round(1 - c / b, 3)
    lowers = [out["before_lower"], out["none_lower"]]
    out["speed_bar"] = None if None in lowers else all(x >= BAR for x in lowers)
    return out


def screen(base: dict[str, Any], cand: dict[str, Any]) -> Optional[str]:
    """Why `cand` is dropped before its first-sound blocks (measure.py's numbers only), or None to go on. Dropped: no
    numbers, its format kept on fewer than 5 of 7 turns, or writing no faster than the baseline's (a 30% lower first
    sound cannot come from a model that writes no faster)."""
    if cand.get("tokens_per_s") is None:
        return f"not measured by measure.py ({cand.get('measure_note') or 'no numbers'})"
    kept = re.fullmatch(r"(\d+)/(\d+)", str(cand.get("format_ok") or ""))
    if not kept or int(kept[1]) * 7 < 5 * int(kept[2]):
        return f"format kept {cand.get('format_ok')} (at least 5/7 needed)"
    if base.get("tokens_per_s") and cand["tokens_per_s"] <= base["tokens_per_s"]:
        return f"writes {cand['tokens_per_s']} tokens/s, no faster than {base['model']}'s {base['tokens_per_s']}"
    return None


def report(rows: list[dict[str, Any]], baseline: str, label: str = "") -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    base = next(r for r in rows if r["model"] == baseline)
    lines = [f"## Fast mind: each model against {baseline}, same runner{(' (' + label + ')') if label else ''}", "",
             "Ears + first sound, medians in seconds (reading ahead: none / before / during); Talks per way; writing speed "
             "(tokens/s: first_sound's median, then measure.py's); gaps as shipped (Talks with a gap over 0.1 s, worst "
             "gap, gaps per Talk, dead time); load (s), memory (GB, Ollama's /api/ps) and format kept (measure.py). "
             f"Bar: first sound at least {int(BAR * 100)}% lower than {baseline}'s, before and none.", "",
             "| model | none | before | during | Talks | tokens/s | gaps: Talks | worst gap | gaps per Talk | dead time | "
             "load | memory | format | before lower | none lower | speed bar |", "|" + "---|" * 16]
    for r in rows:
        j = judge(base, r) if r is not base else {"before_lower": None, "none_lower": None, "speed_bar": None}
        lines.append(
            f"| {r['model']} | {n(r['first_sound_none_s'])} | {n(r['first_sound_before_s'])} | {n(r['first_sound_during_s'])} | "
            f"{r['talks_before']}/{r['talks_none']}/{r['talks_during']} | {n(r['decode_tps'])} / {n(r['tokens_per_s'])} | "
            f"{n(r['talks_with_gap'])} of {n(r['gap_talks'])} | {n(r['gap_worst_s'])} | {n(r['gap_s'])} | {n(r['dead_s'])} | "
            f"{n(r['load_s'])} | {n(r['memory_gb'])} | {n(r['format_ok'])} | "
            f"{'baseline' if r is base else n(j['before_lower'])} | {'' if r is base else n(j['none_lower'])} | "
            f"{'' if r is base else {True: 'met', False: 'missed', None: 'not measured'}[j['speed_bar']]} |")
    lines += ["", "Not measured: the user's 6-core Intel Mac, the hops between machines, the Watch's playback."]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="mind_bakeoff")
    parser.add_argument("folder")
    parser.add_argument("--baseline", default="gemma3:4b")
    parser.add_argument("--models", default="", help="comma separated, the baseline among them (default: the baseline "
                                                     "and every model with a measure file)")
    parser.add_argument("--label", default="")
    parser.add_argument("--screen", default="", help="a candidate: exit 3 and say why when measure.py's numbers drop it")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    folder = Path(args.folder)
    if args.screen:
        why = screen(model_numbers(folder, args.baseline), model_numbers(folder, args.screen))
        text = f"{args.screen}: " + (f"dropped, {why}" if why else "goes on to the first-sound blocks")
        print(text)
        if args.summary:
            with open(args.summary, "a", encoding="utf-8") as f:
                f.write(text + "\n\n")
        return 3 if why else 0
    models = [m.strip() for m in args.models.split(",") if m.strip()]
    if not models:
        found = [(_load(p) or {}).get("models") or [] for p in sorted(folder.glob("measure-*.json"))]
        models = [m["model"] for got in found for m in got if m.get("model")]
    models = [args.baseline] + [m for m in dict.fromkeys(models) if m != args.baseline]
    rows = [model_numbers(folder, m) for m in models]
    base = rows[0]
    for r in rows[1:]:
        r["judged"] = judge(base, r)
    text = report(rows, args.baseline, args.label)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    if args.json:
        Path(args.json).write_text(json.dumps({"baseline": args.baseline, "label": args.label, "models": rows}, indent=1),
                                   encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
