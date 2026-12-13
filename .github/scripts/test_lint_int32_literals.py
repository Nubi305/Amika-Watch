"""lint_int32_literals.py: a decimal literal over the real Watch's 32-bit Int needs a type that holds it on its line.

The first row is the line that broke the device build (lead Compile 49073528519); the rest are the shapes the rule
must flag, the forms it must accept, and what it says it does not read."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lint_int32_literals import DEFAULT, ROOT, findings, main  # noqa: E402

FLAGGED = {
    "the line that broke the device build": "out.append(alone ? [1_000_000_000_000 + whole * 1000 + frac, whole] : [])",
    "a plain let": "let big = 3000000000",
    "one over Int32's largest": "let n = 2147483648",
    "an Int by name": "let n: Int = 5_000_000_000",
    "a default argument": "func wait(limit: Int = 10_000_000_000) {}",
    "a comparison": "if count > 4_294_967_296 { return }",
    "over UInt32's largest with only UInt on the line": "let n: UInt = 4_294_967_296",
    "a comment naming a wide type does not hold it": "let n = 9_000_000_000 // an Int64 would hold this",
    "a string naming a wide type does not hold it": 'log("Int64", 9_000_000_000)',
    "after a block comment": "/* Double */ let n = 9_000_000_000",
}

ACCEPTED = {
    "Int32's largest": "let n = 2147483647",
    "small numbers": "let n = 1000 * 1000",
    "an Int64 annotation": "let n: Int64 = 1_000_000_000_000",
    "an Int64 cast": "let n = Int(truncatingIfNeeded: 1_000_000_000_000 as Int64)",
    "a UInt64 annotation": "public static let needed: UInt64 = 3_012_100_096",
    "a UInt32 that fits": "let n: UInt32 = 4_294_967_295",
    "a UInt that fits": "let n: UInt = 3_000_000_000",
    "a Double": "let n: Double = 5000000000",
    "a TimeInterval": "let far: TimeInterval = 9_999_999_999",
    "a decimal point": "let n = 5000000000.0",
    "an exponent": "let n = 5e12",
    "nanoseconds": "try await Task.sleep(nanoseconds: 3_000_000_000)",
    "the mark on the line": "let n = 9_000_000_000  // int32-lint: ok (never compiled for the Watch: #if os(iOS) above)",
    "the mark on the line above": "// int32-lint: ok (a UInt64 seed, typed where it is declared)\nseed = 9_000_000_000",
    "inside a string": 'let s = "call 18005550199000 now"',
    "inside a multi-line string": 'let s = """\n  3000000000\n  """',
    "inside a raw string": 'let s = #"a "quoted" 3000000000"#',
    "inside a line comment": "let n = 1 // 3000000000 would not fit",
    "inside a block comment": "let n = 1 /* 3000000000\n 9000000000 */",
    "part of a name": "let x3000000000 = 1",
    "a member after a dot": "let n = tuple.3000000000",
    # Not read, by the docstring: bit patterns are written for a sized type named somewhere else.
    "a hex bit pattern": "state &+= 0x9E37_79B9_7F4A_7C15",
    "a hash table's row": "0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,",
    "a binary literal": "let mask = 0b1111_1111_1111_1111_1111_1111_1111_1111_1111",
}


def write(tmp_path: Path, body: str) -> Path:
    file = tmp_path / "Sample.swift"
    file.write_text(body + "\n", encoding="utf-8")
    return file


@pytest.mark.parametrize("name", FLAGGED)
def test_flagged(tmp_path: Path, name: str) -> None:
    file = write(tmp_path, FLAGGED[name])
    assert len(findings(file)) >= 1, name
    assert main([str(file)]) == 1


@pytest.mark.parametrize("name", ACCEPTED)
def test_accepted(tmp_path: Path, name: str) -> None:
    file = write(tmp_path, ACCEPTED[name])
    assert findings(file) == [], name
    assert main([str(file)]) == 0


def test_a_finding_names_the_file_the_line_and_the_literal(tmp_path: Path) -> None:
    file = write(tmp_path, "let a = 1\nlet b = 7_000_000_000")
    (found,) = findings(file)
    assert found.startswith(f"{file}:2: ") and "7_000_000_000" in found and "int32-lint: ok" in found


def test_a_string_that_never_closes_blanks_only_its_line(tmp_path: Path) -> None:
    file = write(tmp_path, 'let s = "open\nlet n = 8_000_000_000')
    assert len(findings(file)) == 1


def test_a_folder_is_read_whole(tmp_path: Path) -> None:
    (tmp_path / "A").mkdir()
    (tmp_path / "A" / "One.swift").write_text("let n = 6_000_000_000\n", encoding="utf-8")
    (tmp_path / "A" / "Two.swift").write_text("let n = 6\n", encoding="utf-8")
    (tmp_path / "A" / "notes.txt").write_text("6000000000\n", encoding="utf-8")
    assert main([str(tmp_path / "A")]) == 1


def test_what_the_watch_compiles_is_what_is_read() -> None:
    """project.yml: the Watch app's sources are AmikaWatch and Shared, it embeds AmikaComplication, and it depends on
    the AmikaCore package; each of those folders exists and is in the default list."""
    assert set(DEFAULT) == {"AmikaCore/Sources", "AmikaWatch", "AmikaComplication", "Shared"}
    for folder in DEFAULT:
        assert (ROOT / folder).is_dir(), folder
    project = (ROOT / "project.yml").read_text(encoding="utf-8")
    start = project.index("\n  AmikaWatch:\n    type: application")
    watch = project[start:project.index("\n    settings:", start)]
    for needle in ("- AmikaWatch", "- Shared", "package: AmikaCore", "target: AmikaComplication"):
        assert needle in watch, needle


def test_the_repository_has_no_finding() -> None:
    assert main([]) == 0
