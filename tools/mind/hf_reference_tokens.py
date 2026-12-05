"""gemma-3's reference tokenization of her 50 recorded prompts, for MindLlama's token test (the lead's bar).

Input: MindBench tokens' output (each turn's rendered prompt). Output: Fixtures/hf_reference_tokens.json, each
turn's id count and SHA-256 of its ids as little-endian int32. The tokenizer is Hugging Face `tokenizers` on an
ungated copy of gemma-3's tokenizer.json, pinned by revision and SHA-256:

    pip install tokenizers
    curl -L -o tokenizer.json https://huggingface.co/unsloth/gemma-3-4b-it/resolve/<REVISION>/tokenizer.json
    MindBench tokens --turns Fixtures/eval_turns.json --vocab gemma3-vocab.gguf --out ours.json
    python3 tools/mind/hf_reference_tokens.py tokenizer.json ours.json Fixtures/hf_reference_tokens.json
"""
from __future__ import annotations

import hashlib
import json
import struct
import sys

REVISION = "bf46152c47f5dd20b896357cb51abc4c03b8ee8c"
SHA256 = "4667f2089529e8e7657cfb6d1c19910ae71ff5f28aa7ab2ff2763330affad795"


def ids_sha256(ids: list[int]) -> str:
    return hashlib.sha256(struct.pack(f"<{len(ids)}i", *ids)).hexdigest()


def main(tokenizer_json: str, ours: str, out: str) -> None:
    import tokenizers
    from tokenizers import Tokenizer

    with open(tokenizer_json, "rb") as f:
        got = hashlib.sha256(f.read()).hexdigest()
    if got != SHA256:
        raise SystemExit(f"tokenizer.json is {got}, not the pinned {SHA256}")
    tokenizer = Tokenizer.from_file(tokenizer_json)
    rows = []
    for turn in json.load(open(ours, encoding="utf-8"))["turns"]:
        ids = tokenizer.encode(turn["rendered"], add_special_tokens=True).ids
        rows.append({"call": turn["call"], "count": len(ids), "ids_sha256": ids_sha256(ids)})
    source = (f"Hugging Face tokenizers {tokenizers.__version__}, unsloth/gemma-3-4b-it tokenizer.json at revision "
              f"{REVISION} (sha256 {SHA256}), encode(rendered, add_special_tokens=True); ids_sha256 is SHA-256 of the "
              "ids as little-endian int32")
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"source": source, "turns": rows}, f, indent=1)


if __name__ == "__main__":
    main(*sys.argv[1:4])
