"""install_iphone_cli.sh: its dry run says every step, in order, and does nothing; a real run off macOS stops before
changing anything; the iph wrapper it writes is USB only and points iph at Amika's own config and state.

Nothing here runs iphone-cli or reaches the network: the dry run only prints, and the wrapper is tried against a fake
iph that echoes what it was given.
"""

from __future__ import annotations

import os
import platform
import re
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).with_name("install_iphone_cli.sh")
TAG = "v0.1.17"
COMMIT = "a614a2c7d4a56486157457bfe466f3c6a76b7a64"


def run(*args: str, home: Path, env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    full = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": str(home), "LC_ALL": "C"}
    full.update(env or {})
    return subprocess.run(["bash", str(SCRIPT), *args], capture_output=True, text=True, env=full, timeout=60)


def files_under(path: Path) -> list[Path]:
    return sorted(path.rglob("*")) if path.exists() else []


@pytest.fixture
def home(tmp_path: Path) -> Path:
    h = tmp_path / "home"
    h.mkdir()
    return h


@pytest.fixture
def dry(home: Path) -> subprocess.CompletedProcess[str]:
    done = run("--dry-run", home=home)
    assert done.returncode == 0, done.stderr
    return done


def steps(out: str) -> list[str]:
    return re.findall(r"^\[(\d+)\] (.*)$", out, flags=re.M)


def file_text(out: str, path_end: str) -> str:
    """The text the dry run shows for the file whose path ends with path_end."""
    lines = out.splitlines()
    start = next(i for i, line in enumerate(lines) if line.startswith("    write ") and f"{path_end} (mode" in line)
    body = []
    for line in lines[start + 1 :]:
        if not line.startswith("      | "):
            break
        body.append(line[len("      | ") :])
    return "\n".join(body) + "\n"


def test_dry_run_says_every_step_in_order(dry: subprocess.CompletedProcess[str], home: Path) -> None:
    found = steps(dry.stdout)
    assert [int(n) for n, _ in found] == list(range(1, len(found) + 1))
    names = [what for _, what in found]
    order = ["Check this is the Mac", "Make the private folders", f"Fetch the source at the pinned tag {TAG}",
             f"Check the tag is the pinned commit {COMMIT}", "Build it from the lockfile", "Put the build in place",
             "Write iph's config", "Write the iph command Amika uses", "Done (dry run)"]
    assert len(names) == len(order)
    for name, want in zip(names, order):
        assert name.startswith(want), (name, want)
    assert "(dry run: nothing is done)" in dry.stdout.splitlines()[0]
    assert str(home / "Amika-Private" / "iphone-cli") in dry.stdout.splitlines()[0]


def test_dry_run_pins_the_tag_and_builds_from_the_lockfile(dry: subprocess.CompletedProcess[str], home: Path) -> None:
    out = dry.stdout
    prefix = home / "Amika-Private" / "iphone-cli"
    assert f"git clone --quiet --depth 1 --branch {TAG} -c advice.detachedHead=false " \
           f"https://github.com/HyunSeob/iphone-cli.git {prefix}/src/iphone-cli" in out
    assert f"git -C {prefix}/src/iphone-cli rev-parse HEAD" in out
    assert f"env CARGO_TARGET_DIR={prefix}/target cargo build --release --locked " \
           f"--manifest-path {prefix}/src/iphone-cli/Cargo.toml" in out
    assert f"install -m 755 {prefix}/target/release/iph {prefix}/libexec/iph" in out
    assert f"mkdir -p -m 700 {prefix} {prefix}/src {prefix}/bin {prefix}/libexec {prefix}/config {prefix}/state" in out


def test_the_config_keeps_the_daemon_quiet(dry: subprocess.CompletedProcess[str]) -> None:
    assert re.search(r"write .*/config/config\.toml \(mode 600\):", dry.stdout)
    config = file_text(dry.stdout, "/config/config.toml")
    settings = [line for line in config.splitlines() if line and not line.startswith("#")]
    assert settings == ["[daemon]", "restart_accessibility = false", "idle_exit_secs = 300", "screen_video = false"]


def test_next_steps_name_the_installed_iph(dry: subprocess.CompletedProcess[str], home: Path) -> None:
    bin_iph = home / "Amika-Private" / "iphone-cli" / "bin" / "iph"
    assert f"{bin_iph} doctor --no-touch-test" in dry.stdout
    assert "python3 -m tools.device --plan" in dry.stdout
    assert f"python3 -m tools.device --iph {bin_iph}" in dry.stdout


def test_no_sudo_no_path_change_nothing_global(dry: subprocess.CompletedProcess[str]) -> None:
    code = "\n".join(line for line in SCRIPT.read_text().splitlines() if not line.lstrip().startswith("#"))
    for text in (dry.stdout, code):
        assert not re.search(r"\bsudo\b", text)
        assert "export PATH" not in text and "PATH=" not in text
        for place in ("/usr/local", "/opt/homebrew", ".zshrc", ".bash_profile", ".profile", "/etc/"):
            assert place not in text, place
    assert "xattr" not in code  # macOS's quarantine is left as it is
    # The script never runs iph: no step's command starts with it, and no code line calls $BIN or $REAL.
    commands = [line[len("    $ ") :] for line in dry.stdout.splitlines() if line.startswith("    $ ")]
    assert commands and not any(re.match(r"\S*iph(\s|$)", c) for c in commands)
    run_code = re.sub(r"<<EOF\n.*?\nEOF", "", code, flags=re.S)  # the printed next steps are text, not commands
    assert not re.search(r'^\s*(step\s+"[^"]*"\s+)?"?\$(BIN|REAL)\b', run_code, flags=re.M)


def test_dry_run_creates_nothing(home: Path, tmp_path: Path) -> None:
    before = files_under(tmp_path)
    assert run("--dry-run", home=home).returncode == 0
    assert run("--dry-run", "--prefix", str(tmp_path / "elsewhere"), home=home).returncode == 0
    assert files_under(tmp_path) == before


def test_prefix_moves_everything(home: Path, tmp_path: Path) -> None:
    other = tmp_path / "other place"
    done = run("--dry-run", "--prefix", str(other), home=home)
    assert done.returncode == 0, done.stderr
    assert "Amika-Private" not in done.stdout
    assert f"{str(other).replace(' ', chr(92) + ' ')}/src/iphone-cli" in done.stdout  # shown shell-quoted
    assert f"IPH_CONFIG_DIR='{other}/config' IPH_STATE_DIR='{other}/state'" in file_text(done.stdout, "/bin/iph")


@pytest.mark.parametrize("args, code, words", [
    (["--prefix", "relative/dir", "--dry-run"], 64, "absolute"),
    (["--yes"], 64, "Unknown option"),
    (["--prefix"], None, "needs a folder"),
])
def test_bad_options_stop_before_anything(home: Path, args: list[str], code: int | None, words: str) -> None:
    done = run(*args, home=home)
    assert done.returncode != 0 if code is None else done.returncode == code
    assert words in done.stderr
    assert "[1]" not in done.stdout
    assert files_under(home) == []


def test_help_prints_the_header(home: Path) -> None:
    done = run("--help", home=home)
    assert done.returncode == 0
    assert "--dry-run" in done.stdout and TAG in done.stdout
    assert files_under(home) == []


@pytest.mark.skipif(platform.system() == "Darwin", reason="the macOS-only stop is for any other system")
def test_a_real_run_off_macos_stops_having_changed_nothing(home: Path) -> None:
    done = run(home=home)
    assert done.returncode == 3
    assert "macOS" in done.stderr and "nothing was changed" in done.stderr
    assert "[2]" not in done.stdout
    assert files_under(home) == []


@pytest.fixture
def wrapper(dry: subprocess.CompletedProcess[str], tmp_path: Path, home: Path) -> Path:
    """The wrapper from the dry run, written into place with a fake iph that prints its env and arguments."""
    prefix = home / "Amika-Private" / "iphone-cli"
    for sub in ("bin", "libexec"):
        (prefix / sub).mkdir(parents=True)
    fake = prefix / "libexec" / "iph"
    fake.write_text('#!/bin/sh\necho "config=$IPH_CONFIG_DIR"\necho "state=$IPH_STATE_DIR"\n'
                    'for a in "$@"; do echo "arg=$a"; done\n')
    fake.chmod(0o755)
    path = prefix / "bin" / "iph"
    path.write_text(file_text(dry.stdout, "/bin/iph"))
    path.chmod(0o755)
    return path


def call(wrapper: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(wrapper), *args], capture_output=True, text=True, timeout=30,
                          env={"PATH": "/usr/bin:/bin"})


