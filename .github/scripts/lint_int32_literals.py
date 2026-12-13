#!/usr/bin/env python3
"""Fails on a whole-number literal that does not fit the real Watch's Int (F-ci-147).

The Watch app is built for arm64_32, where Int and UInt are 32 bits. A literal over 2,147,483,647 that Swift reads as
an Int is a compile error there and nowhere else: Linux, macOS, the iPhone and both simulators are 64 bits, so the
whole Linux gate and every simulator test pass, and only the step "The Watch app for a real Watch (device build)" of a
Mac run fails (lead Compile 49073528519: `integer literal '1000000000000' overflows when stored into 'Int'`, from a
merge that needed no Mac run of its own because it touched no app file). AmikaCore is compiled into the Watch app
whole, so a file the Watch never calls still has to compile for it.

Read: every decimal whole-number literal in the Swift the Watch targets compile, outside strings and comments. A
literal is accepted when its line names a type that holds it:

  over 4,294,967,295:                Int64, UInt64, Double, Float, TimeInterval, Decimal, CGFloat, Duration units
  2,147,483,648 ... 4,294,967,295:   those, and UInt32, UInt

or when the line (or the line above) carries `// int32-lint: ok` with a sentence saying why it compiles.

What this does not read: a hex, octal or binary literal (a bit pattern, written for a sized type named somewhere else:
the hash tables), a constant sum or product that overflows 32 bits with small literals (`60 * 60 * 24 * 365 * 100`),
and a value that only overflows when the code runs. Those still need the Mac run's device build.

    python3 .github/scripts/lint_int32_literals.py [files or folders...]
        (default: AmikaCore/Sources, AmikaWatch, AmikaComplication, Shared)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaCore/Sources", "AmikaWatch", "AmikaComplication", "Shared")
INT_MAX = 2**31 - 1
UINT_MAX = 2**32 - 1
OPT_OUT = "int32-lint: ok"
WIDE = re.compile(r"\b(?:U?Int64|Double|Float(?:32|64|80)?|TimeInterval|Decimal|CGFloat|NSNumber"
                  r"|nanoseconds|microseconds|milliseconds|seconds)\b")
UNSIGNED = re.compile(r"\b(?:UInt32|UInt)\b")
LITERAL = re.compile(r"(?<![\w.])([0-9][0-9_]*)(?![\w]|\.[0-9])")
FLOAT_TAIL = re.compile(r"[eEpP][+-]?[0-9]")


def strip(text: str) -> list[str]:
    """The file's lines with comments and string contents blanked (lengths and line breaks kept)."""
    out, i, n = [], 0, len(text)
    depth = 0  # nested /* */
    while i < n:
        c, two, three = text[i], text[i:i + 2], text[i:i + 3]
        if depth:
            if two == "/*":
                depth, i = depth + 1, i + 2
                out.append("  ")
            elif two == "*/":
                depth, i = depth - 1, i + 2
                out.append("  ")
            else:
                out.append(c if c == "\n" else " ")
                i += 1
        elif two == "//":
            j = text.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif two == "/*":
            depth, i = 1, i + 2
            out.append("  ")
        elif three == '"""' or c == '"' or (c == "#" and re.match(r'#+"', text[i:])):
            hashes = len(re.match(r"#*", text[i:]).group(0))
            quote = '"""' if text[i + hashes:i + hashes + 3] == '"""' else '"'
            close = quote + "#" * hashes
            j = i + hashes + len(quote)
            while j < n:
                if not hashes and text[j] == "\\":
                    j += 2
                    continue
                if text.startswith(close, j):
                    break
                if quote == '"' and text[j] == "\n":
                    break  # an unclosed one-line string: stop at the line's end
                j += 1
            end = min(n, j + len(close)) if text.startswith(close, j) else j
            out.append("".join(ch if ch == "\n" else " " for ch in text[i:end]))
            i = end
        else:
            out.append(c)
            i += 1
    return "".join(out).split("\n")


def value(literal: str) -> int:
    return int(literal.replace("_", ""))


def findings(path: Path) -> list[str]:
    raw = path.read_text(encoding="utf-8").split("\n")
    code = strip("\n".join(raw))
    out = []
    for number, line in enumerate(code, 1):
        for m in LITERAL.finditer(line):
            literal = m.group(1)
            if FLOAT_TAIL.match(line[m.end():]):
                continue  # 1e12, 5E3: a floating-point literal
            n = value(literal)
            if n <= INT_MAX:
                continue
            marked = OPT_OUT in raw[number - 1] or (number > 1 and OPT_OUT in raw[number - 2])
            held = WIDE.search(line) or (n <= UINT_MAX and UNSIGNED.search(line))
            if marked or held:
                continue
            shown = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
            out.append(f"{shown}:{number}: the literal {literal} does not fit the real Watch's 32-bit Int: name a "
                       f"64-bit type on its line (for example `{literal} as Int64`), or mark the line "
                       f"`// {OPT_OUT}` with the reason")
    return out


def main(argv: list[str]) -> int:
    targets = [Path(a) for a in argv] or [ROOT / d for d in DEFAULT]
    files: list[Path] = []
    for target in targets:
        target = target if target.is_absolute() else Path.cwd() / target
        if target.is_dir():
            files += sorted(target.rglob("*.swift"))
        elif target.suffix == ".swift" and target.exists():
            files.append(target)
    problems = [line for f in files for line in findings(f)]
    for line in problems:
        print(line)
    print(f"lint_int32_literals: {len(files)} file(s), {len(problems)} finding(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
