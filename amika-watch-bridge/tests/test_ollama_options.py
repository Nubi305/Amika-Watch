"""D-72: every Bridge call to Ollama goes through bridge/ollama_options.py. On a Mac in B-lite, a call to her model
keeps it loaded (keep_alive -1) with her context window (num_ctx 4096); anywhere else the bodies are as before."""
from __future__ import annotations

import ast
from datetime import date, datetime, timezone
from pathlib import Path

import pytest

from bridge.config import ConfigError, load_settings
from bridge.crisis import OllamaGuard, make_guard
from bridge.journal import JournalFact, OllamaJournalWriter
from bridge.mail_sources import MailThread
from bridge.ollama_options import B_LITE_KEEP_ALIVE, B_LITE_NUM_CTX, OllamaCalls, ollama_body, same_model
from bridge.triage_llm import OllamaTriage
from bridge.vision import OllamaDescriber, make_describer

BRIDGE = Path(__file__).resolve().parents[1] / "bridge"
OLLAMA_PATHS = ("/api/chat", "/api/generate")
B_LITE = OllamaCalls("b-lite", "gemma3:4b")


def test_her_model_on_b_lite_stays_loaded_with_her_context_window():
    body = ollama_body(B_LITE, {"model": "gemma3:4b", "options": {"temperature": 0}})
    assert body["keep_alive"] == B_LITE_KEEP_ALIVE == -1 and isinstance(body["keep_alive"], int)  # not the string "-1": Ollama answers 400
    assert body["options"] == {"temperature": 0, "num_ctx": B_LITE_NUM_CTX} and B_LITE_NUM_CTX == 4096
    # the crisis guard's own 30m does not win over hers
    assert ollama_body(B_LITE, {"model": "gemma3:4b"}, keep_alive="30m")["keep_alive"] == -1


@pytest.mark.parametrize("calls, model", [
    (OllamaCalls("", "gemma3:4b"), "gemma3:4b"),           # a PC: no MAC_TIER
    (OllamaCalls("b-hybrid", "qwen3:8b"), "qwen3:8b"),     # Apple Silicon keeps her brain's 30 minutes
    (OllamaCalls("a", "gemma3:4b"), "gemma3:4b"),
    (B_LITE, "amika-guard"),                               # another model on B-lite
    (None, "gemma3:4b"),
])
def test_elsewhere_bodies_are_as_before(calls, model):
    assert ollama_body(calls, {"model": model, "options": {"temperature": 0}}) == {"model": model, "options": {"temperature": 0}}
    assert ollama_body(calls, {"model": model}, keep_alive="30m") == {"model": model, "keep_alive": "30m"}


def test_model_names_match_as_ollama_names_them():
    assert same_model("llama3.2", "llama3.2:latest") and same_model("Gemma3:4b", "gemma3:4b")
    assert not same_model("gemma3:4b", "gemma3:1b") and not same_model("", "")


def test_mac_tier_is_read_from_the_bridge_settings():
    base = {"BRIDGE_API_KEY": "k" * 40, "OLLAMA_MODEL": "gemma3:4b"}
    assert load_settings(base).mac_tier == ""
    settings = load_settings({**base, "MAC_TIER": "B-lite"})
    calls = OllamaCalls.from_settings(settings)
    assert settings.mac_tier == "b-lite" and (calls.mac_tier, calls.her_model) == ("b-lite", "gemma3:4b")
    assert OllamaCalls.from_settings(load_settings({**base, "MAC_TIER": "b-lite", "OLLAMA_NUM_THREAD": "6"})).num_thread == 6
    assert OllamaCalls.from_settings(load_settings(base)).num_thread is None  # a PC: never sent
    with pytest.raises(ConfigError, match="OLLAMA_NUM_THREAD"):
        load_settings({**base, "OLLAMA_NUM_THREAD": "-1"})
    with pytest.raises(ConfigError, match="MAC_TIER"):
        load_settings({**base, "MAC_TIER": "intel"})


