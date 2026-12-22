"""Which small free vision model can be her eyes on an Intel Mac? (docs/LOOK.md; task look-her, the lead's 2 s / 20 s bar)

    python tools/eyes_check.py --models moondream,granite3.2-vision:2b,qwen2.5vl:3b --her gemma3:4b \
        --sizes 768,512 --summary FILE --json FILE

On an Intel CPU gemma3:4b takes 41-72 s to read any image (docs/PERF.md, "Look on the Intel runner"). This tool tries
smaller vision models as her eyes. Each model looks with the Bridge's describer request, and then her brain says what
it saw in her own words as a text turn (`--her`).

Each model gets a cold call first, then the three made-up images from look_check.py (shapes, desk objects, a sign; no
people, no photos) at each size. A row records:
- the image read time (Ollama's prompt_eval_duration)
- the time to the first token and the whole time
- the prompt token count
- for the sign, whether it was read right ("MEETING" and "3 PM" in the text)

Each model also records its disk size (GET /api/tags) and its memory once loaded (GET /api/ps): his Mac runs gemma3:4b
as well.

With `--her`, each model's sign description at the first size is handed to her brain (OllamaMind with her persona,
read once first, as bridge/look_turn.py's `told` route does with TOLD_WHAT_IS_THERE). The time to her first sentence
after that, added to the eyes' whole time, is when her voice could start. A model that is not pulled is reported as not
measured.
"""
from __future__ import annotations

import argparse
import base64
import json
import re
import threading
import time
from pathlib import Path
from typing import Any, Optional

import look_check
from look_check import CONTEXT, Ollama, OllamaMind, Persona, SegmentStream, _stats, describe, images, jpeg

from bridge.look_turn import with_photo_words  # noqa: E402  (look_check put the Bridge on the path)
from bridge.look_words import TOLD_WHAT_IS_THERE  # noqa: E402


def reads_the_sign(text: str) -> bool:
    """The sign says MEETING / MOVED TO 3 PM."""
    upper = text.upper()
    return "MEETING" in upper and bool(re.search(r"\b3\s*(PM|P\.M\.|O'CLOCK)|THREE", upper))


def same_model(listed: dict[str, Any], model: str) -> bool:
    """Ollama lists `moondream` as `moondream:latest`."""
    names = {listed.get("name"), listed.get("model")}
    return model in names or (":" not in model.split("/")[-1] and f"{model}:latest" in names)


def model_memory(ollama: Ollama, model: str) -> dict[str, Any]:
    """Disk (GET /api/tags) and memory once loaded (GET /api/ps), in MB."""
    out: dict[str, Any] = {}
    try:
        for m in ollama._json("GET", "/api/tags").get("models", []):
            if same_model(m, model):
                out["disk_mb"] = round(m.get("size", 0) / 1e6)
                out["params"] = (m.get("details") or {}).get("parameter_size")
        for m in ollama._json("GET", "/api/ps").get("models", []):
            if same_model(m, model):
                if m.get("size"):
                    out["ram_mb"] = round(m["size"] / 1e6)
    except Exception as exc:  # noqa: BLE001: a number not read is reported, not fatal
        out["memory_error"] = f"{type(exc).__name__}"
    return out


def her_words(mind: OllamaMind, description: str) -> dict[str, Any]:
    """Her brain told what her eyes saw (bridge/look_turn.py `told`), streamed: the time to her first sentence."""
    stop, stats, reader = threading.Event(), {}, SegmentStream()
    started = time.monotonic()
    first: Optional[float] = None
    sentences: list[str] = []
    line = with_photo_words(CONTEXT, description)  # what they saw rides on the context line, as outside text
    try:
        for delta in mind.stream([], TOLD_WHAT_IS_THERE, line, stop, stats):
            fresh = reader.feed(delta)
            if fresh and first is None:
                first = time.monotonic()
            sentences += [s.text for s in fresh]
        rest = reader.finish()
        if rest and first is None:
            first = time.monotonic()
        sentences += [s.text for s in rest]
    except Exception as exc:  # noqa: BLE001: MindError, said in the row
        return {"error": str(exc)[:200]}
    return {"her_first_sentence_s": round(first - started, 2) if first else None,
            "her_whole_s": round(time.monotonic() - started, 2), "her_prompt_tokens": _stats(stats)["prompt_tokens"],
            "her_text": " ".join(sentences)[:300]}


