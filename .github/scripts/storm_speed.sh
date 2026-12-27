#!/usr/bin/env bash
# crash-storm: this Mac's own speed, `before` its first case and `after` its last (storm_machine.py): the same fixed
# prompt and reply on the stand-in mind, in the llama.cpp the app pins, with the app stopped. Adds to build/machine.log.
#   storm_speed.sh before|after   (env: SIM, BUNDLE, RUNNER_TEMP, GH_TOKEN; the mind at $RUNNER_TEMP/mind/small.gguf)
set -uo pipefail
mkdir -p build
[ "$1" = after ] && .github/scripts/storm_clear.sh
xcrun simctl terminate "${SIM:-booted}" "${BUNDLE:-}" 2>/dev/null || true
if [ ! -s "$RUNNER_TEMP/llama.env" ]; then
  TAG=$(sed -n 's/^TAG=//p' tools/mind/fetch_llama_xcframework.sh)
  python3 amika-brain/tools/llama_release.py --tag "$TAG" --platform macos-arm64 --dir "$RUNNER_TEMP/llama" > "$RUNNER_TEMP/llama.env" \
    || { rm -f "$RUNNER_TEMP/llama.env"; echo "STORM-NOT-MEASURED machine: llama-bench could not be fetched" | tee -a build/machine.log; exit 0; }
fi
set -a; . "$RUNNER_TEMP/llama.env"; set +a
python3 .github/scripts/storm_machine.py --bench "${LLAMA_BENCH:-}" --model "$RUNNER_TEMP/mind/small.gguf" --when "$1" | tee -a build/machine.log
