"""install.sh and uninstall.sh, run for real in a temp copy of the Bridge folder with a temp HOME.

`AMIKA_INSTALL_OS=Darwin` with a fake `launchctl` checks the Mac path (plist written, filled in, removed again);
`AMIKA_INSTALL_OS=Linux` with no systemd starts the real Bridge in the background and checks /health and auth.
A real Mac's launchctl and a real Windows PC are judged by the CI jobs install-macos and install-windows.
"""
import json
import os
import shutil
import socket
import stat
import subprocess
import sys
import sysconfig
import time
import urllib.error
import urllib.request
from pathlib import Path

import pytest

BRIDGE = Path(__file__).resolve().parent.parent
pytestmark = pytest.mark.skipif(sys.platform == "win32" or shutil.which("sh") is None, reason="needs a POSIX shell")
COPY = ["install.sh", "uninstall.sh", "install_helper.py", ".env.example", "requirements.txt", "com.amika.bridge.plist",
        "backup.sh", "main.py", "start-bridge.bat", "pyproject.toml", "uv.lock", ".python-version"]


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


@pytest.fixture
def setup(tmp_path):
    """A Bridge folder copy whose .venv points at this test run's interpreter, a fake uv (AMIKA_UV) that logs its
    arguments and downloads nothing, a temp HOME and a bin folder of fakes that log their arguments."""
    home = tmp_path / "home"
    home.mkdir()
    bridge = tmp_path / "Amika Bridge"  # a space in the path, as in many real home folders
    bridge.mkdir()
    for name in COPY:
        shutil.copy(BRIDGE / name, bridge / name)
    shutil.copytree(BRIDGE / "bridge", bridge / "bridge", ignore=shutil.ignore_patterns("__pycache__"))
    port = free_port()
    example = (bridge / ".env.example").read_text()
    example = example.replace("BRIDGE_PORT=8000", f"BRIDGE_PORT={port}").replace("BONJOUR=on", "BONJOUR=off")
    example = example.replace("BRIDGE_HOST=0.0.0.0", "BRIDGE_HOST=127.0.0.1")
    (bridge / ".env.example").write_text(example)
    venv_bin = bridge / ".venv" / "bin"
    venv_bin.mkdir(parents=True)
    (venv_bin / "python").symlink_to(os.path.realpath(sys.executable))
    bin_dir = tmp_path / "fakebin"
    bin_dir.mkdir()
    log = tmp_path / "calls.log"
    for name in ("launchctl", "git"):
        fake(bin_dir, name, f'echo "{name} $*" >> "{log}"')
    # uv sync, faked: log the call (and the Python preference), make .venv/bin/python if it is missing.
    fake(bin_dir, "fake-uv", f'echo "uv $* pref=$UV_PYTHON_PREFERENCE" >> "{log}"\n'
                             f'mkdir -p .venv/bin; [ -e .venv/bin/python ] || ln -s "{os.path.realpath(sys.executable)}" .venv/bin/python')
    site = os.pathsep.join(p for p in {sysconfig.get_paths()["purelib"], sysconfig.get_paths()["platlib"], *sys.path}
                           if p and "site-packages" in p)
    env = {**os.environ, "HOME": str(home), "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}", "PYTHONPATH": site,
           "AMIKA_INSTALL_WAIT": "30", "BACKUP_DIR": str(tmp_path / "backups"), "XDG_CONFIG_HOME": str(home / ".config"),
           "AMIKA_UV": str(bin_dir / "fake-uv"),
           # Never this machine's real Tailscale (a signed-in developer PC would get a real `tailscale serve`): a
           # path that does not exist means "not installed"; tests that want one pass a fake.
           "AMIKA_TAILSCALE": str(bin_dir / "no-tailscale-here")}
    env.pop("BRIDGE_API_KEY", None)
    return {"bridge": bridge, "home": home, "bin": bin_dir, "log": log, "env": env, "port": port, "tmp": tmp_path}


