"""store-ready step 2 (HIG 3, docs/briefs/store-ready.md): no developer tool in an App Store build.

The Lab, her two minds' Lab, Debug Info and the debug counters are compiled in only where the build setting
AMIKA_DEVELOPER_TOOLS is YES (Shared/DeveloperTools.swift). This fails the gate when:

- project.yml does not turn the setting into the Swift condition of the same name for the iPhone and Watch apps
  (YES by default, the condition dropped with NO, and $(inherited) kept so Debug builds keep DEBUG);
- a line of app code that reaches a developer tool sits outside an `#if AMIKA_DEVELOPER_TOOLS` block;
- testflight.yml's App Store path does not pass AMIKA_DEVELOPER_TOOLS=NO;
- a Settings group's title still says Debug.

The macOS side (the build with NO compiles, and the switch hides the rows) is compile.yml's and the UI tests'.

    python3 .github/scripts/lint_store_build.py [root]
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONDITION = "AMIKA_DEVELOPER_TOOLS"
APP_TARGETS = ("AmikaPhone", "AmikaWatch")
SOURCES = ("AmikaPhone", "AmikaWatch", "Shared")
# What reaches a developer tool: their screens' constructors, the old Debug sections and the rows' identifiers.
REACHES = re.compile(r'\b(PhoneLabView|BrainLabScreen|DebugScreen|WatchLabView)\(|Section\("Debug'
                     r'|"(labLink|brainLabLink|debugInfoLink)"')
DIRECTIVE = re.compile(r"^\s*#(if|elseif|else|endif)\b(.*)$")


def guarded_lines(text: str) -> list[tuple[int, str, bool]]:
    """Each line with whether it is compiled only when AMIKA_DEVELOPER_TOOLS is set: inside an `#if` (or `#elseif`)
    branch whose condition names it un-negated, at any depth. An `#else` of such a branch is not guarded."""
    frames: list[bool] = []  # per open #if: is the current branch guarded by the condition
    out = []
    for number, line in enumerate(text.splitlines(), start=1):
        m = DIRECTIVE.match(line)
        if m:
            kind, rest = m.group(1), m.group(2)
            positive = bool(re.search(rf"(?<![!\w]){CONDITION}\b", rest)) and "||" not in rest
            if kind == "if":
                frames.append(positive)
            elif kind == "elseif" and frames:
                frames[-1] = positive
            elif kind == "else" and frames:
                frames[-1] = False
            elif kind == "endif" and frames:
                frames.pop()
            out.append((number, line, any(frames)))
            continue
        out.append((number, line, any(frames)))
    return out


def code_part(line: str) -> str:
    """The line without its `//` comment (a string holding // is rare here and only makes the check stricter)."""
    return line.split("//", 1)[0]


def unguarded_reaches(root: Path) -> list[str]:
    problems = []
    for folder in SOURCES:
        for path in sorted((root / folder).rglob("*.swift")):
            for number, line, guarded in guarded_lines(path.read_text(encoding="utf-8")):
                if not guarded and REACHES.search(code_part(line)):
                    problems.append(f"{path.relative_to(root).as_posix()}:{number}: a developer tool outside "
                                    f"`#if {CONDITION}`: {line.strip()}")
    return problems


def project_settings(root: Path) -> list[str]:
    import yaml
    project = yaml.safe_load((root / "project.yml").read_text(encoding="utf-8"))
    problems = []
    for name in APP_TARGETS:
        base = (((project.get("targets") or {}).get(name) or {}).get("settings") or {}).get("base") or {}
        conditions = str(base.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", ""))
        if str(base.get(CONDITION)) != "YES":
            problems.append(f"project.yml: {name} {CONDITION} must default to YES (TestFlight and Debug builds)")
        if base.get("AMIKA_DEVTOOLS_CONDITION_YES") != CONDITION or base.get("AMIKA_DEVTOOLS_CONDITION_NO", None) != "":
            problems.append(f"project.yml: {name} AMIKA_DEVTOOLS_CONDITION_YES/NO must map YES to {CONDITION}, NO to nothing")
        if "$(inherited)" not in conditions or f"$(AMIKA_DEVTOOLS_CONDITION_$({CONDITION}))" not in conditions:
            problems.append(f"project.yml: {name} SWIFT_ACTIVE_COMPILATION_CONDITIONS must be $(inherited) plus "
                            f"$(AMIKA_DEVTOOLS_CONDITION_$({CONDITION}))")
    return problems


def testflight(root: Path) -> list[str]:
    text = (root / ".github/workflows/testflight.yml").read_text(encoding="utf-8")
    problems = []
    if "store_build:" not in text or 'if [ "${{ inputs.store_build }}" = "yes" ]; then\n            DEVTOOLS=NO' not in text:
        problems.append("testflight.yml: no store_build input that sets DEVTOOLS=NO")
    if f'{CONDITION}="$DEVTOOLS"' not in text:
        problems.append(f"testflight.yml: the upload archive does not pass {CONDITION}=\"$DEVTOOLS\"")
    if f'CURRENT_PROJECT_VERSION="${{GITHUB_RUN_NUMBER}}" {CONDITION}=NO' not in text:
        problems.append(f"testflight.yml: the rehearsal archive (as for the App Store) does not pass {CONDITION}=NO")
    return problems


def group_titles(root: Path) -> list[str]:
    text = (root / "AmikaPhone/Views/SettingsGroupViews.swift").read_text(encoding="utf-8")
    m = re.search(r"func title\(macPaired: Bool\) -> String \{(.*?)\n    \}", text, re.S)
    if not m:
        return ["SettingsGroupViews.swift: SettingsGroup.title not found: update lint_store_build.py"]
    return [f"SettingsGroupViews.swift: a Settings group is titled with Debug: {t}"
            for t in re.findall(r'"([^"]*)"', m.group(1)) if "debug" in t.lower()]


def lint(root: Path = ROOT) -> list[str]:
    return project_settings(root) + unguarded_reaches(root) + testflight(root) + group_titles(root)


if __name__ == "__main__":
    found = lint(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT)
    print("\n".join(found) or "Store build: the developer tools are compiled in only with AMIKA_DEVELOPER_TOOLS, "
          "which an App Store build turns off")
    sys.exit(1 if found else 0)
