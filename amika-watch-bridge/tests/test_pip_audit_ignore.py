"""Every advisory in pip-audit-ignore.txt must stay unreachable; the gate and CI must read the same list (RT-12)."""
from __future__ import annotations

import os
import re
import subprocess
from pathlib import Path

BRIDGE = Path(__file__).resolve().parents[1]
ROOT = BRIDGE.parent
IGNORE = BRIDGE / "pip-audit-ignore.txt"
# Code the Bridge ships or runs: not the tests, not the virtual environment.
SHIPPED = [BRIDGE / "bridge", BRIDGE / "studio", BRIDGE / "main.py"]


def ignored_ids() -> list[str]:
    return [m.group(1) for line in IGNORE.read_text().splitlines() if (m := re.match(r"^([A-Z][A-Z0-9-]*) ", line))]


def shipped_python() -> list[Path]:
    files: list[Path] = []
    for p in SHIPPED:
        files += [p] if p.is_file() else sorted(p.rglob("*.py"))
    return files


def test_each_ignored_advisory_has_a_reason_and_a_security_row():
    ids = ignored_ids()
    assert ids, "pip-audit-ignore.txt lists no advisory; delete the file and the --ignore-vuln plumbing instead"
    security = (ROOT / "docs" / "SECURITY.md").read_text()
    for vid in ids:
        assert vid in security, f"{vid} is ignored by pip-audit but has no row in docs/SECURITY.md"


def test_pillow_imagemath_is_never_used_while_its_advisory_is_ignored():
    if "CVE-2026-137940" not in ignored_ids():
        return
    pattern = re.compile(r"\bImageMath\b|lambda_eval|unsafe_eval")
    users = [str(p.relative_to(ROOT)) for p in shipped_python() if pattern.search(p.read_text(errors="ignore"))]
    assert not users, (
        "Pillow's ImageMath is used, so CVE-2026-137940 (INT32_MIN / -1 traps) may be reachable: "
        f"stop ignoring it in pip-audit-ignore.txt or remove the use: {users}"
    )


def test_the_gate_and_ci_run_the_one_pip_audit_script():
    gate = (ROOT / ".github" / "scripts" / "check_all.sh").read_text()
    ci = (ROOT / ".github" / "workflows" / "ci.yml").read_text()
    for text, name in ((gate, "check_all.sh"), (ci, "ci.yml")):
        assert "pip_audit.sh" in text, f"{name} does not run .github/scripts/pip_audit.sh"
        direct = [l for l in text.splitlines() if re.search(r"pip[-_]audit\s+-r\b", l)]
        assert not direct, f"{name} runs pip-audit directly, around the shared ignore list: {direct}"


def test_the_script_passes_every_ignored_id_from_any_directory(tmp_path):
    # The gate once expanded the list from the repository root, found no file and ignored nothing (batch64's gate).
    script = ROOT / ".github" / "scripts" / "pip_audit.sh"
    out = subprocess.run(
        ["bash", str(script)], cwd=tmp_path, env={**os.environ, "PIP_AUDIT": "echo"},
        capture_output=True, text=True, check=True,
    ).stdout
    assert "-r requirements.txt" in out
    for vid in ignored_ids():
        assert f"--ignore-vuln {vid}" in out, f"{vid} is listed but the script does not pass it: {out!r}"
