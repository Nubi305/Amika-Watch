#!/usr/bin/env bash
# The Swift brain for a character.yml job (docs/briefs/phone-eval.md): builds amika-phone-turn (AmikaCore, in the
# swift:6.2-noble image, the Swift stdlib linked in, so it runs on the ubuntu-24.04 runner), and starts her mind:
#   GGUF=ollama                       Ollama's own model ($HER_MODEL) through its OpenAI endpoint (no llama-server)
#   GGUF=https://...gguf@sha256:HEX   llama-server (llama.cpp $LLAMA_CPP_REF: its prebuilt release, or built here) on that file, checked first
# Then writes BRAIN_ARGS for the run step to $GITHUB_ENV. Free models only (R-001): public files, no key.
set -euo pipefail
: "${GGUF:?GGUF is empty: give the swift brain a GGUF (URL@sha256:HEX) or ollama}"
: "${RUNNER_TEMP:?}" "${GITHUB_ENV:?}"
NUM_CTX="${NUM_CTX:-4096}"
LLAMA_CPP_REF="${LLAMA_CPP_REF:-b13004}"   # phone-mind's pin (commit a105b192)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

echo "== amika-phone-turn"
docker run --rm -v "$ROOT/AmikaCore:/src" -w /src swift:6.2-noble \
  swift build -c release --product amika-phone-turn --static-swift-stdlib > "$RUNNER_TEMP/swift-build.log" 2>&1 \
  || { tail -40 "$RUNNER_TEMP/swift-build.log"; exit 1; }
exe="$ROOT/AmikaCore/.build/release/amika-phone-turn"
sudo chown -R "$(id -u):$(id -g)" "$ROOT/AmikaCore/.build"
printf '{"id":1,"op":"hello"}\n{"id":2,"op":"bye"}\n' | "$exe" | head -1

if [ "$GGUF" = "ollama" ]; then
  echo "BRAIN_ARGS=--brain-exe $exe --mind-url http://127.0.0.1:11434" >> "$GITHUB_ENV"
  exit 0
fi

[[ "$GGUF" =~ ^(https://[A-Za-z0-9._/%+-]+\.gguf)@sha256:([0-9a-f]{64})$ ]] || { echo "GGUF must be https://...gguf@sha256:<64 hex>"; exit 1; }
url="${BASH_REMATCH[1]}"; sha="${BASH_REMATCH[2]}"
file="$RUNNER_TEMP/her.gguf"
echo "== her GGUF: $url"
curl -fsSL --retry 3 -o "$file" "$url"
echo "$sha  $file" | sha256sum -c -
ls -l "$file"

echo "== llama-server (llama.cpp $LLAMA_CPP_REF)"
if [ -f "$ROOT/amika-brain/tools/llama_release.py" ]; then
  # phone-bakeoff's fetch of llama.cpp's own prebuilt Linux release at the pinned tag
  python3 "$ROOT/amika-brain/tools/llama_release.py" --tag "$LLAMA_CPP_REF" --platform ubuntu-x64 --dir "$RUNNER_TEMP/llama" \
    > "$RUNNER_TEMP/llama.env"
  cat "$RUNNER_TEMP/llama.env"
  set -a; . "$RUNNER_TEMP/llama.env"; set +a
  server="$LLAMA_SERVER"
else
  git clone -q --depth 1 --branch "$LLAMA_CPP_REF" https://github.com/ggml-org/llama.cpp "$RUNNER_TEMP/llama.cpp"
  git -C "$RUNNER_TEMP/llama.cpp" log -1 --format='llama.cpp commit %H %cs'
  cmake -S "$RUNNER_TEMP/llama.cpp" -B "$RUNNER_TEMP/llama.cpp/build" -DCMAKE_BUILD_TYPE=Release -DLLAMA_CURL=OFF \
    -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF > "$RUNNER_TEMP/llama-cmake.log" 2>&1 || { tail -30 "$RUNNER_TEMP/llama-cmake.log"; exit 1; }
  cmake --build "$RUNNER_TEMP/llama.cpp/build" --target llama-server -j "$(nproc)" > "$RUNNER_TEMP/llama-build.log" 2>&1 \
    || { tail -30 "$RUNNER_TEMP/llama-build.log"; exit 1; }
  server="$RUNNER_TEMP/llama.cpp/build/bin/llama-server"
fi
"$server" --version 2>&1 | head -2 || true
# One slot (one turn at a time, as on the phone), her context, every core; the prompt cache keeps her persona read.
("$server" -m "$file" -c "$NUM_CTX" --parallel 1 -t "$(nproc)" --host 127.0.0.1 --port 8080 > "$RUNNER_TEMP/llama-server.log" 2>&1 &)
for i in $(seq 1 120); do curl -fsS http://127.0.0.1:8080/health > /dev/null 2>&1 && break || sleep 2; done
curl -fsS http://127.0.0.1:8080/health || { tail -40 "$RUNNER_TEMP/llama-server.log"; exit 1; }
echo
grep -m3 -i -E "model type|n_ctx|system_info" "$RUNNER_TEMP/llama-server.log" || true
echo "BRAIN_ARGS=--brain-exe $exe --mind-url http://127.0.0.1:8080" >> "$GITHUB_ENV"
