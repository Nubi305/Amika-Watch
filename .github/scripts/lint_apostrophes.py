#!/usr/bin/env python3
"""Her memory's rules read his words with their apostrophe marks straightened (memory.py `straight`, MemoryRules.straight;
lead, round 15: the iPhone types ’, and "I can’t take it anymore" missed the distress words). This lint fails when a
rule could read around it, so a new pattern cannot bring the hole back:

memory.py
- `re.compile` only inside `_Rule` (whose search, match, fullmatch, finditer and sub read straightened text);
- a direct `re.search`/`match`/`fullmatch`/`findall`/`finditer`/`sub`/`split` whose pattern has an apostrophe reads a
  subject written with `straight(`;
- a comparison with a literal apostrophe has `straight(` on the other side, or its line carries `# straightened above`
  (its text was straightened where it was read).

MemoryRules.swift, MemoryStore.swift, BrainCare.swift (her turn's copy of stem and words; its other rules' known ’ replaces are
listed in KNOWN, for their owners)
- `NSRegularExpression(` only inside `PyRegex` (whose methods read straightened text);
- a line that compares with or looks for a literal "'" has `straight(` or `marks.contains` on it, or carries
  `// straightened above` (its text was straightened where it was read).

about_him.py, MemoryLearnAboutHim.swift (the learn call)
- the entry (`about_him`, `aboutHim`) straightens both the fact and his words before anything reads them.

Every file: no code handles one mark on its own (a ’ or \u2019 outside comments and docstrings, other than the table
of marks itself): that is a rule reading around the straightening.
"""
import ast
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PY = ROOT / "amika-brain/amika_brain/memory.py"
SWIFT = [ROOT / "AmikaCore/Sources/AmikaCore/MemoryRules.swift", ROOT / "AmikaCore/Sources/AmikaCore/MemoryStore.swift",
         ROOT / "AmikaCore/Sources/AmikaCore/BrainCare.swift"]
LEARN_PY = ROOT / "amika-brain/amika_brain/about_him.py"
LEARN_SWIFT = ROOT / "AmikaCore/Sources/AmikaCore/MemoryLearnAboutHim.swift"
MARKS = "\u2019\u2018\u00b4\u02bc\u02b9\u02bb\u2032\u201b\uff07"  # and the backtick, which code uses for itself
ESCAPES = re.compile(r"\\u\{?0*(?:2019|2018|b4|2bc|2b9|2bb|2032|201b|ff07)\}?", re.I)
RE_READS = {"search", "match", "fullmatch", "findall", "finditer", "sub", "split"}


def literal(node) -> str:
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return node.value
    if isinstance(node, ast.JoinedStr):
        return "".join(literal(v) for v in node.values)
    if isinstance(node, ast.BinOp):
        return literal(node.left) + literal(node.right)
    return ""


