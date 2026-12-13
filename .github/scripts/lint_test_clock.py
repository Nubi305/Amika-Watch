#!/usr/bin/env python3
"""Finds a test that leans on the real clock through a default: a call to an AmikaCore function or init whose clock
parameter defaults to now (`now: Date = Date()`, `at now: TimeInterval = Date().timeIntervalSince1970`) made without
passing that clock. Such a test passes today and fails on the day a dated fixture falls out of a window (the outbox's
one-week limit: a test dated its turns "2026-12-02" and began failing on 2026-12-10; lead, 2026-12-12).

The list of functions keeps itself: every `func` or `init` in AmikaCore/Sources with a parameter of type Date,
TimeInterval or Double whose default reads the clock is read from the source each run. A call in AmikaCore/Tests is
matched to one by its name (an init by its type's name) and its argument labels; a method call's receiver is matched to
the type when the test file shows the variable's type, and otherwise only when the name is the Sources' one function
of that name and the call's labels fit it. A call that only needs "some time" says so on its line or the line above:
`// clock-lint: <why the real clock is fine here>`, or is listed in ALLOW below with its reason (lead, 2026-12-12: the
four calls on the lead that only need "some time"). check_all runs it: a new call that leans on the clock fails the
gate, and so does an ALLOW entry that no longer matches a call.

    python3 .github/scripts/lint_test_clock.py [--report] [files or folders...]   (default: AmikaCore/Tests)

--report prints every flagged call and exits 0 (the count before the lint gates)."""
from __future__ import annotations

import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "AmikaCore/Sources"
DEFAULT = ("AmikaCore/Tests",)
OPT_OUT = "clock-lint:"
# (test file, the call's line as it stands, stripped, why the real clock is fine there)
ALLOW = (
    ("AmikaCore/Tests/AmikaCoreTests/ErrorMatrixAndAccessibilityTests.swift",
     '#expect(AccessibilityText.label(.digest, AccessibilityContext(needsReply: 2)) == "Digest, 2 need reply")',
     "no digest time is given, so the clock is not read"),
    ("AmikaCore/Tests/AmikaCoreTests/BridgeOpsV15Tests.swift", "let export = try await client.exportData()",
     "the clock only names the file, and the name is not read"),
    ("AmikaCore/Tests/AmikaCoreTests/BridgeOpsV15Tests.swift",
     "await #expect(throws: BridgeError.unauthorized) { _ = try await client.exportData() }", "it throws first"),
    ("AmikaCore/Tests/AmikaCoreTests/BridgeOpsV15Tests.swift",
     "await #expect(throws: BridgeError.invalidResponse) { _ = try await client.exportData() }", "it throws first"),
    ("AmikaCore/Tests/AmikaCoreTests/EasySetupTests.swift",
     '#expect(BridgeStatusReport.message(apiKey: key, bridgeUp: up, brainUp: up) == nil, "key \'\\(key)\'")',
     "no key: it returns nil before the time is used (the lead's c35d6931, met on merging 8b45e99c)"),
)
CLOCK_DEFAULT = re.compile(r"^\s*(?:(\w+)\s+)?(\w+)\s*:\s*(?:Date|TimeInterval|Double)\s*=\s*"
                           r"(?:Date\(\)(?:\.timeIntervalSince1970)?|Date\.now|\.now)\s*$")
DECL = re.compile(r"\b(?:func\s+(\w+)|(init))\s*(?:<[^>]*>)?\s*\(")
TYPE_DECL = re.compile(r"^(\s*)(?:@\w+\s+)*(?:(?:public|private|fileprivate|internal|open|final|indirect)\s+)*"
                       r"(?:struct|class|actor|enum|extension)\s+(\w+)")
STRING = re.compile(r'"(?:\\.|[^"\\])*"')


@dataclass(frozen=True)
class Clocked:
    owner: str
    name: str        # "init" for an initializer
    labels: tuple    # external labels in order ("_" for none)
    clock: str       # the clock parameter's external label
    where: str
    required: tuple = ()  # the labels of the parameters with no default


def split_top(text: str) -> list[str]:
    """Splits an argument or parameter list at its top-level commas."""
    out, depth, cur, quote = [], 0, "", False
    for ch in text:
        if ch == '"':
            quote = not quote
        if not quote:
            if ch in "([{<":
                depth += 1
            elif ch in ")]}>":
                depth -= 1
            elif ch == "," and depth == 0:
                out.append(cur)
                cur = ""
                continue
        cur += ch
    return out + ([cur] if cur.strip() else [])


def balanced(text: str, start: int) -> tuple[str, int] | None:
    """The text inside the parenthesis opening at `start`, and the index after its close."""
    depth, quote, i = 0, False, start
    while i < len(text):
        ch = text[i]
        if ch == "\\" and quote:
            i += 2
            continue
        if ch == '"':
            quote = not quote
        elif not quote:
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    return text[start + 1:i], i + 1
        i += 1
    return None


def owner_at(lines: list[str], line_no: int) -> str:
    indent = len(lines[line_no]) - len(lines[line_no].lstrip())
    for j in range(line_no - 1, -1, -1):
        m = TYPE_DECL.match(lines[j])
        if m and len(m.group(1)) < indent:
            return m.group(2)
    return ""


