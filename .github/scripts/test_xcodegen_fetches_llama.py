"""Every job that runs xcodegen fetches MindLlama's XCFramework first (D-271).

project.yml's MindLlama package is a binary target at AmikaCore/MindLlama/Vendor/llama.xcframework, a git-ignored
folder tools/mind/fetch_llama_xcframework.sh makes. Without it package resolution fails for every scheme in the
project, the Watch's included. So in each workflow job, a step that runs xcodegen must come after a step that runs
the fetch script.
"""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"
FETCH = "tools/mind/fetch_llama_xcframework.sh"
# `xcodegen` or `xcodegen generate` as a command of its own (not `brew install xcodegen`, install_xcodegen.sh, or a
# path to the binary's folder).
XCODEGEN = re.compile(r"^\s*(\S*/)?xcodegen(\s+generate)?(\s.*)?$")


def runs_xcodegen(script: str) -> bool:
    for line in script.splitlines():
        line = line.split("#", 1)[0].rstrip()
        if not line or "install" in line or "GITHUB_PATH" in line:
            continue
        if XCODEGEN.match(line):
            return True
    return False


def problems(workflows: Path) -> list[str]:
    found = []
    for path in sorted(workflows.glob("*.yml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        for job_name, job in (doc.get("jobs") or {}).items():
            fetched = False
            for i, step in enumerate(job.get("steps") or []):
                script = step.get("run") or ""
                if FETCH in script:
                    fetched = True
                if runs_xcodegen(script) and not fetched:
                    found.append(f"{path.name} job {job_name} step {i} ({step.get('name', 'unnamed')}): xcodegen "
                                 f"without {FETCH} before it")
    return found


def test_every_xcodegen_comes_after_the_fetch():
    assert problems(WORKFLOWS) == []


def test_a_job_without_the_fetch_is_caught(tmp_path):
    (tmp_path / "w.yml").write_text(
        "jobs:\n"
        "  a:\n"
        "    steps:\n"
        "      - run: .github/scripts/install_xcodegen.sh\n"
        "      - name: Generate\n"
        "        run: |\n"
        "          set -o pipefail\n"
        "          xcodegen\n"
        "  b:\n"
        "    steps:\n"
        f"      - run: {FETCH} --official\n"
        "      - run: xcodegen generate\n"
        "  c:\n"
        "    steps:\n"
        "      - run: ~/.local/xcodegen/bin/xcodegen\n"
        f"      - run: {FETCH}\n",
        encoding="utf-8")
    assert [p.split(" step")[0] for p in problems(tmp_path)] == ["w.yml job a", "w.yml job c"]


def test_installing_xcodegen_is_not_running_it():
    assert not runs_xcodegen("brew install xcodegen\n.github/scripts/install_xcodegen.sh\n"
                             'echo "$HOME/.local/xcodegen/bin" >> "$GITHUB_PATH"')
    assert runs_xcodegen("cd x\nxcodegen generate\n")
