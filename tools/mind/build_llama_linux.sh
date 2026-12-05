#!/usr/bin/env bash
# llama.cpp for MindLlama's Linux build (docs/briefs/phone-mind.md): the pinned source, CPU only, shared libraries,
# into AmikaCore/MindLlama/.llama/{include,lib}. The XCFramework on the phone is the same build number.
#
#   tools/mind/build_llama_linux.sh            (about 3 minutes on 4 cores)
set -euo pipefail
TAG=b13004
COMMIT=a105b192467c08611c1a00aec4f322bb947275ee
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/AmikaCore/MindLlama/.llama"
SRC="$OUT/src"
if [ -f "$OUT/lib/libllama.so" ] && [ "$(cat "$OUT/COMMIT" 2>/dev/null)" = "$COMMIT" ]; then
  echo "llama.cpp $TAG already built in $OUT"
  exit 0
fi
rm -rf "$OUT"
mkdir -p "$OUT/include" "$OUT/lib"
git clone -q --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp "$SRC"
[ "$(git -C "$SRC" rev-parse HEAD)" = "$COMMIT" ] || { echo "tag $TAG is not commit $COMMIT"; exit 1; }
cmake -S "$SRC" -B "$SRC/build" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DGGML_NATIVE=OFF \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_SERVER=OFF -DLLAMA_BUILD_TOOLS=OFF -DLLAMA_CURL=OFF >/dev/null
cmake --build "$SRC/build" -j"$(nproc)" --target llama >/dev/null
cp "$SRC"/include/llama.h "$SRC"/ggml/include/*.h "$OUT/include/"
cp -a "$SRC"/build/bin/lib*.so* "$OUT/lib/"
echo "$COMMIT" > "$OUT/COMMIT"
rm -rf "$SRC"
echo "llama.cpp $TAG ($COMMIT) in $OUT"
