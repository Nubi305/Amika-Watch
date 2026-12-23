#!/usr/bin/env bash
# Runs the Python side, then replays it on the Swift ports. See README.md. Made-up text only.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
OUT=${PARITY_FUZZ_OUT:-/tmp/parity-fuzz}
PY=${PARITY_FUZZ_PYTHON:-$REPO/amika-watch-bridge/.venv/bin/python}
SEEDS=${PARITY_FUZZ_TURN_SEEDS:-"11 12 13"}
export PARITY_FUZZ_OUT=$OUT PARITY_FUZZ_REPO=$REPO

# A mirror of the AmikaCore package: the repo's Sources by link, only these tests.
PKG=$OUT/pkg
mkdir -p "$PKG/Sources" "$PKG/Tests/AmikaCoreTests/Fixtures" "$OUT/pytmp" "$OUT/swtmp"
ln -sfn "$REPO/AmikaCore/Sources/AmikaCore" "$PKG/Sources/AmikaCore"
touch "$PKG/Tests/AmikaCoreTests/Fixtures/x.txt"
cp "$HERE"/swift/*.swift "$PKG/Tests/AmikaCoreTests/"
cat > "$PKG/Package.swift" <<'EOF'
// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "AmikaCore",
    platforms: [.iOS("26.0"), .watchOS("26.0"), .macOS("15.0")],
    products: [.library(name: "AmikaCore", targets: ["AmikaCore"])],
    targets: [
        .target(name: "AmikaCore", resources: [.copy("Resources/given_names.txt"), .copy("Resources/topics.txt")]),  // as AmikaCore/Package.swift
        .testTarget(name: "AmikaCoreTests", dependencies: ["AmikaCore"], resources: [.copy("Fixtures")]),
    ]
)
EOF

echo "== Python side"
"$PY" "$HERE/rules/gen_vectors.py" "$OUT/vectors.json" 7 300
names=""
for seed in $SEEDS; do
    "$PY" "$HERE/rules/gen_turns.py" "$OUT/turns_$seed.json" "$seed" 1500
    names="${names:+$names,}turns_$seed.json"
done
(cd "$HERE/memory" && TZ=UTC "$PY" gen.py "$OUT/cases.json")

echo "== Swift side (each test fails while the two sides differ; the counts are what to read)"
cd "$PKG"
swift build --build-tests 2>&1 | tail -2
swift test --skip-build --filter ZZParityReviewTests 2>&1 | grep -E "vectors differ|agree|recorded an issue|Fatal error|crashed|unexpected signal" | cut -c1-400 || true
PARITY_TURNS=$names swift test --skip-build --filter ZZParityTurnsTests 2>&1 | grep -E "mismatches in|passed after|Fatal error|crashed|unexpected signal" | cut -c1-300 || true
swift test --skip-build --filter MemReviewDiffTests 2>&1 | grep -E "MEMREVIEW|error:|Executed|Fatal error|crashed|unexpected signal" | cut -c1-600 || true
echo "== Reports: $OUT/report.txt (rules), $OUT/turns_report.txt (whole turns), $OUT/diff-report.txt (memory), $OUT/unicode-report.txt (memory: Unicode version only, accepted)"
(cd "$OUT" && "$PY" "$HERE/rules/classify.py" | tail -5) || true
