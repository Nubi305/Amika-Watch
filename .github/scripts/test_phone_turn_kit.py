"""AmikaPhoneTurnKit is the character eval's (the channel waits on her turn with a semaphore, on the eval's main thread):
no app links it. And check_all builds the eval's swift brain before the test that runs it (F-build-89)."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APPS = ("AmikaPhone", "AmikaWatch", "AmikaMac", "AmikaWidgets", "AmikaComplication", "Shared", "AmikaVoiceKit")


def test_no_app_links_or_imports_the_eval_kit():
    assert "AmikaPhoneTurnKit" not in (ROOT / "project.yml").read_text(encoding="utf-8")
    importing = [str(p.relative_to(ROOT)) for app in APPS for p in (ROOT / app).rglob("*.swift")
                 if re.search(r"^\s*(@testable\s+)?import\s+AmikaPhoneTurnKit\b", p.read_text(encoding="utf-8"), re.M)]
    assert importing == []


def test_check_all_builds_the_swift_brain_before_the_evals_pytest():
    lines = (ROOT / ".github/scripts/check_all.sh").read_text(encoding="utf-8").splitlines()
    built = next(i for i, l in enumerate(lines) if l.startswith('step "amika-phone-turn build"'))
    tested = next(i for i, l in enumerate(lines) if l.startswith('step "evals pytest"'))
    assert built < tested and "swift build --product amika-phone-turn" in lines[built]
