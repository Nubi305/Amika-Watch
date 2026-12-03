"""How long does a Look take on this machine? (docs/LOOK.md; task look-her, step 1)

    python tools/look_check.py --model gemma3:4b --sizes 1024,768,512 --summary FILE --json FILE [--voice]

Three made-up test images (drawn here: shapes, desk objects, a sign with writing; no people, no photos), each sent at
each size the iPhone could send (the long edge in pixels, JPEG 70% as the Bridge's `prepare` makes it), two ways:

- describer (the Look today): the Bridge's OllamaDescriber body (POST /api/generate, its VISION_PROMPT, temperature
  0.2). Today it is not streamed, and the system voice says the whole description: his first sound comes after the
  whole time. Streamed here only to time the first token as well.
- her turn (the Look as her turn): her brain's own request (OllamaMind: her persona, read once first as her brain
  does at start, then his Look message with the photo attached, bridge/look_words.py), streamed: the time to her
  first whole sentence is when her voice can start on it. With --voice, her Kokoro voice makes that sentence too and
  "first sound" adds that time.

Every row records the image's size in bytes and pixels, Ollama's prompt token count and read time, and the whole time.
Needs the Bridge's code importable (its words and prompt) and Pillow.
"""
from __future__ import annotations

import argparse
import base64
import http.client
import io
import json
import sys
import threading
import time
from pathlib import Path
from typing import Any, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT.parent / "amika-watch-bridge"))

from amika_brain.ollama import Ollama, OllamaMind  # noqa: E402
from amika_brain.persona import Persona, SegmentStream  # noqa: E402
from bridge.look_words import SEE_FOR_YOURSELF  # noqa: E402

# The Bridge's describer prompt, as bridge/vision.py has it (imported when the Bridge's packages are here)
try:
    from bridge.vision import VISION_PROMPT  # noqa: E402
except ImportError:  # httpx missing: the same words, read from the file
    import re as _re
    _src = (ROOT.parent / "amika-watch-bridge" / "bridge" / "vision.py").read_text()
    VISION_PROMPT = "".join(_re.findall(r'"([^"]*)"', _src.split("VISION_PROMPT = (", 1)[1].split(")\n", 1)[0]))

CONTEXT = "[Context: Time 3:10pm, at home]"


def images(base: tuple[int, int] = (1600, 1200)) -> dict[str, Any]:
    """The three test images, drawn (PIL), at a phone-like 4:3 size. Never a photo, never a person."""
    from PIL import Image, ImageDraw, ImageFont

    w, h = base
    out: dict[str, Any] = {}

    shapes = Image.new("RGB", base, (225, 225, 220))
    d = ImageDraw.Draw(shapes)
    d.ellipse((150, 300, 550, 700), fill=(210, 40, 40))
    d.rectangle((650, 350, 1000, 700), fill=(40, 80, 200))
    d.polygon([(1250, 300), (1050, 700), (1450, 700)], fill=(240, 200, 30))
    d.rectangle((0, 900, w, h), fill=(140, 110, 80))  # a table edge
    out["shapes"] = shapes

    desk = Image.new("RGB", base, (200, 215, 230))
    d = ImageDraw.Draw(desk)
    d.rectangle((0, 760, w, h), fill=(150, 100, 60))  # a wooden desk
    d.rectangle((250, 470, 470, 760), fill=(250, 250, 245), outline=(60, 60, 60), width=6)  # a white mug
    d.arc((420, 530, 560, 680), -90, 90, fill=(60, 60, 60), width=18)  # its handle
    d.ellipse((250, 440, 470, 500), fill=(90, 50, 20), outline=(60, 60, 60), width=6)  # coffee in it
    d.rectangle((700, 640, 1150, 760), fill=(30, 110, 60), outline=(20, 20, 20), width=4)  # a closed book
    d.rectangle((700, 640, 1150, 665), fill=(240, 235, 210))  # its pages
    d.polygon([(1300, 560), (1460, 560), (1430, 760), (1330, 760)], fill=(190, 90, 50))  # a pot
    for cx, cy in ((1380, 470), (1320, 420), (1440, 420), (1380, 360)):
        d.ellipse((cx - 70, cy - 45, cx + 70, cy + 45), fill=(50, 140, 50))  # its plant
    out["desk"] = desk

    sign = Image.new("RGB", base, (120, 120, 125))
    d = ImageDraw.Draw(sign)
    d.rectangle((200, 250, 1400, 950), fill=(250, 250, 250), outline=(20, 20, 20), width=14)
    try:
        font = ImageFont.load_default(size=130)
    except TypeError:  # an old Pillow: the small built-in font
        font = ImageFont.load_default()
    d.text((800, 470), "MEETING", fill=(10, 10, 10), font=font, anchor="mm")
    d.text((800, 680), "MOVED TO 3 PM", fill=(200, 20, 20), font=font, anchor="mm")
    out["sign"] = sign
    return out