def test_each_bridge_call_to_her_model_on_b_lite_carries_it():
    thread = MailThread(source="gmail", thread_id="t1", message_id="m1", sender_name="Ana", sender_email="ana@example.com",
                        subject="Dinner", snippet="Are you free on Friday?",
                        received_at=datetime(2026, 12, 2, 18, 0, tzinfo=timezone.utc), last_from_user=False)
    triage = OllamaTriage("http://127.0.0.1:11434", "gemma3:4b", calls=B_LITE).request_body(thread, datetime(2026, 12, 2, 19, 0, tzinfo=timezone.utc))
    journal = OllamaJournalWriter("http://127.0.0.1:11434", "gemma3:4b", calls=B_LITE).request_body(
        [JournalFact(id="f1", kind="talk", text="He cooked dinner.")], date(2026, 12, 2))
    for body in (triage, journal):
        assert (body["keep_alive"], body["options"]["num_ctx"], body["options"]["temperature"]) == (-1, 4096, 0)
    plain = OllamaTriage("http://127.0.0.1:11434", "gemma3:4b").request_body(thread, datetime(2026, 12, 2, 19, 0, tzinfo=timezone.utc))
    assert "keep_alive" not in plain and "num_ctx" not in plain["options"]  # a PC: as before


def test_look_and_the_crisis_guard_on_b_lite_send_it():
    import asyncio

    import httpx

    seen: list[dict] = []

    def handler(request: httpx.Request) -> httpx.Response:
        import json

        seen.append(json.loads(request.content))
        if request.url.path == "/api/generate" and "raw" in seen[-1]:
            return httpx.Response(200, json={"response": "no", "logprobs": [{"token": "no", "top_logprobs": [{"token": "no", "logprob": -0.01}]}]})
        return httpx.Response(200, json={"response": "A mug on a desk."})

    transport = httpx.MockTransport(handler)

    async def both() -> None:
        async with httpx.AsyncClient(transport=transport) as client:
            await OllamaDescriber("http://127.0.0.1:11434", "gemma3:4b", client=client, calls=B_LITE).describe(bytearray(b"\xff\xd8 photo"))
        guard = OllamaGuard("http://127.0.0.1:11434", "gemma3:4b", transport=transport, calls=B_LITE)
        try:
            await guard.judge("Is this a crisis? Answer yes or no.")
        except Exception:
            pass  # the answer's shape is the guard's own tests' business; only the body is checked here

    asyncio.run(both())
    assert [(b["keep_alive"], b["options"]["num_ctx"]) for b in seen] == [(-1, 4096), (-1, 4096)]


def test_the_factories_pass_the_settings_on():
    settings = load_settings({"BRIDGE_API_KEY": "k" * 40, "OLLAMA_MODEL": "gemma3:4b", "MAC_TIER": "b-lite",
                              "VISION_PROVIDER": "ollama", "VISION_MODEL": "gemma3:4b", "CRISIS_GUARD": "ollama",
                              "CRISIS_GUARD_MODEL": "gemma3:4b"})
    describer = make_describer("ollama", ollama_base_url=settings.ollama_base_url, vision_model=settings.vision_model,
                               openamika_base_url=settings.openamika_base_url, openamika_vision_url=settings.openamika_vision_url,
                               calls=OllamaCalls.from_settings(settings))
    assert describer.calls == make_guard(settings).calls == OllamaCalls.from_settings(settings)
    assert describer.calls.keeps_her("gemma3:4b")


def _posts_to_ollama(call: ast.Call) -> bool:
    texts = [n.value for arg in [*call.args, *(k.value for k in call.keywords)] for n in ast.walk(arg)
             if isinstance(n, ast.Constant) and isinstance(n.value, str)]
    return any(path in text for text in texts for path in OLLAMA_PATHS)


def _builders(tree: ast.AST) -> set[str]:
    """`ollama_body` and the functions whose every return is a call to it (e.g. request_body)."""
    names = {"ollama_body"}
    for fn in ast.walk(tree):
        if isinstance(fn, (ast.FunctionDef, ast.AsyncFunctionDef)):
            returns = [r for r in ast.walk(fn) if isinstance(r, ast.Return) and r.value is not None]
            if returns and all(isinstance(r.value, ast.Call) and _name(r.value.func) == "ollama_body" for r in returns):
                names.add(fn.name)
    return names


def _name(func: ast.AST) -> str:
    return func.attr if isinstance(func, ast.Attribute) else func.id if isinstance(func, ast.Name) else ""