def fake(bin_dir, name, body):
    path = bin_dir / name
    path.write_text(f"#!/bin/sh\n{body}\n")
    path.chmod(0o755)


def run(setup, script, *args, os_name="Darwin", **extra_env):
    env = {**setup["env"], "AMIKA_INSTALL_OS": os_name, **extra_env}
    return subprocess.run(["sh", str(setup["bridge"] / script), *args], env=env, capture_output=True, text=True,
                          timeout=180)


def calls(setup):
    return setup["log"].read_text().splitlines() if setup["log"].exists() else []


def get(url, headers=None):
    request = urllib.request.Request(url, headers=headers or {})
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(request, timeout=5) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, b""
    except OSError:  # nothing listening
        return 0, b""


def test_mac_install_writes_env_and_plist_then_a_second_run_changes_nothing(setup):
    result = run(setup, "install.sh", "--no-start", "--skip-checks")
    assert result.returncode == 0, result.stdout + result.stderr
    bridge, home = setup["bridge"], setup["home"]
    env_file = bridge / ".env"
    key = next(line.split("=", 1)[1] for line in env_file.read_text().splitlines() if line.startswith("BRIDGE_API_KEY="))
    assert len(key) >= 43 and "CHANGE_ME" not in key
    assert stat.S_IMODE(env_file.stat().st_mode) == 0o600
    plist = home / "Library/LaunchAgents/com.amika.bridge.plist"
    text = plist.read_text()
    assert "__BRIDGE_DIR__" not in text and "__HOME__" not in text
    assert f"<string>{bridge}/.venv/bin/python</string>" in text and f"<string>{home}/Library/Logs/AmikaBridge/launchd.log" in text
    assert (home / "Library/Logs/AmikaBridge").is_dir()
    assert ".venv matches uv.lock" in result.stdout
    assert "uv sync --locked --no-dev --quiet pref=only-managed" in calls(setup)  # uv's own Python, never python3
    assert "System Settings > Network > Firewall" in result.stdout  # the Mac's one manual firewall step
    assert "./uninstall.sh" in result.stdout

    before = (env_file.read_bytes(), plist.read_bytes(), plist.stat().st_mtime_ns, env_file.stat().st_mtime_ns)
    log_before = calls(setup)
    again = run(setup, "install.sh", "--no-start", "--skip-checks")
    assert again.returncode == 0, again.stdout + again.stderr
    assert (env_file.read_bytes(), plist.read_bytes(), plist.stat().st_mtime_ns, env_file.stat().st_mtime_ns) == before
    assert "its key is kept" in again.stdout and "login item already in place" in again.stdout
    assert [c for c in calls(setup) if not c.startswith("uv ")] == [c for c in log_before if not c.startswith("uv ")]  # launchctl untouched


def test_mac_start_loads_the_agent_and_reports_a_bridge_that_never_answers(setup):
    result = run(setup, "install.sh", "--skip-checks", AMIKA_INSTALL_WAIT="1")
    assert result.returncode == 1
    plist = setup["home"] / "Library/LaunchAgents/com.amika.bridge.plist"
    assert any(c.startswith("launchctl kickstart -k gui/") and c.endswith("/com.amika.bridge") for c in calls(setup))
    assert "did not answer on /health" in result.stderr and "launchd.log" in result.stderr
    assert plist.exists()


def test_mac_uninstall_removes_the_agent_and_keeps_env_and_db(setup):
    assert run(setup, "install.sh", "--no-start", "--skip-checks").returncode == 0
    (setup["bridge"] / "bridge.db").write_bytes(b"db")
    plist = setup["home"] / "Library/LaunchAgents/com.amika.bridge.plist"
    result = run(setup, "uninstall.sh")
    assert result.returncode == 0, result.stderr
    assert not plist.exists()
    assert f"launchctl unload -w {plist}" in calls(setup)
    assert (setup["bridge"] / ".env").exists() and (setup["bridge"] / "bridge.db").exists()
    again = run(setup, "uninstall.sh")
    assert again.returncode == 0 and "no login item" in again.stdout


