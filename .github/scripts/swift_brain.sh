#!/usr/bin/env bash
# The Swift brain for a character.yml job (docs/briefs/phone-eval.md). Her mind, by $GGUF:
#   GGUF=https://...gguf@sha256:HEX   the phone's own engine: MindLlamaEngine (llama.cpp b13004, CPU) through
#                                     MindGovernor, her persona's prefix saved and restored as on the phone, in
#                                     PhoneEval's amika-phone-turn-mind. The file is checked against its SHA-256 first.
#   GGUF=ollama                       wiring only: amika-phone-turn with Ollama's own model ($HER_MODEL) through its
#                                     OpenAI endpoint; not the phone's engine, and its report says so.
# Builds in the swift:6.2-noble image (the Swift stdlib linked in, so it runs on the ubuntu-24.04 runner), then writes
# BRAIN_EXE (the brain's command line) and BRAIN_ARGS for the run step to $GITHUB_ENV. Free models only (R-001).
set -euo pipefail
: "${GGUF:?GGUF is empty: give the swift brain a GGUF (URL@sha256:HEX) or ollama}"
: "${RUNNER_TEMP:?}" "${GITHUB_ENV:?}"
NUM_CTX="${NUM_CTX:-4096}"
MIND_REUSE="${MIND_REUSE:-0}"  # 1: MindLlamaConfig.reuseAcrossTurns on (character.yml's swift-reuse brain); the app's default is 0
[[ "$MIND_REUSE" =~ ^[01]$ ]] || { echo "MIND_REUSE must be 0 or 1"; exit 1; }
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
swift_build() {  # dir product: a release build in the Swift image, the tree mounted at its own path (the llama.cpp libraries' path)
  docker run --rm -v "$ROOT:$ROOT" -w "$1" swift:6.2-noble \
    swift build -c release --product "$2" --static-swift-stdlib > "$RUNNER_TEMP/swift-build.log" 2>&1 \
    || { tail -40 "$RUNNER_TEMP/swift-build.log"; exit 1; }
  sudo chown -R "$(id -u):$(id -g)" "$1/.build"
}

if [ "$GGUF" = "ollama" ]; then
  [ "$MIND_REUSE" = 0 ] || { echo "reuse across turns is the phone engine's: not with GGUF=ollama"; exit 1; }
  echo "== amika-phone-turn (wiring: Ollama's model, not the phone's engine)"
  swift_build "$ROOT/AmikaCore" amika-phone-turn
  exe="$ROOT/AmikaCore/.build/release/amika-phone-turn"
  # the whole answer read, then its first line shown (a pipe to head closes under the brain's next line: run 47503796982)
  out=$(printf '{"id":1,"op":"hello"}\n{"id":2,"op":"bye"}\n' | "$exe")
  echo "${out%%$'\n'*}"
  echo "BRAIN_EXE=$exe" >> "$GITHUB_ENV"
  echo "BRAIN_ARGS=--mind-url http://127.0.0.1:11434" >> "$GITHUB_ENV"
  exit 0
fi

# What CI scores is what the lead ships: the engine comes from this checkout (phone-mind merged into the lead), never
# fetched from another branch.
for need in AmikaCore/MindLlama/Package.swift AmikaCore/PhoneEval/Package.swift tools/mind/build_llama_linux.sh; do
  [ -f "$ROOT/$need" ] || { echo "no $need on this branch: the phone's engine is not merged here yet (use GGUF=ollama for wiring)"; exit 1; }
done
[[ "$GGUF" =~ ^(https://[A-Za-z0-9._/%+-]+\.gguf)@sha256:([0-9a-f]{64})$ ]] || { echo "GGUF must be https://...gguf@sha256:<64 hex>"; exit 1; }
url="${BASH_REMATCH[1]}"; sha="${BASH_REMATCH[2]}"
file="$RUNNER_TEMP/her.gguf"
echo "== her GGUF: $url"
curl -fsSL --retry 3 -o "$file" "$url"
echo "$sha  $file" | sha256sum -c -
ls -l "$file"

echo "== llama.cpp for MindLlama (tools/mind/build_llama_linux.sh)"
bash "$ROOT/tools/mind/build_llama_linux.sh"
lib="$ROOT/AmikaCore/MindLlama/.llama/lib"

echo "== amika-phone-turn-mind (PhoneEval)"
swift_build "$ROOT/AmikaCore/PhoneEval" amika-phone-turn-mind
exe="$ROOT/AmikaCore/PhoneEval/.build/release/amika-phone-turn-mind"
mkdir -p "$RUNNER_TEMP/mind-state"
cmd="$exe --gguf $file --sha $sha --state $RUNNER_TEMP/mind-state --threads $(nproc) --ctx $NUM_CTX --reuse $MIND_REUSE"
# the whole answer read, then its first line shown (a pipe to head closes under the brain's next line: run 47503796982)
out=$(printf '{"id":1,"op":"hello"}\n{"id":2,"op":"bye"}\n' | LD_LIBRARY_PATH="$lib" $cmd)
echo "${out%%$'\n'*}"
# llama.cpp's libraries name each other by a build path that is gone; the brain finds them here
echo "LD_LIBRARY_PATH=$lib" >> "$GITHUB_ENV"
echo "BRAIN_EXE=$cmd" >> "$GITHUB_ENV"
echo "BRAIN_ARGS=" >> "$GITHUB_ENV"