def jpeg(image, edge: int) -> tuple[bytes, tuple[int, int]]:
    """As the Bridge's `prepare`: at most `edge` px on the long side, JPEG quality 70, no metadata."""
    copy = image.copy()
    copy.thumbnail((edge, edge))
    out = io.BytesIO()
    copy.save(out, format="JPEG", quality=70)
    return out.getvalue(), copy.size


def describe(ollama: Ollama, model: str, photo_b64: str, timeout_s: float) -> dict[str, Any]:
    """The Bridge's describer request, streamed to time its first token too."""
    body = {"model": model, "prompt": VISION_PROMPT, "images": [photo_b64], "stream": True, "options": {"temperature": 0.2},
            "keep_alive": "30m"}
    conn = http.client.HTTPConnection(ollama.host, ollama.port, timeout=timeout_s)
    started = time.monotonic()
    first: Optional[float] = None
    text, stats = "", {}
    try:
        conn.request("POST", "/api/generate", body=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
        response = conn.getresponse()
        if response.status != 200:
            return {"error": f"HTTP {response.status}: {response.read()[:200]!r}"}
        for line in response:
            if not line.strip():
                continue
            data = json.loads(line)
            if data.get("error"):
                return {"error": str(data["error"])[:200]}
            if data.get("response"):
                if first is None:
                    first = time.monotonic()
                text += data["response"]
            if data.get("done"):
                stats = {k: v for k, v in data.items() if isinstance(v, (int, float))}
                break
    except (OSError, http.client.HTTPException) as exc:
        return {"error": f"{type(exc).__name__} after {time.monotonic() - started:.1f} s"}
    finally:
        conn.close()
    done = time.monotonic()
    return {"first_token_s": round(first - started, 2) if first else None, "whole_s": round(done - started, 2),
            "first_sound_s": round(done - started, 2),  # today: the system voice says the whole description at the end
            **_stats(stats), "text": text.strip()[:300]}


def her_turn(mind: OllamaMind, photo_b64: str, voice: Any = None) -> dict[str, Any]:
    """Her brain's request for a Look, streamed through her segment reader."""
    stop = threading.Event()
    stats: dict = {}
    reader = SegmentStream()
    started = time.monotonic()
    first_token = first_sentence = None
    sentences: list[str] = []
    try:
        for delta in mind.stream([], SEE_FOR_YOURSELF, CONTEXT, stop, stats, images=[photo_b64]):
            if first_token is None and delta.strip():
                first_token = time.monotonic()
            fresh = reader.feed(delta)
            if fresh and first_sentence is None:
                first_sentence = time.monotonic()
            sentences += [s.text for s in fresh]
        rest = reader.finish()
        if rest and first_sentence is None:
            first_sentence = time.monotonic()
        sentences += [s.text for s in rest]
    except Exception as exc:  # MindError: Ollama said why
        return {"error": str(exc)[:200]}
    done = time.monotonic()
    row = {"first_token_s": round(first_token - started, 2) if first_token else None,
           "first_sentence_s": round(first_sentence - started, 2) if first_sentence else None,
           "whole_s": round(done - started, 2), **_stats(stats), "text": " ".join(sentences)[:300]}
    if voice is not None and sentences and first_sentence is not None:
        spoke = time.monotonic()
        voice.speak(sentences[0])
        row["voice_first_s"] = round(time.monotonic() - spoke, 2)
        row["first_sound_s"] = round(row["first_sentence_s"] + row["voice_first_s"], 2)
    return row


def _stats(stats: dict) -> dict[str, Any]:
    return {"prompt_tokens": stats.get("prompt_eval_count"),
            "prompt_read_s": round(stats["prompt_eval_duration"] / 1e9, 2) if stats.get("prompt_eval_duration") else None,
            "load_s": round(stats["load_duration"] / 1e9, 2) if stats.get("load_duration") else None,
            "tokens_written": stats.get("eval_count")}


def report(result: dict[str, Any]) -> str:
    def n(v: Any) -> str:
        return "-" if v is None else f"{v}"

    lines = [f"## Look on this machine: {result['model']}", "",
             "Made-up images (shapes, desk objects, a sign), JPEG 70%. Describer: the Look today (its first sound is its "
             "whole time: the system voice says it at the end). Her turn: her persona read first, then his Look with the "
             "photo, streamed.", "",
             "| image | edge px | pixels | bytes | route | first token s | first sentence s | first sound s | whole s | prompt tokens | prompt read s | reply |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for row in result["rows"]:
        if row.get("error"):
            lines.append(f"| {row['image']} | {row['edge']} | {row['pixels']} | {row['bytes']} | {row['route']} | not measured: {row['error']} |||||||")
            continue
        lines.append(f"| {row['image']} | {row['edge']} | {row['pixels']} | {row['bytes']} | {row['route']} | {n(row.get('first_token_s'))} | "
                     f"{n(row.get('first_sentence_s'))} | {n(row.get('first_sound_s'))} | {n(row.get('whole_s'))} | {n(row.get('prompt_tokens'))} | "
                     f"{n(row.get('prompt_read_s'))} | {str(row.get('text', '')).replace('|', '/')[:140]} |")
    if result.get("persona_read"):
        lines += ["", f"Her persona read before her turns: {result['persona_read']}."]
    if result.get("cold"):
        lines += ["", f"Cold first Look (the model loaded by it): {result['cold']}."]
    if result.get("notes"):
        lines += [""] + [f"- {note}" for note in result["notes"]]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--sizes", default="1024,768,512")
    parser.add_argument("--num-ctx", type=int, default=4096)  # setup-mac.sh's context on an Intel Mac
    parser.add_argument("--timeout", type=float, default=300.0)
    parser.add_argument("--budget", type=float, default=1800.0, help="stop starting new rows after this many seconds")
    parser.add_argument("--voice", action="store_true", help="also time her Kokoro voice on her first sentence")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    parser.add_argument("--save-images", help="write the test images (1024 px) to this folder, to look at them")
    args = parser.parse_args(argv)

    ollama = Ollama(timeout_s=args.timeout)
    sizes = [int(s) for s in args.sizes.split(",") if s.strip()]
    drawn = images()
    if args.save_images:
        Path(args.save_images).mkdir(parents=True, exist_ok=True)
        for name, image in drawn.items():
            Path(args.save_images, f"{name}.jpg").write_bytes(jpeg(image, 1024)[0])
    result: dict[str, Any] = {"model": args.model, "rows": [], "notes": []}
    try:
        result["sees"] = ollama.can_see(args.model)
    except Exception as exc:
        result["sees"] = None
        result["notes"].append(f"could not ask Ollama whether {args.model} sees: {exc}")
    started = time.monotonic()

    # A cold first Look (the model is loaded by it), then the describer rows
    small, _ = jpeg(drawn["shapes"], min(sizes))
    cold = describe(ollama, args.model, base64.b64encode(small).decode(), args.timeout)
    result["cold"] = {k: cold.get(k) for k in ("whole_s", "load_s", "prompt_tokens", "error") if cold.get(k) is not None}
    plan = [(name, edge) for name in drawn for edge in sizes]
    for name, edge in plan:
        if time.monotonic() - started > args.budget:
            result["notes"].append(f"budget of {args.budget:.0f} s spent: rows after describer {name} {edge} not measured")
            break
        data, pixels = jpeg(drawn[name], edge)
        row = {"image": name, "edge": edge, "pixels": f"{pixels[0]}x{pixels[1]}", "bytes": len(data), "route": "describer"}
        row.update(describe(ollama, args.model, base64.b64encode(data).decode(), args.timeout))
        result["rows"].append(row)
        print(json.dumps(row), flush=True)

    # Her turns: her persona read first (as her brain does at start), then each Look
    voice = None
    if args.voice:
        try:
            from amika_brain.voice import load_kokoro
            voice = load_kokoro()
            voice.speak("Ready.")
        except Exception as exc:
            result["notes"].append(f"her voice not timed: {type(exc).__name__}: {str(exc)[:120]}")
    mind = OllamaMind(ollama, args.model, Persona(user_name="Sam", city="Larkhaven"), num_ctx=args.num_ctx, keep_alive="30m")
    try:
        stats: dict = {}
        read_started = time.monotonic()
        mind.warm(None, stats)
        result["persona_read"] = {"seconds": round(time.monotonic() - read_started, 1), "tokens": stats.get("prompt_eval_count")}
    except Exception as exc:
        result["notes"].append(f"her persona could not be read: {str(exc)[:160]}")
    for name, edge in plan:
        if time.monotonic() - started > args.budget:
            result["notes"].append(f"budget of {args.budget:.0f} s spent: rows after her turn {name} {edge} not measured")
            break
        data, pixels = jpeg(drawn[name], edge)
        row = {"image": name, "edge": edge, "pixels": f"{pixels[0]}x{pixels[1]}", "bytes": len(data), "route": "her turn"}
        row.update(her_turn(mind, base64.b64encode(data).decode(), voice))
        result["rows"].append(row)
        print(json.dumps(row), flush=True)

    text = report(result)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text)
    if args.json:
        Path(args.json).write_text(json.dumps(result, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
