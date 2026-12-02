"""Run the day: `python -m dayinlife.run --mode stub|standin --out DIR` (from testkit/, in the Bridge's venv).
Writes scorecard.md, diary.md and results.json to DIR, and both markdown files to $GITHUB_STEP_SUMMARY when set.
Exit code 1 when an enforced line fails; 2 when the day could not start."""
from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
from pathlib import Path
from typing import Any, Optional

from .diary import diary
from .scenario import VARIANTS, Day, DayResult
from .scorecard import Line, failures, score, table
from .world import ModelOpenAmika, NetworkWatch, StubOpenAmika


def open_openamika(mode: str) -> Any:
    if mode == "stub":
        return StubOpenAmika()
    if mode == "standin":
        return ModelOpenAmika()
    raise ValueError(f"unknown mode {mode!r}: stub or standin")


def run_day(variant: str, openamika: Any, workdir: Path, mode: str, talk_timeout_s: int = 60) -> DayResult:
    """One variant of the day against a running OpenAmika (stand-in). Raises when the day cannot start or breaks."""
    reply_wer = None
    if mode == "standin":
        reply_wer = _reply_wer(openamika)
    with NetworkWatch() as net:
        day = Day(VARIANTS[variant], openamika, workdir, mode, talk_timeout_s, reply_wer)
        result = day.run()
    result.facts["off_pc"] = net.off_pc
    return result


def _reply_wer(openamika: Any):
    """Her spoken reply, heard back by the stand-in's own ear, against the words she meant (as the talk loop does)."""
    import httpx
    import talkloop

    def measure(pcm_file: Path, said: str) -> Optional[float]:
        try:
            heard = httpx.post(openamika.urls["gateway"] + "/api/v1/asr", timeout=120,
                               files={"files": ("reply.wav", talkloop.wav_of(pcm_file.read_bytes()), "audio/wav")})
            results = heard.json().get("result", [])
            return round(talkloop.wer(said, results[0]["text"] if results else ""), 3)
        except Exception:  # a number that could not be taken is "not measured", never a failed day
            return None

    return measure


def report(results: list[DayResult], mode: str, info: dict[str, Any]) -> tuple[str, str, list[Line]]:
    failed: list[Line] = []
    card = [f"## A day with Amika: scorecard ({mode})", "",
            f"Models: {json.dumps(info.get('models', {}), sort_keys=True)}. \"FAIL\" fails the run; \"fail (reported)\" is a number "
            "that is reported and not yet enforced (docs/DAY_IN_LIFE.md).", ""]
    story = [f"## A day with Amika: diary ({mode})", ""]
    for result in results:
        lines = score(result)
        failed += failures(lines)
        card += [f"### {result.variant.title}", "", table(lines), ""]
        story.append(diary(result))
    return "\n".join(card), "\n".join(story), failed


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", default=os.environ.get("DAY_IN_LIFE", "stub"), choices=["stub", "standin"])
    parser.add_argument("--out", default="dayinlife-out")
    parser.add_argument("--variant", action="append", choices=sorted(VARIANTS))
    args = parser.parse_args(argv)
    out = Path(args.out)
    try:
        openamika = open_openamika(args.mode)
    except Exception as error:
        print(f"A day with Amika could not start: {error}", file=sys.stderr)
        return 2
    results: list[DayResult] = []
    try:
        for name in args.variant or list(VARIANTS):
            with tempfile.TemporaryDirectory(prefix=f"day-{name}-") as work:
                results.append(run_day(name, openamika, Path(work), args.mode))
    except Exception as error:
        print(f"A day with Amika could not run: {type(error).__name__}: {error}", file=sys.stderr)
        return 2
    finally:
        openamika.stop()
    card, story, failed = write(results, args.mode, getattr(openamika, "info", {}), out)
    print(card)
    for item in failed:
        print(f"FAILED: {item.name}: {item.detail}", file=sys.stderr)
    return 1 if failed else 0


def write(results: list[DayResult], mode: str, info: dict[str, Any], out: Path) -> tuple[str, str, list[Line]]:
    """scorecard.md, diary.md and results.json in `out`; both markdown files on the job summary when there is one."""
    out.mkdir(parents=True, exist_ok=True)
    card, story, failed = report(results, mode, info)
    (out / "scorecard.md").write_text(card, encoding="utf-8")
    (out / "diary.md").write_text(story, encoding="utf-8")
    (out / "results.json").write_text(json.dumps([r.to_json() for r in results], indent=1, default=str), encoding="utf-8")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(card + "\n\n" + story + "\n")
    return card, story, failed


if __name__ == "__main__":
    sys.exit(main())