@pytest.mark.parametrize("args", [
    ["connect"], ["connect", "--help"], ["--json", "connect"], ["--udid", "X", "connect"],
    ["doctor", "--fix-wifi"], ["read", "--ip", "10.0.0.2"], ["read", "--ip=10.0.0.2"], ["--fix-wifi"],
])
def test_the_wrapper_refuses_wifi(wrapper: Path, args: list[str]) -> None:
    done = call(wrapper, *args)
    assert done.returncode == 64
    assert "USB only" in done.stderr
    assert done.stdout == ""  # the real iph never ran


@pytest.mark.parametrize("args", [
    ["doctor", "--no-touch-test"], ["read", "--app"], ["screenshot", "-o", "/tmp/x y.png"],
    ["type", "connect"], ["--udid", "connect", "read"], ["tap", "label=\"it's ok\""],
])
def test_the_wrapper_passes_everything_else_with_amikas_config(wrapper: Path, home: Path, args: list[str]) -> None:
    done = call(wrapper, *args)
    assert done.returncode == 0, done.stderr
    prefix = home / "Amika-Private" / "iphone-cli"
    lines = done.stdout.splitlines()
    assert lines[:2] == [f"config={prefix}/config", f"state={prefix}/state"]
    assert lines[2:] == [f"arg={a}" for a in args]


def test_the_wrapper_is_posix_sh(dry: subprocess.CompletedProcess[str]) -> None:
    text = file_text(dry.stdout, "/bin/iph")
    assert text.startswith("#!/bin/sh\n")
    assert subprocess.run(["sh", "-n"], input=text, text=True, timeout=30).returncode == 0
