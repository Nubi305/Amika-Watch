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


def _app_parse_loop(tmp_path, swiftc_exit: int) -> tuple[int, str]:
    """Runs check_all's "app files parse" loop with a fake git (naming one file that exists and one that does not)
    and a fake swiftc that logs each file and exits with swiftc_exit."""
    import subprocess

    loop = re.search(r'step "app files parse"\s+bash -c \'(.*)\'\n', ALL).group(1)
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "git").write_text("#!/bin/sh\nprintf 'Here.swift\\nGone.swift\\n'\n")
    (bin_dir / "swiftc").write_text(f"#!/bin/sh\necho \"$2\" >> {tmp_path}/parsed\nexit {swiftc_exit}\n")
    for tool in ("git", "swiftc"):
        (bin_dir / tool).chmod(0o755)
    (tmp_path / "Here.swift").write_text("let x = 1\n")
    script = loop.replace("'\"$SWIFT\"'", str(bin_dir))
    run = subprocess.run(["bash", "-c", script], cwd=tmp_path, env={"PATH": f"{bin_dir}:/usr/bin:/bin"})
    parsed = (tmp_path / "parsed").read_text() if (tmp_path / "parsed").exists() else ""
    return run.returncode, parsed


def test_app_files_parse_skips_a_file_the_tree_lacks(tmp_path):
    # phone-mind, 2026-12-05: a branch that had fetched the lead but not merged it stopped on a file only the lead had.
    code, parsed = _app_parse_loop(tmp_path, swiftc_exit=0)
    assert code == 0
    assert parsed.split() == ["Here.swift"]


def test_app_files_parse_still_fails_on_a_file_that_does_not_parse(tmp_path):
    code, parsed = _app_parse_loop(tmp_path, swiftc_exit=1)
    assert code == 1
    assert parsed.split() == ["Here.swift"]