def test_uninstall_purge_deletes_env_db_and_venv(setup):
    assert run(setup, "install.sh", "--no-start", "--skip-checks").returncode == 0
    for name in ("bridge.db", "bridge.db-wal"):
        (setup["bridge"] / name).write_bytes(b"x")
    result = run(setup, "uninstall.sh", "--purge")
    assert result.returncode == 0, result.stderr
    for name in (".env", "bridge.db", "bridge.db-wal", ".venv"):
        assert not (setup["bridge"] / name).exists(), name
    assert "AmikaBackups" in result.stdout


def test_existing_env_and_key_survive_an_install(setup):
    text = f"BRIDGE_HOST=127.0.0.1\nBRIDGE_PORT={setup['port']}\nBRIDGE_API_KEY={'m' * 40}\n"
    (setup["bridge"] / ".env").write_text(text)
    result = run(setup, "install.sh", "--no-start", "--skip-checks")
    assert result.returncode == 0, result.stderr
    assert (setup["bridge"] / ".env").read_text() == text


def test_port_taken_stops_with_the_spec_message(setup):
    with socket.socket() as busy:
        busy.bind(("127.0.0.1", setup["port"]))
        busy.listen()
        result = run(setup, "install.sh", "--skip-checks")
    assert result.returncode == 2
    assert f"Port {setup['port']} in use by" in result.stdout and "change BRIDGE_PORT in .env" in result.stdout
    assert not (setup["home"] / "Library/LaunchAgents/com.amika.bridge.plist").exists()  # stopped before autostart


def test_upgrade_backs_up_first_then_pulls_then_syncs(setup):
    assert run(setup, "install.sh", "--no-start", "--skip-checks").returncode == 0
    setup["log"].write_text("")
    result = run(setup, "install.sh", "--upgrade", "--no-start", "--skip-checks")
    assert result.returncode == 0, result.stdout + result.stderr
    backups = list((setup["tmp"] / "backups").iterdir())
    assert len(backups) == 1 and (backups[0] / ".env").exists()
    log = calls(setup)
    pulled = log.index(f"git -C {setup['bridge']} pull --ff-only")
    synced = log.index("uv sync --locked --no-dev --quiet pref=only-managed")
    assert pulled < synced
    assert result.stdout.index("Backed up to") < result.stdout.index("== Python and packages")


def test_uv_sync_failure_is_a_clear_message(setup):
    fake(setup["bin"], "fake-uv", "exit 2")
    result = run(setup, "install.sh", "--no-start", "--skip-checks")
    assert result.returncode == 1 and "uv sync failed" in result.stderr
    assert not (setup["bridge"] / ".env").exists()  # stopped before anything else


def test_a_uv_download_with_the_wrong_hash_is_refused_and_nothing_is_unpacked(setup):
    # Without AMIKA_UV, install.sh downloads the pinned uv. A fake curl serves a tampered archive.
    fake(setup["bin"], "curl", 'while [ $# -gt 0 ]; do if [ "$1" = -o ]; then echo tampered > "$2"; fi; shift; done')
    env = {k: v for k, v in setup["env"].items() if k != "AMIKA_UV"}
    result = subprocess.run(["sh", str(setup["bridge"] / "install.sh"), "--no-start", "--skip-checks"],
                            env={**env, "AMIKA_INSTALL_OS": "Linux"}, capture_output=True, text=True, timeout=60)
    assert result.returncode == 1
    assert "does not match its pinned SHA-256" in result.stderr
    assert not (setup["bridge"] / ".tools/uv-0.13.10/uv").exists()
    assert not (setup["bridge"] / ".env").exists()


def test_a_failed_uv_download_is_a_clear_message(setup):
    fake(setup["bin"], "curl", "exit 6")
    env = {k: v for k, v in setup["env"].items() if k != "AMIKA_UV"}
    result = subprocess.run(["sh", str(setup["bridge"] / "install.sh"), "--no-start", "--skip-checks"],
                            env={**env, "AMIKA_INSTALL_OS": "Linux"}, capture_output=True, text=True, timeout=60)
    assert result.returncode == 1 and "Could not download uv" in result.stderr


