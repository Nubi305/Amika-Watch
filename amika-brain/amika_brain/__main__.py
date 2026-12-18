"""python -m amika_brain            start her brain: brain :5202, speech gateway :53000, and her voice on :8002 unless
                                 OpenAmika's own voice server is there (127.0.0.1 only). Prints one line
                                 `READY {json}` when everything is loaded.
python -m amika_brain --check    print what is ready on this Mac and what is missing (exit 0 when she can answer:
                                 Ollama up, the model pulled, her persona and memory readable). `--json` for programs.

Options (also config.json and AMIKA_BRAIN_* variables: config.py): --model, --voice auto|openamika|genie|kokoro|none,
--ear small.en|base.en|none, --mind ollama|standin (standin: the talk loop's small test model, for the simulated runs),
--testing (allow the test helpers `standin_reset` and /standin/seen; never on his Mac), ports.
"""
from __future__ import annotations

import argparse
import asyncio
import importlib.util
import json
import logging
import socket
import sys
import threading
import time
from typing import Any

from . import __version__, config
from .memory import MemoryStore
from .ollama import MindError, Ollama, OllamaMind
from .persona import Persona

log = logging.getLogger("amika_brain")


def _port_free(host: str, port: int) -> bool:
    with socket.socket() as probe:
        probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            probe.bind((host, port))
            return True
        except OSError:
            return False


def _voice_requirements(settings: config.Settings) -> str:
    return "requirements-voice.txt" if settings.tier.name != "Intel" else "requirements-voice-intel.txt"


def _own_voice_runs(args: argparse.Namespace) -> str:
    """"kokoro" or "genie" when an amika-brain is already running here and serves that voice itself, else ""."""
    import http.client

    conn = http.client.HTTPConnection("127.0.0.1", args.gateway_port, timeout=1.5)
    try:
        conn.request("GET", "/health")
        health = json.loads(conn.getresponse().read() or b"{}")
        conn.request("GET", "/api/voice_map")
        state = json.loads(conn.getresponse().read() or b"{}")
        engine = state.get("engine") if health.get("app") == "amika-brain" else ""
        return engine if engine in ("kokoro", "genie") else ""
    except (OSError, ValueError, http.client.HTTPException, AttributeError):
        return ""
    finally:
        conn.close()


