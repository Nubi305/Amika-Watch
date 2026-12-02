"""The shared steps of install.sh and install.ps1 (docs/INSTALL.md), so both platforms behave the same and the logic
is tested once with pytest. Standard library only: it runs with the venv's Python right after the venv is made.

    python install_helper.py env      <bridge_dir>   write .env from .env.example with a fresh key (never overwrite)
    python install_helper.py port     <bridge_dir>   is BRIDGE_PORT free? (spec 17.3 wording when it is not)
    python install_helper.py checks   <bridge_dir>   OpenAmika's four services and Ollama: ok / missing / not checked
    python install_helper.py wait     <bridge_dir> [seconds]     wait until /health answers 200
    python install_helper.py pair     <bridge_dir>   print the pairing QR (/pair.txt), else the address and the key
    python install_helper.py tailscale <bridge_dir> [--setup]   is Tailscale here? --setup: tailscale serve + TAILSCALE_URL

Exit codes: 0 ok; 1 a step failed; 3 the port is taken by another program (`port`).
It never downloads a model and never calls anything off this PC (R-001): the checks only knock on local ports.
"""
from __future__ import annotations

import json
import os
import re
import secrets
import shutil
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from urllib.parse import urlparse

PLACEHOLDER_MARKERS = ("CHANGE_ME", "PASTE", "YOUR_KEY")  # same list as bridge/config.py
DEFAULT_PORT = 8000
EXIT_PORT_TAKEN = 3
# A small free model to suggest when none is pulled (R-001: local Ollama only, never a paid or cloud model).
SMALL_FREE_MODEL = "qwen2.5:3b"

OPENAMIKA_SERVICES = (
    # (label, .env key, default URL)
    ("OpenAmika brain", "OPENAMIKA_BRAIN_URL", "http://127.0.0.1:5202"),
    ("OpenAmika speech", "OPENAMIKA_BASE_URL", "http://127.0.0.1:53000"),
    ("OpenAmika voice", "OPENAMIKA_TTS_URL", "http://127.0.0.1:8002"),
    ("OpenAmika vision (VLM)", "OPENAMIKA_VISION_URL", "http://127.0.0.1:8014"),
)


# ---------------------------------------------------------------- .env

def read_env(path: Path) -> dict[str, str]:
    """KEY=VALUE lines; the last one wins; quotes and a Windows line end are dropped. Comments are skipped."""
    values: dict[str, str] = {}
    if not path.is_file():
        return values
    for raw in path.read_text(encoding="utf-8-sig", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        if key.startswith("export "):
            key = key[len("export "):].strip()
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
            value = value[1:-1]
        values[key] = value
    return values


def key_is_usable(key: str) -> bool:
    return len(key) >= 32 and not any(marker in key.upper() for marker in PLACEHOLDER_MARKERS)


def new_key() -> str:
    return secrets.token_urlsafe(32)  # 43 characters, 256 bits


KEY_LINE = re.compile(r"^(\s*BRIDGE_API_KEY\s*=)(.*)$", re.MULTILINE)


def restrict_to_owner(path: Path) -> None:
    """600 on Mac/Linux; on Windows only the current user (icacls, as README.md says)."""
    if os.name == "nt":
        user = os.environ.get("USERNAME", "")
        if user:
            subprocess.run(["icacls", str(path), "/inheritance:r", "/grant:r", f"{user}:F"],
                           capture_output=True, check=False)
    else:
        os.chmod(path, 0o600)


def ensure_env(bridge_dir: Path, out=None) -> str:
    """Write .env from .env.example with a fresh random BRIDGE_API_KEY. An existing .env is never overwritten and a
    usable key is never replaced; only a key that is empty or still the placeholder gets a fresh one.
    Returns "created", "key_added" or "kept"."""
    env_path = bridge_dir / ".env"
    if env_path.exists():
        text = env_path.read_text(encoding="utf-8-sig")
        current = read_env(env_path).get("BRIDGE_API_KEY", "")
        if key_is_usable(current):
            print("ok       .env exists, its key is kept", file=out or sys.stdout)
            return "kept"
        key = new_key()
        if KEY_LINE.search(text):
            # Only the placeholder (or empty) key line changes; every other line stays as the user left it.
            matches = list(KEY_LINE.finditer(text))
            last = matches[-1]
            text = text[:last.start()] + last.group(1) + key + text[last.end():]
        else:
            text = text + ("" if text.endswith("\n") or not text else "\n") + f"BRIDGE_API_KEY={key}\n"
        _write_private(env_path, text)
        print("ok       .env exists; its key was empty or the placeholder, so a fresh random key was put in", file=out or sys.stdout)
        return "key_added"
    example = bridge_dir / ".env.example"
    if not example.is_file():
        raise FileNotFoundError(f"No .env.example in {bridge_dir}: is this the amika-watch-bridge folder?")
    text = example.read_text(encoding="utf-8")
    key = new_key()
    if KEY_LINE.search(text):
        text = KEY_LINE.sub(lambda m: m.group(1) + key, text, count=1)
    else:
        text += f"\nBRIDGE_API_KEY={key}\n"
    _write_private(env_path, text)
    print("ok       .env written from .env.example with a fresh random key (readable by you only)", file=out or sys.stdout)
    return "created"


def _write_private(path: Path, text: str) -> None:
    tmp = path.with_name(path.name + ".tmp")
    if os.name != "nt":
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(text)
    else:
        tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)
    restrict_to_owner(path)


