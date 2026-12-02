"""install_helper.py: the steps install.sh and install.ps1 share (.env, port, checks, pairing). No network:
every service it would knock on is faked, except the port tests, which bind real sockets on 127.0.0.1."""
import io
import json
import os
import socket
import stat
import subprocess
import sys
from pathlib import Path

import pytest

BRIDGE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BRIDGE))
import install_helper as h  # noqa: E402

PLACEHOLDER = "CHANGE_ME_32_PLUS_RANDOM_CHARS"


@pytest.fixture
def bridge(tmp_path):
    (tmp_path / ".env.example").write_text((BRIDGE / ".env.example").read_text(encoding="utf-8"), encoding="utf-8")
    (tmp_path / "requirements.txt").write_text("fastapi==1\n", encoding="utf-8")
    return tmp_path


def out():
    return io.StringIO()


# ---------------------------------------------------------------- .env

def test_env_is_written_from_the_example_with_a_fresh_key_owner_only(bridge):
    assert h.ensure_env(bridge, out()) == "created"
    env = h.read_env(bridge / ".env")
    key = env["BRIDGE_API_KEY"]
    assert h.key_is_usable(key) and PLACEHOLDER not in key and len(key) >= 43
    assert env["BRIDGE_API_KEY_NEXT"] == ""  # the NEXT line is not mistaken for the key line
    # every other line of the example is kept as it was
    example = (bridge / ".env.example").read_text().splitlines()
    written = (bridge / ".env").read_text().splitlines()
    assert len(example) == len(written)
    assert [a for a, b in zip(example, written) if a != b] == [f"BRIDGE_API_KEY={PLACEHOLDER}"]
    if os.name != "nt":
        assert stat.S_IMODE((bridge / ".env").stat().st_mode) == 0o600


def test_two_installs_get_different_keys(bridge, tmp_path_factory):
    other = tmp_path_factory.mktemp("other")
    (other / ".env.example").write_text((bridge / ".env.example").read_text())
    h.ensure_env(bridge, out())
    h.ensure_env(other, out())
    assert h.read_env(bridge / ".env")["BRIDGE_API_KEY"] != h.read_env(other / ".env")["BRIDGE_API_KEY"]


def test_an_existing_env_and_key_are_never_overwritten(bridge):
    text = "# mine\nBRIDGE_API_KEY=" + "k" * 40 + "\nBRIDGE_PORT=9123\n"
    (bridge / ".env").write_text(text)
    assert h.ensure_env(bridge, out()) == "kept"
    assert (bridge / ".env").read_text() == text


def test_only_a_placeholder_key_is_replaced_and_nothing_else_changes(bridge):
    text = f"BRIDGE_PORT=9123\nBRIDGE_API_KEY={PLACEHOLDER}\nBRIDGE_API_KEY_NEXT=\n# note\n"
    (bridge / ".env").write_text(text)
    assert h.ensure_env(bridge, out()) == "key_added"
    lines = (bridge / ".env").read_text().splitlines()
    assert lines[0] == "BRIDGE_PORT=9123" and lines[2:] == ["BRIDGE_API_KEY_NEXT=", "# note"]
    assert h.key_is_usable(lines[1].split("=", 1)[1])


def test_an_env_without_a_key_line_gets_one_appended(bridge):
    (bridge / ".env").write_text("BRIDGE_PORT=9123")
    assert h.ensure_env(bridge, out()) == "key_added"
    env = h.read_env(bridge / ".env")
    assert env["BRIDGE_PORT"] == "9123" and h.key_is_usable(env["BRIDGE_API_KEY"])


def test_no_example_is_a_clear_error(tmp_path):
    with pytest.raises(FileNotFoundError, match="amika-watch-bridge"):
        h.ensure_env(tmp_path, out())
    assert h.main(["env", str(tmp_path)]) == 1


def test_read_env_handles_quotes_bom_crlf_comments_and_export(tmp_path):
    (tmp_path / ".env").write_bytes(b'\xef\xbb\xbfA="1"\r\n# B=2\r\nexport C=\'3\'\r\nA=4\r\nnoequals\r\n')
    assert h.read_env(tmp_path / ".env") == {"A": "4", "C": "3"}
    assert h.read_env(tmp_path / "missing") == {}