def check(settings: config.Settings, args: argparse.Namespace) -> dict[str, Any]:
    """What is ready. Every item: {ok, detail, fix?}. `ready` = she can answer (text); `voice`/`ears` say how."""
    from .voice import choose_voice, kokoro_installed, voice_server_answers, why_this_voice

    items: dict[str, dict[str, Any]] = {}
    gb = settings.memory_gb
    items["mac"] = {"ok": True, "detail": f"{'unknown' if gb is None else round(gb)} GB memory, {settings.chip}: "
                                          f"tier {settings.tier.name} ({settings.tier.route}). {settings.tier.note}"}
    for problem in settings.problems:
        items.setdefault("config", {"ok": False, "detail": ""})["detail"] += problem + " "
    try:
        ollama = Ollama(settings.ollama_url)
        version = ollama.version()
        items["ollama"] = {"ok": True, "detail": f"Ollama {version} at {ollama.base_url}"}
        if ollama.has_model(settings.model):
            items["model"] = {"ok": True, "detail": f"{settings.model} is pulled (num_ctx {settings.num_ctx}, "
                                                    f"keep_alive {settings.keep_alive}, "
                                                    f"{settings.num_thread or 'Ollama default'} threads)"}
        else:
            items["model"] = {"ok": False, "detail": f"{settings.model} is not pulled", "fix": f"ollama pull {settings.model}"}
    except ValueError as exc:
        items["ollama"] = {"ok": False, "detail": str(exc), "fix": "set ollama_url to http://127.0.0.1:11434"}
        items["model"] = {"ok": False, "detail": "not checked (no Ollama)"}
    except MindError as exc:
        items["ollama"] = {"ok": False, "detail": str(exc), "fix": "install Ollama from ollama.com and open it (or: ollama serve)"}
        items["model"] = {"ok": False, "detail": "not checked (no Ollama)", "fix": f"ollama pull {settings.model}"}
    try:
        persona = Persona(user_name=settings.user_name, city=settings.city)
        items["persona"] = {"ok": True, "detail": f"loaded ({len(persona.character.split()) + len(persona.format.split())} words); "
                                                  f"he is {persona.user_name or 'not named (set user_name)'}"}
    except (OSError, ValueError) as exc:
        items["persona"] = {"ok": False, "detail": f"persona files unreadable: {type(exc).__name__}"}
    try:
        store = MemoryStore(settings.memory_path)
        counts = store.counts()
        store.close()
        items["memory"] = {"ok": True, "detail": f"{settings.memory_path}: {counts['turns']} turns, {counts['facts']} facts"}
    except (OSError, ValueError) as exc:
        items["memory"] = {"ok": False, "detail": f"{settings.memory_path}: {exc}"}
    answers = voice_server_answers(settings.voice_url)
    voice = choose_voice(settings.voice, settings.voice_url, settings.own_voice_live)
    why = why_this_voice(settings.voice, voice, settings.voice_url, settings.own_voice_live)
    own = _own_voice_runs(args) if voice == "openamika" and settings.voice == "auto" else ""
    if own:  # what answers on :8002 is the amika-brain that is already running, not OpenAmika
        voice = own
        items["voice"] = {"ok": True, "detail": ("her own voice through Genie" if own == "genie" else "Kokoro (not her own voice)") +
                          f", served by the amika-brain that is running, at {settings.voice_url}"}
    elif voice == "openamika":
        items["voice"] = {"ok": answers is not None,
                          "detail": f"OpenAmika's voice server at {settings.voice_url}: {answers or 'not answering'} (her own voice). Why: {why}."}
        if answers is None:
            items["voice"]["fix"] = "start OpenAmika's voice server (her clone: scripts/setup_tts.py installs it), or set voice to auto"
    elif voice == "genie":
        items["voice"] = {"ok": True, "detail": f"her own voice on the CPU through Genie. Why: {why}."}
    elif voice == "kokoro":
        items["voice"] = {"ok": True, "detail": f"Kokoro (not her own voice). Why: {why}."}
    else:
        items["voice"] = {"ok": False, "detail": f"no voice: the Watch and iPhone will use the system voice. Why: {why}.",
                          "fix": f"pip install -r {_voice_requirements(settings)} (Kokoro), or convert her voice (amika-studio voice), "
                                 "or install OpenAmika's voice server"}
    if settings.ear == "none":
        items["ears"] = {"ok": False, "detail": "speech to text is switched off (ear: none): typed Talk only"}
    elif importlib.util.find_spec("faster_whisper") is None:
        items["ears"] = {"ok": False, "detail": "faster-whisper is not installed: typed Talk only",
                         "fix": f"pip install -r {_voice_requirements(settings)}"}
    else:
        items["ears"] = {"ok": True, "detail": f"faster-whisper {settings.ear}"}
    ports = {"brain": args.brain_port, "gateway": args.gateway_port}
    if voice == "genie" or (voice == "kokoro" and kokoro_installed()):
        ports["voice"] = args.voice_port
    busy = [f"{name} :{port}" for name, port in ports.items() if not _port_free(args.host, port)]
    items["ports"] = {"ok": not busy, "detail": "free" if not busy else "in use: " + ", ".join(busy) +
                      " (amika-brain already running, or OpenAmika itself)"}
    ready = all(items[name]["ok"] for name in ("ollama", "model", "persona", "memory"))
    return {"version": __version__, "ready": ready, "route": settings.tier.route, "model": settings.model,
            "voice": voice, "home": str(settings.home), "items": items,
            "bridge_env": {"OPENAMIKA_MODE": "live", "OPENAMIKA_BASE_URL": f"http://127.0.0.1:{args.gateway_port}",
                           "OPENAMIKA_BRAIN_URL": f"http://127.0.0.1:{args.brain_port}",
                           "OPENAMIKA_TTS_URL": settings.voice_url if voice == "openamika" else f"http://127.0.0.1:{args.voice_port}",
                           "VISION_PROVIDER": "ollama"}}


