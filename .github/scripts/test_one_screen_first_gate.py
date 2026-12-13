"""One ScreenFirstGate in the app: the crisis screen's own (crisis-reach's check on phone-meaning, docs/MEANING.md).

Meaning work gives way to a crisis read only through the gate the screen marks. A second gate built anywhere else
(the meaning encoder's default, an app helper) would let meaning run beside a screening without giving way. So
outside tests, the only place a ScreenFirstGate is made is CrisisScreen.swift's own default; everyone else is
handed that one.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MADE = re.compile(r"\bScreenFirstGate\s*(\.init)?\s*\(\s*\)")
ALLOWED = {"CrisisScreen.swift"}


def made_outside_tests(root: Path = ROOT) -> list[str]:
    found = []
    for path in root.rglob("*.swift"):
        rel = path.relative_to(root)
        parts = set(rel.parts)
        if ".build" in parts or any(p.endswith("Tests") or p == "Tests" for p in rel.parts) or path.name in ALLOWED:
            continue
        for n, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            code = line.split("//", 1)[0]
            if MADE.search(code):
                found.append(f"{rel}:{n}: {line.strip()}")
    return found


def test_no_second_gate_is_made_outside_tests_and_the_screen():
    assert made_outside_tests() == []


def test_the_check_finds_a_second_gate(tmp_path):
    (tmp_path / "AmikaPhone").mkdir()
    (tmp_path / "AmikaPhone" / "App.swift").write_text("let g = ScreenFirstGate()\nlet h = ScreenFirstGate.init()\n")
    (tmp_path / "Core").mkdir()
    (tmp_path / "Core" / "CrisisScreen.swift").write_text("init(gate: ScreenFirstGate = ScreenFirstGate()) {}\n")
    (tmp_path / "AmikaCoreTests").mkdir()
    (tmp_path / "AmikaCoreTests" / "T.swift").write_text("let g = ScreenFirstGate()\n")
    (tmp_path / "AmikaPhone" / "Ok.swift").write_text("let g = screen.gate // not ScreenFirstGate()\n")
    assert [f.split(":")[0] + ":" + f.split(":")[1] for f in made_outside_tests(tmp_path)] == [
        "AmikaPhone/App.swift:1", "AmikaPhone/App.swift:2"]
