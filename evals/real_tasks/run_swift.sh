#!/usr/bin/env bash
# The real-task bench's Swift port: RealTaskBenchTests writes out/swift.json (the app's route, the Mac paired and away).
#   evals/real_tasks/run_swift.sh [cases_dev.jsonl[,cases_heldout.jsonl]]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/out"
SWIFT="${SWIFT:-/opt/swift/usr/bin}"
cd "$here/../../AmikaCore"
REAL_TASKS_OUT="$here/out/swift.json" REAL_TASKS_SETS="${1:-cases_dev.jsonl}" PATH="$SWIFT:$PATH" \
  swift test --filter RealTaskBenchTests 2>&1 | tail -3
