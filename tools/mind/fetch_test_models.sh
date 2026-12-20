#!/usr/bin/env bash
# The test models for MindLlamaTests, each pinned by SHA-256, into AmikaCore/MindLlama/.models (docs/briefs/phone-mind.md):
# - stories260K.gguf (1.2 MB, ggml-org/models, MIT): a tiny public llama model, for the engine's mechanics;
# - gemma3-vocab.gguf (6.5 MB): her model's tokenizer and chat template with no weights, cut from the first bytes of
#   the pinned gemma-3-4b-it Q4_K_M GGUF by tools/mind/make_vocab_gguf.py (an HTTP Range request, not 2.5 GB);
# - gemma4-vocab.gguf (15.8 MB) and qwen35-vocab.gguf (10.9 MB): the same cut of the candidates' pinned GGUFs
#   (gemma-4-E2B-it Q4_0, Qwen3.5-4B Q4_K_M; docs/briefs/mind-next.md), for their templates and end tokens;
# - with `full`: gemma-3-4b-it-Q4_K_M.gguf itself (2.49 GB), for greedy parity and the speed proxy, and its vision
#   projector mmproj-model-f16.gguf (851 MB, the same repository and revision), for her eyes (MindLook).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/AmikaCore/MindLlama/.models"
mkdir -p "$OUT"
TINY_URL=https://huggingface.co/ggml-org/models/resolve/499bc8821c6b12b4e53c5bffcb21ec206f212d81/tinyllamas/stories260K.gguf
TINY_SHA=270cba1bd5109f42d03350f60406024560464db173c0e387d91f0426d3bd256d
GEMMA_URL=https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf
GEMMA_SHA=882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863
VOCAB_SHA=309d324ff840bed1ac75aebd76c2db00ac0fc9cb4944eee7a6f4bc68c3d67a5a
GEMMA4_URL=https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/2a8538c2e2d4687953a86c422c7c623cfd022880/gemma-4-E2B-it-Q4_0.gguf
GEMMA4_VOCAB_SHA=76a4a13b1fac1127be4ee1d987a7a10368b5d0c63e766b339e31cb443a4f1e1b
MMPROJ_URL=https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/mmproj-model-f16.gguf
MMPROJ_SHA=8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb
QWEN35_URL=https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/e87f176479d0855a907a41277aca2f8ee7a09523/Qwen3.5-4B-Q4_K_M.gguf
QWEN35_VOCAB_SHA=d7ea0f1f7e7f14c43d35e8146ac10895cb014235f75a5100225fda029ab67c39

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
have "$OUT/gemma4-vocab.gguf" "$GEMMA4_VOCAB_SHA" \
  || python3 "$ROOT/tools/mind/make_vocab_gguf.py" --url "$GEMMA4_URL" --out "$OUT/gemma4-vocab.gguf" --sha256 "$GEMMA4_VOCAB_SHA"
have "$OUT/qwen35-vocab.gguf" "$QWEN35_VOCAB_SHA" \
  || python3 "$ROOT/tools/mind/make_vocab_gguf.py" --url "$QWEN35_URL" --out "$OUT/qwen35-vocab.gguf" --sha256 "$QWEN35_VOCAB_SHA"
if [ "${1:-}" = "full" ]; then
  get "$GEMMA_URL" "$GEMMA_SHA" "$OUT/gemma-3-4b-it-Q4_K_M.gguf"
  get "$MMPROJ_URL" "$MMPROJ_SHA" "$OUT/mmproj-model-f16.gguf"
fi
ls -la "$OUT"
