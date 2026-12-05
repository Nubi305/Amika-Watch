"""What llama-server read for each call, from Ollama's log with OLLAMA_DEBUG=1, joined to slot_check's Talks.

    python tools/llama_log.py OLLAMA_LOG --json slots-history.json [--summary FILE]
    python tools/llama_log.py OLLAMA_LOG --first-sound first-sound.json [--summary FILE]

For each llama-server task (one per chat): how the slot was chosen (LRU, LCP similarity), how long the prompt cache
restore took, where it resumed (the first `cached n_tokens`: tokens it did not read again), the tokens it read and
the milliseconds per token (`prompt eval time`), and whether it had to read the whole prompt again (SWA). A call with no
`prompt eval time` was stopped: `read_before_next` is how far it read, from where the next call resumed. With
--json (slot_check --history-only), the last tasks are joined to its Talks in order (it sends nothing else after the
warm-up), and the table gives both per Talk. Stop Ollama before reading its log: lines still buffered are missing.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from typing import Any, Iterable, Optional


def tasks(lines: Iterable[str]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    pending: dict[str, Any] = {}
    cur: Optional[dict[str, Any]] = None
    for line in lines:
        if "selected slot by" in line:
            pending["selected"] = "LCP" if "LCP" in line else "LRU"
        m = re.search(r"prompt cache restore took ([\d.]+) ms", line)
        if m:
            pending["restore_ms"] = float(m.group(1))
        m = re.search(r"task (\d+) \| new prompt.*task\.n_tokens = (\d+)", line)
        if m:
            cur = {"task": int(m.group(1)), "prompt_tokens": int(m.group(2)), "full_reread": False, **pending}
            pending = {}
            out.append(cur)
            continue
        if cur is None:
            continue
        if "forcing full prompt re-processing" in line:
            cur["full_reread"] = True
        m = re.search(r"cached n_tokens = (\d+)", line)
        if m and "resumed_at" not in cur:
            cur["resumed_at"] = int(m.group(1))
        m = re.search(r"prompt eval time =\s+([\d.]+) ms /\s+(\d+) tokens \(\s*([\d.]+) ms per token", line)
        if m:
            cur["read_tokens"], cur["read_ms"], cur["ms_per_token"] = int(m.group(2)), float(m.group(1)), float(m.group(3))
    return stopped(out)


def stopped(found: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """A call without `prompt eval time` was stopped (its client hung up). What it had read by then is where the next
    call resumed, when that is past where it began: `read_before_next` of its `to_read` (Intel run 47172521947: every
    stopped reading ahead read all of it, since closing the request does not stop the batch under way)."""
    for this, after in zip(found, found[1:] + [{}]):
        if "read_tokens" in this or "resumed_at" not in this:
            continue
        this["stopped"] = True
        this["to_read"] = this["prompt_tokens"] - this["resumed_at"]
        if "resumed_at" in after and not after.get("full_reread"):
            this["read_before_next"] = max(0, min(after["resumed_at"], this["prompt_tokens"]) - this["resumed_at"])
    return found


def join(talks: list[dict[str, Any]], found: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """The last len(talks) tasks, in order, onto the Talks; a Talk without its task (log cut short) gets none."""
    last = found[-len(talks):] if talks else []
    missing = len(talks) - len(last)
    return [{**t, **({"llama": last[i - missing]} if i >= missing else {})} for i, t in enumerate(talks)]


def join_calls(data: dict[str, Any], found: list[dict[str, Any]]) -> Optional[str]:
    """first_sound.py's rows onto llama-server's tasks by the index of each Talk's own request (`talk_call`; the tool
    counts every request that starts a task, from the warm-up on). When the log's tasks are not as many as the
    requests counted, nothing is joined: the reason is returned."""
    if data.get("calls") != len(found):
        return f"not joined: {len(found)} llama-server tasks in the log, {data.get('calls')} requests counted"
    for row in data.get("rows") or []:
        if row.get("talk_call") is not None and row["talk_call"] < len(found):
            row["llama"] = dict(found[row["talk_call"]])
            # a provisional Talk (listen-ahead) reads in pieces, then its reply: its read is all of their reads
            more = found[row["talk_call"] + 1: row["talk_call"] + int(row.get("talk_calls") or 1)]
            if more:
                mine = [row["llama"], *more]
                tokens = sum(int(k.get("read_tokens") or 0) for k in mine)
                ms = sum(float(k.get("read_ms") or 0) for k in mine)
                row["llama"].update(read_tokens=tokens, read_ms=round(ms, 1), requests=len(mine),
                                    ms_per_token=round(ms / tokens, 2) if tokens else None)
    return None


def _label(r: dict[str, Any]) -> str:
    """As first_sound.label: the tail (when rounds took them in turn), listen-ahead's old or new (when rounds took them
    in blocks), the way, and the start of a way "next"."""
    return " ".join(x for x in (r.get("tail"), r.get("listen") if "block" in r else None, r["way"],
                                r.get("start") if r["way"] == "next" else None) if x)


def report_first_sound(rows: list[dict[str, Any]]) -> str:
    """Per Talk and per tail and way: what llama-server read for the Talk's own request (after what its cache held)."""
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    groups = list(dict.fromkeys(_label(r) for r in rows))
    lines = ["## Her Talks' own reads (llama-server's counts)", "",
             "| round | Talk | tail and way | prompt tokens | resumed at | tokens read | read (ms) | ms per token |",
             "|---|---|---|---|---|---|---|---|"]
    for r in rows:
        k = r.get("llama") or {}
        lines.append(f"| {r['round']} | {r['talk']} | {_label(r)} | "
                     f"{n(k.get('prompt_tokens'))} | {n(k.get('resumed_at'))} | {n(k.get('read_tokens'))} | "
                     f"{n(k.get('read_ms'))} | {n(k.get('ms_per_token'))} |")
    lines += ["", "| tail and way | Talks | tokens read, median (min to max) | read (s), median | ms per token, median |",
              "|---|---|---|---|---|"]
    for g in groups:
        mine = [(r.get("llama") or {}) for r in rows if _label(r) == g]
        read = [k["read_tokens"] for k in mine if k.get("read_tokens") is not None]
        ms = _median(k.get("read_ms") for k in mine)
        lines.append(f"| {g} | {len(mine)} | {n(_median(read))}{f' ({min(read)} to {max(read)})' if read else ''} | "
                     f"{n(None if ms is None else round(ms / 1000, 2))} | {n(_median(k.get('ms_per_token') for k in mine))} |")
    return "\n".join(lines) + "\n"