def bridge_port(env: dict[str, str]) -> int:
    try:
        return int(env.get("BRIDGE_PORT") or DEFAULT_PORT)
    except ValueError:
        return DEFAULT_PORT


# ---------------------------------------------------------------- port

def port_free(host: str, port: int) -> bool:
    """The same probe main.py makes before it serves."""
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
        try:
            probe.bind((host, port))
        except OSError:
            return False
    return True


def http_get(url: str, timeout: float = 2.0) -> tuple[int, bytes]:
    """GET without any proxy (everything asked here is on this PC). (0, b"") when nothing answers."""
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(url, timeout=timeout) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, b""
    except (OSError, ValueError):
        return 0, b""


def bridge_answers(port: int, get=http_get) -> bool:
    status, body = get(f"http://127.0.0.1:{port}/health")
    if status != 200:
        return False
    try:
        data = json.loads(body)
    except ValueError:
        return False
    return isinstance(data, dict) and "version" in data and "openamika" in data


def port_owner(port: int, run=subprocess.run) -> str | None:
    """The name of the program listening on `port`, if the system says (lsof on Mac/Linux, netstat on Windows)."""
    try:
        if os.name == "nt":
            listing = run(["netstat", "-ano", "-p", "TCP"], capture_output=True, text=True, timeout=10).stdout
            for line in listing.splitlines():
                parts = line.split()
                if len(parts) >= 5 and parts[3].upper() == "LISTENING" and parts[1].endswith(f":{port}"):
                    pid = parts[4]
                    tasks = run(["tasklist", "/FI", f"PID eq {pid}", "/FO", "CSV", "/NH"], capture_output=True,
                                text=True, timeout=10).stdout.strip()
                    if tasks.startswith('"'):
                        return f"{tasks.split(',')[0].strip(chr(34))} (PID {pid})"
                    return f"PID {pid}"
            return None
        if shutil.which("lsof") is None:
            return None
        listing = run(["lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN", "-Fpc"], capture_output=True, text=True,
                      timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    pid = name = None
    for line in listing.splitlines():
        if line.startswith("p") and pid is None:
            pid = line[1:]
        elif line.startswith("c") and name is None:
            name = line[1:]
    if name:
        return f"{name} (PID {pid})" if pid else name
    return f"PID {pid}" if pid else None


def check_port(bridge_dir: Path, out=None, get=http_get, run=subprocess.run, free=port_free) -> int:
    env = read_env(bridge_dir / ".env")
    port = bridge_port(env)
    host = env.get("BRIDGE_HOST") or "0.0.0.0"
    if free(host, port):
        print(f"ok       port {port} is free", file=out or sys.stdout)
        return 0
    if bridge_answers(port, get):
        print(f"ok       port {port}: the Amika Bridge is already running there", file=out or sys.stdout)
        return 0
    owner = port_owner(port, run) or "another program"
    # Spec 17.3: "Port 8000 in use by X, change BRIDGE_PORT in .env".
    print(f"PROBLEM  Port {port} in use by {owner}, change BRIDGE_PORT in .env "
          f"(and the same port in the iPhone app's Settings), then run the installer again.", file=out or sys.stdout)
    return EXIT_PORT_TAKEN


# ---------------------------------------------------------------- checks

def tcp_open(url: str, timeout: float = 1.5) -> bool | None:
    """True if something listens at the URL's host:port, False if not, None if the URL cannot be read."""
    try:
        parsed = urlparse(url)
        host = parsed.hostname
        port = parsed.port or (443 if parsed.scheme in ("https", "wss") else 80)
    except ValueError:
        return None
    if not host:
        return None
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


def is_cloud_model(name: str) -> bool:
    return name.endswith("-cloud") or name.endswith(":cloud")


def local_host(url: str) -> bool:
    host = (urlparse(url).hostname or "").lower()
    return host in ("localhost", "127.0.0.1", "::1") or host.startswith("127.")


def check_ollama(env: dict[str, str], get=http_get, which=shutil.which) -> tuple[str, str]:
    """(status, line). Never pulls a model: it only suggests the command."""
    base = (env.get("OLLAMA_BASE_URL") or "http://127.0.0.1:11434").rstrip("/")
    model = env.get("OLLAMA_MODEL") or "qwen2.5:7b"
    if is_cloud_model(model):
        return "missing", (f"OLLAMA_MODEL={model} is an Ollama cloud model; only free local models are allowed. "
                           f"Set a local one, e.g. OLLAMA_MODEL={SMALL_FREE_MODEL}, then: ollama pull {SMALL_FREE_MODEL}")
    suggestion = model
    status, body = get(f"{base}/api/tags")
    if status != 200:
        if which("ollama") is None and local_host(base):
            return "missing", ("Ollama is not installed (free, https://ollama.com). Then: "
                               f"ollama pull {suggestion}   (the digest works without it: threads stay NEEDS REPLY)")
        return "missing", (f"Ollama is not answering at {base}. Start it (ollama serve), then: ollama pull {suggestion}")
    try:
        names = [m.get("name", "") for m in json.loads(body).get("models", [])]
    except (ValueError, AttributeError):
        names = []
    local = [n for n in names if not is_cloud_model(n)]
    wanted = {model, model + ":latest"} if ":" not in model else {model}
    if wanted & set(local):
        return "ok", f"Ollama is running with {model}"
    have = f" (pulled: {', '.join(local[:5])})" if local else ""
    return "missing", (f"Ollama is running but {model} is not pulled{have}. To get it (a free download, only with your "
                       f"OK): ollama pull {model}   A smaller one: ollama pull {SMALL_FREE_MODEL} and set OLLAMA_MODEL")


def run_checks(bridge_dir: Path, out=None, probe=tcp_open, get=http_get, which=shutil.which,
               skip: bool = False) -> dict[str, str]:
    env = read_env(bridge_dir / ".env")
    results: dict[str, str] = {}
    mock = (env.get("OPENAMIKA_MODE") or "mock").lower() == "mock"
    for label, key, default in OPENAMIKA_SERVICES:
        url = env.get(key) or default
        if skip:
            status, note = "not checked", "(--skip-checks)"
        else:
            found = probe(url)
            if found is None:
                status, note = "not checked", f"{key}={url} is not an address I can read"
            elif found:
                status, note = "ok", url
            else:
                status, note = "missing", f"nothing answers at {url}"
        results[label] = status
        print(f"{status:<12} {label}: {note}", file=out or sys.stdout)
    if skip:
        results["Ollama"] = "not checked"
        print("not checked  Ollama: (--skip-checks)", file=out or sys.stdout)
    else:
        status, line = check_ollama(env, get=get, which=which)
        results["Ollama"] = status
        print(f"{status:<12} Ollama: {line}", file=out or sys.stdout)
    if any(results[label] == "missing" for label, _, _ in OPENAMIKA_SERVICES):
        hint = ("OPENAMIKA_MODE=mock: the Bridge answers with canned replies until OpenAmika runs; then set "
                "OPENAMIKA_MODE=live in .env." if mock else
                "OPENAMIKA_MODE=live but OpenAmika is not fully up: start OpenAmika, Talk falls back until then.")
        print(f"             {hint}", file=out or sys.stdout)
    return results


# ---------------------------------------------------------------- start, pair

def wait_for_health(bridge_dir: Path, seconds: float, get=http_get, sleep=time.sleep, clock=time.monotonic) -> bool:
    port = bridge_port(read_env(bridge_dir / ".env"))
    deadline = clock() + seconds
    while True:
        if bridge_answers(port, get):
            return True
        if clock() >= deadline:
            return False
        sleep(1.0)


def lan_ip() -> str | None:
    """This PC's address on the home network (a UDP 'connect' sends nothing)."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
            probe.connect(("192.0.2.1", 9))  # TEST-NET-1: never routed, nothing is sent
            address = probe.getsockname()[0]
    except OSError:
        return None
    return None if address.startswith("127.") or address == "0.0.0.0" else address


def print_pairing(bridge_dir: Path, out=None, get=http_get, ip=lan_ip) -> str:
    """The QR from the pairing service when the Bridge has it; otherwise the address and where the key is.
    Returns "qr" or "manual"."""
    env = read_env(bridge_dir / ".env")
    port = bridge_port(env)
    status, body = get(f"http://127.0.0.1:{port}/pair.txt", timeout=5.0)
    if status == 200 and body:
        print("Pair your iPhone: open Amika on the iPhone, Settings > Pair Bridge, and scan this code.", file=out or sys.stdout)
        print(body.decode("utf-8", errors="replace"), file=out or sys.stdout)
        print(f"(A new code any time: http://localhost:{port}/pair in a browser on this Mac.)", file=out or sys.stdout)
        return "qr"
    address = ip() or "<this Mac's IP address>"
    print("Pair your iPhone by hand: open Amika on the iPhone, Settings > Bridge, and type:", file=out or sys.stdout)
    print(f"  Address: http://{address}:{port}", file=out or sys.stdout)
    # The key itself is never printed: this output ends up in terminals' scrollback and in log files.
    print(f"  API key: the value after BRIDGE_API_KEY= in {bridge_dir / '.env'}", file=out or sys.stdout)
    print(f"(The pairing page did not answer. When the Bridge runs, http://localhost:{port}/pair shows a code to scan "
          "instead. Keep the key private: anyone with it can talk to your Bridge.)", file=out or sys.stdout)
    return "manual"


# ---------------------------------------------------------------- main

# ---------------------------------------------------------------- Tailscale (D-34: access away from home)
# Optional. It never installs Tailscale. The Bridge speaks plain HTTP, and the iPhone sends plain HTTP only to LAN
# addresses (spec 16.13), so the tailnet address must be HTTPS: `tailscale serve --bg <port>` terminates TLS in
# Tailscale itself (its own certificate, renewed by Tailscale) and proxies to http://127.0.0.1:<port>. It sets
# X-Forwarded-For to the caller's tailnet address (100.64.0.0/10), which uvicorn trusts from 127.0.0.1 only, so the
# LAN-only guard sees the real caller (and refuses a public one, e.g. through Funnel).

TAILSCALE_SIGNUP = "https://tailscale.com"
TAILSCALE_DNS_ADMIN = "https://login.tailscale.com/admin/dns"


def find_tailscale(which=shutil.which, exists=os.path.exists) -> str | None:
    if os.environ.get("AMIKA_TAILSCALE"):  # tests: a fake, or a missing path for "not installed"
        return os.environ["AMIKA_TAILSCALE"] if exists(os.environ["AMIKA_TAILSCALE"]) else None
    found = which("tailscale")
    if found:
        return found
    for path in ("/Applications/Tailscale.app/Contents/MacOS/Tailscale",
                 os.path.join(os.environ.get("ProgramFiles", r"C:\Program Files"), "Tailscale", "tailscale.exe")):
        if exists(path):
            return path
    return None


def tailscale_state(exe: str, run=subprocess.run) -> dict:
    try:
        result = run([exe, "status", "--json"], capture_output=True, text=True, timeout=20)
        return json.loads(result.stdout or "{}") if result.stdout else {"BackendState": "NotRunning"}
    except (OSError, ValueError, subprocess.SubprocessError):
        return {"BackendState": "NotRunning"}


def set_env_value(path: Path, name: str, value: str) -> str:
    """Sets NAME=value in .env when it is missing or empty: "set", "same", or "kept" (another value is never replaced)."""
    text = path.read_text(encoding="utf-8")
    current = read_env(path).get(name, "")
    if current == value:
        return "same"
    if current:
        return "kept"
    pattern = re.compile(rf"^[ \t]*{re.escape(name)}[ \t]*=.*$", re.M)
    if pattern.search(text):
        text = pattern.sub(f"{name}={value}", text, count=1)
    else:
        text = text.rstrip("\n") + f"\n{name}={value}\n"
    _write_private(path, text)
    return "set"


def tailscale_step(bridge_dir: Path, setup: bool, out=None, run=subprocess.run, which=shutil.which,
                   exists=os.path.exists) -> int:
    say = lambda text: print(text, file=out or sys.stdout)  # noqa: E731
    exe = find_tailscale(which, exists)
    if not exe:
        say("not set  Tailscale is not installed (optional: Amika away from home, D-34). Nothing was installed.")
        say(f"         It is free: make your own account at {TAILSCALE_SIGNUP}, install Tailscale on this computer and")
        say("         on the iPhone, sign in to the same account on both, then run the installer again with --tailscale")
        say("         (Windows: -Tailscale). docs/INSTALL.md, \"Away from home\".")
        return 0
    state = tailscale_state(exe, run)
    backend = state.get("BackendState", "")
    if backend != "Running":
        say(f"not set  Tailscale is installed but not connected ({backend or 'unknown'}): open Tailscale, sign in, turn it on,")
        say("         then run the installer again with --tailscale (Windows: -Tailscale).")
        return 1 if setup else 0
    name = ((state.get("Self") or {}).get("DNSName") or "").rstrip(".")
    if not name:
        say(f"not set  Tailscale has no MagicDNS name for this computer. Turn on MagicDNS: {TAILSCALE_DNS_ADMIN}")
        return 1 if setup else 0
    url = f"https://{name}"
    env_path = bridge_dir / ".env"
    env = read_env(env_path)
    port = bridge_port(env)
    if not state.get("CertDomains"):
        say(f"note     HTTPS certificates are not on for your tailnet yet: {TAILSCALE_DNS_ADMIN} > HTTPS Certificates >")
        say("         Enable (tailscale serve may also offer a link to do it the first time).")
    command = f"tailscale serve --bg {port}"
    if not setup:
        if env.get("TAILSCALE_URL") == url:
            say(f"ok       TAILSCALE_URL={url} (served by: {command}; check with: tailscale serve status)")
        else:
            say(f"not set  Tailscale is on ({name}). To reach the Bridge away from home over HTTPS, run the installer")
            say(f"         again with --tailscale (Windows: -Tailscale). It runs  {command}  and sets TAILSCALE_URL={url}")
        return 0
    if env.get("BRIDGE_HOST", "0.0.0.0") not in ("0.0.0.0", "127.0.0.1", "::", "localhost", ""):
        say(f"PROBLEM  tailscale serve proxies to 127.0.0.1:{port}, but BRIDGE_HOST is {env['BRIDGE_HOST']}. Set BRIDGE_HOST=0.0.0.0 in .env.")
        return 1
    try:
        result = run([exe, "serve", "--bg", str(port)], timeout=300)  # its own output (and any link) goes to the console
        code = result.returncode
    except (OSError, subprocess.SubprocessError) as error:
        say(f"PROBLEM  tailscale serve could not run: {error}")
        return 1
    if code != 0:
        say("PROBLEM  tailscale serve failed (see above). On Linux it may need: sudo tailscale set --operator=$USER")
        return 1
    outcome = set_env_value(env_path, "TAILSCALE_URL", url)
    if outcome == "kept":
        say(f"note     .env already has TAILSCALE_URL={env['TAILSCALE_URL']}; kept it (this computer is {url}).")
    else:
        say(f"ok       {url} serves the Bridge on your tailnet (HTTPS by Tailscale); TAILSCALE_URL set in .env")
    say("         The pairing QR now offers it after the LAN address. Restart the Bridge if it was running.")
    say("         Turn it off: tailscale serve --https=443 off")
    return 0


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(errors="replace")  # a QR code on a console that cannot show it must not crash
        except (AttributeError, ValueError):
            pass
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 1
    command, bridge_dir = argv[0], Path(argv[1]).resolve()
    rest = argv[2:]
    if command == "env":
        try:
            ensure_env(bridge_dir)
        except (OSError, FileNotFoundError) as error:
            print(f"PROBLEM  {error}", file=sys.stderr)
            return 1
        return 0
    if command == "port":
        return check_port(bridge_dir)
    if command == "checks":
        run_checks(bridge_dir, skip="--skip-checks" in rest)
        return 0
    if command == "wait":
        return 0 if wait_for_health(bridge_dir, float(rest[0]) if rest else 30.0) else 1
    if command == "pair":
        print_pairing(bridge_dir)
        return 0
    if command == "tailscale":
        return tailscale_step(bridge_dir, setup="--setup" in rest)
    print(__doc__, file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