def print_check(report: dict[str, Any]) -> None:
    print(f"amika-brain {report['version']}  (data: {report['home']})")
    for name, item in report["items"].items():
        print(f"  [{'ok' if item['ok'] else '--'}] {name:8} {item['detail'].strip()}")
        if not item["ok"] and item.get("fix"):
            print(f"       {'':8} fix: {item['fix']}")
    print("She can answer." if report["ready"] else "She cannot answer yet: fix the lines marked [--] for ollama, model, persona, memory.")
    print("Bridge .env: " + "  ".join(f"{key}={value}" for key, value in report["bridge_env"].items()))


async def serve(settings: config.Settings, args: argparse.Namespace) -> None:
    from aiohttp import web

    from .brain import AmikaBrain, guard
    from .ears import Ear, NoEar
    from .voice import (MacGateway, choose_voice, genie_state, kokoro_installed, kokoro_state, load_kokoro, no_voice_state,
                        openamika_voice_state)

    started = time.perf_counter()
    from . import agent_policy, soul, soul_routes

    soul_store = soul.SoulStore(settings.home)  # SOUL.md: written from the shipped persona on first start
    persona = Persona(user_name=settings.user_name, city=settings.city, character=soul_store.character())
    store = MemoryStore(settings.memory_path)
    if args.mind == "standin":
        from openamika_protocol.models import Mind

        mind: Any = Mind()  # the talk loop's 0.5B test model: no persona, for the simulated runs only
    else:
        ollama = Ollama(settings.ollama_url)
        mind = OllamaMind(ollama, settings.model, persona, num_ctx=settings.num_ctx, keep_alive=settings.keep_alive)
        mind.num_thread = settings.num_thread
        if settings.embed:  # recall by meaning too: her facts are embedded in her idle time (brain.py), his message at recall
            store.embed = lambda texts, _o=ollama, _m=settings.embed: _o.embed(_m, texts)
    brain = AmikaBrain(mind, store, persona, testing=args.testing, learn=settings.learn)
    brain.on_forget = lambda: config.forget_him(settings.home)  # Delete All: his name and city too
    soul_routes.register(brain, soul_store, agent_policy.AgentPolicy.load(settings.home))

    try:
        ear: Any = NoEar() if settings.ear == "none" else Ear(settings.ear)
    except Exception as exc:  # not installed, or its files could not be fetched: she still answers typed text
        log.warning("no speech to text: %s", type(exc).__name__)
        ear = NoEar()
    voice = choose_voice(settings.voice, settings.voice_url, settings.own_voice_live)
    services: dict[str, tuple[Any, int]] = {}
    genie = None
    if voice == "genie":
        try:
            from .genie_voice import GenieVoice

            genie = GenieVoice()
            genie.speak("Ready.")  # the first call pays for warming up, not the first turn
            speaker: Any = genie
        except Exception as exc:  # her converted voice does not start: the next voice in the order
            log.warning("no Genie voice: %s", type(exc).__name__)
            if genie is not None:
                genie.close()
            genie, voice = None, "kokoro" if kokoro_installed() else "none"
    if voice == "kokoro":
        try:
            speaker = load_kokoro()
            speaker.speak("Ready.")
        except Exception as exc:
            log.warning("no Kokoro voice: %s", type(exc).__name__)
            voice = "none"
    if voice in ("genie", "kokoro"):
        from openamika_protocol.models import AMIKA_VOICE
        from openamika_protocol.voice import VoiceServer

        services["voice"] = (voice_server(brain, speaker, VoiceServer, AMIKA_VOICE).app, args.voice_port)
    state = {"openamika": lambda: openamika_voice_state(settings.voice_character, settings.openamika_dir),
             "genie": genie_state, "kokoro": kokoro_state, "none": no_voice_state}[voice]
    name = getattr(mind, "name", "mind")
    gateway = MacGateway(ear, state, brain.wipe, name).app
    gateway.middlewares.append(brain.activity_middleware("ear"))  # his voice being heard: a Talk is coming
    services = {"brain": (brain.app, args.brain_port), "gateway": (gateway, args.gateway_port), **services}
    runners = []
    for app, port in services.values():
        runner = web.AppRunner(app, handle_signals=False, shutdown_timeout=0.5)
        await runner.setup()
        await web.TCPSite(runner, args.host, port, reuse_address=True).start()
        runners.append(runner)
    warm_stop = threading.Event()
    if isinstance(mind, OllamaMind):
        # Load the model and read her persona in the background, and keep trying: Ollama may still be starting, or be
        # installed (and the model pulled) only after her brain, and it may restart later.
        threading.Thread(target=mind.keep_warm, args=(warm_stop,), kwargs={"log": log.info}, daemon=True,
                         name="amika-warm").start()
    urls = {service: f"http://{args.host}:{port}" for service, (_app, port) in services.items()}
    if voice == "openamika":
        urls["voice"] = settings.voice_url
    print("READY " + json.dumps({**urls, "models": {"ear": ear.name, "mind": name, "voice": voice},
                                 "memory": store.counts(), "load_s": round(time.perf_counter() - started, 1)}), flush=True)
    try:
        await asyncio.Event().wait()
    finally:
        warm_stop.set()
        brain.close_hold()  # crisis-reach (d): held turns whose verdict came clear are learned before the store closes
        for runner in runners:
            await runner.cleanup()
        if genie is not None:
            genie.close()
        store.close()


