"""select_xcode.sh: which Xcode a macOS job builds with (ship-27), on a made-up /Applications."""
from __future__ import annotations

import os
import subprocess
from pathlib import Path

SCRIPT = Path(__file__).with_name("select_xcode.sh")


def run(apps: Path, *args: str, env_file: Path | None = None) -> subprocess.CompletedProcess:
    env = {**os.environ, "XCODE_APPS": str(apps), "SELECT_XCODE_DRY_RUN": "1"}
    env.pop("GITHUB_ENV", None)
    if env_file:
        env["GITHUB_ENV"] = str(env_file)
    return subprocess.run(["bash", str(SCRIPT), *args], capture_output=True, text=True, env=env)


def apps(tmp_path: Path, *names: str) -> Path:
    for name in names:
        (tmp_path / name).mkdir()
    return tmp_path


def last(result: subprocess.CompletedProcess) -> str:
    return Path(result.stdout.strip().splitlines()[-1]).name


def test_the_newest_release_of_the_version_asked(tmp_path):
    root = apps(tmp_path, "Xcode_26.0.1.app", "Xcode_26.2.app", "Xcode_26.10.app", "Xcode_27.0.app", "Xcode_260.app")
    result = run(root, "26")
    assert result.returncode == 0 and last(result) == "Xcode_26.10.app"
    assert last(run(root, "26.2")) == "Xcode_26.2.app"
    assert last(run(root, "27")) == "Xcode_27.0.app"


def test_a_release_beats_a_newer_beta_and_a_beta_alone_is_used_with_a_warning(tmp_path):
    root = apps(tmp_path, "Xcode_27.0.app", "Xcode_27.1_beta_2.app", "Xcode_28.0_beta.app")
    assert last(run(root, "27")) == "Xcode_27.0.app"
    beta = run(root, "28")
    assert beta.returncode == 0 and last(beta) == "Xcode_28.0_beta.app" and "prerelease" in beta.stdout


def test_the_fallback_is_used_and_said_and_nothing_at_all_fails(tmp_path):
    root = apps(tmp_path, "Xcode_26.3.app", "Xcode_16.4.app")
    result = run(root, "27", "26")
    assert result.returncode == 0 and last(result) == "Xcode_26.3.app"
    assert "::warning::Xcode 27 is not on this runner" in result.stdout
    missing = run(root, "27")
    assert missing.returncode == 1 and "No Xcode 27" in missing.stderr and "Xcode_26.3.app" in missing.stderr


def test_it_writes_the_path_and_version_for_later_steps(tmp_path):
    (tmp_path / "apps").mkdir()
    root = apps(tmp_path / "apps", "Xcode_27.0.1.app")
    env_file = tmp_path / "env"
    assert run(root, "27", env_file=env_file).returncode == 0
    assert env_file.read_text().splitlines() == [f"XCODE_PATH={root}/Xcode_27.0.1.app", "XCODE_VERSION=27.0.1"]


def test_a_version_that_is_not_one_is_refused(tmp_path):
    for bad in ("27; id", "$(id)", "latest", ""):
        assert run(tmp_path, bad).returncode == 2
    assert run(tmp_path, "27", "26 x").returncode == 2
