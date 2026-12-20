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
# The libraries find each other next to themselves ($ORIGIN), not in the deleted build folder (phone-eval's finding).
# mtmd: llama.cpp's multimodal library (her eyes, docs/briefs/phone-look.md), the same library the XCFramework carries.
STAMP="$COMMIT rpath-origin mtmd"
if [ -f "$OUT/lib/libllama.so" ] && [ "$(cat "$OUT/COMMIT" 2>/dev/null)" = "$STAMP" ]; then
  echo "llama.cpp $TAG already built in $OUT"
  exit 0
fi
rm -rf "$OUT"
mkdir -p "$OUT/include" "$OUT/lib"
git clone -q --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp "$SRC"
[ "$(git -C "$SRC" rev-parse HEAD)" = "$COMMIT" ] || { echo "tag $TAG is not commit $COMMIT"; exit 1; }
# One compiler family for C and C++: in the swift image `cc` is gcc while ggml picks clang's warning flags (mind.yml
# run 47503477788: "cc: error: unrecognized command-line option '-Wunreachable-code-break'").
if command -v clang > /dev/null && command -v clang++ > /dev/null; then
  COMPILERS=(-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++)
else
  COMPILERS=(-DCMAKE_C_COMPILER=gcc -DCMAKE_CXX_COMPILER=g++)
fi
cmake -S "$SRC" -B "$SRC/build" "${COMPILERS[@]}" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DGGML_NATIVE=OFF \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_SERVER=OFF -DLLAMA_BUILD_TOOLS=OFF -DLLAMA_CURL=OFF \
  -DLLAMA_BUILD_MTMD=ON -DMTMD_VIDEO=OFF \
  -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON -DCMAKE_INSTALL_RPATH='$ORIGIN' >/dev/null
cmake --build "$SRC/build" -j"$(nproc)" --target llama mtmd >/dev/null
cp "$SRC"/include/llama.h "$SRC"/ggml/include/*.h "$SRC"/tools/mtmd/mtmd.h "$SRC"/tools/mtmd/mtmd-helper.h "$OUT/include/"
cp -a "$SRC"/build/bin/lib*.so* "$OUT/lib/"
for so in "$OUT"/lib/libllama.so "$OUT"/lib/libggml.so "$OUT"/lib/libmtmd.so; do
  readelf -d "$so" | grep -qE 'R(UN)?PATH.*\[\$ORIGIN\]' || { echo "$so: runpath is not \$ORIGIN"; readelf -d "$so" | grep -i path; exit 1; }
done
echo "$STAMP" > "$OUT/COMMIT"
rm -rf "$SRC"
echo "llama.cpp $TAG ($COMMIT) in $OUT"