def clocked_functions() -> list[Clocked]:
    found = []
    for path in sorted(SOURCES.rglob("*.swift")):
        text = path.read_text()
        lines = text.split("\n")
        for m in DECL.finditer(text):
            inside = balanced(text, m.end() - 1)
            if inside is None:
                continue
            params = [p.split("//")[0] for p in split_top(inside[0].replace("\n", " "))]
            labels, required, clock = [], [], None
            for p in params:
                head = p.split(":")[0].split()
                label = head[0] if head else "_"
                labels.append(label)
                if "=" not in p.split(":", 1)[-1]:
                    required.append(label)
                c = CLOCK_DEFAULT.match(p)
                if c:
                    clock = c.group(1) or c.group(2)
            if clock and clock != "_":
                line_no = text.count("\n", 0, m.start())
                found.append(Clocked(owner_at(lines, line_no), m.group(1) or "init", tuple(labels), clock,
                                     f"{path.relative_to(ROOT)}:{line_no + 1}", tuple(required)))
    return found


def call_labels(args: str) -> list[str]:
    out = []
    for a in split_top(args):
        m = re.match(r"\s*(\w+)\s*:(?!:)", a)
        out.append(m.group(1) if m else "_")
    return out


def fits(decl: Clocked, labels: list[str]) -> bool:
    """The call's labels are the declaration's in order, with defaulted ones left out, and every parameter with no
    default is given (another overload otherwise)."""
    if any(labels.count(r) < list(decl.required).count(r) for r in set(decl.required)):
        return False
    want = list(decl.labels)
    i = 0
    for label in labels:
        while i < len(want) and want[i] != label:
            i += 1
        if i == len(want):
            return False
        i += 1
    return True


def types_in(text: str) -> dict[str, str]:
    """Variable name -> type, as a test file shows it."""
    out = {}
    for m in re.finditer(r"\b(?:let|var)\s+(\w+)\s*(?::\s*(\w+))?\s*=\s*(?:try\s+|await\s+)*(\w+)?", text):
        name, annotated, value = m.groups()
        if annotated:
            out[name] = annotated
        elif value and value[:1].isupper():
            out[name] = value
    for m in re.finditer(r"\b(?:let|var)\s+\(([^)]*)\)\s*=", text):
        pass  # tuples are not followed
    return out


def func_counts() -> dict[str, int]:
    counts: dict[str, int] = {}
    for path in SOURCES.rglob("*.swift"):
        for m in re.finditer(r"\bfunc\s+(\w+)", path.read_text()):
            counts[m.group(1)] = counts.get(m.group(1), 0) + 1
    return counts


def flagged(paths: list[Path], decls: list[Clocked]) -> list[tuple[str, int, str, Clocked]]:
    counts = func_counts()
    by_name: dict[str, list[Clocked]] = {}
    for d in decls:
        by_name.setdefault(d.owner if d.name == "init" else d.name, []).append(d)
    out = []
    for path in paths:
        text = path.read_text()
        lines = text.split("\n")
        types = types_in(text)
        for name, options in by_name.items():
            for m in re.finditer(r"(?<![\w.])" + re.escape(name) + r"\s*\(" if options[0].name == "init"
                                 else r"([\w.)\]?!]*)\.\s*" + re.escape(name) + r"\s*\(", text):
                line_no = text.count("\n", 0, m.start())
                line = lines[line_no]
                code = STRING.sub('""', line).split("//")[0]
                if name not in code or OPT_OUT in line or (line_no and OPT_OUT in lines[line_no - 1]):
                    continue
                if re.match(r"\s*(?:public\s+|private\s+|static\s+|mutating\s+)*func\b", line):
                    continue
                inside = balanced(text, m.end() - 1)
                if inside is None:
                    continue
                labels = call_labels(inside[0])
                for d in options:
                    if d.name != "init":
                        receiver = (m.group(1) or "").rstrip("?!").split(".")[-1]
                        known = types.get(receiver) or (receiver if receiver[:1].isupper() else None)
                        unique = counts.get(d.name, 0) == 1  # the one func of that name in all of Sources
                        if known is not None and known != d.owner:
                            continue
                        if known is None and not (unique and fits(d, labels) and (len(d.labels) == 1 or
                                                                                   any(l != "_" for l in labels))):
                            continue
                    if not fits(d, labels):
                        continue
                    if d.name == "init" and len(d.labels) > 1 and d.labels[0] not in labels:
                        continue  # another init of the type (its first parameter is the one it is called by)
                    if d.clock not in labels:
                        out.append((str(path.relative_to(ROOT)) if path.is_relative_to(ROOT) else str(path), line_no + 1,
                                    line.strip(), d))
                    break
    return out


def main(argv: list[str]) -> int:
    report = "--report" in argv
    targets = [a for a in argv if a != "--report"] or list(DEFAULT)
    paths = []
    for t in targets:
        p = ROOT / t
        paths += sorted(p.rglob("*.swift")) if p.is_dir() else [p]
    decls = clocked_functions()
    found = flagged(paths, decls)
    allowed = {(f, t) for f, t, _ in ALLOW}
    hits = [h for h in found if (h[0], h[2]) not in allowed]
    stale = [] if [a for a in argv if a != "--report"] else sorted(allowed - {(h[0], h[2]) for h in found})
    print(f"lint_test_clock: {len(decls)} functions default to the real clock: "
          + ", ".join(f"{d.owner}.{d.name}({d.clock}:)" for d in decls))
    for file, line, text, d in hits:
        print(f"{file}:{line}: {d.owner}.{d.name} without {d.clock}: ({d.where}): {text[:120]}")
    for file, text in stale:
        print(f"{file}: ALLOW entry matches no call any more: {text[:120]}")
    print(f"lint_test_clock: {len(hits)} test call(s) lean on the real clock ({len(found) - len(hits)} allowed, "
          f"{len(stale)} stale allow entries)")
    return 0 if report or not (hits or stale) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
