"""check_all.sh runs every Linux check of ci.yml (the lead missed the Bridge suite once and bandit once, 2026-12-03)."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CI = (ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8")
ALL = (ROOT / ".github" / "scripts" / "check_all.sh").read_text(encoding="utf-8")


def test_every_lint_and_check_ci_runs_is_in_check_all():
    for script in sorted(set(re.findall(r"\.github/scripts/((?:lint_|check_)\w+\.py)", CI))):
        assert script in ALL, f"ci.yml runs {script}; check_all.sh does not"


def test_the_scanners_and_suites_are_there():
    for word in ("bandit", "pip_audit", "pytest tests/", "swift test", "amika-brain", ".github/scripts", "swiftc -parse",
                 "testkit/evals/tests"):
        assert word in ALL, word


def test_a_half_filled_venv_stops_with_the_install_command():
    assert "import cryptography, bandit, pip_audit, pytest, fastapi" in ALL
    assert "pip install -q -r requirements.txt -r requirements-dev.txt" in ALL


def test_every_pytest_target_ci_runs_is_in_check_all():
    # ci.yml's art pytest was not here, and a merge that broke it passed check_all (lead run 47296620287).
    targets = set(re.findall(r"python -m pytest ([\w./-]+)", CI))
    assert targets, "no pytest targets found in ci.yml"
    for target in sorted(targets):
        assert re.search(rf"pytest[^\n]* {re.escape(target)}", ALL), f"ci.yml runs pytest {target}; check_all.sh does not"
