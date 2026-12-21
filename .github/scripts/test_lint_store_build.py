"""lint_store_build: the developer tools are compiled in only with AMIKA_DEVELOPER_TOOLS (store-ready step 2, HIG 3)."""
import shutil
from pathlib import Path

import pytest

import lint_store_build

ROOT = Path(__file__).resolve().parents[2]


def test_the_repository_passes():
    assert lint_store_build.lint(ROOT) == []


@pytest.fixture
def repo(tmp_path):
    for folder in ("AmikaPhone", "AmikaWatch", "Shared"):
        shutil.copytree(ROOT / folder, tmp_path / folder, ignore=shutil.ignore_patterns("*.xcassets", "*.png"))
    (tmp_path / ".github/workflows").mkdir(parents=True)
    shutil.copy(ROOT / ".github/workflows/testflight.yml", tmp_path / ".github/workflows/testflight.yml")
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    return tmp_path


def edit(root, path, old, new, count=1):
    f = root / path
    text = f.read_text()
    assert text.count(old) == count, f"{old!r} found {text.count(old)} times in {path}: update this test"
    f.write_text(text.replace(old, new))


def test_the_copy_passes(repo):
    assert lint_store_build.lint(repo) == []


def test_the_phone_lab_row_outside_the_condition_fails(repo):
    """Turn the fix off: the Developer section compiled into every build."""
    edit(repo, "AmikaPhone/Views/SettingsGroupViews.swift", "#if AMIKA_DEVELOPER_TOOLS\n", "#if true\n", count=2)
    found = lint_store_build.lint(repo)
    assert any("SettingsGroupViews.swift" in p and "PhoneLabView(lab: model.lab)" in p for p in found), found
    assert any('"debugInfoLink"' in p for p in found), found


def test_the_watch_lab_row_outside_the_condition_fails(repo):
    edit(repo, "AmikaWatch/Views/WatchViews.swift", "#if AMIKA_DEVELOPER_TOOLS\n", "", count=2)
    edit(repo, "AmikaWatch/Views/WatchViews.swift", "#endif\n", "", count=2)
    found = lint_store_build.lint(repo)
    assert any("WatchViews.swift" in p and "WatchLabView(lab: model.lab)" in p for p in found), found


def test_the_listening_counts_outside_the_condition_fail(repo):
    edit(repo, "AmikaWatch/Views/AlwaysListeningViews.swift", "#if AMIKA_DEVELOPER_TOOLS\n", "#if DEBUG\n")
    found = lint_store_build.lint(repo)
    assert any('AlwaysListeningViews.swift' in p and 'Section("Debug")' in p for p in found), found


def test_the_else_branch_is_not_guarded():
    text = "#if AMIKA_DEVELOPER_TOOLS\na\n#else\nb\n#endif\n#if !AMIKA_DEVELOPER_TOOLS\nc\n#endif\n#if DEBUG\n#if AMIKA_DEVELOPER_TOOLS\nd\n#endif\ne\n#endif"
    guarded = {line: g for _, line, g in lint_store_build.guarded_lines(text) if len(line) == 1}
    assert guarded == {"a": True, "b": False, "c": False, "d": True, "e": False}


def test_a_new_debug_section_anywhere_fails(repo):
    edit(repo, "AmikaPhone/Views/SettingsGroupViews.swift", "struct FeedbackDataSection: View {",
         'struct Planted: View { var body: some View { Section("Debug") { EmptyView() } } }\nstruct FeedbackDataSection: View {')
    assert any("Planted" in p for p in lint_store_build.lint(repo))


def test_the_condition_dropped_from_the_project_fails(repo):
    edit(repo, "project.yml", "$(inherited) $(AMIKA_DEVTOOLS_CONDITION_$(AMIKA_DEVELOPER_TOOLS))", "$(inherited)", count=2)
    found = lint_store_build.lint(repo)
    assert any("AmikaPhone SWIFT_ACTIVE_COMPILATION_CONDITIONS" in p for p in found)
    assert any("AmikaWatch SWIFT_ACTIVE_COMPILATION_CONDITIONS" in p for p in found)


def test_the_tools_on_by_default_only_through_yes(repo):
    edit(repo, "project.yml", 'AMIKA_DEVTOOLS_CONDITION_NO: ""', "AMIKA_DEVTOOLS_CONDITION_NO: AMIKA_DEVELOPER_TOOLS", count=2)
    assert any("AMIKA_DEVTOOLS_CONDITION_YES/NO" in p for p in lint_store_build.lint(repo))


def test_an_app_store_upload_that_keeps_the_tools_fails(repo):
    edit(repo, ".github/workflows/testflight.yml", 'AMIKA_DEVELOPER_TOOLS="$DEVTOOLS"', "")
    assert any("upload archive does not pass" in p for p in lint_store_build.lint(repo))


def test_a_group_titled_debug_fails(repo):
    edit(repo, "AmikaPhone/Views/SettingsGroupViews.swift", 'case .about: "About"', 'case .about: "About & Debug"')
    assert any("titled with Debug: About & Debug" in p for p in lint_store_build.lint(repo))
