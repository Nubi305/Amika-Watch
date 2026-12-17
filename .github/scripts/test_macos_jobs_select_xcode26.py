"""Every macOS job that runs swift or xcodebuild selects Xcode 26 (or a named newer one) first.

The packages need Swift tools 6.2; a macos-15 runner's default Xcode has Swift 6.1, so a job that skips the selection
fails at `swift build` ("package 'mindllama' is using Swift tools version 6.2.0 but the installed version is 6.1.0",
mind.yml proxy, run 47513930304). The selection is ci.yml's and compile.yml's line:

    XCODE=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1)

or, since ship-27, `.github/scripts/select_xcode.sh <version>` (compile.yml's legs), or a DEVELOPER_DIR= on the
command itself (compile.yml's inventory, which asks every Xcode on the image for its SDKs).
"""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"
SELECTS = ("ls -d /Applications/Xcode_26", ".github/scripts/select_xcode.sh ", "DEVELOPER_DIR=")
# A command that runs swift (build, test, run, a script) or xcodebuild, directly or through xcrun. Asking only for the
# version (`xcodebuild -version`, `swift --version`) builds nothing, so a job may report the runner's default with it
# (setup-mac-intel.yml), and a tool named inside quotes is text (`grep -q "+ xcodebuild build" dry.log`, ci.yml).
TOOL = re.compile(r"(^|[\s;&|(`$])(xcrun\s+)?(swift|swiftc|xcodebuild)(\s+(?!-{1,2}version\b)|$)")
QUOTED = re.compile(r"'[^']*'|\"(?:[^\"$]|\$(?!\())*\"")


def runs_tool(script: str) -> bool:
    for line in script.splitlines():
        line = QUOTED.sub("''", line.split(" #", 1)[0] if not line.lstrip().startswith("#") else "")
        if TOOL.search(line):
            return True
    return False


def is_macos(job: dict) -> bool:
    runs_on = job.get("runs-on") or ""
    labels = runs_on if isinstance(runs_on, list) else [runs_on]
    # A runner from the matrix (compile.yml's legs and inventory): a macOS job unless every matrix value says Linux.
    if any("${{" in str(label) and "matrix." in str(label) for label in labels):
        matrix = str((job.get("strategy") or {}).get("matrix") or "").lower()
        return "macos" in matrix or "fromjson" in matrix
    return any("macos" in str(label).lower() for label in labels)


def problems(workflows: Path) -> list[str]:
    found = []
    for path in sorted(workflows.glob("*.yml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        for job_name, job in (doc.get("jobs") or {}).items():
            if not isinstance(job, dict) or not is_macos(job):
                continue
            selected = False
            for i, step in enumerate(job.get("steps") or []):
                script = step.get("run") or ""
                if any(select in script for select in SELECTS):
                    selected = True
                if runs_tool(script) and not selected:
                    found.append(f"{path.name} job {job_name} step {i} ({step.get('name', 'unnamed')}): swift or "
                                 f"xcodebuild before Xcode 26 is selected")
                    break
    return found


def test_every_macos_job_selects_xcode26_before_swift():
    assert problems(WORKFLOWS) == []


def test_a_job_on_the_default_xcode_is_caught(tmp_path):
    (tmp_path / "w.yml").write_text(
        "jobs:\n"
        "  a:\n"
        "    runs-on: macos-15\n"
        "    steps:\n"
        "      - run: cd AmikaCore && swift build -c release 2>&1 | tail -5\n"
        "  b:\n"
        "    runs-on: macos-15\n"
        "    steps:\n"
        "      - run: |\n"
        "          XCODE=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1)\n"
        "          sudo xcode-select -s \"$XCODE\"\n"
        "      - run: xcodebuild build -scheme X\n"
        "  c:\n"
        "    runs-on: [self-hosted, macOS]\n"
        "    steps:\n"
        "      - run: xcrun xcodebuild -create-xcframework\n"
        "  d:\n"
        "    runs-on: ubuntu-24.04\n"
        "    steps:\n"
        "      - run: swift test\n"
        "  e:\n"
        "    strategy:\n"
        "      matrix:\n"
        "        runner: [macos-15, macos-26]\n"
        "    runs-on: ${{ matrix.runner }}\n"
        "    steps:\n"
        "      - run: xcodebuild -showsdks\n"
        "  f:\n"
        "    strategy:\n"
        "      matrix:\n"
        "        leg: ${{ fromJSON(needs.plan.outputs.legs) }}\n"
        "    runs-on: ${{ matrix.leg.runner }}\n"
        "    steps:\n"
        "      - run: .github/scripts/select_xcode.sh 27\n"
        "      - run: xcodebuild build -scheme X\n"
        "  g:\n"
        "    strategy:\n"
        "      matrix:\n"
        "        runner: [macos-26]\n"
        "    runs-on: ${{ matrix.runner }}\n"
        "    steps:\n"
        "      - run: for x in /Applications/Xcode*.app; do DEVELOPER_DIR=\"$x/Contents/Developer\" xcodebuild -showsdks; done\n",
        encoding="utf-8")
    assert [p.split(" step")[0] for p in problems(tmp_path)] == ["w.yml job a", "w.yml job c", "w.yml job e"]


def test_what_counts_as_running_swift():
    assert runs_tool("set -e\ncd x && swift test 2>&1 | tail -40\n")
    assert runs_tool("xcrun swift build -c release")
    assert runs_tool("out=$(xcodebuild -showsdks)")
    assert runs_tool('echo "built: $(xcodebuild build -scheme X)"')
    assert not runs_tool("xcodebuild -version || true\nswift --version\n")
    assert not runs_tool('grep -q "+ xcodebuild build" dry.log\necho \'swift test\'\n')
    assert not runs_tool("brew install swiftlint\necho swift-format\n# swift build later\n")
    assert not runs_tool("tools/mind/swift_brain.sh\n")