def report(result: dict[str, Any]) -> str:
    def n(v: Any) -> str:
        return "-" if v is None else str(v)
    lines = [f"## Her eyes on this machine (her words: {result.get('her') or 'not measured'})", "",
             "Made-up images (shapes, desk objects, a sign), JPEG 70%. Eyes: the Bridge's describer request. "
             "Her first sentence: her brain told what the eyes saw, as a text turn.", "",
             "| model | disk MB | RAM MB | image | edge px | read s | first token s | whole s | prompt tokens | sign read right | text |",
             "|---|---|---|---|---|---|---|---|---|---|---|"]
    for m in result["models"]:
        for r in m.get("rows", []):
            sign = "-" if r["image"] != "sign" else ("yes" if r.get("sign_ok") else "NO")
            lines.append(f"| {m['model']} | {n(m.get('disk_mb'))} | {n(m.get('ram_mb'))} | {r['image']} | {r['edge']} | "
                         f"{n(r.get('prompt_read_s'))} | {n(r.get('first_token_s'))} | {n(r.get('whole_s'))} | "
                         f"{n(r.get('prompt_tokens'))} | {sign} | {(r.get('error') or r.get('text') or '')[:120]} |")
        if m.get("not_measured"):
            lines.append(f"| {m['model']} | - | - | - | - | - | - | - | - | - | not measured: {m['not_measured']} |")
    lines += ["", "| model | eyes whole s (sign) | her first sentence s | first real sentence s | her words |", "|---|---|---|---|---|"]
    for m in result["models"]:
        h = m.get("her_turn") or {}
        lines.append(f"| {m['model']} | {n(h.get('eyes_whole_s'))} | {n(h.get('her_first_sentence_s'))} | "
                     f"{n(h.get('first_real_sentence_s'))} | {(h.get('error') or h.get('her_text') or '')[:120]} |")
    lines += [f"- {note}" for note in result["notes"]]
    return "\n".join(lines) + "\n"


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--models", default="moondream,granite3.2-vision:2b,qwen2.5vl:3b")
    parser.add_argument("--her", default="", help="her model, told what the eyes saw (e.g. gemma3:4b); empty: not measured")
    parser.add_argument("--sizes", default="768,512")
    parser.add_argument("--num-ctx", type=int, default=4096)
    parser.add_argument("--timeout", type=float, default=300.0)
    parser.add_argument("--budget", type=float, default=2400.0, help="stop starting new models after this many seconds")
    parser.add_argument("--summary")
    parser.add_argument("--json")
    args = parser.parse_args(argv)
    ollama = look_check.Ollama(timeout_s=args.timeout)
    sizes = [int(s) for s in args.sizes.split(",") if s.strip()]
    drawn = images()
    started = time.monotonic()
    result: dict[str, Any] = {"her": args.her or None, "sizes": sizes, "models": [], "notes": []}
    mind: Optional[OllamaMind] = None
    if args.her:
        mind = OllamaMind(ollama, args.her, Persona(user_name="Sam", city="Larkhaven"), num_ctx=args.num_ctx, keep_alive="30m")
        try:
            mind.warm(threading.Event(), {})  # her persona read once, as her brain does at start
        except Exception as exc:  # noqa: BLE001
            result["notes"].append(f"her model {args.her} did not warm: {str(exc)[:160]}; her words not measured")
            mind = None
    for model in [m.strip() for m in args.models.split(",") if m.strip()]:
        entry: dict[str, Any] = {"model": model, "rows": []}
        result["models"].append(entry)
        if time.monotonic() - started > args.budget:
            entry["not_measured"] = f"the {args.budget:.0f} s budget was spent"
            continue
        try:
            if not ollama.has_model(model):
                entry["not_measured"] = "not pulled (the pull failed or Ollama does not serve it)"
                continue
            entry["sees"] = ollama.can_see(model)
        except Exception as exc:  # noqa: BLE001
            entry["not_measured"] = f"Ollama: {str(exc)[:160]}"
            continue
        small, _ = jpeg(drawn["shapes"], min(sizes))
        cold = describe(ollama, model, base64.b64encode(small).decode(), args.timeout)
        entry["cold"] = {k: cold.get(k) for k in ("load_s", "whole_s", "error")}
        if cold.get("error"):
            entry["not_measured"] = f"its first call failed: {cold['error']}"
            continue
        entry.update(model_memory(ollama, model))
        for edge in sizes:
            for name, image in drawn.items():
                if name == "shapes" and edge == min(sizes):
                    image = image.rotate(180)  # not the cold call's image, so Ollama's cache cannot answer it
                data, (w, h) = jpeg(image, edge)
                row: dict[str, Any] = {"image": name, "edge": edge, "pixels": f"{w}x{h}", "bytes": len(data)}
                row.update(describe(ollama, model, base64.b64encode(data).decode(), args.timeout))
                row.pop("first_sound_s", None)
                if name == "sign":
                    row["sign_ok"] = reads_the_sign(row.get("text", ""))
                entry["rows"].append(row)
                print(json.dumps({"model": model, **row}), flush=True)
        sign = next((r for r in entry["rows"] if r["image"] == "sign" and r["edge"] == sizes[0] and not r.get("error")), None)
        if mind is not None and sign is not None:
            heard = her_words(mind, sign.get("text", ""))
            if heard.get("her_first_sentence_s") is not None:
                heard["eyes_whole_s"] = sign["whole_s"]
                heard["first_real_sentence_s"] = round(sign["whole_s"] + heard["her_first_sentence_s"], 2)
            entry["her_turn"] = heard
            print(json.dumps({"model": model, "her_turn": heard}), flush=True)
        try:  # unload this model's eyes: the next one is timed with her model alone beside it
            ollama._json("POST", "/api/generate", {"model": model, "keep_alive": 0}, timeout_s=30)
        except Exception:  # noqa: BLE001
            pass
    text = report(result)
    print(text)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as f:
            f.write(text)
    if args.json:
        Path(args.json).write_text(json.dumps(result, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