def report(rows: list[dict[str, Any]]) -> str:
    def n(v: Any) -> str:
        return "not measured" if v is None else str(v)

    modes = list(dict.fromkeys(r["history"] for r in rows))
    lines = [f"## Her Talks: {' / '.join(modes)} (llama-server's own counts)", "",
             "| round | history | Talk | turns given | window dropped | first word (s) | prompt tokens | resumed at | "
             "tokens read | ms per token | slot | restore (ms) | read all again |", "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        k = r.get("llama") or {}
        lines.append(f"| {r['round']} | {r['history']} | {r['talk']} | {r['given']} | {'yes' if r['dropped'] else ''} | "
                     f"{n(r['first_word_s'])} | {n(k.get('prompt_tokens'))} | {n(k.get('resumed_at'))} | {n(k.get('read_tokens'))} | "
                     f"{n(k.get('ms_per_token'))} | {n(k.get('selected'))} | {n(k.get('restore_ms'))} | {'YES' if k.get('full_reread') else ''} |")
    lines += ["", "| history | Talks | first word, median (s) | tokens read, median | Talks after the first, tokens read, median |",
              "|---|---|---|---|---|"]
    for mode in modes:
        mine = [r for r in rows if r["history"] == mode]
        later = [r for r in mine if r["talk"] > 1]
        lines.append(f"| {mode} | {len(mine)} | {n(_median(r['first_word_s'] for r in mine))} | "
                     f"{n(_median((r.get('llama') or {}).get('read_tokens') for r in mine))} | "
                     f"{n(_median((r.get('llama') or {}).get('read_tokens') for r in later))} |")
    return "\n".join(lines) + "\n"


def _median(values: Iterable[Optional[float]]) -> Optional[float]:
    got = sorted(v for v in values if v is not None)
    if not got:
        return None
    mid = len(got) // 2
    return got[mid] if len(got) % 2 else round((got[mid - 1] + got[mid]) / 2, 2)


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="llama_log")
    parser.add_argument("log")
    parser.add_argument("--json", help="slot_check --history-only's output")
    parser.add_argument("--first-sound", help="first_sound.py --json's output: each Talk's own read joined to it")
    parser.add_argument("--summary")
    args = parser.parse_args(argv)
    with open(args.log, encoding="utf-8", errors="replace") as f:
        found = tasks(f)
    if args.json:
        with open(args.json, encoding="utf-8") as f:
            data = json.load(f)
        rows = join(data.get("history") or [], found)
        data["history"] = rows
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=1)
        text = report(rows) + f"\nllama-server tasks in the log: {len(found)}; Talks: {len(rows)}.\n"
    elif args.first_sound:
        with open(args.first_sound, encoding="utf-8") as f:
            data = json.load(f)
        why = join_calls(data, found)
        with open(args.first_sound, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=1)
        text = why + "\n" if why else report_first_sound(data.get("rows") or [])
    else:
        text = "\n".join(json.dumps(t) for t in found) + "\n"
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
