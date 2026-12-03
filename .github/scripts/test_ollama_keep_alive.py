"""Ollama 0.40.19 refuses a keep_alive string without a unit ("-1", "300") with HTTP 400: it parses it as a Go
duration. D-71 shipped one and her brain never got ready on Intel (run 47005251901). This finds one written by hand
in a request body in the workflows, the shell scripts and JSON files: it goes as a number (-1) or with a unit ("30m").
The Python senders convert theirs (amika_brain.ollama.wire_keep_alive, bridge.ollama_options.wire_keep_alive) and
their tests' fake Ollamas refuse one. The OLLAMA_KEEP_ALIVE environment variable is parsed apart and takes -1."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UNITLESS = re.compile(r"""\\?["']?keep_alive\\?["']?\s*:\s*\\?["']\s*-?\d+\s*\\?["']""")


def files():
    for pattern in (".github/workflows/*.yml", "**/*.sh", "**/*.json"):
        for path in ROOT.glob(pattern):
            if not any(part in (".git", "node_modules", ".venv", ".context-librarian", "memory") for part in path.parts):
                yield path


def test_no_request_body_sends_keep_alive_as_a_unitless_string():
    found = [f"{p.relative_to(ROOT)}:{n}" for p in files() for n, line in
             enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1) if UNITLESS.search(line)]
    assert not found, f'keep_alive as a string without a unit (Ollama answers 400; send -1 or "30m"): {found}'


def test_the_pattern_catches_the_shapes_a_curl_call_writes():
    for line in ('''-d '{"model":"gemma3:4b","keep_alive":"-1"}' ''', '''"keep_alive": "300",''', '''{\\"keep_alive\\":\\"-1\\"}'''):
        assert UNITLESS.search(line), line
    for line in ('''"keep_alive": -1''', '''"keep_alive":"30m"''', "OLLAMA_KEEP_ALIVE=-1 ollama serve"):
        assert not UNITLESS.search(line), line
