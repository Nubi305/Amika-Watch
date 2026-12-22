"""setup-mac.sh (repo root), run for real on Linux in a temp copy of the repo with a temp HOME and fakes on PATH for
everything Mac: uname, sysctl, sw_vers, id, launchctl, curl, ollama, git, open, uv, Python 3.11 (OpenAmika's
setup_tts.py / setup_core.py) and the Bridge's install.sh. What is judged here is the script's logic: the tier it
picks, that a second run changes nothing, that it refuses root, that her voice license is only ever typed by the
person, and that nothing lands outside the folders it lists. A run on a real Mac is not measured.
"""
import hashlib
import json
import os
import pty
import re
import shutil
import stat
import subprocess
import sys
import zipfile
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "setup-mac.sh"
pytestmark = pytest.mark.skipif(sys.platform == "win32" or shutil.which("bash") is None, reason="needs bash")
GB = 1024 ** 3
COMMIT = "eaf2a641ca4e324a7617e4ee5f0f3e134b306402"

FAKE_BRIDGE_INSTALL = """#!/bin/sh
HERE=$(cd "$(dirname "$0")" && pwd)
echo "bridge-install $*" >> "$FAKE_LOG"
[ -z "${FAKE_BRIDGE_FAILS:-}" ] || { echo "PROBLEM  uv sync failed"; exit 1; }
[ -f "$HERE/.env" ] || printf 'BRIDGE_API_KEY=fake-key-0123456789abcdef0123456789abcdef\\nART_PACK_DIR=\\nBRIDGE_PORT=8000\\nOPENAMIKA_MODE=mock\\nOLLAMA_MODEL=qwen2.5:7b\\nVISION_PROVIDER=mock\\nVISION_MODEL=qwen2.5vl:7b\\nTALK_TIMEOUT_S=10\\n' > "$HERE/.env"
mkdir -p "$HERE/.venv/bin"
if [ ! -e "$HERE/.venv/bin/python" ]; then
    printf '#!/bin/sh\\ncase "$1" in -|-I) exec "$FAKE_REAL_PYTHON" "$@" ;; esac\\n[ "$2" != bridge.connect ] || { cat "$FAKE_STATE/mail" 2>/dev/null; exit 0; }\\necho "bridge-python $*" >> "$FAKE_LOG"\\necho "[QR CODE]"\\n' > "$HERE/.venv/bin/python"
    chmod 755 "$HERE/.venv/bin/python"
fi
echo "$HERE" > "$FAKE_STATE/up/bridge"
"""

FAKES = {
    "uname": 'case "$1" in -m) echo "${FAKE_ARCH:-arm64}" ;; *) echo "${FAKE_OS:-Darwin}" ;; esac',
    "sysctl": 'case "$2" in hw.memsize) echo "${FAKE_MEM:-17179869184}" ;; hw.optional.arm64) echo "${FAKE_ARM64:-1}" ;; '
              "*) exit 1 ;; esac",
    "sw_vers": 'echo "${FAKE_MACOS:-15.5}"',
    # Xcode's tools: FAKE_XCODE is its version ("none": only the command-line tools); the devices are devices.json.
    "xcodebuild": 'if [ "${FAKE_XCODE:-26.3}" = none ]; then echo "xcode-select: error: tool requires Xcode" >&2; exit 1; fi; '
                  'echo "Xcode ${FAKE_XCODE:-26.3}"; echo "Build version 17C529"',
    "xcrun": """echo "xcrun $*" >> "$FAKE_LOG"
case "$2 $3" in "list preferredDDI") cat "$FAKE_STATE/preferred.txt" 2>/dev/null; exit 0 ;; esac
case "$2 $3" in "device info") cat "$FAKE_STATE/ddi.txt" >&2 2>/dev/null; exit "$(cat "$FAKE_STATE/ddi_status" 2>/dev/null || echo 0)" ;; esac
[ -f "$FAKE_STATE/devices.json" ] || exit 1
while [ $# -gt 0 ]; do [ "$1" = --json-output ] && cp "$FAKE_STATE/devices.json" "$2"; shift; done""",
    "id": 'if [ "$1" = -u ]; then echo "${FAKE_UID:-501}"; else echo tester; fi',
    # launchctl: remembers which labels are loaded, so "list LABEL" answers like the real one.
    "launchctl": """echo "launchctl $*" >> "$FAKE_LOG"
last=""; for a in "$@"; do last=$a; done
# her brain loads its model into Ollama when it starts, if Ollama runs then (Ollama's /api/ps then lists it)
warm() {
    [ -e "$FAKE_STATE/up/ollama" ] || return 0
    model=$(sed -n 's/.*"model"[^"]*"\\([^"]*\\)".*/\\1/p' "$HOME/Library/Application Support/AmikaBrain/config.json" 2>/dev/null | head -n 1)
    case "$model" in *:*) ;; *) model="$model:latest" ;; esac
    printf '{"models":[{"name":"%s"}]}' "$model" > "$FAKE_STATE/ps"
}
case "$1" in
    kickstart) case "$last" in */com.amika.brain) warm ;; esac ;;
    load) touch "$FAKE_STATE/loaded/$(basename "$last" .plist)"
          # a loaded brain answers at once, unless the test wants a slow one
          case "$(basename "$last" .plist)" in com.amika.brain|com.amika.openamika)
              [ -n "${FAKE_BRAIN_SLOW:-}" ] || touch "$FAKE_STATE/up/brain"
              [ "$(basename "$last" .plist)" != com.amika.brain ] || warm
              # in B-lite her brain serves the stock voice on :8002 itself
              if [ -z "${FAKE_BRAIN_SLOW:-}${FAKE_VOICE_DOWN:-}" ] && grep -q "AMIKA_BRAIN_VOICE=kokoro\\|<string>kokoro</string>" "$last" 2>/dev/null; then
                  touch "$FAKE_STATE/up/voice"; fi ;; esac ;;
    unload) rm -f "$FAKE_STATE/loaded/$(basename "$last" .plist)" ;;
    list) [ -e "$FAKE_STATE/loaded/$2" ] || exit 1 ;;
    # the login session's settings for apps (launchctl setenv): one file per name
    setenv) mkdir -p "$FAKE_STATE/env"; printf '%s' "$3" > "$FAKE_STATE/env/$2" ;;
    getenv) cat "$FAKE_STATE/env/$2" 2>/dev/null; echo ;;
    unsetenv) rm -f "$FAKE_STATE/env/$2" ;;
esac""",
    # curl: a URL answers when a file in up/ names its service.
    "curl": """last=""; for a in "$@"; do last=$a; done
case "$last" in
    *:11434/api/ps) [ -e "$FAKE_STATE/up/ollama" ] || exit 7; cat "$FAKE_STATE/ps" 2>/dev/null || echo '{"models":[]}' ;;
    *:11434/*) [ -e "$FAKE_STATE/up/ollama" ] ;;
    # her brain's health: the test's own answer (file health), else "ready" once Ollama lists her model, else "waiting"
    *:5202/api/evo/health) [ -e "$FAKE_STATE/up/brain" ] || exit 7
        if [ -f "$FAKE_STATE/health" ]; then cat "$FAKE_STATE/health"
        elif [ -f "$FAKE_STATE/ps" ]; then echo '{"status": "ok", "mind_state": "ready", "mind_ready": true, "persona_read": {"seconds": 101.3, "tokens": 900}}'
        else echo '{"status": "ok", "mind_state": "waiting", "mind_ready": false}'; fi ;;
    *:5202/*) [ -e "$FAKE_STATE/up/brain" ] ;;
    *:8002/*) [ -e "$FAKE_STATE/up/voice" ] ;;
    */health) [ -e "$FAKE_STATE/up/bridge" ] ;;
    # the Bridge's art index: one "method" per size that has its manifest in the folder its .env names; the key
    # must arrive on curl's standard input (-K -), never as an argument
    */art/manifest)
        [ -e "$FAKE_STATE/up/bridge" ] || exit 7
        echo "curl-art $*" >> "$FAKE_LOG"
        grep -q "X-API-Key: fake-key-0123456789abcdef0123456789abcdef" || exit 22
        dir=$(sed -n 's/^ART_PACK_DIR=//p' "$(cat "$FAKE_STATE/up/bridge")/.env")
        n=$(ls "$dir"/layers/*/manifest.json 2>/dev/null | wc -l)
        [ "$n" -gt 0 ] || exit 22
        printf '{"targets": {'; i=0; while [ "$i" -lt "$n" ]; do printf '"t%s": {"method": "layers"},' "$i"; i=$((i + 1)); done; echo '}}' ;;
    *) exit 7 ;;
esac""",
    "ollama": """echo "ollama $*" >> "$FAKE_LOG"
case "$1" in
    list) echo "NAME ID SIZE MODIFIED"; cat "$FAKE_STATE/models" 2>/dev/null ;;
    pull) echo "$2 abc 5GB now" >> "$FAKE_STATE/models" ;;
esac""",
    "git": """echo "git $*" >> "$FAKE_LOG"
dir=$2
case "$3" in
    init) mkdir -p "$dir/.git" ;;
    fetch) ;;
    checkout) echo "%s" > "$dir/.git/FAKE_HEAD" ;;
    rev-parse) cat "$dir/.git/FAKE_HEAD" 2>/dev/null || exit 1 ;;
esac""" % COMMIT,
    "open": 'echo "open $*" >> "$FAKE_LOG"; touch "$FAKE_STATE/up/ollama"',
    "fake-uv": """echo "uv $*" >> "$FAKE_LOG"
case "$1 $2" in
    "python find") echo "$FAKE_BIN/python311" ;;
    "sync --locked"|"venv --quiet") mkdir -p .venv/bin
        # her brain's Python: asked to run voice_check.py it answers what the test says the voice did
        printf '#!/bin/sh\\ncase "$*" in *voice_check.py*) echo "brain-python voice_check" >> "$FAKE_LOG"; echo "${FAKE_VOICE_SAYS-ok 2.1 1.4}" ;; esac\\n' > .venv/bin/python
        chmod 755 .venv/bin/python ;;
esac""",
    # OpenAmika's installers, as far as setup-mac.sh can tell them apart: setup_tts.py asks for "yes" on its own
    # stdin (the person's keyboard) unless her files are already there; setup_core.py makes envs/ and settings.json.
    "python311": """echo "python311 $*" >> "$FAKE_LOG"
case "$*" in *--accept-voice-license*) echo "LICENSE ACCEPTED BY A FLAG" >> "$FAKE_LOG" ;; esac
case "$1" in
    scripts/setup_tts.py)
        voice=vendor/tts-engine/Speakers/MekaHime_Amika
        if [ ! -f "$voice/character.json" ]; then
            printf 'type yes to accept: '
            read -r answer
            echo "license-answer $answer" >> "$FAKE_LOG"
            if [ "$answer" = yes ]; then mkdir -p "$voice"; echo '{}' > "$voice/character.json"; fi
        fi
        case "$*" in
            *--assets-only*) ;;
            *) mkdir -p vendor/tts-engine/.venv/bin
               printf '#!/bin/sh\\n' > vendor/tts-engine/.venv/bin/python; chmod 755 vendor/tts-engine/.venv/bin/python ;;
        esac ;;
    scripts/setup_core.py)
        mkdir -p envs/brain/bin brain
        ln -sf "$FAKE_REAL_PYTHON" envs/brain/bin/python
        cat > settings.json <<'EOF'
{"speech_device": "cuda:0", "embedder": {"device": "cuda", "dtype": "fp16", "port": 8011},
 "vision": {"enabled": true},
 "services": {"tts": {"command": ["vendor/tts-engine/.venv/bin/python", "main.py", "--port", "8002"]}}}
EOF
        ;;
esac""",
}