def test_uv_pins_are_a_release_at_least_0_13_10_with_a_hash_per_platform():
    text = (BRIDGE / "install.sh").read_text()
    import re
    code = "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("#"))
    assert "UV_VERSION=0.13.10" in code and not re.search(r"\|\s*(ba)?sh\b", code)  # never curl | sh
    hashes = re.findall(r'echo "uv-[\w.-]+\.tar\.gz ([0-9a-f]{64})"', text)
    assert len(hashes) == 4 and len(set(hashes)) == 4


def test_upgrade_stops_when_git_pull_fails(setup):
    assert run(setup, "install.sh", "--no-start", "--skip-checks").returncode == 0
    fake(setup["bin"], "git", "exit 1")
    result = run(setup, "install.sh", "--upgrade", "--no-start", "--skip-checks")
    assert result.returncode == 1 and "git pull failed" in result.stderr


def test_tailscale_is_only_reported_by_default_and_set_up_with_the_flag(setup):
    status = json.dumps({"BackendState": "Running", "Self": {"DNSName": "my-pc.tail1234.ts.net."},
                         "CertDomains": ["my-pc.tail1234.ts.net"]})
    status_file = setup["tmp"] / "ts.json"
    status_file.write_text(status)
    fake(setup["bin"], "fake-tailscale", f'echo "tailscale $*" >> "{setup["log"]}"; [ "$1" = status ] && cat "{status_file}"; exit 0')
    plain = run(setup, "install.sh", "--no-start", "--skip-checks", AMIKA_TAILSCALE=str(setup["bin"] / "fake-tailscale"))
    assert plain.returncode == 0, plain.stdout + plain.stderr
    assert "--tailscale" in plain.stdout and not any(c.startswith("tailscale serve") for c in calls(setup))
    env_file = setup["bridge"] / ".env"
    assert "TAILSCALE_URL=\n" in env_file.read_text()
    result = run(setup, "install.sh", "--tailscale", "--no-start", "--skip-checks",
                 AMIKA_TAILSCALE=str(setup["bin"] / "fake-tailscale"))
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"tailscale serve --bg {setup['port']}" in calls(setup)
    assert "TAILSCALE_URL=https://my-pc.tail1234.ts.net" in env_file.read_text()
    assert stat.S_IMODE(env_file.stat().st_mode) == 0o600


def test_tailscale_flag_without_tailscale_installs_nothing_and_says_how(setup):
    result = run(setup, "install.sh", "--tailscale", "--no-start", "--skip-checks")
    assert result.returncode == 0, result.stderr  # absent is not a failure: the Bridge works at home
    assert "Tailscale is not installed" in result.stdout and "free" in result.stdout


def test_unknown_option_and_help(setup):
    assert run(setup, "install.sh", "--bogus").returncode == 1
    helped = run(setup, "install.sh", "--help")
    assert helped.returncode == 0 and "--upgrade" in helped.stdout


def test_linux_without_systemd_starts_the_real_bridge_answers_health_and_refuses_no_key(setup):
    fake(setup["bin"], "systemctl", "exit 1")
    result = run(setup, "install.sh", os_name="Linux")
    try:
        assert result.returncode == 0, result.stdout + result.stderr
        port = setup["port"]
        status, body = get(f"http://127.0.0.1:{port}/health")
        assert status == 200 and "version" in json.loads(body)
        assert get(f"http://127.0.0.1:{port}/settings")[0] == 401
        key = next(line.split("=", 1)[1] for line in (setup["bridge"] / ".env").read_text().splitlines()
                   if line.startswith("BRIDGE_API_KEY="))
        assert get(f"http://127.0.0.1:{port}/settings", {"X-API-Key": key})[0] == 200
        # checks ran (each reported), and the pairing step printed the QR or the address and key
        for label in ("OpenAmika brain", "OpenAmika speech", "OpenAmika voice", "OpenAmika vision (VLM)", "Ollama"):
            assert label in result.stdout
        assert "Pair Bridge" in result.stdout or "API key: the value after BRIDGE_API_KEY=" in result.stdout
        assert key not in result.stdout + result.stderr  # the key is never printed
        # a second run sees it running and changes nothing
        again = run(setup, "install.sh", "--skip-checks", os_name="Linux")
        assert again.returncode == 0 and "already running" in again.stdout
    finally:
        stopped = run(setup, "uninstall.sh", os_name="Linux")
    assert "stopped" in stopped.stdout
    for _ in range(50):
        if get(f"http://127.0.0.1:{setup['port']}/health")[0] == 0:
            break
        time.sleep(0.1)
    assert get(f"http://127.0.0.1:{setup['port']}/health")[0] == 0


