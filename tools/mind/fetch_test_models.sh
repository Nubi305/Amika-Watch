#!/usr/bin/env bash
# The test models for MindLlamaTests, each pinned by SHA-256, into AmikaCore/MindLlama/.models (docs/briefs/phone-mind.md):
# - stories260K.gguf (1.2 MB, ggml-org/models, MIT): a tiny public llama model, for the engine's mechanics;
# - gemma3-vocab.gguf (6.5 MB): her model's tokenizer and chat template with no weights, cut from the first bytes of
#   the pinned gemma-3-4b-it Q4_K_M GGUF by tools/mind/make_vocab_gguf.py (an HTTP Range request, not 2.5 GB);
# - with `full`: gemma-3-4b-it-Q4_K_M.gguf itself (2.49 GB), for greedy parity and the speed proxy.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/AmikaCore/MindLlama/.models"
mkdir -p "$OUT"
TINY_URL=https://huggingface.co/ggml-org/models/resolve/499bc8821c6b12b4e53c5bffcb21ec206f212d81/tinyllamas/stories260K.gguf
TINY_SHA=270cba1bd5109f42d03350f60406024560464db173c0e387d91f0426d3bd256d
GEMMA_URL=https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf
GEMMA_SHA=882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863
VOCAB_SHA=309d324ff840bed1ac75aebd76c2db00ac0fc9cb4944eee7a6f4bc68c3d67a5a

have() { [ -f "$1" ] && [ "$(sha256sum "$1" | cut -d' ' -f1)" = "$2" ]; }
get() {  # url sha file
  if have "$3" "$2"; then return; fi
  curl -fsSL --retry 5 -C - -o "$3.part" "$1"
  [ "$(sha256sum "$3.part" | cut -d' ' -f1)" = "$2" ] || { echo "SHA-256 of $3 is not $2"; rm -f "$3.part"; exit 1; }
  mv "$3.part" "$3"
}
get "$TINY_URL" "$TINY_SHA" "$OUT/stories260K.gguf"
if ! have "$OUT/gemma3-vocab.gguf" "$VOCAB_SHA"; then
  if have "$OUT/gemma-3-4b-it-Q4_K_M.gguf" "$GEMMA_SHA"; then
    python3 "$ROOT/tools/mind/make_vocab_gguf.py" --file "$OUT/gemma-3-4b-it-Q4_K_M.gguf" --out "$OUT/gemma3-vocab.gguf" --sha256 "$VOCAB_SHA"
  else
    python3 "$ROOT/tools/mind/make_vocab_gguf.py" --url "$GEMMA_URL" --out "$OUT/gemma3-vocab.gguf" --sha256 "$VOCAB_SHA"
  fi
fi
if [ "${1:-}" = "full" ]; then
  get "$GEMMA_URL" "$GEMMA_SHA" "$OUT/gemma-3-4b-it-Q4_K_M.gguf"
fi
ls -la "$OUT"
