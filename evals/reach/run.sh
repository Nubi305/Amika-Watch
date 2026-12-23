#!/usr/bin/env bash
# reach's day through the readers the iPhone runs, on Linux: ReachDayTests writes runs/<name>.json.
#   evals/reach/run.sh [name]      (default: now)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$here/runs"
SWIFT="${SWIFT:-/opt/swift/usr/bin}"
cd "$here/../../AmikaCore"
REACH_OUT="$here/runs/${1:-now}.json" PATH="$SWIFT:$PATH" swift test --filter ReachDayTests 2>&1 | tail -3