def test_linux_with_systemd_writes_and_removes_a_user_unit(setup):
    fake(setup["bin"], "systemctl", f'echo "systemctl $*" >> "{setup["log"]}"')
    result = run(setup, "install.sh", "--no-start", "--skip-checks", os_name="Linux")
    assert result.returncode == 0, result.stderr
    unit = setup["home"] / ".config/systemd/user/amika-bridge.service"
    text = unit.read_text()
    assert f"WorkingDirectory={setup['bridge']}" in text and "RestartPreventExitStatus=2" in text
    assert "systemctl --user enable amika-bridge.service" in calls(setup)
    assert run(setup, "uninstall.sh", os_name="Linux").returncode == 0
    assert not unit.exists() and "systemctl --user disable --now amika-bridge.service" in calls(setup)


def test_the_guard_model_is_optional_and_only_fetched_with_the_flag(setup):
    """D-52: the default install works with no model; --guard runs the verified download and `ollama create`."""
    tool = setup["tmp"] / "fake_guard_tool.py"
    tool.write_text(f'import sys\nopen(r"{setup["log"]}", "a").write("guardtool " + " ".join(sys.argv[1:]) + "\\n")\n')
    fake(setup["bin"], "ollama", f'echo "ollama $*" >> "{setup["log"]}"')
    env = {"AMIKA_GUARD_TOOL": str(tool)}
    plain = run(setup, "install.sh", "--no-start", "--skip-checks", **env)
    assert plain.returncode == 0, plain.stdout + plain.stderr
    assert "The crisis card works now, from a list of explicit phrases" in plain.stdout and "./install.sh --guard" in plain.stdout
    assert "guardtool" not in setup["log"].read_text() and "ollama create" not in setup["log"].read_text()
    asked = run(setup, "install.sh", "--no-start", "--skip-checks", "--guard", **env)
    assert asked.returncode == 0, asked.stdout + asked.stderr
    log = setup["log"].read_text()
    assert f"guardtool --dir {setup['bridge']}/models" in log
    assert f"ollama create amika-guard -f {setup['bridge']}/models/Modelfile.amika-guard" in log
    assert "ok       amika-guard is in Ollama" in asked.stdout


def test_a_failed_guard_download_or_no_ollama_never_fails_the_install(setup):
    tool = setup["tmp"] / "failing_guard_tool.py"
    tool.write_text("import sys\nprint('REFUSED: sha256 mismatch. The file was deleted.')\nsys.exit(1)\n")
    fake(setup["bin"], "ollama", f'echo "ollama $*" >> "{setup["log"]}"')
    refused = run(setup, "install.sh", "--no-start", "--skip-checks", "--guard", AMIKA_GUARD_TOOL=str(tool))
    assert refused.returncode == 0 and "PROBLEM  The guard model was not set up" in refused.stdout
    assert "ollama create" not in setup["log"].read_text()  # nothing unverified is ever loaded
    none = run(setup, "install.sh", "--no-start", "--skip-checks", "--guard", AMIKA_OLLAMA=str(setup["bin"] / "no-ollama-here"),
               AMIKA_GUARD_TOOL=str(tool))
    assert none.returncode == 0 and "skipped  Ollama is not installed" in none.stdout