@pytest.fixture
def mac(tmp_path):
    """A temp "Mac": HOME, a repo copy holding setup-mac.sh and a fake Bridge installer, and the fakes on PATH."""
    home = tmp_path / "home"
    home.mkdir()
    repo = tmp_path / "Amika Watch"  # a space in the path, as in many real home folders
    (repo / "amika-watch-bridge").mkdir(parents=True)
    shutil.copy(SCRIPT, repo / "setup-mac.sh")
    (repo / "tools").mkdir()
    shutil.copy(REPO / "tools" / "device_ready.py", repo / "tools" / "device_ready.py")
    (repo / "amika-watch-bridge" / "install.sh").write_text(FAKE_BRIDGE_INSTALL)
    (repo / "amika-watch-bridge" / "install_helper.py").write_text("")
    shutil.copy(REPO / "amika-watch-bridge" / "art_unpack.py", repo / "amika-watch-bridge" / "art_unpack.py")
    shutil.copy(REPO / "amika-watch-bridge" / "voice_check.py", repo / "amika-watch-bridge" / "voice_check.py")
    bin_dir = tmp_path / "fakebin"
    bin_dir.mkdir()
    for name, body in FAKES.items():
        path = bin_dir / name
        path.write_text(f"#!/bin/sh\n{body}\n")
        path.chmod(0o755)
    state = tmp_path / "state"
    (state / "up").mkdir(parents=True)
    (state / "loaded").mkdir()
    log = tmp_path / "calls.log"
    env = {"HOME": str(home), "PATH": f"{bin_dir}{os.pathsep}/usr/bin{os.pathsep}/bin", "FAKE_LOG": str(log),
           "FAKE_STATE": str(state), "FAKE_BIN": str(bin_dir), "AMIKA_UV": str(bin_dir / "fake-uv"),
           "FAKE_REAL_PYTHON": os.path.realpath(sys.executable), "AMIKA_SETUP_WAIT": "0",
           "AMIKA_BRAIN_RECHECK": "0", "AMIKA_OLLAMA_LOG": str(tmp_path / "ollama-server.log"),
           "AMIKA_BREW_PREFIXES": str(tmp_path / "no-homebrew")}
    if os.environ.get("LD_LIBRARY_PATH"):  # some CI Pythons need it to start (the fake setup_core.py links to ours)
        env["LD_LIBRARY_PATH"] = os.environ["LD_LIBRARY_PATH"]
    return {"home": home, "repo": repo, "bin": bin_dir, "state": state, "log": log, "env": env, "tmp": tmp_path}