# ---------------------------------------------------------------- port

def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def test_free_port_is_ok(bridge):
    port = free_port()
    (bridge / ".env").write_text(f"BRIDGE_HOST=127.0.0.1\nBRIDGE_PORT={port}\n")
    buf = out()
    assert h.check_port(bridge, buf) == 0
    assert f"port {port} is free" in buf.getvalue()


def test_taken_port_names_the_program_in_the_spec_wording(bridge):
    with socket.socket() as busy:
        busy.bind(("127.0.0.1", 0))
        busy.listen()
        port = busy.getsockname()[1]
        (bridge / ".env").write_text(f"BRIDGE_HOST=127.0.0.1\nBRIDGE_PORT={port}\n")
        buf = out()
        code = h.check_port(bridge, buf, get=lambda url, timeout=2.0: (0, b""),
                            run=lambda *a, **k: type("R", (), {"stdout": f"p4242\ncnginx\n"})())
    assert code == h.EXIT_PORT_TAKEN
    assert f"Port {port} in use by nginx (PID 4242), change BRIDGE_PORT in .env" in buf.getvalue()


def test_taken_port_by_our_own_bridge_is_fine(bridge):
    (bridge / ".env").write_text("BRIDGE_PORT=8000\n")
    health = json.dumps({"status": "ok", "openamika": "mock", "version": "1.0.0"}).encode()
    buf = out()
    assert h.check_port(bridge, buf, get=lambda url, timeout=2.0: (200, health), free=lambda host, port: False) == 0
    assert "already running" in buf.getvalue()


def test_port_owner_unknown_says_another_program(bridge):
    (bridge / ".env").write_text("BRIDGE_PORT=8000\n")
    buf = out()
    h.check_port(bridge, buf, get=lambda url, timeout=2.0: (404, b""), free=lambda host, port: False,
                 run=lambda *a, **k: (_ for _ in ()).throw(OSError("no lsof")))
    assert "Port 8000 in use by another program" in buf.getvalue()


def test_windows_port_owner_from_netstat_and_tasklist(monkeypatch):
    monkeypatch.setattr(h.os, "name", "nt")
    calls = []

    def run(cmd, **kwargs):
        calls.append(cmd[0])
        if cmd[0] == "netstat":
            text = ("  TCP    0.0.0.0:8000     0.0.0.0:0    LISTENING    912\n"
                    "  TCP    0.0.0.0:18000    0.0.0.0:0    LISTENING    1\n")
        else:
            text = '"httpd.exe","912","Console","1","10,000 K"\n'
        return type("R", (), {"stdout": text})()
    assert h.port_owner(8000, run) == "httpd.exe (PID 912)"
    assert calls == ["netstat", "tasklist"]
    assert h.port_owner(9999, run) is None


def test_bad_port_value_falls_back_to_8000():
    assert h.bridge_port({"BRIDGE_PORT": "eighty"}) == 8000
    assert h.bridge_port({}) == 8000


# ---------------------------------------------------------------- checks

def fake_get(routes):
    def get(url, timeout=2.0):
        return routes.get(url, (0, b""))
    return get


def tags(*names):
    return 200, json.dumps({"models": [{"name": n} for n in names]}).encode()


def test_checks_report_ok_missing_per_service_and_ollama_ok(bridge):
    (bridge / ".env").write_text("OPENAMIKA_MODE=mock\nOLLAMA_MODEL=qwen2.5:7b\n")
    up = {"http://127.0.0.1:5202", "http://127.0.0.1:8002"}
    buf = out()
    results = h.run_checks(bridge, buf, probe=lambda url: url in up,
                           get=fake_get({"http://127.0.0.1:11434/api/tags": tags("qwen2.5:7b", "llama3.2:3b")}),
                           which=lambda name: "/usr/bin/ollama")
    assert results == {"OpenAmika brain": "ok", "OpenAmika speech": "missing", "OpenAmika voice": "ok",
                       "OpenAmika vision (VLM)": "missing", "Ollama": "ok"}
    text = buf.getvalue()
    assert "nothing answers at http://127.0.0.1:53000" in text and "OPENAMIKA_MODE=mock" in text


