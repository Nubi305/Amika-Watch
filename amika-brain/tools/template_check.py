"""Does the eval read the same prompt as the phone? (docs/briefs/phone-bakeoff.md; phone-mind needs the answer.)

    python tools/template_check.py --ollama http://127.0.0.1:11434 --model NAME --llama http://127.0.0.1:8091 \
        --json out.json [--summary FILE]

The character measure runs her model through Ollama, which renders her messages with its own Go template (the one
gguf_model.py copied from a library model, or the one Ollama picked). The phone runs the same GGUF file in llama.cpp,
which renders them with the file's own Jinja chat template. Her real messages (persona, examples, a conversation, his
newest words; made up) go three ways, greedy, 24 tokens, the model unloaded before each so no cache is reused:

1. Ollama /api/chat: Ollama's template;
2. Ollama /api/generate raw, with the prompt llama-server's /apply-template rendered: the file's template, Ollama's engine;
3. llama-server /completion with that same prompt: the file's template, llama.cpp's engine.

1 = 2 (reply and prompt tokens) means the two templates give the same prompt; 2 = 3 means the two engines agree on it.
Where 1 ≠ 2, the phone must render Ollama's template (or the eval the file's) for the eval to score what the phone runs.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Callable, Optional

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from phone_speed import her_messages, post  # noqa: E402

GREEDY = {"temperature": 0, "top_k": 1, "seed": 1, "num_predict": 24, "num_ctx": 8192}
BOS = ("<bos>", "<|begin_of_text|>")


def unload(ollama: str, model: str, send: Callable[..., dict] = post) -> None:
    send(ollama, "/api/generate", {"model": model, "keep_alive": 0})


def check(ollama: str, model: str, llama: str, messages: list[dict], send: Callable[..., dict] = post) -> dict[str, Any]:
    rendered = send(llama, "/apply-template", {"messages": messages})["prompt"]
    tokens = send(llama, "/tokenize", {"content": rendered, "add_special": False, "parse_special": True})["tokens"]
    raw = next((rendered[len(b):] for b in BOS if rendered.startswith(b)), rendered)  # Ollama adds the BOS itself
    unload(ollama, model, send)
    chat = send(ollama, "/api/chat", {"model": model, "messages": messages, "stream": False, "options": GREEDY, "think": False}
                if _thinks(ollama, model, send) else {"model": model, "messages": messages, "stream": False, "options": GREEDY})
    unload(ollama, model, send)
    gen = send(ollama, "/api/generate", {"model": model, "prompt": raw, "raw": True, "stream": False, "options": GREEDY})
    unload(ollama, model, send)
    llama_reply = send(llama, "/completion", {"prompt": rendered, "n_predict": GREEDY["num_predict"], "temperature": 0,
                                              "top_k": 1, "cache_prompt": False})
    out = {"model": model, "file_template_tokens": len(tokens),
           "ollama_chat_tokens": chat.get("prompt_eval_count"), "ollama_raw_tokens": gen.get("prompt_eval_count"),
           "ollama_chat_reply": (chat.get("message") or {}).get("content", ""), "ollama_raw_reply": gen.get("response", ""),
           "llama_reply": llama_reply.get("content", ""), "file_template_head": rendered[:400]}
    out["same_prompt"] = (out["ollama_chat_reply"] == out["ollama_raw_reply"]
                          and out["ollama_chat_tokens"] == out["ollama_raw_tokens"])
    out["same_engine_reply"] = out["ollama_raw_reply"].strip() == out["llama_reply"].strip()
    return out


def _thinks(ollama: str, model: str, send: Callable[..., dict]) -> bool:
    try:
        return "thinking" in (send(ollama, "/api/show", {"model": model}).get("capabilities") or [])
    except OSError:
        return False


def row(result: dict[str, Any]) -> str:
    return (f"| {result['model']} | {result['file_template_tokens']} | {result['ollama_chat_tokens']} | {result['ollama_raw_tokens']} "
            f"| {'yes' if result['same_prompt'] else 'NO'} | {'yes' if result['same_engine_reply'] else 'no'} |")


HEADER = ("| model | prompt tokens, file template (llama.cpp) | Ollama chat | Ollama raw (file template) | same prompt | "
          "same greedy reply, llama.cpp vs Ollama |\n|---|---|---|---|---|---|")


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--ollama", required=True)
    parser.add_argument("--model", required=True)
    parser.add_argument("--llama", required=True)
    parser.add_argument("--json", required=True)
    parser.add_argument("--summary")
    args = parser.parse_args(argv)
    result = check(args.ollama, args.model, args.llama, her_messages(rounds=1))
    Path(args.json).write_text(json.dumps(result, indent=1))
    text = HEADER + "\n" + row(result) + "\n"
    print(text)
    print(json.dumps({k: result[k] for k in ("ollama_chat_reply", "ollama_raw_reply", "llama_reply")}, ensure_ascii=False))
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as out:
            out.write(text + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