def run(mac, *args, typed=None, **extra_env):
    """Runs setup-mac.sh. `typed` (a string) makes stdin a terminal with those keystrokes waiting in it."""
    env = {**mac["env"], **{k: str(v) for k, v in extra_env.items()}}
    command = ["bash", str(mac["repo"] / "setup-mac.sh"), *args]
    if typed is None:
        return subprocess.run(command, env=env, capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
    master, slave = pty.openpty()
    try:
        os.write(master, typed.encode())
        return subprocess.run(command, env=env, capture_output=True, text=True, timeout=60, stdin=slave)
    finally:
        os.close(master)
        os.close(slave)


def calls(mac):
    return mac["log"].read_text().splitlines() if mac["log"].exists() else []


def snapshot(*roots):
    """Every file under the roots with a hash of its bytes (the call log and service state live elsewhere)."""
    out = {}
    for root in roots:
        for path in sorted(root.rglob("*")):
            if path.is_symlink():
                out[str(path)] = "link:" + os.readlink(path)
            elif path.is_file():
                out[str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
    return out


def add_brain(mac):
    brain = mac["repo"] / "amika-brain"
    (brain / "amika_brain").mkdir(parents=True)
    (brain / "uv.lock").write_text("")
    return brain


def agents(mac):
    folder = mac["home"] / "Library" / "LaunchAgents"
    return sorted(p.name for p in folder.glob("*.plist")) if folder.exists() else []


def line(result, label):
    """The health line that starts with `label`."""
    found = [text for text in result.stdout.splitlines() if text.startswith(label)]
    assert len(found) == 1, result.stdout
    return found[0]


# ------------------------------------------------------------------ what this Mac can run
@pytest.mark.parametrize("arch, gb, macos, tier, model", [
    ("arm64", 8, "15.5", "B-lite", "gemma3:4b"),
    ("arm64", 16, "15.5", "B-hybrid", "qwen3:8b"),
    ("arm64", 18, "14.0", "B-hybrid", "qwen3:8b"),
    ("arm64", 24, "26.1", "B-hybrid", "gemma3:12b"),
    ("arm64", 32, "15.5", "B-hybrid", "gemma3:12b"),  # A is offered, never picked without --tier a
    ("arm64", 16, "13.6", "B-lite", "qwen3:8b"),      # her voice engine needs macOS 14; the model follows memory
    ("x86_64", 64, "15.5", "B-lite", "gemma3:4b"),    # Intel: no voice engine build; the processor alone runs the model
    ("x86_64", 16, "15.4", "B-lite", "gemma3:4b"),    # the Mac this is for (D-61)
])
def test_tier_follows_chip_memory_and_macos(mac, arch, gb, macos, tier, model):
    result = run(mac, "--check", FAKE_ARCH=arch, FAKE_MEM=gb * GB, FAKE_MACOS=macos, FAKE_ARM64=int(arch == "arm64"))
    assert result.returncode == 0, result.stderr
    assert f"memory   {gb} GB" in result.stdout
    assert f"Setting up: {tier}" in result.stdout
    assert f"Language model: {model}" in result.stdout


def test_what_it_can_run_is_said_plainly(mac):
    small = run(mac, "--check", FAKE_MEM=8 * GB).stdout
    assert "no   Option A, real OpenAmika: it needs 32 GB of memory or more (this Mac has 8 GB)" in small
    assert "no   B-hybrid, her own voice: it needs 16 GB of memory or more (this Mac has 8 GB)" in small
    big = run(mac, "--check", FAKE_MEM=48 * GB).stdout
    assert "yes  Option A: real OpenAmika" in big and "macOS untested" in big
    intel = run(mac, "--check", FAKE_ARCH="x86_64", FAKE_ARM64=0, FAKE_MEM=32 * GB).stdout
    assert "chip     Intel (x86_64)" in intel
    assert intel.count("no build for Intel Macs") == 2


def test_option_a_only_on_request_and_only_where_it_fits(mac):
    asked = run(mac, "--check", "--tier", "a", FAKE_MEM=36 * GB)
    assert "Setting up: Option A" in asked.stdout and "Language model: gemma3:27b" in asked.stdout
    refused = run(mac, "--check", "--tier", "a", FAKE_MEM=16 * GB)
    assert refused.returncode == 1
    assert "PROBLEM  Option A (real OpenAmika) cannot run here: it needs 32 GB" in refused.stderr
    assert run(mac, "--check", "--tier=b-hybrid", FAKE_MEM=8 * GB).returncode == 1
    assert run(mac, "--check", "--tier", "huge").returncode == 1


def test_memory_that_cannot_be_read_means_b_lite(mac):
    result = run(mac, "--check", FAKE_MEM="unknown")
    assert "memory   could not be read" in result.stdout and "Setting up: B-lite" in result.stdout


def test_rosetta_terminal_is_stopped_with_the_fix(mac):
    result = run(mac, FAKE_ARCH="x86_64", FAKE_ARM64=1)
    assert result.returncode == 1 and "Rosetta" in result.stderr and "Get Info" in result.stderr
    assert calls(mac) == []


# ------------------------------------------------------------------ refusals
def test_refuses_root_before_doing_anything(mac):
    result = run(mac, "--yes", FAKE_UID=0)
    assert result.returncode == 1
    assert "Do not run this with sudo or as root" in result.stderr
    assert calls(mac) == [] and snapshot(mac["home"]) == {}


def test_refuses_anything_but_a_mac(mac):
    result = run(mac, "--yes", FAKE_OS="Linux")
    assert result.returncode == 1 and "for a Mac (this is Linux)" in result.stderr
    assert calls(mac) == []


def test_unknown_option(mac):
    assert run(mac, "--frobnicate").returncode == 1
    assert run(mac, "--keep-awake", "maybe").returncode == 1


def test_bridge_failure_stops_with_its_last_lines(mac):
    result = run(mac, "--yes", FAKE_BRIDGE_FAILS=1)
    assert result.returncode == 1
    assert "PROBLEM  uv sync failed" in result.stderr and "The Bridge installer stopped" in result.stderr
    assert not any(c.startswith("ollama pull") for c in calls(mac))


# ------------------------------------------------------------------ Ollama: told how, never installed
def test_missing_ollama_gets_instructions_and_nothing_is_installed(mac):
    (mac["bin"] / "ollama").unlink()
    result = run(mac, "--yes")
    assert result.returncode == 0, result.stderr
    assert "This script never installs an app for you" in result.stdout
    assert "https://ollama.com/download/mac" in result.stdout and "Drag Ollama into the Applications folder" in result.stdout
    assert "Ollama model  missing   Ollama is not installed" in result.stdout
    assert not any(c.startswith(("ollama", "open")) for c in calls(mac))


def test_ollama_installed_but_not_running(mac):
    # --yes never opens an app; in a Terminal the person is asked first.
    result = run(mac, "--yes")
    assert "waiting  Ollama is not running" in result.stdout
    assert not any(c.startswith("open") for c in calls(mac))
    asked = run(mac, typed="y\ny\nno\nn\n")  # open Ollama, the model, her license (no), keep awake
    assert "open -a Ollama" in calls(mac)
    assert line(asked, "Ollama model").split()[2] == "ok"


def homebrew_ollama(mac, starts=True):
    """A Homebrew prefix holding Ollama and a brew whose `services start ollama` starts it (or fails)."""
    prefix = mac["tmp"] / "homebrew"
    (prefix / "Cellar" / "ollama" / "0.30.9").mkdir(parents=True)
    (prefix / "bin").mkdir()
    brew = prefix / "bin" / "brew"
    action = 'touch "$FAKE_STATE/up/ollama"' if starts else "exit 1"
    brew.write_text(f'#!/bin/sh\necho "brew $*" >> "$FAKE_LOG"\n'
                    f'[ "$1 $2 $3" = "services start ollama" ] || exit 1\n{action}\n')
    brew.chmod(0o755)
    return {"AMIKA_BREW_PREFIXES": f"{mac['tmp'] / 'elsewhere'} {prefix}"}


def test_a_homebrew_ollama_that_is_not_running_is_started_as_its_service_even_with_yes(mac):
    # Found on an Intel Mac: Ollama from Homebrew has no app to open, so "open Ollama from Applications" led nowhere.
    result = run(mac, "--yes", **homebrew_ollama(mac))
    assert result.returncode == 0, result.stderr
    assert "brew services start ollama" in calls(mac)
    assert "ok       Ollama started with brew services; it starts again at each login" in result.stdout
    assert "Ollama is not running" not in result.stdout
    assert any(c.startswith("ollama pull") for c in calls(mac))
    assert not any(c.startswith("open") for c in calls(mac))


def test_in_a_terminal_the_homebrew_start_is_asked_first_and_no_means_no(mac):
    env = homebrew_ollama(mac)
    declined = run(mac, typed="n\nn\nno\nn\n", **env)
    assert "Start it now and at each login (brew services start ollama)? [Y/n]" in declined.stdout
    assert not any(c.startswith("brew") for c in calls(mac))
    assert "waiting  Ollama is not running: run  brew services start ollama  then run ./setup-mac.sh again." in declined.stdout
    accepted = run(mac, typed="y\ny\nno\nn\n", **env)
    assert "brew services start ollama" in calls(mac)
    assert line(accepted, "Ollama model").split()[2] == "ok"


def test_a_homebrew_start_that_fails_says_so_and_what_to_run(mac):
    result = run(mac, "--yes", AMIKA_OLLAMA_WAIT=0, **homebrew_ollama(mac, starts=False))
    assert result.returncode == 0, result.stderr
    assert "PROBLEM  'brew services start ollama' did not start Ollama. Run it yourself, then ./setup-mac.sh again." in result.stdout
    assert "waiting  Ollama is not running: run  brew services start ollama  then run ./setup-mac.sh again." in result.stdout
    assert not any(c.startswith("ollama pull") for c in calls(mac))


def test_an_ollama_app_is_opened_as_before_even_when_homebrew_also_has_ollama(mac):
    (mac["home"] / "Applications" / "Ollama.app").mkdir(parents=True)
    result = run(mac, "--yes", **homebrew_ollama(mac))
    assert not any(c.startswith("brew") for c in calls(mac))
    assert "waiting  Ollama is not running: open Ollama from Applications" in result.stdout


def test_model_is_pulled_once(mac):
    (mac["state"] / "up" / "ollama").touch()
    first = run(mac, "--yes")
    assert "ollama pull qwen3:8b" in calls(mac)
    assert "Ollama model  ok        qwen3:8b" in first.stdout
    second = run(mac, "--yes")
    assert calls(mac).count("ollama pull qwen3:8b") == 1
    assert "the language model qwen3:8b is already downloaded" in second.stdout


def test_skip_model_and_declined_model(mac):
    (mac["state"] / "up" / "ollama").touch()
    run(mac, "--yes", "--skip-model")
    run(mac, typed="n\nno\nn\n")
    assert not any(c.startswith("ollama pull") for c in calls(mac))


# ------------------------------------------------------------------ her voice: the license is the person's to type
def test_voice_license_is_never_accepted_without_the_person(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, "--yes")
    assert result.returncode == 0, result.stderr
    assert "never accepts it for you" in result.stdout
    assert not any(c.startswith("python311") for c in calls(mac))
    assert "Her voice     waiting   not installed: its license is yours to accept" in result.stdout
    assert "com.amika.voice.plist" not in agents(mac)


def test_typing_yes_installs_her_voice_and_no_flag_ever_accepts_it(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, typed="y\nyes\nn\n")
    assert result.returncode == 0, result.stderr
    log = calls(mac)
    assert "license-answer yes" in log
    assert not any("accept-voice-license" in c or "LICENSE ACCEPTED BY A FLAG" in c for c in log)
    tts = [c for c in log if c.startswith("python311 scripts/setup_tts.py")]
    assert len(tts) == 2 and "--assets-only" in tts[0] and "--assets-only" not in tts[1]
    assert all("--skip-avatar --skip-paper-doll" in c and "--cpu" not in c for c in tts)
    assert f"fetch -q --depth 1 https://github.com/zeekk0/OpenAmika {COMMIT}" in " ".join(log)
    assert "her voice server starts when you log in" in result.stdout
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.voice.plist").read_text()
    assert "<string>--device</string>\n    <string>cpu</string>" in plist and "MekaHime_Amika" in plist


def test_typing_anything_else_skips_her_voice_and_the_big_download(mac):
    (mac["state"] / "up" / "ollama").touch()
    result = run(mac, typed="y\nmaybe later\nn\n")
    assert result.returncode == 0, result.stderr
    tts = [c for c in calls(mac) if c.startswith("python311 scripts/setup_tts.py")]
    assert len(tts) == 1 and "--assets-only" in tts[0]
    assert "her voice was not downloaded" in result.stdout
    assert "Run  ./setup-mac.sh  in a Terminal window and type yes" in result.stdout or "Her brain is" in result.stdout


def test_b_lite_never_touches_her_voice(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, typed="y\nn\n", FAKE_MEM=8 * GB)
    assert not any(c.startswith(("python311", "git")) for c in calls(mac))
    assert "Her voice     ok        spoke a test line" in result.stdout and "the stock voice (Kokoro), not Amika's own" in result.stdout
    assert agents(mac) == ["com.amika.brain.plist"]
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.brain.plist").read_text()
    assert "<key>AMIKA_BRAIN_VOICE</key><string>kokoro</string>" in plist and "OPENAMIKA_DIR" not in plist
    assert json.loads((mac["home"] / "Library/Application Support/AmikaBrain/config.json").read_text()) == {"model": "gemma3:4b"}


# ------------------------------------------------------------------ her brain, and a second run changes nothing
def test_brain_missing_from_the_folder_is_said_not_failed(mac):
    result = run(mac, "--yes")
    assert result.returncode == 0
    assert "Her brain     waiting   not in this copy of the folder yet" in result.stdout
    assert (mac["repo"] / "amika-watch-bridge/.env").read_text().count("OPENAMIKA_MODE=mock") == 1


def test_full_run_then_second_run_changes_nothing(mac):
    (mac["state"] / "up" / "ollama").touch()
    brain = add_brain(mac)
    first = run(mac, typed="y\nyes\nn\n")
    assert first.returncode == 0, first.stderr
    assert agents(mac) == ["com.amika.brain.plist", "com.amika.voice.plist"]
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.brain.plist").read_text()
    assert f"<string>{brain}/.venv/bin/python</string>\n    <string>-m</string>\n    <string>amika_brain</string>" in plist
    # Her own voice server is installed, so her brain must not start its stock voice on the same port.
    assert "<key>AMIKA_BRAIN_VOICE</key><string>openamika</string>" in plist
    assert f"<key>AMIKA_BRAIN_OPENAMIKA_DIR</key><string>{mac['home']}/Library/Application Support/Amika/openamika</string>" in plist
    assert f"<key>WorkingDirectory</key><string>{brain}</string>" in plist
    bridge_env = (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert "OPENAMIKA_MODE=live" in bridge_env and "OLLAMA_MODEL=qwen3:8b" in bridge_env
    assert any(c.startswith("launchctl kickstart -k gui/501/com.amika.bridge") for c in calls(mac))
    assert "Pairing QR    ok" in first.stdout and "[QR CODE]" in first.stdout
    assert first.stdout.count("Next step:") == 1

    for name in ("brain", "voice"):
        (mac["state"] / "up" / name).touch()
    before, log_before = snapshot(mac["home"], mac["repo"]), calls(mac)
    second = run(mac, typed="n\n")  # the one question left: keep awake?
    assert second.returncode == 0, second.stderr
    after = snapshot(mac["home"], mac["repo"])
    changed = {p for p in before.keys() | after.keys() if before.get(p) != after.get(p)}
    assert {Path(p).name for p in changed} <= {"bridge-install.log", "setup.log"}, changed
    new = calls(mac)[len(log_before):]
    assert not any(c.startswith(("launchctl load", "launchctl unload", "launchctl kickstart", "ollama pull",
                                 "python311", "git -C")) and "rev-parse" not in c for c in new), new
    for label in ("Bridge", "Ollama model", "Her brain", "Her voice", "Pairing QR"):
        assert line(second, label).split()[2 if " " in label else 1] == "ok", second.stdout
    assert "Next step: put the apps on your iPhone and Watch" in second.stdout


def test_a_chosen_env_value_is_never_replaced(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge" / ".env"
    env_file.write_text("BRIDGE_PORT=8000\nOPENAMIKA_MODE=mock\nOLLAMA_MODEL=llama3.2:3b\n")
    config = mac["home"] / "Library/Application Support/AmikaBrain/config.json"
    config.parent.mkdir(parents=True)
    config.write_text('{"model": "mine:1b", "city": "Lisbon"}\n')
    result = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert env_file.read_text() == "BRIDGE_PORT=8000\nOPENAMIKA_MODE=live\nOLLAMA_MODEL=llama3.2:3b\n"
    assert config.read_text() == '{"model": "mine:1b", "city": "Lisbon"}\n'
    assert "Language model: mine:1b" in result.stdout and "ollama pull mine:1b" in calls(mac)
    # "live" is set once: a "mock" the person sets afterwards stays.
    env_file.write_text(env_file.read_text().replace("=live", "=mock"))
    run(mac, "--yes", FAKE_MEM=8 * GB)
    assert "OPENAMIKA_MODE=mock" in env_file.read_text()


def test_mail_goes_live_only_once_an_account_is_connected(mac):
    """mail-truth: the .env install.sh writes has no DIGEST_MODE (the Bridge then says to connect mail); once
    `python -m bridge.connect` has connected an account, setup writes DIGEST_MODE=live and restarts the Bridge."""
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge" / ".env"
    first = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert first.returncode == 0, first.stderr
    assert "DIGEST_MODE" not in env_file.read_text()
    assert "no mail account is connected, so the hourly says the time only" in first.stdout
    # The old .env.example's made-up mail is switched off when nothing is connected.
    env_file.write_text(env_file.read_text() + "DIGEST_MODE=mock\n")
    run(mac, "--yes", FAKE_MEM=8 * GB)
    assert "DIGEST_MODE=none\n" in env_file.read_text()

    (mac["state"] / "mail").write_text("gmail: connected (someone@example.com)\noutlook: not_connected\n")
    log_before = calls(mac)
    second = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert second.returncode == 0, second.stderr
    text = env_file.read_text()
    assert "DIGEST_MODE=live\n" in text and "DIGEST_MODE=none" not in text
    assert "mail connected: gmail. The Bridge reads it on this Mac (DIGEST_MODE=live)" in second.stdout
    assert "someone@example.com" not in second.stdout  # the address stays out of the screen and the log
    assert any(c.startswith("launchctl kickstart -k gui/501/com.amika.bridge") for c in calls(mac)[len(log_before):])
    # Once live, a run changes nothing more; a value the person chose afterwards stays.
    third = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert env_file.read_text() == text and "mail connected: gmail" in third.stdout
    env_file.write_text(text.replace("DIGEST_MODE=live", "DIGEST_MODE=off-for-now"))
    kept = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert "DIGEST_MODE=off-for-now" in env_file.read_text() and "which you chose: it is kept" in kept.stdout


FAKE_SCREEN_GETTER = """# fake tools/get_crisis_screen_model.py: run by the fake Bridge python below"""


def add_screen_getter(mac):
    """The crisis screen's getter, faked through the Bridge's python: --verify passes once a fetch has worked;
    FAKE_SCREEN_OFFLINE makes every fetch fail."""
    bridge = mac["repo"] / "amika-watch-bridge"
    (bridge / "tools").mkdir(exist_ok=True)
    (bridge / "tools" / "get_crisis_screen_model.py").write_text(FAKE_SCREEN_GETTER)
    py = bridge / ".venv" / "bin" / "python"
    py.parent.mkdir(parents=True, exist_ok=True)
    py.write_text('#!/bin/sh\ncase "$1" in -|-I) exec "$FAKE_REAL_PYTHON" "$@" ;; esac\n'
                  '[ "$2" != bridge.connect ] || { cat "$FAKE_STATE/mail" 2>/dev/null; exit 0; }\n'
                  'echo "bridge-python $*" >> "$FAKE_LOG"\n'
                  'if [ "$1" = tools/get_crisis_screen_model.py ]; then\n'
                  '  [ ! -f "$FAKE_STATE/screen" ] || exit 0\n'
                  '  [ "$2" != --verify ] && [ -z "${FAKE_SCREEN_OFFLINE:-}" ] && touch "$FAKE_STATE/screen" && exit 0\n'
                  '  exit 1\nfi\necho "[QR CODE]"\n')
    py.chmod(0o755)


def test_the_crisis_screen_files_are_fetched_once_and_offline_is_never_fatal(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    add_screen_getter(mac)
    offline = run(mac, "--yes", FAKE_MEM=8 * GB, FAKE_SCREEN_OFFLINE=1)
    assert offline.returncode == 0, offline.stderr
    assert "crisis screen: its model files are not here, so crisis care on this Mac uses the phrase list only" in offline.stdout
    before = calls(mac)
    fetched = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert fetched.returncode == 0 and "crisis screen: its model files are fetched and verified" in fetched.stdout
    new = calls(mac)[len(before):]
    assert "bridge-python tools/get_crisis_screen_model.py" in new  # the pinned fetch, no other source
    assert any(c.startswith("launchctl kickstart -k gui/501/com.amika.bridge") for c in new)  # loaded at start
    again = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert "crisis screen: its model files are here and verified" in again.stdout
    assert "bridge-python tools/get_crisis_screen_model.py" not in calls(mac)[len(before) + len(new):]
    env_file = mac["repo"] / "amika-watch-bridge" / ".env"
    env_file.write_text(env_file.read_text() + "MODEL_DIR=~/models\n")
    run(mac, "--yes", FAKE_MEM=8 * GB)
    assert "bridge-python tools/get_crisis_screen_model.py --verify --dir ~/models" in calls(mac)


def test_check_changes_nothing(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    run(mac, "--yes")
    before, log_before = snapshot(mac["home"], mac["repo"]), calls(mac)
    result = run(mac, "--check")
    assert result.returncode == 0, result.stderr
    assert snapshot(mac["home"], mac["repo"]) == before
    new = calls(mac)[len(log_before):]
    assert all(c == "ollama list" or c.startswith(("xcrun devicectl list devices", "xcrun devicectl list preferredDDI", "xcrun devicectl device info ddiServices", "curl-art")) for c in new), new
    assert "Pairing QR    ready" in result.stdout and "[QR CODE]" not in result.stdout
    fresh = run({**mac, "env": {**mac["env"], "HOME": str(mac["tmp"] / "nohome")}}, "--check")
    assert not (mac["tmp"] / "nohome").exists()
    assert "Next step:" in fresh.stdout


# ------------------------------------------------------------------ only where it says
def test_everything_lands_in_the_folders_it_lists(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    outside_before = snapshot(mac["tmp"])
    result = run(mac, "--keep-awake", "on")
    result = run(mac, typed="y\nyes\ny\n")
    assert result.returncode == 0, result.stderr
    listed = [text.split("   ")[0].strip() for text in result.stdout.split("== What this script touches")[1]
              .split("Nothing else")[0].splitlines() if text.startswith("  ")]
    home, repo = str(mac["home"]), str(mac["repo"])
    allowed = [repo, f"{home}/Library/LaunchAgents", f"{home}/Library/Application Support/Amika",
               f"{home}/Library/Application Support/AmikaBrain", f"{home}/Library/Logs/Amika"]
    for folder in allowed:
        assert any(folder in entry for entry in listed), (folder, listed)
    assert any(f"{home}/.cache/huggingface" in entry for entry in listed), listed
    ours = {str(mac["log"]), str(mac["state"])}
    for path in snapshot(mac["tmp"]).keys() - outside_before.keys():
        if any(path.startswith(o) for o in ours):
            continue
        assert any(path.startswith(folder + "/") for folder in allowed), f"{path} is outside the listed folders"
    assert "Nothing else, nothing with sudo" in result.stdout
    assert not any("sudo" in c or "pmset" in c for c in calls(mac))


# ------------------------------------------------------------------ sleep
def test_sleep_is_explained_and_keep_awake_is_opt_in_and_reversible(mac):
    result = run(mac, "--yes")
    assert "fall back" in result.stdout and "Lite Amika" in result.stdout
    assert "keep-awake is off" in result.stdout and "com.amika.awake.plist" not in agents(mac)

    on = run(mac, "--keep-awake", "on")
    assert on.returncode == 0, on.stderr
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.awake.plist").read_text()
    assert "<string>/usr/bin/caffeinate</string>\n    <string>-s</string>" in plist
    assert "Closing the lid still sleeps it" in on.stdout and "--keep-awake off" in on.stdout
    assert "ok       keep-awake is on" in run(mac, "--yes").stdout

    off = run(mac, "--keep-awake=off")
    assert "removed  keep-awake" in off.stdout and "com.amika.awake.plist" not in agents(mac)
    assert any(c.startswith("launchctl unload -w") and "com.amika.awake" in c for c in calls(mac))
    assert "nothing to remove" in run(mac, "--keep-awake", "off").stdout


def test_keep_awake_question_in_a_terminal(mac):
    (mac["bin"] / "ollama").unlink()
    run(mac, typed="y\n", FAKE_MEM=8 * GB)  # Ollama is missing, so the only question is keep-awake
    assert "com.amika.awake.plist" in agents(mac)


# ------------------------------------------------------------------ Option A
def test_option_a_uses_the_studys_settings(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, "--tier", "a", typed="y\nyes\nn\n", FAKE_MEM=36 * GB)
    assert result.returncode == 0, result.stderr
    log = calls(mac)
    assert "ollama pull gemma3:27b" in log
    core = [c for c in log if c.startswith("python311 scripts/setup_core.py")]
    assert len(core) == 1 and "--vision off" in core[0] and "--no-token-prompt" in core[0]
    assert not any("--cpu" in c for c in log if c.startswith("python311"))
    tts = [c for c in log if c.startswith("python311 scripts/setup_tts.py")]
    assert tts and not any("--skip-avatar" in c or "accept-voice-license" in c for c in tts)
    openamika = mac["home"] / "Library/Application Support/Amika/openamika"
    cfg = json.loads((openamika / "settings.json").read_text())
    assert cfg["speech_device"] == "cpu"
    assert cfg["embedder"] == {"device": "cpu", "dtype": "fp32", "port": 8011}
    assert cfg["vision"]["enabled"] is False
    assert cfg["services"]["tts"]["command"][-2:] == ["--device", "cpu"]
    assert not (openamika / "brain" / ".env").exists()  # no OpenRouter key is ever written
    assert agents(mac) == ["com.amika.openamika.plist"]
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.openamika.plist").read_text()
    assert "<string>launch.py</string>\n    <string>--no-browser</string>" in plist
    assert "Brain > Ollama > Detect models" in result.stdout and "do not enter an OpenRouter key" in result.stdout
    assert "OLLAMA_MODEL=gemma3:27b" in (mac["repo"] / "amika-watch-bridge/.env").read_text()

    # The choice is remembered, and a second run rewrites nothing in settings.json.
    settings_before = (openamika / "settings.json").read_bytes()
    again = run(mac, "--yes", FAKE_MEM=36 * GB)
    assert "Setting up: Option A" in again.stdout and "already has the Mac settings" in again.stdout
    assert (openamika / "settings.json").read_bytes() == settings_before
    assert len([c for c in calls(mac) if c.startswith("python311 scripts/setup_core.py")]) == 1

    # Back to the small brain: OpenAmika's login item goes, with a line saying so.
    back = run(mac, "--yes", "--tier", "b-hybrid", FAKE_MEM=36 * GB)
    assert "removed  OpenAmika (this Mac now runs the smaller brain instead)" in back.stdout
    assert agents(mac) == ["com.amika.brain.plist", "com.amika.voice.plist"]


def test_an_openrouter_key_is_called_out(mac):
    (mac["state"] / "up" / "ollama").touch()
    run(mac, "--tier", "a", typed="y\nyes\nn\n", FAKE_MEM=36 * GB)
    key_file = mac["home"] / "Library/Application Support/Amika/openamika/brain/.env"
    key_file.write_text("OPENROUTER_API_KEY=sk-or-something\n")
    result = run(mac, "--yes", FAKE_MEM=36 * GB)
    assert "paid cloud service" in result.stdout and "free local models only" in result.stdout
    assert key_file.read_text() == "OPENROUTER_API_KEY=sk-or-something\n"  # reported, never edited


# ------------------------------------------------------------------ uninstall
def test_uninstall_removes_only_the_login_items(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    run(mac, typed="y\nyes\ny\n")
    assert len(agents(mac)) == 3
    voice = mac["home"] / "Library/Application Support/Amika/openamika/vendor/tts-engine/Speakers/MekaHime_Amika"
    result = run(mac, "--uninstall")
    assert result.returncode == 0, result.stderr
    assert agents(mac) == [] and voice.is_dir()
    assert (mac["home"] / "Library/Application Support/AmikaBrain/config.json").exists()
    assert "./amika-watch-bridge/uninstall.sh" in result.stdout


# ------------------------------------------------------------------ the script itself
def test_shellcheck_clean():
    shellcheck = shutil.which("shellcheck")
    if shellcheck is None:
        if os.environ.get("CI"):
            pytest.fail("shellcheck is missing on the CI runner (ubuntu images ship it)")
        pytest.skip("shellcheck is not installed here")
    result = subprocess.run([shellcheck, str(SCRIPT)], capture_output=True, text=True)
    assert result.returncode == 0, result.stdout


def test_no_bash_4_only_syntax_and_no_silent_installs():
    # macOS ships bash 3.2; and the script must never install an app, use sudo or accept her license.
    text = SCRIPT.read_text()
    code = "\n".join(t for t in text.splitlines() if not t.lstrip().startswith("#"))
    for banned in ("declare -A", "mapfile", "readarray", "${!", ",,}", "^^}", "&>>", "brew install", "sudo ", "pmset",
                   "curl | sh", "installer -pkg"):
        # The one sudo it names is a command it tells the person to run themselves (pointing the Mac at Xcode).
        allowed = code.replace("with sudo", "").replace("nothing with sudo", "").replace("run:  sudo xcode-select", "").replace("needs sudo, nothing", "")
        assert banned not in allowed, banned
    assert "--accept-voice-license" not in code
    assert text.startswith("#!/bin/bash\n") and os.access(SCRIPT, os.X_OK)


def test_brain_without_a_lockfile_gets_python_312_and_its_voice_packages(mac):
    # amika-brain as it is on claude/v15-mac-brain: requirements.txt + requirements-voice.txt (ears, Kokoro), no uv.lock.
    brain = add_brain(mac)
    (brain / "uv.lock").unlink()
    (brain / "requirements.txt").write_text("")
    (brain / "requirements-voice.txt").write_text("")
    result = run(mac, "--yes", FAKE_MEM=8 * GB)
    assert result.returncode == 0, result.stderr
    log = calls(mac)
    assert any(c.startswith("uv venv --quiet --python 3.12 .venv") for c in log), log
    assert any(c.startswith("uv pip install") and "-r requirements.txt -r requirements-voice.txt" in c for c in log), log
    run(mac, "--yes", FAKE_MEM=8 * GB)
    assert len([c for c in calls(mac) if c.startswith("uv venv")]) == 1


# ------------------------------------------------------------------ an Intel Mac, Xcode, the iPhone and the Watch
INTEL = {"FAKE_ARCH": "x86_64", "FAKE_ARM64": 0, "FAKE_MEM": 16 * GB}


def device(platform="iOS", model="iPhone 16", version="26.2", kind="iPhone", name="Somebody's iPhone", devmode="enabled"):
    return {"hardwareProperties": {"platform": platform, "deviceType": kind, "marketingName": model},
            "deviceProperties": {"name": name, "osVersionNumber": version, "developerModeStatus": devmode}}


def see(mac, *devices):
    (mac["state"] / "devices.json").write_text(json.dumps({"result": {"devices": list(devices)}}))


def test_an_intel_mac_is_told_the_model_runs_on_the_processor_only(mac):
    result = run(mac, "--check", FAKE_MACOS="15.7", **INTEL)
    assert "Setting up: B-lite" in result.stdout and "Language model: gemma3:4b" in result.stdout
    assert "Intel Mac: Ollama runs the model on the processor only" in result.stdout and "not measured" in result.stdout
    assert "Intel Mac" not in run(mac, "--check").stdout


def test_macos_too_old_for_the_xcode_that_builds_the_apps_says_to_update_macos_first(mac):
    (mac["state"] / "up" / "ollama").touch()
    (mac["state"] / "models").write_text("gemma3:4b abc 3GB now\n")
    add_brain(mac)
    run(mac, "--yes", FAKE_MACOS="15.4", FAKE_XCODE="none", **INTEL)
    (mac["state"] / "up" / "brain").touch()
    result = run(mac, "--check", FAKE_MACOS="15.4", FAKE_XCODE="none", **INTEL)
    assert result.returncode == 0, result.stderr
    assert "Xcode         PROBLEM   macOS 15.4 is too old for Xcode 26.3" in result.stdout and "macOS 15.6 or newer" in result.stdout
    assert "to do     Apple menu > System Settings > General > Software Update: install the newest macOS it offers" in result.stdout
    assert "Next step: Update macOS so that Xcode 26.3 can run (the Xcode line above has the steps)." in result.stdout
    assert not any(c.startswith("xcrun") for c in calls(mac))  # no Xcode: its device list is not asked for


def test_missing_xcode_names_the_one_this_mac_can_run_and_where_to_get_it(mac):
    sequoia = run(mac, "--check", FAKE_MACOS="15.7", FAKE_XCODE="none", **INTEL).stdout
    assert "Xcode         missing" in sequoia
    assert "Get Xcode 26.3 (free): open  https://developer.apple.com/download/all/?q=Xcode%2026.3" in sequoia
    assert "Not the App Store: it offers only the newest Xcode, which does not run on this macOS" in sequoia
    tahoe = run(mac, "--check", FAKE_MACOS="26.2", FAKE_XCODE="none").stdout
    assert "Install Xcode from the App Store" in tahoe and "Xcode%2026.3" not in tahoe


def test_an_old_xcode_and_an_unselected_xcode_are_told_apart(mac, tmp_path):
    old = run(mac, "--check", FAKE_MACOS="15.7", FAKE_XCODE="16.4").stdout
    assert "Xcode         PROBLEM   Xcode 16.4 is too old" in old and "Get Xcode 26.3" in old
    apps = tmp_path / "Applications"
    (apps / "Xcode.app").mkdir(parents=True)
    unselected = run(mac, "--check", FAKE_MACOS="15.7", FAKE_XCODE="none", AMIKA_APPS_DIR=apps).stdout
    assert "Xcode         waiting" in unselected and f'sudo xcode-select -s "{apps}/Xcode.app"' in unselected
    assert "Xcode         ok        26.3" in run(mac, "--check", FAKE_MACOS="15.7").stdout
    assert "older than 26.3" in run(mac, "--check", FAKE_MACOS="15.7", FAKE_XCODE="26.1").stdout


def test_it_prints_each_device_and_its_software_version_but_never_its_name(mac):
    run(mac, "--yes")  # the Bridge's Python reads Xcode's device list
    see(mac, device(), device("watchOS", "Apple Watch Series 10", "26.2", "appleWatch", "Somebody's Watch"),
        device("tvOS", "Apple TV", "26.0", "appleTV"))
    out = run(mac, "--check").stdout
    assert "iPhone        ok        iPhone 16, iOS 26.2" in out
    assert "Watch         ok        Apple Watch Series 10, watchOS 26.2" in out
    assert "Somebody" not in out and "Apple TV" not in out
    assert any(c.startswith("xcrun devicectl list devices") for c in calls(mac))


def test_a_device_newer_than_xcode_is_called_not_measured_and_an_old_one_must_update(mac):
    run(mac, "--yes")
    see(mac, device(version="26.4.1"), device("watchOS", "Apple Watch SE", "11.5", "appleWatch"),
        device(model="iPhone 15", version="26.3.1", devmode="disabled"))
    out = run(mac, "--check").stdout
    assert "iPhone        check     iPhone 16, iOS 26.4.1: newer than Xcode 26.3. Whether this Xcode installs onto it is not measured." in out
    assert "When Xcode refuses your" in out
    assert "Watch         PROBLEM   Apple Watch SE runs watchOS 11.5: the apps need watchOS 26.0 or newer" in out
    assert "iPhone        ok        iPhone 15, iOS 26.3.1" in out  # a patch release of Xcode's own version
    assert out.count("Developer Mode is off on this iPhone") == 1


def test_no_device_connected_is_a_wait_not_a_failure(mac):
    result = run(mac, "--check")
    assert result.returncode == 0
    assert "iPhone        waiting   Xcode sees none: connect the iPhone by cable" in result.stdout
    see(mac)
    assert "iPhone        waiting   Xcode sees none" in run(mac, "--check").stdout


def test_speech_packages_that_do_not_install_leave_her_brain_for_typed_chat_and_say_so(mac):
    # An Intel Mac today: PyTorch's last Intel-Mac build is 2.2, and requirements-voice.txt asks for a newer one.
    brain = add_brain(mac)
    (brain / "uv.lock").unlink()
    (brain / "requirements.txt").write_text("")
    (brain / "requirements-voice.txt").write_text("")
    uv = mac["bin"] / "fake-uv"
    working = uv.read_text()
    uv.write_text(working.replace('case "$1 $2" in', 'case "$*" in *requirements-voice.txt*) exit 1 ;; esac\ncase "$1 $2" in'))
    (mac["state"] / "up" / "ollama").touch()
    (mac["state"] / "up" / "brain").touch()
    (mac["state"] / "models").write_text("gemma3:4b abc 3GB now\n")
    result = run(mac, "--yes", **INTEL)
    assert result.returncode == 0, result.stderr
    assert "PROBLEM  her brain's ears and stock voice did not install on this Mac" in result.stdout
    assert "com.amika.brain.plist" in agents(mac)
    assert line(result, "Her voice").split()[2] == "PROBLEM"
    assert "Her brain answers typed messages only on this Mac for now" in result.stdout
    uv.write_text(working)  # a later copy of the folder whose packages install: the next run repairs it
    again = run(mac, "--yes", **INTEL)
    assert line(again, "Her voice").split()[2] == "ok"


def test_look_uses_her_model_when_it_can_see_and_stays_off_with_a_reason_when_it_cannot(mac):
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    seeing = run(mac, "--yes", **INTEL)  # gemma3:4b
    assert "VISION_PROVIDER=ollama" in env_file.read_text() and "VISION_MODEL=gemma3:4b" in env_file.read_text()
    assert "Look uses the same model" in seeing.stdout
    assert line(seeing, "Look").split()[1] == "ok" and "gemma3:4b" in line(seeing, "Look")
    env_file.write_text(env_file.read_text().replace("VISION_PROVIDER=ollama", "VISION_PROVIDER=mock"))
    run(mac, "--yes", **INTEL)  # once only: a value the person set back stays
    assert "VISION_PROVIDER=mock" in env_file.read_text()


def test_look_stays_off_with_a_model_that_cannot_see(mac):
    add_brain(mac)
    result = run(mac, "--yes")  # Apple Silicon, 16 GB: qwen3:8b
    env_text = (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert "VISION_PROVIDER=mock" in env_text and "VISION_MODEL=qwen2.5vl:7b" in env_text
    assert "Look stays off: qwen3:8b cannot see images" in result.stdout
    assert line(result, "Look").split()[1] == "off"
    assert not any(c.startswith("ollama pull") and "qwen3:8b" not in c for c in calls(mac))  # never a second model


def test_an_intel_mac_gets_its_own_speech_packages_and_never_the_pytorch_list(mac):
    brain = add_brain(mac)
    (brain / "uv.lock").unlink()
    for name in ("requirements.txt", "requirements-voice.txt", "requirements-voice-intel.txt"):
        (brain / name).write_text("")
    assert run(mac, "--yes", **INTEL).returncode == 0
    installs = [c for c in calls(mac) if c.startswith("uv pip install")]
    assert installs and all("-r requirements.txt -r requirements-voice-intel.txt" in c for c in installs), installs
    assert "<key>AMIKA_BRAIN_VOICE</key><string>kokoro</string>" in (mac["home"] / "Library/LaunchAgents/com.amika.brain.plist").read_text()
    assert "com.amika.voice.plist" not in agents(mac)


# ------------------------------------------------------------------ Option A that does not install (review B1)
def working_b(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    assert run(mac, typed="y\nyes\nn\n", FAKE_MEM=36 * GB).returncode == 0
    assert agents(mac) == ["com.amika.brain.plist", "com.amika.voice.plist"]
    mac["log"].write_text("")  # only what the Option A run does is looked at
    return mac["home"] / "Library/Application Support/Amika/tier"


def test_option_a_without_a_terminal_removes_nothing_and_keeps_the_working_brain(mac):
    tier = working_b(mac)
    result = run(mac, "--tier", "a", "--yes", FAKE_MEM=36 * GB)
    assert result.returncode == 0, result.stderr
    assert agents(mac) == ["com.amika.brain.plist", "com.amika.voice.plist"]
    assert tier.read_text().strip() == "b-hybrid"
    assert "OPENAMIKA_MODE=live" in (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert "PROBLEM  Option A (real OpenAmika) is not installed" in result.stdout and "Her working brain was not touched" in result.stdout
    assert not any(c.startswith("ollama pull") for c in calls(mac))  # N6: no 27B download for an Option A that cannot install
    assert line(result, "Option A").split()[2] == "PROBLEM"
    assert "Next step: Option A is not installed" in result.stdout
    assert not any(c.startswith("launchctl unload") for c in calls(mac))
    later = run(mac, "--check", FAKE_MEM=36 * GB)  # the next plain run is B again, not a broken A
    assert "Setting up: B-hybrid" in later.stdout


def test_option_a_whose_installer_fails_removes_nothing_and_keeps_the_working_brain(mac):
    tier = working_b(mac)
    py = mac["bin"] / "python311"
    py.write_text(py.read_text().replace("    scripts/setup_core.py)", "    scripts/setup_core.py) echo 'step failed'; exit 1 ;;\n    scripts/never)"))
    result = run(mac, "--tier", "a", typed="n\nn\nn\n", FAKE_MEM=36 * GB)  # the 27B download, keep-awake
    assert result.returncode == 0, result.stderr
    assert agents(mac) == ["com.amika.brain.plist", "com.amika.voice.plist"]
    assert tier.read_text().strip() == "b-hybrid"
    assert "OpenAmika's installer did not finish" in result.stdout
    assert not any(c.startswith("launchctl unload") for c in calls(mac))


def test_option_a_that_fails_on_a_fresh_mac_leaves_the_smaller_brain_running(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, "--tier", "a", "--yes", FAKE_MEM=36 * GB)
    assert result.returncode == 0, result.stderr
    assert "com.amika.brain.plist" in agents(mac) and "com.amika.openamika.plist" not in agents(mac)
    assert (mac["home"] / "Library/Application Support/Amika/tier").read_text().strip() == "b-hybrid"


def test_option_a_that_installs_swaps_the_login_items_and_only_then_is_written_down(mac):
    tier = working_b(mac)
    result = run(mac, "--tier", "a", typed="n\nn\nn\n", FAKE_MEM=36 * GB)  # the 27B download, keep-awake
    assert result.returncode == 0, result.stderr
    assert agents(mac) == ["com.amika.openamika.plist"]
    assert tier.read_text().strip() == "a"


# ------------------------------------------------------------------ the review's smaller findings
def test_the_bridge_keeps_canned_replies_until_her_brain_answers(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    slow = run(mac, "--yes", FAKE_BRAIN_SLOW=1)
    assert "OPENAMIKA_MODE=mock" in env_file.read_text() and "OLLAMA_MODEL=qwen2.5:7b" in env_file.read_text()
    assert "the Bridge keeps its canned replies for now" in slow.stdout
    assert "Next step: Give her brain a minute" in slow.stdout and "run  ./setup-mac.sh  again" in slow.stdout
    (mac["state"] / "up" / "brain").touch()
    answered = run(mac, "--yes")
    assert "OPENAMIKA_MODE=live" in env_file.read_text() and "OLLAMA_MODEL=qwen3:8b" in env_file.read_text()
    assert "OPENAMIKA_MODE=live (it was mock" in answered.stdout


def test_check_cannot_be_combined_with_something_that_changes_the_mac(mac):
    add_brain(mac)
    run(mac, "--yes")
    before = agents(mac)
    for extra in (("--uninstall",), ("--keep-awake", "on")):
        result = run(mac, "--check", *extra)
        assert result.returncode == 1 and "--check only looks and changes nothing" in result.stderr
    assert agents(mac) == before and "com.amika.brain.plist" in before


def test_a_cloud_model_in_her_settings_is_never_pulled_or_handed_to_the_bridge(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    home = mac["home"] / "Library/Application Support/AmikaBrain"
    home.mkdir(parents=True)
    (home / "config.json").write_text('{"model": "gpt-oss:120b-cloud"}')
    result = run(mac, "--yes")
    assert result.returncode == 0, result.stderr
    assert "gpt-oss:120b-cloud: that is a cloud model" in result.stdout and "Language model: qwen3:8b" in result.stdout
    assert not any("gpt-oss" in c for c in calls(mac)), calls(mac)
    assert "gpt-oss" not in (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert (home / "config.json").read_text() == '{"model": "gpt-oss:120b-cloud"}'  # theirs to change; said, not edited


def test_a_model_named_without_a_tag_is_found_as_latest_and_not_pulled_again(mac):
    (mac["state"] / "up" / "ollama").touch()
    (mac["state"] / "models").write_text("gemma3:latest abc 3GB now\n")
    home = mac["home"] / "Library/Application Support/AmikaBrain"
    home.mkdir(parents=True)
    (home / "config.json").write_text('{"model": "gemma3"}')
    result = run(mac, "--yes")
    assert "the language model gemma3 is already downloaded" in result.stdout
    assert not any(c.startswith("ollama pull") for c in calls(mac))


def test_the_bridge_key_never_stays_in_the_install_log(mac):
    installer = mac["repo"] / "amika-watch-bridge/install.sh"
    installer.write_text(installer.read_text().replace("OLLAMA_MODEL=qwen2.5:7b\\n", "OLLAMA_MODEL=qwen2.5:7b\\nBRIDGE_API_KEY=s3cr3t-key-000\\n")
                         + '\necho "Pair by hand with this key: s3cr3t-key-000 (twice: s3cr3t-key-000)"\n')
    result = run(mac, "--yes")
    assert result.returncode == 0, result.stderr
    log = (mac["home"] / "Library/Logs/Amika/bridge-install.log").read_text()
    assert "s3cr3t-key-000" not in log and log.count("[the key: it is in amika-watch-bridge/.env]") == 2
    assert "s3cr3t-key-000" not in result.stdout + result.stderr


def test_the_example_values_the_script_swaps_are_the_ones_in_the_bridges_env_example():
    example = (REPO / "amika-watch-bridge/.env.example").read_text()
    script = SCRIPT.read_text()
    for name, key in (("BRIDGE_EXAMPLE_TRIAGE_MODEL", "OLLAMA_MODEL"), ("BRIDGE_EXAMPLE_VISION_MODEL", "VISION_MODEL"),
                      ("BRIDGE_EXAMPLE_TALK_TIMEOUT", "TALK_TIMEOUT_S"), ("BRIDGE_EXAMPLE_VISION_TIMEOUT", "VISION_TIMEOUT_S")):
        value = re.search(rf'^{name}="([^"]+)"', script, re.M).group(1)
        assert f"\n{key}={value}\n" in example, (name, value)
    assert "\nOPENAMIKA_MODE=mock\n" in example and "\nVISION_PROVIDER=mock\n" in example


def test_ci_runs_the_script_on_the_intel_runner_from_its_own_workflow():
    # Its own workflow file, so a change to the script never starts ci.yml's macOS app jobs.
    workflow = (REPO / ".github/workflows/setup-mac-intel.yml").read_text()
    assert "runs-on: macos-15-intel" in workflow and "./setup-mac.sh --yes" in workflow
    assert "workflow_dispatch" in workflow and "schedule" in workflow and "\n  push:" not in workflow  # never on a push
    assert "setup-mac" not in (REPO / ".github/workflows/ci.yml").read_text()


# ------------------------------------------------------------------ the second review's follow-ups (N1 to N8)
def test_a_missing_brain_folder_does_not_remove_a_running_openamika(mac):
    tier = working_b(mac)
    assert run(mac, "--tier", "a", typed="n\nn\nn\n", FAKE_MEM=36 * GB).returncode == 0
    assert agents(mac) == ["com.amika.openamika.plist"]
    shutil.rmtree(mac["repo"] / "amika-brain")
    tier.write_text("b-hybrid\n")
    result = run(mac, "--yes", FAKE_MEM=36 * GB)
    assert result.returncode == 0, result.stderr
    assert agents(mac) == ["com.amika.openamika.plist"]  # nothing to replace it with: it stays
    assert "removed" not in result.stdout


def test_a_cloud_model_is_refused_whatever_its_capitals(mac):
    home = mac["home"] / "Library/Application Support/AmikaBrain"
    home.mkdir(parents=True)
    (home / "config.json").write_text('{"model": "GPT-OSS:120B-Cloud"}')
    out = run(mac, "--check").stdout
    assert "GPT-OSS:120B-Cloud: that is a cloud model" in out and "Language model: qwen3:8b" in out


@pytest.mark.parametrize("model, sees", [("gemma3:4b", True), ("gemma3:12b-it-qat", True), ("gemma3:27b", True),
                                         ("gemma3:1b", False), ("gemma3:270m", False)])
def test_only_the_gemma3_sizes_that_take_images_turn_look_on(mac, model, sees):
    add_brain(mac)
    home = mac["home"] / "Library/Application Support/AmikaBrain"
    home.mkdir(parents=True)
    (home / "config.json").write_text('{"model": "%s"}' % model)
    result = run(mac, "--yes")
    env_text = (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert ("VISION_PROVIDER=ollama" in env_text) == sees
    assert ("Look stays off" in result.stdout) != sees


@pytest.mark.parametrize("odd", ['[]', '{"result": []}', '{"result": {"devices": {"a": 1}}}', '{"result": {"devices": [1, "x", null]}}',
                                 '{"result": {"devices": [{"hardwareProperties": "?", "deviceProperties": 3}]}}', 'not json'])
def test_odd_device_lists_never_print_a_traceback(mac, odd):
    run(mac, "--yes")
    (mac["state"] / "devices.json").write_text(odd)
    result = run(mac, "--check")
    assert result.returncode == 0
    assert "Traceback" not in result.stdout + result.stderr
    assert "iPhone        waiting   Xcode sees none" in result.stdout


def test_an_ipad_is_not_listed_as_a_target(mac):
    run(mac, "--yes")
    see(mac, device(model="iPad Air", kind="iPad"), device())
    out = run(mac, "--check").stdout
    assert "iPad" not in out and "iPhone        ok        iPhone 16, iOS 26.2" in out


def test_tahoe_advice_does_not_promise_that_the_app_stores_xcode_runs(mac):
    out = run(mac, "--check", FAKE_MACOS="26.3", FAKE_XCODE="none").stdout
    assert "If the App Store says this macOS is too old for its Xcode" in out
    assert "the newest Xcode 26.4 or later whose page names macOS 26.3" in out


def test_a_flag_without_its_value_says_what_is_missing(mac):
    for flag, words in (("--tier", "--tier needs a value: a, b-hybrid or b-lite"), ("--keep-awake", "--keep-awake needs a value: on or off")):
        result = run(mac, "--check", flag)
        assert result.returncode == 1 and words in result.stderr


def test_a_quoted_key_is_scrubbed_from_the_install_log_too(mac):
    installer = mac["repo"] / "amika-watch-bridge/install.sh"
    installer.write_text(installer.read_text() + """
grep -q s3cr3t "$HERE/.env" || { grep -v BRIDGE_API_KEY "$HERE/.env" > "$HERE/.env.t"; mv "$HERE/.env.t" "$HERE/.env"; echo 'BRIDGE_API_KEY="s3cr3t-key-000"' >> "$HERE/.env"; }
echo "key: s3cr3t-key-000"
""")
    assert run(mac, "--yes").returncode == 0
    assert 'BRIDGE_API_KEY="s3cr3t-key-000"' in (mac["repo"] / "amika-watch-bridge/.env").read_text()
    assert "s3cr3t-key-000" not in (mac["home"] / "Library/Logs/Amika/bridge-install.log").read_text()


def test_an_intel_mac_gives_her_20_seconds_to_answer_once_and_says_how_to_measure(mac):
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    result = run(mac, "--yes", **INTEL)
    assert "TALK_TIMEOUT_S=30" in env_file.read_text() and "TALK_TIMEOUT_S=10" not in env_file.read_text()
    assert "TALK_TIMEOUT_S=30 (it was 10)" in result.stdout and "python -m amika_brain.measure" in result.stdout
    env_file.write_text(env_file.read_text().replace("TALK_TIMEOUT_S=30", "TALK_TIMEOUT_S=10"))
    run(mac, "--yes", **INTEL)  # once only: a value set back by hand stays
    assert "TALK_TIMEOUT_S=10" in env_file.read_text()


def test_the_talk_wait_is_added_when_unset_kept_when_chosen_and_untouched_on_apple_silicon(mac):
    add_brain(mac)
    installer = mac["repo"] / "amika-watch-bridge/install.sh"
    plain = installer.read_text()
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    installer.write_text(plain.replace("TALK_TIMEOUT_S=10\\n", ""))
    run(mac, "--yes", **INTEL)
    assert env_file.read_text().count("TALK_TIMEOUT_S=30") == 1
    for chosen, env in (("TALK_TIMEOUT_S=35", INTEL), ("TALK_TIMEOUT_S=10", {})):
        env_file.unlink()
        (mac["home"] / "Library/Application Support/Amika/bridge-live").unlink()
        installer.write_text(plain.replace("TALK_TIMEOUT_S=10", chosen))
        run(mac, "--yes", **env)
        assert chosen in env_file.read_text() and "TALK_TIMEOUT_S=30" not in env_file.read_text()


def test_an_intel_mac_gives_a_look_longer_once_and_apple_silicon_keeps_the_bridges_ten(mac):
    """docs/LOOK.md: VISION_TIMEOUT_S on Intel, set once (added when missing, swapped from the example's 10), kept
    when chosen; untouched on Apple silicon."""
    add_brain(mac)
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    intel = re.search(r'^VISION_TIMEOUT_INTEL="(\d+)"', SCRIPT.read_text(), re.M).group(1)
    result = run(mac, "--yes", **INTEL)
    assert env_file.read_text().count(f"VISION_TIMEOUT_S={intel}") == 1 and int(intel) > 10
    assert f"VISION_TIMEOUT_S={intel}" in result.stdout and "tools/look_check.py" in result.stdout
    env_file.write_text(env_file.read_text().replace(f"VISION_TIMEOUT_S={intel}", "VISION_TIMEOUT_S=10"))
    run(mac, "--yes", **INTEL)  # once only: a value set back by hand stays
    assert "VISION_TIMEOUT_S=10" in env_file.read_text() and f"VISION_TIMEOUT_S={intel}" not in env_file.read_text()
    installer = mac["repo"] / "amika-watch-bridge/install.sh"
    plain = installer.read_text()
    for chosen, env in (("VISION_TIMEOUT_S=90", INTEL), ("VISION_TIMEOUT_S=10", {})):
        env_file.unlink()
        (mac["home"] / "Library/Application Support/Amika/bridge-live").unlink()
        installer.write_text(plain.replace("TALK_TIMEOUT_S=10\\n", f"TALK_TIMEOUT_S=10\\n{chosen}\\n"))
        run(mac, "--yes", **env)
        assert chosen in env_file.read_text() and f"VISION_TIMEOUT_S={intel}" not in env_file.read_text()


# ------------------------------------------------------------------ her look (the private art pack)
PNG = b"\x89PNG\r\n\x1a\n" + b"made-up bytes, not a picture"
SIZES = ("phone", "watch-40", "watch-41", "watch-42", "watch-44", "watch-45", "watch-46", "watch-49")


def art_zip(path, sizes=SIZES, extra=()):
    """A made-up pack: pack/layers/<size>/{manifest.json, base.png, eyes_open.png, mouth_a.png} and two loose files."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("README.md", "about the pack")
        z.writestr("checksums.txt", "ignored")
        for size in sizes:
            z.writestr(f"pack/layers/{size}/manifest.json", json.dumps({"schema": "amika-alive/1", "target": size}))
            for name in ("base.png", "eyes_open.png", "mouth_a.png"):
                z.writestr(f"pack/layers/{size}/{name}", PNG)
        for name, data in extra:
            z.writestr(name, data)
    return path


def art_dir(mac):
    return mac["home"] / "Library/Application Support/Amika/art"


def bridge_env(mac):
    return (mac["repo"] / "amika-watch-bridge" / ".env").read_text()


def test_art_pack_lands_outside_the_checkout_owner_only_and_the_bridge_is_pointed_at_it(mac):
    pack = art_zip(mac["tmp"] / "given" / "amika-art-pack.zip")
    result = run(mac, "--yes", "--art-pack", pack)
    assert result.returncode == 0, result.stderr
    art = art_dir(mac)
    assert sorted(p.name for p in (art / "layers").iterdir()) == sorted(SIZES)
    assert (art / "layers" / "phone" / "base.png").read_bytes() == PNG
    assert not list(art.rglob("README.md")) and not list(art.rglob("checksums.txt"))
    for path in [art, *art.rglob("*")]:
        assert stat.S_IMODE(path.stat().st_mode) == (0o700 if path.is_dir() else 0o600), path
    assert f"ART_PACK_DIR={art}\n" in bridge_env(mac)
    assert any(c.startswith("launchctl kickstart -k") and c.endswith("com.amika.bridge") for c in calls(mac))
    assert "her art is on this Mac: 8 sizes (32 files)" in result.stdout
    assert line(result, "Her look").split()[2:] == "ok her own art (8 sizes)".split()
    # nothing of it in the checkout, and no file name of the art on the screen or in a log
    assert not [p for p in mac["repo"].rglob("*") if p.suffix == ".png" or p.name == "manifest.json"]
    logs = "".join(p.read_text() for p in (mac["home"] / "Library/Logs").rglob("*") if p.is_file())
    for name in ("base.png", "eyes_open", "mouth_a", "manifest.json", "watch-41"):
        assert name not in result.stdout + result.stderr + logs, name


def test_the_bridge_key_reaches_curl_on_stdin_only(mac):
    run(mac, "--yes", "--art-pack", art_zip(mac["tmp"] / "p.zip"))
    asked = [c for c in calls(mac) if c.startswith("curl-art")]
    assert asked and all("fake-key" not in c and "-K -" in c for c in asked)


def test_a_second_run_with_the_same_pack_changes_nothing(mac):
    pack = art_zip(mac["tmp"] / "p.zip")
    run(mac, "--yes", "--art-pack", pack)
    before, log_before = snapshot(mac["home"], mac["repo"]), calls(mac)
    inode = (art_dir(mac) / "layers" / "phone" / "base.png").stat().st_ino
    again = run(mac, "--yes", "--art-pack", pack)
    assert "her art is on this Mac already" in again.stdout
    assert snapshot(mac["home"], mac["repo"]) == before
    assert (art_dir(mac) / "layers" / "phone" / "base.png").stat().st_ino == inode
    assert not any("kickstart" in c for c in calls(mac)[len(log_before):])
    plain = run(mac, "--yes")  # and without the flag: her art stays, the Bridge still serves it
    assert "her art is on this Mac already" in plain.stdout and "her own art (8 sizes)" in plain.stdout
    check = run(mac, "--check")
    assert "her own art (8 sizes)" in check.stdout and snapshot(mac["home"], mac["repo"]) == before


def test_a_pack_in_downloads_is_offered_and_a_no_leaves_it_alone(mac):
    art_zip(mac["home"] / "Downloads" / "amika-art-pack.zip")
    no = run(mac, typed="n\nn\nn\nn\n")
    assert "Found amika-art-pack.zip in your Downloads folder" in no.stdout
    assert not art_dir(mac).exists() and "ART_PACK_DIR=\n" in bridge_env(mac)
    assert line(no, "Her look").split()[2] == "missing" and "no art pack found" in line(no, "Her look")
    yes = run(mac, typed="y\nn\nn\nn\n")
    assert (art_dir(mac) / "layers" / "watch-49" / "manifest.json").exists()
    assert "her own art (8 sizes)" in yes.stdout
    later = run(mac, typed="n\nn\nn\n")  # the same file is not offered twice
    assert "Found amika-art-pack.zip" not in later.stdout and "her art is on this Mac already" in later.stdout


def test_without_a_pack_the_missing_look_is_named_with_how_to_change_it(mac):
    result = run(mac, "--yes")
    assert "no art pack yet" in result.stdout and "--art-pack PATH_TO_ZIP" in result.stdout
    assert line(result, "Her look").startswith("Her look      missing   a soft glow (no art pack found:")
    assert not art_dir(mac).exists()


def test_a_pack_with_fewer_sizes_says_how_many(mac):
    result = run(mac, "--yes", "--art-pack", art_zip(mac["tmp"] / "p.zip", sizes=("phone", "watch-45")))
    assert "her own art (2 of 8 sizes" in line(result, "Her look")


@pytest.mark.parametrize("entry, why", [
    (("/etc/evil.png", PNG), "absolute"),
    (("pack/layers/phone/../../../../evil.png", PNG), "'..'"),
    (("pack\\layers\\phone\\evil.png", PNG), "odd path"),
])
def test_an_unsafe_pack_is_refused_whole_and_what_was_there_stays(mac, entry, why):
    good = art_zip(mac["tmp"] / "good.zip", sizes=("phone",))
    run(mac, "--yes", "--art-pack", good)
    before = snapshot(mac["home"])
    bad = art_zip(mac["tmp"] / "bad.zip", extra=[entry])
    result = run(mac, "--yes", "--art-pack", bad)
    assert result.returncode == 0
    assert "PROBLEM  the art pack was not used" in result.stdout and why in result.stdout
    assert "evil" not in result.stdout + result.stderr
    after = snapshot(mac["home"])
    assert {k: v for k, v in after.items() if "/Amika/art" in k} == {k: v for k, v in before.items() if "/Amika/art" in k}
    assert not list(mac["tmp"].rglob("evil.png"))
    assert "her own art (1 of 8 sizes" in result.stdout


def test_a_missing_or_broken_zip_is_a_problem_line_not_a_crash(mac):
    missing = run(mac, "--yes", "--art-pack", mac["tmp"] / "nothing.zip")
    assert missing.returncode == 0 and "there is no file at the art pack path" in missing.stdout
    broken = mac["tmp"] / "broken.zip"
    broken.write_bytes(b"not a zip")
    result = run(mac, "--yes", "--art-pack", broken)
    assert result.returncode == 0 and "not a zip file that can be read" in result.stdout
    assert not art_dir(mac).exists() and "Traceback" not in result.stdout + result.stderr


def test_an_art_folder_you_chose_in_env_is_not_replaced(mac):
    run(mac, "--yes")
    env_file = mac["repo"] / "amika-watch-bridge" / ".env"
    env_file.write_text(env_file.read_text().replace("ART_PACK_DIR=\n", "ART_PACK_DIR=/somewhere/else\n"))
    result = run(mac, "--yes", "--art-pack", art_zip(mac["tmp"] / "p.zip"))
    assert "ART_PACK_DIR=/somewhere/else\n" in bridge_env(mac) and "which you chose" in result.stdout
    assert "names another folder" in line(result, "Her look")


def test_uninstall_asks_before_removing_her_art_and_keeps_it_unless_you_say_yes(mac):
    run(mac, "--yes", "--art-pack", art_zip(mac["tmp"] / "p.zip"))
    kept = run(mac, "--uninstall")
    assert art_dir(mac).is_dir() and "Kept: her art" in kept.stdout
    kept = run(mac, "--uninstall", typed="n\n")
    assert art_dir(mac).is_dir() and "Also remove her art" in kept.stdout
    gone = run(mac, "--uninstall", typed="y\n")
    assert not art_dir(mac).exists() and "removed  her art" in gone.stdout
    assert "ART_PACK_DIR=\n" in bridge_env(mac)


def test_check_refuses_an_art_pack_and_the_flag_needs_its_value(mac):
    assert run(mac, "--check", "--art-pack", "x.zip").returncode == 1
    result = run(mac, "--art-pack")
    assert result.returncode == 1 and "--art-pack needs a value" in result.stderr


# ------------------------------------------------------------------ her voice in B-lite is a real check
def lite(mac, **env):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    return run(mac, "--yes", "--tier", "b-lite", **env)


def test_b_lite_voice_is_ok_only_when_it_spoke_a_test_line(mac):
    result = lite(mac)
    voice = line(result, "Her voice")
    assert voice.split()[2] == "ok" and "1.4 s of sound, made in 2.1 s" in voice and "not Amika's own" in voice
    assert "brain-python voice_check" in calls(mac)


@pytest.mark.parametrize("says, shown", [
    ("timeout 60", "did not speak a test line within 60 s"),
    ("error RuntimeError: could not voice this sentence", "could not speak a test line (error RuntimeError"),
    ("unreachable", "could not speak a test line (unreachable)"),
    ("", "could not speak a test line (the check did not run)"),
])
def test_b_lite_voice_that_does_not_speak_is_a_problem_with_a_next_step(mac, says, shown):
    (mac["state"] / "up" / "voice").touch()
    result = lite(mac, FAKE_VOICE_SAYS=says)
    voice = line(result, "Her voice")
    assert voice.split()[2] == "PROBLEM" and shown in voice
    assert "brain.log" in result.stdout.split("Next step:")[1]


def test_b_lite_voice_not_answering_yet_is_starting_and_no_line_is_asked_for(mac):
    result = lite(mac, FAKE_VOICE_DOWN=1)
    assert line(result, "Her voice").split()[2] == "starting"
    assert "brain-python voice_check" not in calls(mac)


def test_b_lite_without_her_brain_installed_keeps_the_plain_stock_line(mac):
    result = run(mac, "--yes", "--tier", "b-lite")
    assert line(result, "Her voice").split()[2] == "stock"


def test_the_intel_talk_step_is_on_demand_only_and_never_prints_the_key():
    import yaml

    steps = yaml.safe_load((REPO / ".github/workflows/setup-mac-intel.yml").read_text())["jobs"]["setup-mac-intel"]["steps"]
    talk = next(s for s in steps if s.get("name", "").startswith("one Talk through the Bridge"))
    assert talk["if"] == "github.event_name == 'workflow_dispatch'" and talk["continue-on-error"] is True
    assert "/talk" in talk["run"] and "X-API-Key" in talk["run"] and "not measured" in talk["run"]
    assert not re.search(r"(print|echo)[^\n]*\bkey\b", talk["run"]) and "cat amika-watch-bridge/.env" not in talk["run"]


# ------------------------------------------------------------------ her brain says where she is (GET /api/evo/health)
def health(mac, body):
    (mac["state"] / "health").write_text(json.dumps(body))


def brain_kicks(mac, since=0):
    return [c for c in calls(mac)[since:] if "kickstart" in c and c.endswith("com.amika.brain")]


def test_a_brain_still_waiting_with_ollama_and_the_model_there_is_started_again_once(mac):
    add_brain(mac)
    first = run(mac, "--yes")  # no Ollama yet: her brain is installed and waits for it
    assert "Her brain loads the language model" not in first.stdout and not brain_kicks(mac)
    assert line(first, "Her brain").split()[2] == "waiting" and "she loads it by herself" in first.stdout
    (mac["state"] / "up" / "ollama").touch()  # the person installs Ollama and runs the script again
    second = run(mac, "--yes")  # the model is pulled; she still says "waiting", looked at twice
    assert 'her brain still said "waiting" with Ollama and qwen3:8b both there' in second.stdout
    assert brain_kicks(mac) == ["launchctl kickstart -k gui/501/com.amika.brain"]
    assert line(second, "Her brain") == "Her brain     ok        ready (read her persona in 101 s; model qwen3:8b)"
    before = len(calls(mac))
    third = run(mac, "--yes")  # ready now: nothing is restarted
    assert "Her brain loads the language model" not in third.stdout and not brain_kicks(mac, before)


@pytest.mark.parametrize("body", [
    {"status": "ok", "mind_state": "warming", "mind_ready": False, "warming_s": 42.7},
    {"status": "ok", "mind_state": "ready", "mind_ready": True},
    {"status": "ok"},  # a brain from before mind_state: never restarted for it
])
def test_a_brain_that_is_warming_ready_or_does_not_say_is_never_restarted(mac, body):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    run(mac, "--yes")
    health(mac, body)
    before = len(calls(mac))
    result = run(mac, "--yes")
    assert not brain_kicks(mac, before) and "Her brain loads the language model" not in result.stdout
    expected = {"warming": "Her brain     warming   reading her persona, 42 s so far (model qwen3:8b)",
                "ready": "Her brain     ok        ready (model qwen3:8b)"}.get(body.get("mind_state"),
                                                                           "Her brain     ok        answers on port 5202 (model qwen3:8b)")
    assert line(result, "Her brain") == expected


def test_a_warming_brain_is_the_next_step_and_a_waiting_one_names_what_she_waits_for(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    run(mac, "--yes", "--tier", "b-lite")
    health(mac, {"mind_state": "warming", "warming_s": None})
    warming = run(mac, "--check")
    assert line(warming, "Her brain") == "Her brain     warming   reading her persona, 0 s so far (model qwen3:8b)"
    assert "Next step: Her brain is reading her persona (on an Intel Mac about two minutes" in warming.stdout
    (mac["state"] / "up" / "ollama").unlink()  # Ollama quit: the Ollama line's step comes first
    health(mac, {"mind_state": "waiting"})
    waiting = run(mac, "--check")
    assert line(waiting, "Her brain").split()[2] == "waiting"
    assert "Next step: Open Ollama from Applications" in waiting.stdout


def test_check_never_restarts_her_brain_and_a_fresh_install_is_not_restarted_twice(mac):
    (mac["state"] / "up" / "ollama").touch()
    add_brain(mac)
    result = run(mac, "--yes")  # Ollama was there when her brain first started: it loads the model itself
    assert "Her brain loads the language model" not in result.stdout and not brain_kicks(mac)
    health(mac, {"mind_state": "waiting"})
    before = len(calls(mac))
    run(mac, "--check")
    assert not any("kickstart" in c for c in calls(mac)[before:])


# ------------------------------------------------------------------ Ollama's server settings on an Intel Mac (D-71, D-72)
SETTINGS = {"OLLAMA_KEEP_ALIVE": "-1", "OLLAMA_CONTEXT_LENGTH": "4096", "OLLAMA_NUM_PARALLEL": "1"}
# The shape of Ollama's own "server config" log line (server/routes.go: slog "server config" env=map[...]).
CONFIG_LINE = ('time=2026-12-03T05:00:00.000Z level=INFO source=routes.go:1331 msg="server config" env="map[HTTPS_PROXY: '
               'OLLAMA_CONTEXT_LENGTH:{ctx} OLLAMA_DEBUG:INFO OLLAMA_HOST:http://127.0.0.1:11434 OLLAMA_KEEP_ALIVE:{keep} '
               'OLLAMA_MAX_LOADED_MODELS:0 OLLAMA_NUM_PARALLEL:{par} OLLAMA_ORIGINS:[http://localhost] no_proxy:]"\n')


def session_env(mac):
    folder = mac["state"] / "env"
    return {p.name: p.read_text() for p in folder.iterdir()} if folder.exists() else {}


def test_an_intel_mac_sets_ollamas_settings_for_the_login_session_and_at_each_login(mac):
    (mac["state"] / "up" / "ollama").touch()
    result = run(mac, "--yes", **INTEL)
    assert session_env(mac) == SETTINGS
    plist = (mac["home"] / "Library/LaunchAgents/com.amika.ollama-env.plist").read_text()
    assert "<string>/bin/launchctl setenv OLLAMA_KEEP_ALIVE -1; /bin/launchctl setenv OLLAMA_CONTEXT_LENGTH 4096; " \
           "/bin/launchctl setenv OLLAMA_NUM_PARALLEL 1</string>" in plist
    assert "<key>RunAtLoad</key><true/>" in plist and "KeepAlive" not in plist  # once at login, never again
    assert "ok       Ollama's settings for this Mac: OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1" in result.stdout
    assert "launchctl setenv): OLLAMA_KEEP_ALIVE=-1" in result.stdout  # listed under what this script touches
    # Ollama runs, and its log has no "server config" line: set, and how to check is named
    assert line(result, "Ollama setup").startswith("Ollama setup  set       OLLAMA_KEEP_ALIVE=-1")
    assert "docs/INSTALL.md says how to check" in result.stdout


def test_ollamas_log_says_whether_the_running_ollama_started_with_them(mac):
    log = Path(mac["env"]["AMIKA_OLLAMA_LOG"])
    (mac["state"] / "up" / "ollama").touch()
    run(mac, "--yes", **INTEL)
    # started before they were set: Ollama's defaults
    log.write_text("older line\n" + CONFIG_LINE.format(ctx=2048, keep="5m0s", par=0))
    old = run(mac, "--check", **INTEL)
    assert line(old, "Ollama setup") == ("Ollama setup  waiting   Ollama was started before its settings were set (its log says: "
                                         "OLLAMA_KEEP_ALIVE=5m0s OLLAMA_CONTEXT_LENGTH=2048 OLLAMA_NUM_PARALLEL=0)")
    assert "Next step: Quit Ollama (the llama in the menu bar > Quit Ollama) and open it again" in old.stdout
    # quit and opened again: the newest line counts; -1 is printed as the longest Go duration
    with log.open("a") as f:
        f.write(CONFIG_LINE.format(ctx=4096, keep="2562047h47m16.854775807s", par=1))
    ok = run(mac, "--check", **INTEL)
    assert line(ok, "Ollama setup") == ("Ollama setup  ok        Ollama started with OLLAMA_KEEP_ALIVE=-1 "
                                        "OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1 (its log says so)")
    # Ollama not running: set, for its next start
    (mac["state"] / "up" / "ollama").unlink()
    off = run(mac, "--check", **INTEL)
    assert line(off, "Ollama setup") == "Ollama setup  set       OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1, read by Ollama when it starts"


def test_check_names_settings_that_are_missing_and_sets_nothing(mac):
    run(mac, "--yes", **INTEL)
    shutil.rmtree(mac["state"] / "env")  # a restart without the login item: launchd forgot them
    before = len(calls(mac))
    result = run(mac, "--check", **INTEL)
    assert line(result, "Ollama setup").split()[2] == "missing" and session_env(mac) == {}
    assert not any(c.startswith("launchctl setenv") for c in calls(mac)[before:])


def test_the_bridge_gets_mac_tier_b_lite_on_intel_once_and_a_chosen_value_stays(mac):
    env_file = mac["repo"] / "amika-watch-bridge/.env"
    result = run(mac, "--yes", **INTEL)  # the fake .env has no MAC_TIER line: it is added
    assert env_file.read_text().count("MAC_TIER=b-lite") == 1 and "Bridge .env: MAC_TIER=b-lite" in result.stdout
    assert "launchctl kickstart -k gui/501/com.amika.bridge" in calls(mac)
    before = len(calls(mac))
    again = run(mac, "--yes", **INTEL)
    assert "MAC_TIER" not in again.stdout and not any("com.amika.bridge" in c and "kickstart" in c for c in calls(mac)[before:])
    # the .env.example's empty line is filled in
    env_file.write_text(env_file.read_text().replace("MAC_TIER=b-lite", "MAC_TIER="))
    run(mac, "--yes", **INTEL)
    assert "MAC_TIER=b-lite" in env_file.read_text() and "MAC_TIER=\n" not in env_file.read_text()
    # a value you chose stays, with a note
    env_file.write_text(env_file.read_text().replace("MAC_TIER=b-lite", "MAC_TIER=a"))
    chosen = run(mac, "--yes", **INTEL)
    assert "MAC_TIER=a" in env_file.read_text() and "which you chose: it is kept" in chosen.stdout


def test_apple_silicon_gets_no_ollama_settings_and_no_mac_tier(mac):
    result = run(mac, "--yes")
    assert session_env(mac) == {} and "com.amika.ollama-env.plist" not in agents(mac)
    assert "MAC_TIER" not in (mac["repo"] / "amika-watch-bridge/.env").read_text() and "Ollama setup" not in result.stdout


def test_uninstall_removes_the_settings_login_item_and_only_the_values_it_set(mac):
    run(mac, "--yes", **INTEL)
    (mac["state"] / "env" / "OLLAMA_NUM_PARALLEL").write_text("2")  # you changed one yourself
    result = run(mac, "--uninstall", **INTEL)
    assert "com.amika.ollama-env.plist" not in agents(mac) and "Ollama's settings at login" in result.stdout
    assert session_env(mac) == {"OLLAMA_NUM_PARALLEL": "2"}


def test_the_intel_talk_steps_own_request_is_accepted_by_the_real_bridge(client, tmp_path, monkeypatch, capsys):
    """The step's embedded Python, run here against the real Bridge app (mock brain): a refused request fails on
    Linux, not on the runner. Its urlopen is pointed at the test client; everything else is the step's own code."""
    import io
    import urllib.error
    import urllib.request

    import yaml
    from conftest import API_KEY

    steps = yaml.safe_load((REPO / ".github/workflows/setup-mac-intel.yml").read_text())["jobs"]["setup-mac-intel"]["steps"]
    run_text = next(s for s in steps if s.get("name", "").startswith("one Talk through the Bridge"))["run"]
    code = run_text.split("<<'EOF'\n", 1)[1].rsplit("\nEOF", 1)[0]
    contract = json.loads((REPO / "AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/talk_request.json").read_text())
    (tmp_path / "amika-watch-bridge").mkdir()
    (tmp_path / "amika-watch-bridge" / ".env").write_text(f'# a comment\nBRIDGE_API_KEY="{API_KEY}"\nBRIDGE_PORT=8000\nTALK_TIMEOUT_S=20\n')
    monkeypatch.chdir(tmp_path)
    sent = []

    class Answer(io.BytesIO):
        def __enter__(self):
            return self

        def __exit__(self, *_):
            return False

    def urlopen(request, timeout=None):
        assert request.full_url == "http://127.0.0.1:8000/talk"
        body = json.loads(request.data)
        sent.append(body)
        r = client.post("/talk", content=request.data, headers=dict(request.header_items()))
        if r.status_code != 200:
            raise urllib.error.HTTPError(request.full_url, r.status_code, "refused", {}, io.BytesIO(r.content))
        return Answer(r.content)

    monkeypatch.setattr(urllib.request, "urlopen", urlopen)
    exec(compile(code, "talk-step", "exec"), {"__name__": "talk-step"})
    out = capsys.readouterr().out
    assert len(sent) == 3 and all(set(body) <= set(contract) and set(body["context"]) <= set(contract["context"]) for body in sent)
    talks = [text for text in out.splitlines() if text.startswith("talk ")]
    assert len(talks) == 3 and all("HTTP 200, whole reply in" in t and "fallback=False" in t and "sound: " in t for t in talks), out
    assert "none came back" not in out and API_KEY not in out and "TALK_TIMEOUT_S=20" in out

    # and a refusal is shown with its status and the start of its body, never as "no answer"
    (tmp_path / "amika-watch-bridge" / ".env").write_text("BRIDGE_API_KEY=wrong-key-" + "y" * 40 + "\n")
    exec(compile(code, "talk-step", "exec"), {"__name__": "talk-step"})
    refused = capsys.readouterr().out
    assert refused.count("not measured: the Bridge answered HTTP 401") == 3 and "wrong-key" not in refused


def test_the_intel_workflow_starts_ollama_through_launchd_and_waits_for_her_brain_to_be_ready():
    import yaml

    steps = yaml.safe_load((REPO / ".github/workflows/setup-mac-intel.yml").read_text())["jobs"]["setup-mac-intel"]["steps"]
    ollama = next(s for s in steps if s.get("name", "").startswith("gemma3:4b on the processor"))["run"]
    talk = next(s for s in steps if s.get("name", "").startswith("one Talk through the Bridge"))["run"]
    assert "brew services start ollama" in ollama and 'msg="server config"' in ollama
    assert "/api/evo/health" in talk and '"mind_state": *"ready"' in talk and "-ge 300" in talk
    assert "AMIKA_OLLAMA_LOG=" in talk and "/api/ps | grep -q" not in talk


def test_check_says_which_install_way_applies(mac):
    """Way 1 or 1b (docs/INSTALL.md): from devicectl's own words as Apple's forums show them (threads 812754, 847600)."""
    run(mac, "--yes")
    phone = device(model="iPhone 17 Pro Max", version="27.2.1")
    phone["hardwareProperties"]["udid"] = "00008150-000A1B2C3D4E5F60"
    see(mac, phone, device("watchOS", "Apple Watch Series 11", "27.1", "appleWatch"))
    out = run(mac, "--check").stdout
    assert "Install way   1         way 1 should work (Xcode 26.3, iPhone on iOS 27.2.1" in out
    assert "Watch         check     Apple Watch Series 11, watchOS 27.1" in out
    (mac["state"] / "preferred.txt").write_text("WARNING: No usable DDI found for the iOS platform (The DDI's CoreDevice content is too old.).")
    (mac["state"] / "ddi_status").write_text("1")
    out = run(mac, "--check").stdout
    assert "Install way   1b        this Xcode has no developer services for this iOS (Xcode 26.3, iPhone on iOS 27.2.1)" in out
    assert "./resideload.sh --way-1b" in out
    (mac["state"] / "preferred.txt").write_text("")
    out = run(mac, "--check").stdout
    assert "Install way   not read  not read whether this Xcode has developer services" in out
