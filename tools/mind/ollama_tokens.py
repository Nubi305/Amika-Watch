"""What Ollama feeds gemma3:4b for her recorded eval turns: its rendered prompt and its own token ids (phone-mind).

Run on a machine with Ollama and gemma3:4b pulled (mind.yml's `ollama-ids` job; ollama.com is not reachable from
the agents' containers). For each turn of eval_turns.json (tools/mind/record_turns.py):
- POST /api/chat with `_debug_render_only`: the prompt exactly as Ollama renders her messages with gemma3:4b's
  template (Ollama's own debug switch: no model call);
- POST /api/generate with that prompt under the template "{{ .Prompt }}", one greedy token: Ollama answers with
  `context`, its runner's tokenization of the prompt and that token (server/routes.go: Tokenize(prompt + response)).
Also /api/show's parameters (her sampling's defaults: top_k, top_p, ...) and Ollama's version.

    python3 tools/mind/ollama_tokens.py --turns eval_turns.json --out ollama_tokens.json

Output, compact: the token ids every turn starts with once ("prefix_ids"), then per turn the ids after them, the
response text, and the SHA-256 of the rendered prompt (the text itself is long and the same for every engine that
agrees). Standard library only.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import urllib.request

URL = "http://127.0.0.1:11434"


def post(path: str, body: dict) -> dict:
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=900) as resp:  # noqa: S310 (loopback)
        return json.loads(resp.read())


def get(path: str) -> dict:
    with urllib.request.urlopen(URL + path, timeout=60) as resp:  # noqa: S310 (loopback)
        return json.loads(resp.read())


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--turns", required=True)
    parser.add_argument("--model", default="gemma3:4b")
    parser.add_argument("--out", required=True)
    args = parser.parse_args(argv)
    data = json.load(open(args.turns, encoding="utf-8"))
    show = post("/api/show", {"model": args.model})
    rows = []
    for turn in data["turns"]:
        messages = data["prefix"] + turn["tail"]
        options = {"num_ctx": 4096, "temperature": 0, "num_predict": 1, "seed": 0}
        rendered = post("/api/chat", {"model": args.model, "messages": messages, "stream": False, "options": options,
                                      "_debug_render_only": True})["_debug_info"]["rendered_template"]
        gen = post("/api/generate", {"model": args.model, "prompt": rendered, "template": "{{ .Prompt }}", "stream": False,
                                     "options": options, "keep_alive": "30m"})
        rows.append({"call": turn["call"], "rendered_sha256": hashlib.sha256(rendered.encode()).hexdigest(),
                     "rendered_chars": len(rendered), "response": gen.get("response", ""), "context": gen["context"],
                     "prompt_eval_count": gen.get("prompt_eval_count")})
        print(f"call {turn['call']}: {len(rendered)} chars, {len(gen['context'])} ids, response {gen.get('response', '')!r}", flush=True)
    shared = 0
    first = rows[0]["context"] if rows else []
    while shared < len(first) and all(len(r["context"]) > shared and r["context"][shared] == first[shared] for r in rows):
        shared += 1
    for r in rows:
        r["ids_after_prefix"] = r.pop("context")[shared:]
    out = {"ollama": get("/api/version").get("version"), "model": args.model,
           "model_digest": next((m.get("digest") for m in get("/api/tags").get("models", []) if m.get("name") == args.model), None),
           "parameters": show.get("parameters"), "template": show.get("template"), "details": show.get("details"),
           "prefix_ids": first[:shared], "turns": rows}
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False)
        fh.write("\n")
    print(f"{len(rows)} turns, {shared} shared ids -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
