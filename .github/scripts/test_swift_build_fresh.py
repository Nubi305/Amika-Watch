"""swift_build_fresh.py: a merge that changed AmikaCore's sources means a clean build (F-build-103, F-ci-148)."""
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".github" / "scripts" / "swift_build_fresh.py"
ALL = (ROOT / ".github" / "scripts" / "check_all.sh").read_text(encoding="utf-8")


def git(repo: Path, *args: str) -> str:
    done = subprocess.run(["git", "-C", str(repo), "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                           "-c", "commit.gpgsign=false", *args], capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
    return done.stdout.strip()


def commit(repo: Path, path: str, text: str) -> str:
    file = repo / path
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(text, encoding="utf-8")
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", f"change {path}")
    return git(repo, "rev-parse", "HEAD")


@pytest.fixture
def repo(tmp_path: Path) -> Path:
    git(tmp_path, "init", "-q", "-b", "trunk")
    (tmp_path / ".gitignore").write_text(".build/\n", encoding="utf-8")
    commit(tmp_path, "AmikaCore/Sources/AmikaCore/A.swift", "let a = 1\n")
    return tmp_path


def built(repo: Path, at: str | None) -> Path:
    """A build folder with one object in it, checked at commit `at` (None: an older folder with no such file)."""
    build = repo / "AmikaCore" / ".build"
    (build / "debug").mkdir(parents=True)
    (build / "debug" / "A.o").write_text("object", encoding="utf-8")
    if at:
        (build / "built-at.txt").write_text(at + "\n", encoding="utf-8")
    return build


def run(repo: Path) -> str:
    done = subprocess.run([sys.executable, str(SCRIPT), "--root", str(repo)], capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
    return done.stdout


def merge_of(repo: Path, path: str) -> None:
    """A side branch changes `path`, trunk changes a doc, and trunk merges the side branch."""
    git(repo, "checkout", "-q", "-b", "side")
    commit(repo, path, "changed on the side\n")
    git(repo, "checkout", "-q", "trunk")
    commit(repo, "docs/NOTE.md", "trunk moved\n")
    git(repo, "merge", "-q", "--no-ff", "-m", "merge side", "side")


def test_a_merge_that_changed_the_sources_removes_the_build_folder(repo):
    build = built(repo, git(repo, "rev-parse", "HEAD"))
    merge_of(repo, "AmikaCore/Sources/AmikaCore/B.swift")
    out = run(repo)
    assert "removed AmikaCore/.build" in out and "a merge since" in out
    assert not (build / "debug").exists()
    assert (build / "built-at.txt").read_text().strip() == git(repo, "rev-parse", "HEAD")


def test_the_manifest_counts_as_sources(repo):
    build = built(repo, git(repo, "rev-parse", "HEAD"))
    merge_of(repo, "AmikaCore/Package.swift")
    assert "removed" in run(repo) and not (build / "debug").exists()


def test_a_merge_that_changed_no_source_keeps_it(repo):
    build = built(repo, git(repo, "rev-parse", "HEAD"))
    merge_of(repo, "docs/OTHER.md")
    assert "kept" in run(repo)
    assert (build / "debug" / "A.o").exists()
    assert (build / "built-at.txt").read_text().strip() == git(repo, "rev-parse", "HEAD")


def test_ordinary_commits_to_the_sources_keep_it(repo):
    build = built(repo, git(repo, "rev-parse", "HEAD"))
    commit(repo, "AmikaCore/Sources/AmikaCore/A.swift", "let a = 2\n")
    commit(repo, "AmikaCore/Tests/AmikaCoreTests/ATests.swift", "// a test\n")
    assert "kept" in run(repo)
    assert (build / "debug" / "A.o").exists()


def test_a_second_run_after_the_clean_one_keeps_the_new_build(repo):
    built(repo, git(repo, "rev-parse", "HEAD"))
    merge_of(repo, "AmikaCore/Sources/AmikaCore/B.swift")
    assert "removed" in run(repo)
    build = repo / "AmikaCore" / ".build"
    (build / "debug").mkdir()
    (build / "debug" / "A.o").write_text("fresh object", encoding="utf-8")
    assert "kept" in run(repo)
    assert (build / "debug" / "A.o").read_text() == "fresh object"


def test_a_build_folder_that_names_no_commit_is_removed_once(repo):
    build = built(repo, None)
    out = run(repo)
    assert "does not say which commit" in out and not (build / "debug").exists()
    assert "kept" in run(repo)


def test_a_commit_this_clone_does_not_have_removes_it(repo):
    build = built(repo, "0123456789abcdef0123456789abcdef01234567")
    assert "does not have" in run(repo) and not (build / "debug").exists()


def test_a_branch_that_is_not_ahead_of_the_built_commit_removes_it_when_the_sources_differ(repo):
    base = git(repo, "rev-parse", "HEAD")
    git(repo, "checkout", "-q", "-b", "other")
    other = commit(repo, "AmikaCore/Sources/AmikaCore/C.swift", "let c = 3\n")
    git(repo, "checkout", "-q", "trunk")
    build = built(repo, other)
    assert "not behind HEAD" in run(repo) and not (build / "debug").exists()
    # The same switch with equal sources keeps it.
    git(repo, "checkout", "-q", "-b", "docs-only", base)
    docs = commit(repo, "docs/X.md", "x\n")
    git(repo, "checkout", "-q", "trunk")
    build = built_again(repo, docs)
    assert "kept" in run(repo) and (build / "debug" / "A.o").exists()


def built_again(repo: Path, at: str) -> Path:
    build = repo / "AmikaCore" / ".build"
    (build / "debug").mkdir(parents=True, exist_ok=True)
    (build / "debug" / "A.o").write_text("object", encoding="utf-8")
    (build / "built-at.txt").write_text(at + "\n", encoding="utf-8")
    return build


def test_no_build_folder_only_writes_the_commit(repo):
    out = run(repo)
    assert "kept" in out
    build = repo / "AmikaCore" / ".build"
    assert [p.name for p in build.iterdir()] == ["built-at.txt"]


def test_check_all_runs_it_before_its_first_swift_build():
    step = ALL.index("swift_build_fresh.py")
    assert step < ALL.index('step "amika-phone-turn build"') < ALL.index('step "AmikaCore swift test"')