def python_findings(path: Path) -> list[str]:
    src = path.read_text()
    tree = ast.parse(src)
    out = []
    rule = next((n for n in tree.body if isinstance(n, ast.ClassDef) and n.name == "_Rule"), None)
    inside = set() if rule is None else {id(n) for n in ast.walk(rule)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and isinstance(node.func.value, ast.Name) \
                and node.func.value.id == "re":
            fn, line = node.func.attr, node.lineno
            if fn == "compile" and id(node) not in inside:
                out.append(f"{path.name}:{line}: re.compile outside _Rule: use _Rule(...)")
            if fn in RE_READS and node.args and "'" in literal(node.args[0]):
                subject = node.args[2] if fn == "sub" and len(node.args) > 2 else node.args[1] if len(node.args) > 1 else None
                if subject is None or "straight(" not in ast.get_source_segment(src, subject):
                    out.append(f"{path.name}:{line}: re.{fn} with an apostrophe in its pattern reads text not straightened")
        if isinstance(node, ast.Compare):
            parts = [node.left, *node.comparators]
            if any(literal(p) == "'" for p in parts) and not any("straight(" in ast.get_source_segment(src, p) for p in parts) \
                    and "# straightened above" not in src.splitlines()[node.lineno - 1]:
                out.append(f"{path.name}:{node.lineno}: a comparison with \"'\" on text not straightened")
    return out


def swift_findings(path: Path) -> list[str]:
    out, in_pyregex, depth = [], False, 0
    for n, line in enumerate(path.read_text().splitlines(), 1):
        if re.match(r"\s*(?:final )?class PyRegex\b", line):
            in_pyregex, depth = True, 0
        if in_pyregex:
            depth += line.count("{") - line.count("}")
            if depth <= 0 and "}" in line:
                in_pyregex = False
        if "NSRegularExpression(" in line and not in_pyregex:
            out.append(f"{path.name}:{n}: NSRegularExpression outside PyRegex")
        if re.search(r"""(?:==|!=)\s*"'"|"'"\s*(?:==|!=)|(?:pyHas|contains|hasSuffix|hasPrefix|pyEndsWith|pyStartsWith)\("'""", line) \
                and not re.search(r"straight\(|marks\.contains|// straightened above", line):
            out.append(f"{path.name}:{n}: a literal \"'\" read on text not straightened")
    return out


def python_marks(path: Path) -> list[str]:
    """A mark in a string of code: not a docstring, not the table of marks (`_MARKS = ...`)."""
    tree, out = ast.parse(path.read_text()), []
    skip = set()
    for node in ast.walk(tree):
        body = getattr(node, "body", None)
        if isinstance(body, list) and body and isinstance(body[0], ast.Expr) and isinstance(body[0].value, ast.Constant):
            skip.add(id(body[0].value))
        if isinstance(node, ast.Assign) and any(isinstance(n, ast.Name) and n.id == "_MARKS" for n in node.targets):
            skip |= {id(n) for n in ast.walk(node)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, str) and id(node) not in skip \
                and any(c in node.value for c in MARKS):
            out.append(f"{path.name}:{node.lineno}: a string of code with one apostrophe mark: straighten instead")
    return out


# BrainCare.swift's turn rules that read only ’ as ' today (lead, round 16: BrainCare.swift under the lint, these left to
# their owners): the Swift twins of context_guard.py (phone-turn), recall_care.py (his-life), story_care.py, canon_care.py
# and day_care.py. Each line by its text and how many times it may appear; any other mark in code fails, and these go
# when their owner moves them to MemoryRules.straight (and its Python twin to memory.straight).
KNOWN = {
    "BrainCare.swift": {
        'return String(String.UnicodeScalarView(flat)).replacingOccurrences(of: "’", with: "\'", options: .literal).pyLower.pySplit().joined(separator: " ")': 1,
        'let t = text.replacingOccurrences(of: "’", with: "\'", options: .literal)': 2,
        'return BrainRules.storySentence.findall(reply.replacingOccurrences(of: "’", with: "\'", options: .literal))': 1,
        'for sentence in BrainRules.canonSentence.findall(segment.text.replacingOccurrences(of: "’", with: "\'", options: .literal)) {': 1,
        'let sentence = sentenceIn.replacingOccurrences(of: "’", with: "\'", options: .literal)': 2,
    },
}


def swift_marks(path: Path) -> list[str]:
    out, table = [], False
    known = dict(KNOWN.get(path.name, {}))
    for n, line in enumerate(path.read_text().splitlines(), 1):
        code = line.split("//", 1)[0]
        table = table or "static let marks" in code
        if table:
            table = "]" not in code
            continue
        if known.get(line.strip(), 0) > 0:
            known[line.strip()] -= 1
            continue
        if any(c in code for c in MARKS) or ESCAPES.search(code):
            out.append(f"{path.name}:{n}: one apostrophe mark in code: straighten instead")
    return out


def entry_findings(path: Path, entry: str, swift: bool) -> list[str]:
    src = path.read_text()
    m = re.search((rf"func {entry}\(" if swift else rf"def {entry}\(") + r"[\s\S]*?(?=\n    (?:public |private )?(?:static )?func |\ndef |\Z)", src)
    body = m.group(0) if m else ""
    if not all(re.search(rf"straight\({arg}\)", body) for arg in ("fact", "said")):
        return [f"{path.name}: {entry} does not straighten both the fact and his words first"]
    return []


def main(argv: list[str]) -> int:
    py = Path(argv[1]) if len(argv) > 1 else PY
    swift = [Path(p) for p in argv[2:]] or SWIFT
    findings = python_findings(py) + [f for p in swift for f in swift_findings(p)]
    if len(argv) <= 1:
        findings += python_marks(py) + [f for p in swift for f in swift_marks(p)]
        findings += python_marks(LEARN_PY) + swift_marks(LEARN_SWIFT)
        findings += entry_findings(LEARN_PY, "about_him", False) + entry_findings(LEARN_SWIFT, "aboutHim", True)
        print(f"lint_apostrophes: {3 + len(swift)} files covered")
    for f in findings:
        print(f)
    print(f"lint_apostrophes: {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