def test_checks_use_the_urls_from_env(bridge):
    (bridge / ".env").write_text("OPENAMIKA_BRAIN_URL=http://127.0.0.1:6202\n")
    seen = []
    h.run_checks(bridge, out(), probe=lambda url: seen.append(url) or True, get=fake_get({}), which=lambda n: None)
    assert seen[0] == "http://127.0.0.1:6202" and "http://127.0.0.1:53000" in seen


def test_skip_checks_reports_not_checked_and_knocks_on_nothing(bridge):
    results = h.run_checks(bridge, out(), probe=lambda url: pytest.fail("probed"),
                           get=lambda *a, **k: pytest.fail("fetched"), skip=True)
    assert set(results.values()) == {"not checked"}


def test_unreadable_url_is_not_checked(bridge):
    (bridge / ".env").write_text("OPENAMIKA_VISION_URL=nonsense\n")
    results = h.run_checks(bridge, out(), get=fake_get({}), which=lambda n: None,
                           probe=lambda url: h.tcp_open(url) if url == "nonsense" else False)
    assert results["OpenAmika vision (VLM)"] == "not checked"


def test_ollama_not_installed_suggests_it_without_downloading():
    status, line = h.check_ollama({}, get=fake_get({}), which=lambda n: None)
    assert status == "missing" and "ollama.com" in line and "ollama pull qwen2.5:7b" in line


def test_ollama_installed_but_not_running():
    status, line = h.check_ollama({}, get=fake_get({}), which=lambda n: "/bin/ollama")
    assert status == "missing" and "ollama serve" in line


def test_ollama_model_not_pulled_suggests_the_pull_and_a_small_free_one():
    status, line = h.check_ollama({"OLLAMA_MODEL": "qwen2.5:7b"},
                                  get=fake_get({"http://127.0.0.1:11434/api/tags": tags("gpt-oss:120b-cloud")}),
                                  which=lambda n: "/bin/ollama")
    assert status == "missing"
    assert "ollama pull qwen2.5:7b" in line and f"ollama pull {h.SMALL_FREE_MODEL}" in line
    assert "gpt-oss" not in line  # a cloud model is never offered as what you have


def test_ollama_untagged_model_matches_latest():
    status, _ = h.check_ollama({"OLLAMA_MODEL": "llama3.2"},
                               get=fake_get({"http://127.0.0.1:11434/api/tags": tags("llama3.2:latest")}),
                               which=lambda n: None)
    assert status == "ok"


def test_a_cloud_model_in_env_is_refused_r001():
    status, line = h.check_ollama({"OLLAMA_MODEL": "gpt-oss:120b-cloud"}, get=lambda *a, **k: pytest.fail("asked"),
                                  which=lambda n: None)
    assert status == "missing" and "only free local models" in line


def test_tcp_open_against_a_real_listener_and_a_closed_port():
    with socket.socket() as srv:
        srv.bind(("127.0.0.1", 0))
        srv.listen()
        port = srv.getsockname()[1]
        assert h.tcp_open(f"http://127.0.0.1:{port}") is True
    assert h.tcp_open(f"http://127.0.0.1:{free_port()}", timeout=0.5) is False
    assert h.tcp_open("http://:99999") is None


# ---------------------------------------------------------------- wait, pair

def test_wait_for_health_polls_until_the_bridge_answers(bridge):
    answers = iter([(0, b""), (0, b""), (200, b'{"version": "1", "openamika": "mock"}')])
    t = [0.0]
    assert h.wait_for_health(bridge, 10, get=lambda url, timeout=2.0: next(answers),
                             sleep=lambda s: t.__setitem__(0, t[0] + s), clock=lambda: t[0])
    assert t[0] == 2.0