def _outermost_functions(tree: ast.AST) -> list:
    out, stack = [], [tree]
    while stack:
        node = stack.pop()
        for child in ast.iter_child_nodes(node):
            if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef)):
                out.append(child)
            else:
                stack.append(child)
    return out


def test_no_module_posts_to_ollama_without_the_helper():
    """The guard: a post to /api/chat or /api/generate whose json= is not built by ollama_body (directly, through a
    function that returns it, or through a variable assigned from one in the same function) fails this test."""
    found, wrong = [], []
    for path in sorted(BRIDGE.glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8"))
        builders = _builders(tree)
        for fn in _outermost_functions(tree):  # a nested post() sees the body its enclosing function built
            built = {t.id for a in ast.walk(fn) if isinstance(a, ast.Assign) and isinstance(a.value, ast.Call)
                     and _name(a.value.func) in builders for t in a.targets if isinstance(t, ast.Name)}
            for call in [c for c in ast.walk(fn) if isinstance(c, ast.Call) and _name(c.func) == "post" and _posts_to_ollama(c)]:
                found.append(f"{path.name}:{fn.name}")
                body = next((k.value for k in call.keywords if k.arg == "json"), None)
                ok = (isinstance(body, ast.Call) and _name(body.func) in builders) or (isinstance(body, ast.Name) and body.id in built)
                if not ok:
                    wrong.append(f"{path.name}:{call.lineno}")
    assert not wrong, f"posts to Ollama without ollama_body: {wrong}"
    # the guard sees every call it is meant to: mail sorting, journal, Look, crisis guard
    assert {f.split(":")[0] for f in found} >= {"triage_llm.py", "journal.py", "vision.py", "crisis.py"}, found


def test_on_b_lite_her_threads_go_too_or_ollama_would_load_her_model_again(monkeypatch):
    """num_thread is a runner option in Ollama (server/sched.go reloadReason: "runner options changed"); her brain
    sends the physical core count on Intel, so the Bridge's calls to her model send the same."""
    import bridge.ollama_options as options

    body = ollama_body(OllamaCalls("b-lite", "gemma3:4b", 6), {"model": "gemma3:4b", "options": {"temperature": 0}})
    assert body["options"] == {"temperature": 0, "num_ctx": 4096, "num_thread": 6}
    assert "num_thread" not in ollama_body(OllamaCalls("b-lite", "gemma3:4b", 6), {"model": "qwen2.5vl:7b"}).get("options", {})
    monkeypatch.setattr(options, "physical_cores", lambda: 6)
    settings = load_settings({"BRIDGE_API_KEY": "k" * 40, "OLLAMA_MODEL": "gemma3:4b", "MAC_TIER": "b-lite"})
    assert OllamaCalls.from_settings(settings).num_thread == 6


def test_a_keep_alive_without_a_unit_goes_as_a_number():
    """Ollama 0.40.19 refuses keep_alive "-1" (a string, HTTP 400); the body carries a plain number of seconds as a
    JSON number whichever caller named it."""
    from bridge.ollama_options import wire_keep_alive

    assert [wire_keep_alive(v) for v in ("-1", " 300 ", "0", "30m", -1, 0)] == [-1, 300, 0, "30m", -1, 0]
    assert ollama_body(None, {"model": "m"}, keep_alive="-1")["keep_alive"] == -1
    assert ollama_body(None, {"model": "m", "keep_alive": "600"})["keep_alive"] == 600
    assert ollama_body(None, {"model": "m"}, keep_alive="30m")["keep_alive"] == "30m"


def test_every_fake_ollama_in_these_tests_refuses_it_as_ollama_does():
    """conftest makes every httpx.MockTransport answer a unitless keep_alive string at /api/chat or /api/generate
    with Ollama's 400, so a test whose code sends one fails as it would on a Mac."""
    import httpx

    ok = httpx.MockTransport(lambda request: httpx.Response(200, json={"done": True}))
    with httpx.Client(transport=ok) as client:
        bad = client.post("http://127.0.0.1:11434/api/chat", json={"model": "m", "keep_alive": "-1"})
        assert bad.status_code == 400 and "missing unit" in bad.json()["error"]
        assert client.post("http://127.0.0.1:11434/api/generate", json={"model": "m", "keep_alive": -1}).status_code == 200
        assert client.post("http://127.0.0.1:11434/api/chat", json={"model": "m", "keep_alive": "30m"}).status_code == 200
