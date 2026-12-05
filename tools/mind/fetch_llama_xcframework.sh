#!/usr/bin/env bash
# llama.cpp's XCFramework for her mind (docs/briefs/phone-mind.md, the lead's D-271), at
# AmikaCore/MindLlama/Vendor/llama.xcframework (git-ignored; MindLlama's binary target `llama` points at it).
# - ios-arm64 and macOS: the official b13004 release zip's own bytes, pinned by SHA-256. What ships to the phone.
# - ios-arm64_x86_64-simulator: built here from the same pinned commit with llama.cpp's build-xcframework.sh. The
#   release has no simulator slice (F-phone-06); this one is for the simulator only and never ships.
# The three are put together with `xcodebuild -create-xcframework`. macOS only (Xcode, cmake).
#
#   tools/mind/fetch_llama_xcframework.sh              # all three slices
#   tools/mind/fetch_llama_xcframework.sh --official   # the release's two slices only (no build; MindBench on a Mac)
#
# Does nothing when the framework there already carries this script's pin (.amika-pin). CI caches the folder,
# keyed by this file's hash.
set -euo pipefail

TAG=b13004
COMMIT=a105b192467c08611c1a00aec4f322bb947275ee
ZIP_URL="https://github.com/ggml-org/llama.cpp/releases/download/${TAG}/llama-${TAG}-xcframework.zip"
ZIP_SHA256=cac206964a11eb406a6e9d92a251d70758c54192bcf18ab515be17b3a225749a

MODE=full
[[ "${1:-}" == "--official" ]] && MODE=official

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VENDOR="$ROOT/AmikaCore/MindLlama/Vendor"
OUT="$VENDOR/llama.xcframework"
PIN="llama.cpp ${TAG} ${COMMIT} zip ${ZIP_SHA256} slices ${MODE}"

if [[ -f "$OUT/.amika-pin" ]] && [[ "$(cat "$OUT/.amika-pin")" == "$PIN" ]]; then
    echo "llama.xcframework is there: $PIN"
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
started=$(date +%s)

echo "== the release zip ($TAG)"
curl -fsSL --retry 5 -o "$WORK/official.zip" "$ZIP_URL"
echo "$ZIP_SHA256  $WORK/official.zip" | shasum -a 256 -c -
mkdir "$WORK/official"
(cd "$WORK/official" && unzip -q ../official.zip)
OFFICIAL="$(find "$WORK/official" -maxdepth 3 -type d -name llama.xcframework | head -1)"
[[ -n "$OFFICIAL" ]] || { echo "no llama.xcframework in the zip" >&2; exit 1; }
IOS_FW="$(find "$OFFICIAL" -maxdepth 2 -type d -path '*ios-arm64/llama.framework')"
MAC_FW="$(find "$OFFICIAL" -maxdepth 2 -type d -path '*macos-*/llama.framework')"
[[ -d "$IOS_FW" && -d "$MAC_FW" ]] || { echo "the zip lacks ios-arm64 or macOS: $(ls "$OFFICIAL")" >&2; exit 1; }
ARGS=(-framework "$IOS_FW" -framework "$MAC_FW")

if [[ "$MODE" == full ]]; then
    echo "== the simulator slice from $COMMIT"
    git clone -q --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp "$WORK/llama.cpp"
    test "$(git -C "$WORK/llama.cpp" rev-parse HEAD)" = "$COMMIT"
    # build-xcframework.sh builds the slices it is named, then makes its own xcframework of them: only the
    # simulator framework it leaves in build-ios-sim is used.
    (cd "$WORK/llama.cpp" && ./build-xcframework.sh ios-sim > "$WORK/build.log" 2>&1) || { tail -60 "$WORK/build.log"; exit 1; }
    SIM_FW="$WORK/llama.cpp/build-ios-sim/framework/llama.framework"
    [[ -d "$SIM_FW" ]] || { echo "no simulator framework at $SIM_FW" >&2; ls "$WORK/llama.cpp/build-ios-sim" >&2; exit 1; }
    ARGS+=(-framework "$SIM_FW")
fi

rm -rf "$OUT"
mkdir -p "$VENDOR"
xcrun xcodebuild -create-xcframework "${ARGS[@]}" -output "$OUT"
echo "$PIN" > "$OUT/.amika-pin"
echo "== $OUT ($(du -sh "$OUT" | cut -f1)) in $(( $(date +%s) - started )) s"
ls "$OUT"