def test_wait_for_health_gives_up(bridge):
    t = [0.0]
    assert not h.wait_for_health(bridge, 3, get=lambda url, timeout=2.0: (0, b""),
                                 sleep=lambda s: t.__setitem__(0, t[0] + s), clock=lambda: t[0])


def test_a_non_bridge_answer_is_not_the_bridge():
    assert not h.bridge_answers(8000, lambda url, timeout=2.0: (200, b"<html>"))
    assert not h.bridge_answers(8000, lambda url, timeout=2.0: (200, b'{"status": "ok"}'))


def test_pairing_prints_the_qr_when_the_bridge_has_it(bridge):
    (bridge / ".env").write_text("BRIDGE_PORT=8123\nBRIDGE_API_KEY=" + "s" * 43 + "\n")
    buf = out()
    got = h.print_pairing(bridge, buf, get=fake_get({"http://127.0.0.1:8123/pair.txt": (200, "██ QR ██".encode())}))
    assert got == "qr"
    text = buf.getvalue()
    assert "██ QR ██" in text and "Pair Bridge" in text and "s" * 43 not in text  # the key is not printed


def test_pairing_falls_back_to_the_address_and_where_the_key_is_never_the_key(bridge):
    (bridge / ".env").write_text("BRIDGE_PORT=8123\nBRIDGE_API_KEY=" + "s" * 43 + "\n")
    buf = out()
    assert h.print_pairing(bridge, buf, get=fake_get({}), ip=lambda: "192.168.1.20") == "manual"
    text = buf.getvalue()
    assert "Address: http://192.168.1.20:8123" in text
    assert "s" * 43 not in text  # scrollback and install logs keep this output
    assert f"API key: the value after BRIDGE_API_KEY= in {bridge / '.env'}" in text and "http://localhost:8123/pair" in text


def test_main_dispatch(bridge, capsys):
    assert h.main([]) == 1
    assert h.main(["nope", str(bridge)]) == 1
    assert h.main(["env", str(bridge)]) == 0
    assert h.main(["stamp", str(bridge), "check"]) == 1  # gone: uv sync --locked decides what is installed
    assert h.main(["checks", str(bridge), "--skip-checks"]) == 0
    assert "not checked" in capsys.readouterr().out


def test_requirements_pin_tzdata_for_windows():
    # Windows Python has no IANA zone database: without tzdata, TIMEZONE fails and the Bridge cannot start there.
    pins = [line.split("==")[0].strip().lower() for line in (BRIDGE / "requirements.txt").read_text().splitlines()
            if "==" in line and not line.startswith("#")]
    assert "tzdata" in pins


# ---------------------------------------------------------------- Tailscale (D-34)

class FakeTailscale:
    """Answers `tailscale status --json` and logs `tailscale serve ...`."""

    def __init__(self, state=None, serve_code=0):
        self.state = state if state is not None else {
            "BackendState": "Running", "Self": {"DNSName": "my-pc.tail1234.ts.net."}, "CertDomains": ["my-pc.tail1234.ts.net"]}
        self.serve_code = serve_code
        self.calls = []

    def __call__(self, args, **kwargs):
        self.calls.append(args[1:])
        if args[1] == "status":
            return subprocess.CompletedProcess(args, 0, stdout=json.dumps(self.state), stderr="")
        return subprocess.CompletedProcess(args, self.serve_code)


def ts_env(bridge):
    h.ensure_env(bridge, out=out())
    return bridge / ".env"


def found(name):
    return "/usr/bin/tailscale" if name == "tailscale" else None


def test_amika_tailscale_pointing_nowhere_means_not_installed_and_never_the_real_one(tmp_path, monkeypatch):
    monkeypatch.setenv("AMIKA_TAILSCALE", str(tmp_path / "missing"))
    assert h.find_tailscale(which=lambda _: "/usr/bin/tailscale", exists=os.path.exists) is None
    fake = tmp_path / "tailscale"
    fake.write_text("")
    monkeypatch.setenv("AMIKA_TAILSCALE", str(fake))
    assert h.find_tailscale(which=lambda _: None) == str(fake)


