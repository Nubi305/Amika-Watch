"""Helpers of the art-pack proof (.github/workflows/art-proof.yml, docs/ALIVE.md "Proof on a simulator").

    art_proof.py fetch BRIDGE_URL OUT_DIR      # key in BRIDGE_API_KEY
        What the real Bridge serves, for the Watch simulator (AmikaCore ArtPackSideload): GET /art/manifest into
        OUT_DIR/index.json, then every file of every watch target into OUT_DIR/<target>/<name>, each checked against
        the index's SHA-256 and size. Prints counts only.
    art_proof.py must-fail LOG PASSED_TEST FAILED_TEST MESSAGE
        The "no pack" phase: exit 0 only if the xcodebuild log shows PASSED_TEST passed, FAILED_TEST failed, and
        MESSAGE (the assertion's words) is in the log. That the check can fail is part of the proof.
    art_proof.py served BRIDGE_LOG
        Counts the Bridge's own request log: how often the app asked for the index and for files, by status.

Standard library only.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

NAME = re.compile(r"[a-z0-9][a-z0-9_\-]{0,95}\.png")
TARGET = re.compile(r"(phone|watch-\d{2})")


def http_get(url: str, key: str) -> bytes:
    if not url.startswith("http://127.0.0.1:"):  # the runner's own Bridge, nothing else
        raise ValueError("the proof only talks to a Bridge on 127.0.0.1")
    request = urllib.request.Request(url, headers={"X-API-Key": key})
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))  # never through a proxy
    with opener.open(request, timeout=30) as response:  # nosec B310: http://127.0.0.1 only, checked above
        return response.read()


def fetch(base: str, key: str, out: Path, get=http_get) -> tuple[int, int]:
    """Returns (watch targets, files written). Raises ValueError when the Bridge's answer does not hold together."""
    raw = get(f"{base}/art/manifest", key)
    index = json.loads(raw)
    if index.get("schema") != "amika-art-pack/1" or not isinstance(index.get("targets"), dict):
        raise ValueError("not an amika-art-pack/1 index")
    out.mkdir(parents=True, exist_ok=True)
    (out / "index.json").write_bytes(raw)
    targets = files = 0
    for target, entry in index["targets"].items():
        if TARGET.fullmatch(target) is None:
            raise ValueError("an index target with an odd name")
        if not target.startswith("watch-"):
            continue
        targets += 1
        folder = out / target
        folder.mkdir(exist_ok=True)
        for listed in entry["files"]:
            name = listed["name"]
            if name != "manifest.json" and NAME.fullmatch(name) is None:
                raise ValueError("an index file with an odd name")
            data = get(f"{base}/art/file/{target}/{name}", key)
            if len(data) != listed["bytes"] or hashlib.sha256(data).hexdigest() != listed["sha256"]:
                raise ValueError("a file does not match the index's size or SHA-256")
            (folder / name).write_bytes(data)
            files += 1
    if not targets:
        raise ValueError("the index has no watch target")
    return targets, files


def results(log: str) -> dict[str, str]:
    """Test name -> "passed" / "failed" / "skipped", from xcodebuild's `Test Case '-[Target.Class name]' passed` lines."""
    found: dict[str, str] = {}
    for name, verdict in re.findall(r"Test Case '-\[\S+ (\w+)\]' (passed|failed|skipped)", log):
        found[name] = verdict
    return found


def must_fail(log: str, passed: str, failed: str, message: str) -> list[str]:
    """What is wrong with the "no pack" phase; empty when it went as it must."""
    seen = results(log)
    problems = []
    if seen.get(passed) != "passed":
        problems.append(f"{passed}: {seen.get(passed, 'did not run')}, wanted passed")
    if seen.get(failed) != "failed":
        problems.append(f"{failed}: {seen.get(failed, 'did not run')}, wanted failed (the check cannot fail?)")
    if message not in log:
        problems.append(f"the log does not hold the assertion's words: {message!r}")
    return problems


def served(log: str) -> dict[str, int]:
    """`index 200`, `index 404`, `file 200`, ...: counts from the Bridge's JSON log lines."""
    counts: dict[str, int] = {}
    for line in log.splitlines():
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        path = entry.get("path") if isinstance(entry, dict) else None
        if not isinstance(path, str) or not path.startswith("/art/"):
            continue
        kind = "index" if path == "/art/manifest" else "file"
        key = f"{kind} {entry.get('status')}"
        counts[key] = counts.get(key, 0) + 1
    return counts


def main(argv: list[str]) -> int:
    if len(argv) == 3 and argv[0] == "fetch":
        try:
            targets, files = fetch(argv[1].rstrip("/"), os.environ.get("BRIDGE_API_KEY", ""), Path(argv[2]))
        except (ValueError, KeyError, TypeError, OSError, urllib.error.URLError) as problem:
            print(f"ART-PROOF fetch failed: {type(problem).__name__}: {problem}")
            return 1
        print(f"ART-PROOF fetched from the Bridge: {targets} watch targets, {files} files, every SHA-256 matched")
        return 0
    if len(argv) == 5 and argv[0] == "must-fail":
        problems = must_fail(Path(argv[1]).read_text(errors="replace"), argv[2], argv[3], argv[4])
        for problem in problems:
            print(f"ART-PROOF no-pack phase: {problem}")
        if not problems:
            print(f"ART-PROOF no-pack phase: {argv[2]} passed and {argv[3]} failed with {argv[4]!r}: the check can fail")
        return 1 if problems else 0
    if len(argv) == 2 and argv[0] == "served":
        if not Path(argv[1]).is_file():
            print(f"ART-PROOF no Bridge log at {argv[1]}: that phase did not run")
            return 0
        counts = served(Path(argv[1]).read_text(errors="replace"))
        print("ART-PROOF the Bridge's own log, /art requests by status: "
              + (", ".join(f"{k}: {v}" for k, v in sorted(counts.items())) or "none"))
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
