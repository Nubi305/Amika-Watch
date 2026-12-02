"""Line coverage of AmikaCore's Sources from `swift test --enable-code-coverage` (spec 23.1-e, 24.5: 60% minimum).

Reads the llvm-cov export JSON that `swift test --show-codecov-path` names, counts only files under a `Sources/`
directory (tests and .build are left out), prints a per-file table and the total, and exits 1 under the gate.
Usage: python3 swift_coverage.py <codecov.json> [--fail-under 60] [--markdown summary.md]
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def source_files(report: dict) -> list[tuple[str, int, int]]:
    """(path from Sources/ on, lines covered, lines counted) for each source file, sorted by path."""
    rows = []
    for data in report.get("data", []):
        for f in data.get("files", []):
            name = f["filename"].replace("\\", "/")
            if "/.build/" in name or "/Sources/" not in name:
                continue
            lines = f["summary"]["lines"]
            rows.append((name[name.index("/Sources/") + 1:], int(lines["covered"]), int(lines["count"])))
    return sorted(rows)


def total(rows: list[tuple[str, int, int]]) -> float:
    count = sum(r[2] for r in rows)
    return 100.0 * sum(r[1] for r in rows) / count if count else 0.0


def table(rows: list[tuple[str, int, int]]) -> str:
    out = ["| File | Lines | Covered | % |", "|---|---:|---:|---:|"]
    for name, covered, count in rows:
        out.append(f"| {name} | {count} | {covered} | {100.0 * covered / count if count else 0:.1f} |")
    out.append(f"| **Total** | {sum(r[2] for r in rows)} | {sum(r[1] for r in rows)} | **{total(rows):.1f}** |")
    return "\n".join(out)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("report", type=Path)
    parser.add_argument("--fail-under", type=float, default=60.0)
    parser.add_argument("--markdown", type=Path)
    args = parser.parse_args(argv)
    rows = source_files(json.loads(args.report.read_text()))
    if not rows:
        print("swift_coverage: no Sources/ files in the report (wrong path, or coverage not enabled)")
        return 1
    text = table(rows)
    print(text)
    pct = total(rows)
    verdict = "PASS" if pct >= args.fail_under else "FAIL"
    line = f"AmikaCore line coverage {pct:.1f}% (gate {args.fail_under:.0f}%): {verdict}"
    print(line)
    if args.markdown:
        args.markdown.write_text(f"## Swift coverage\n\n{line}\n\n{text}\n")
    return 0 if verdict == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