def test_tailscale_absent_explains_the_free_account_and_installs_nothing(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env = ts_env(bridge)
    before = env.read_bytes()
    text = out()
    assert h.tailscale_step(bridge, setup=True, out=text, run=FakeTailscale(), which=lambda _: None,
                            exists=lambda _: False) == 0
    assert "not installed" in text.getvalue() and "free" in text.getvalue() and "https://tailscale.com" in text.getvalue()
    assert env.read_bytes() == before


def test_tailscale_without_setup_only_reports_and_runs_no_serve(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env, fake, text = ts_env(bridge), FakeTailscale(), out()
    before = env.read_bytes()
    assert h.tailscale_step(bridge, setup=False, out=text, run=fake, which=found) == 0
    assert fake.calls == [["status", "--json"]] and env.read_bytes() == before
    assert "--tailscale" in text.getvalue() and "tailscale serve --bg 8000" in text.getvalue()


def test_tailscale_setup_serves_https_and_sets_the_url_owner_only(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env, fake, text = ts_env(bridge), FakeTailscale(), out()
    key_before = h.read_env(env)["BRIDGE_API_KEY"]
    assert h.tailscale_step(bridge, setup=True, out=text, run=fake, which=found) == 0
    assert ["serve", "--bg", "8000"] in fake.calls
    values = h.read_env(env)
    assert values["TAILSCALE_URL"] == "https://my-pc.tail1234.ts.net" and values["BRIDGE_API_KEY"] == key_before
    assert env.read_text().count("TAILSCALE_URL=") == 1
    if os.name != "nt":
        assert stat.S_IMODE(env.stat().st_mode) == 0o600
    again = out()
    assert h.tailscale_step(bridge, setup=False, out=again, run=FakeTailscale(), which=found) == 0
    assert "ok       TAILSCALE_URL=https://my-pc.tail1234.ts.net" in again.getvalue()


def test_tailscale_setup_keeps_a_url_the_user_set(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env = ts_env(bridge)
    env.write_text(env.read_text().replace("TAILSCALE_URL=", "TAILSCALE_URL=https://other.ts.net"))
    text = out()
    assert h.tailscale_step(bridge, setup=True, out=text, run=FakeTailscale(), which=found) == 0
    assert h.read_env(env)["TAILSCALE_URL"] == "https://other.ts.net" and "kept it" in text.getvalue()


def test_tailscale_not_signed_in_or_serve_failing_is_a_clear_failure(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env = ts_env(bridge)
    text = out()
    assert h.tailscale_step(bridge, setup=True, out=text, run=FakeTailscale({"BackendState": "NeedsLogin"}), which=found) == 1
    assert "not connected (NeedsLogin)" in text.getvalue()
    text = out()
    assert h.tailscale_step(bridge, setup=True, out=text, run=FakeTailscale(serve_code=1), which=found) == 1
    assert "tailscale serve failed" in text.getvalue()
    assert h.read_env(env).get("TAILSCALE_URL", "") == ""  # nothing set when serve failed


def test_tailscale_https_certificates_off_and_a_bridge_bound_elsewhere(bridge, monkeypatch):
    monkeypatch.delenv("AMIKA_TAILSCALE", raising=False)
    env = ts_env(bridge)
    state = {"BackendState": "Running", "Self": {"DNSName": "pc.tail1.ts.net."}, "CertDomains": None}
    text = out()
    h.tailscale_step(bridge, setup=False, out=text, run=FakeTailscale(state), which=found)
    assert "HTTPS certificates are not on" in text.getvalue() and "login.tailscale.com/admin/dns" in text.getvalue()
    env.write_text(env.read_text().replace("BRIDGE_HOST=0.0.0.0", "BRIDGE_HOST=192.168.1.20"))
    fake, text = FakeTailscale(), out()
    assert h.tailscale_step(bridge, setup=True, out=text, run=fake, which=found) == 1
    assert "BRIDGE_HOST is 192.168.1.20" in text.getvalue() and ["serve", "--bg", "8000"] not in fake.calls