def voice_server(brain: Any, speaker: Any, server_class: Any, default_voice: str) -> Any:
    """Her voice server on this Mac. The Bridge reaches it over a Socket.IO websocket, which no aiohttp middleware sees,
    so her voice itself tells her brain it is speaking (`AmikaBrain.voiced`): no reading ahead while it does."""
    from .brain import guard

    server = server_class(brain.voiced(speaker), default_voice)
    server.app.middlewares.append(guard)  # as the brain and the gateway: no web page may use her voice
    server.app.middlewares.append(brain.activity_middleware("voice"))  # its plain HTTP calls too
    return server


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="amika_brain", description="Amika's brain on this Mac (OpenAmika protocol).")
    parser.add_argument("command", nargs="?", default="serve", choices=["serve", "check"])
    parser.add_argument("--check", action="store_true", help="print what is ready and stop")
    parser.add_argument("--json", action="store_true", help="with --check: one JSON object")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--brain-port", type=int, default=config.PORTS["brain"])
    parser.add_argument("--gateway-port", type=int, default=config.PORTS["gateway"])
    parser.add_argument("--voice-port", type=int, default=config.PORTS["voice"])
    parser.add_argument("--model")
    parser.add_argument("--voice", choices=["auto", "openamika", "genie", "kokoro", "none"])
    parser.add_argument("--ear", choices=["small.en", "base.en", "none"])
    parser.add_argument("--mind", default="ollama", choices=["ollama", "standin"])
    parser.add_argument("--testing", action="store_true")
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s", stream=sys.stderr)
    if args.host not in ("127.0.0.1", "localhost", "::1"):
        parser.error("amika-brain listens on this Mac only (127.0.0.1): its ports have no password, as OpenAmika's have none")
    settings = config.load(overrides={"model": args.model, "voice": args.voice, "ear": args.ear})
    if args.check or args.command == "check":
        report = check(settings, args)
        print(json.dumps(report, indent=1)) if args.json else print_check(report)
        return 0 if report["ready"] else 1
    for problem in settings.problems:
        log.warning(problem)
    try:
        asyncio.run(serve(settings, args))
    except KeyboardInterrupt:
        pass
    except (OSError, ValueError) as exc:
        log.error("could not start: %s", exc)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
