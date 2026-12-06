#!/usr/bin/env python3
"""Fails on a test wait bounded below 600 s (F-ci-113), and on a test that starts its work on a global queue.

A test that waits for something to happen must poll and give up only after 600 s: a busy CI runner can be more than a
minute late, and a short bound turns that lateness into a red run nobody can reproduce (lead's rule, 2026-12-06). The
wait still ends as soon as the thing happens, so a long bound costs nothing on a good run. Three shapes are read:

  for _ in 0..<N where <cond> { ... sleep(X) }   or a `for _ in 0..<N {` whose body sleeps and breaks:  N x X < 600 s
  while <cond> && Date().timeIntervalSince(t) < n   (and `while ... < n` deadlines written that way):     n < 600
  <semaphore or group>.wait(timeout: .now() + n)                                                           n < 600

A wait that expects `.timedOut` is a check that something did NOT happen, and is left alone. A short bound that is the
point of the test (it must happen at once) is marked on its line or the line above with `// wait-lint: timing` and a
sentence saying why. Single sleeps outside a loop are pacing, not waits, and are not read.

A global queue in a test: `DispatchQueue.global(...)` in test code (not in a string or a comment). swift-testing runs
tests on Swift concurrency's pool, one thread per core, and a test that blocks holds its thread; on GitHub's 3-core
macOS runner three tests blocked at once, each waiting for a block they had put on a global queue, the queues got no
thread while the pool's were held, and the run stood still (Compile run 47679608659's stack sample). What a test waits
for starts on a thread of its own (`OffPool.start`, AmikaCoreTests/OffPool.swift), and a body that blocks runs in
`OffPool.run`. A deliberate use is marked `// wait-lint: queue` with a sentence saying why.

    python3 .github/scripts/lint_test_waits.py [files or folders...]   (default: AmikaCore/Tests)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaCore/Tests",)
LIMIT = 600.0
OPT_OUT = "wait-lint: timing"
QUEUE_OPT_OUT = "wait-lint: queue"
GLOBAL_QUEUE = re.compile(r"\bDispatchQueue\s*\.\s*global\s*\(")
STRING = re.compile(r'"(?:\\.|[^"\\])*"')

NUM = r"([0-9][0-9_]*(?:\.[0-9_]+)?)"
LOOP = re.compile(r"\bfor\s+_\s+in\s+0\s*\.\.<\s*" + NUM + r"\s*(where\b[^{]*)?\{")
SLEEPS = (
    (re.compile(r"Task\.sleep\(\s*for:\s*\.seconds\(\s*" + NUM + r"\s*\)"), 1.0),
    (re.compile(r"Task\.sleep\(\s*for:\s*\.milliseconds\(\s*" + NUM + r"\s*\)"), 1e-3),
    (re.compile(r"Task\.sleep\(\s*nanoseconds:\s*" + NUM), 1e-9),
    (re.compile(r"Thread\.sleep\(\s*forTimeInterval:\s*" + NUM), 1.0),
    (re.compile(r"\busleep\(\s*" + NUM), 1e-6),
)
DEADLINE = re.compile(r"\bwhile\b.*timeIntervalSince(?:Now)?\([^)]*\)\s*<\s*" + NUM)
SEMAPHORE = re.compile(r"\.wait\(\s*timeout:\s*\.now\(\)\s*\+\s*(?:\.seconds\()?\s*" + NUM)


def number(text: str) -> float:
    return float(text.replace("_", ""))


def code(line: str) -> str:
    return line.split("//", 1)[0]


def body(lines: list[str], start: int, column: int) -> str:
    """The loop's body: from its `{` to the matching `}` (strings and comments are not special-cased)."""
    depth, out = 0, []
    for number_, line in enumerate(lines[start:], start):
        text = code(line)[column:] if number_ == start else code(line)
        for i, ch in enumerate(text):
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    out.append(text[: i + 1])
                    return "\n".join(out)
        out.append(text)
    return "\n".join(out)


def sleep_seconds(text: str) -> float | None:
    for pattern, scale in SLEEPS:
        found = pattern.search(text)
        if found:
            return number(found.group(1)) * scale
    return None


def opted_out(lines: list[str], index: int) -> bool:
    return OPT_OUT in lines[index] or (index > 0 and OPT_OUT in lines[index - 1])


def problems(text: str) -> list[tuple[int, str, float]]:
    """(line number, the line, the bound in seconds) for each wait bounded below 600 s."""
    lines = text.split("\n")
    found: list[tuple[int, str, float]] = []
    for index, line in enumerate(lines):
        if opted_out(lines, index):
            continue
        plain = code(line)
        loop = LOOP.search(plain)
        if loop:
            inside = body(lines, index, loop.end() - 1)
            per = sleep_seconds(inside)
            polls = loop.group(2) is not None or re.search(r"\bbreak\b|\breturn\b", inside) is not None
            if per is not None and polls:
                bound = number(loop.group(1)) * per
                if bound < LIMIT:
                    found.append((index + 1, line.strip(), bound))
            continue
        deadline = DEADLINE.search(plain)
        if deadline and number(deadline.group(1)) < LIMIT:
            found.append((index + 1, line.strip(), number(deadline.group(1))))
            continue
        semaphore = SEMAPHORE.search(plain)
        if semaphore and number(semaphore.group(1)) < LIMIT and ".timedOut" not in plain:
            found.append((index + 1, line.strip(), number(semaphore.group(1))))
    return found


def global_queues(text: str) -> list[tuple[int, str]]:
    """(line number, the line) for each global queue used in test code: not in a string literal, not in a comment."""
    lines = text.split("\n")
    found: list[tuple[int, str]] = []
    for index, line in enumerate(lines):
        if QUEUE_OPT_OUT in line or (index > 0 and QUEUE_OPT_OUT in lines[index - 1]):
            continue
        if GLOBAL_QUEUE.search(code(STRING.sub('""', line))):
            found.append((index + 1, line.strip()))
    return found


def main(argv: list[str]) -> int:
    targets = [Path(a) for a in argv] or [ROOT / d for d in DEFAULT]
    files = [f for t in targets for f in ([t] if t.is_file() else sorted(t.rglob("*.swift")) if t.is_dir() else [])]
    bad = 0
    for file in files:
        for line_number, line, bound in problems(file.read_text(encoding="utf-8")):
            bad += 1
            shown = file.relative_to(ROOT) if file.is_relative_to(ROOT) else file
            print(f"{shown}:{line_number}: a test wait bounded at {bound:g} s, under {LIMIT:g} s: poll until it happens "
                  f"and give up at 600 s, or mark a deliberate short bound `// {OPT_OUT}` with why: {line}")
    queues = 0
    for file in files:
        for line_number, line in global_queues(file.read_text(encoding="utf-8")):
            queues += 1
            shown = file.relative_to(ROOT) if file.is_relative_to(ROOT) else file
            print(f"{shown}:{line_number}: a test puts its work on a global queue: start it on a thread of its own "
                  f"(OffPool.start) and block only inside OffPool.run, or mark a deliberate use `// {QUEUE_OPT_OUT}` "
                  f"with why: {line}")
    if bad:
        print(f"{bad} short test wait(s)")
    if queues:
        print(f"{queues} global queue(s) in tests")
    return 1 if bad or queues else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
