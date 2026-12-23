#!/usr/bin/env bash
# review-71 step 2: the reach blind set through the builder's own harness at one sha, then this set's judge.
#   evals/blind71/reach/run_at.sh <sha> [out dir]
# The sha is extracted with git archive into the scratch folder (its branch is never checked out), to_day.py puts the
# 140 lines in that copy's evals/reach/day.jsonl, its ReachDayTests/writesTheRunsWhenAsked writes the runs, and
# score71.py judges them. Everything written goes to the scratch folder (or [out dir]); nothing into the repo.
# The first build of a sha takes several minutes; a second run of the same sha reuses its build.
set -euo pipefail
sha="${1:?usage: run_at.sh <sha> [out dir]}"
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../.." && pwd)"
scratch="${REVIEW71_SCRATCH:-/tmp/claude-0/s/929755578435/scratchpad}"
SWIFT="${SWIFT:-/opt/swift/usr/bin}"
full="$(git -C "$repo" rev-parse --verify "$sha^{commit}")"
short="$(git -C "$repo" rev-parse --short=7 "$full")"
work="$scratch/reach-$short"
out="${2:-$work/out}"
mkdir -p "$work" "$out"
if [ ! -f "$work/.extracted-$full" ]; then
  git -C "$repo" archive "$full" | tar -x -C "$work"
  touch "$work/.extracted-$full"
fi
python3 "$here/to_day.py" "$work/evals/reach/day.jsonl"
rm -f "$out/run.json"
start=$(date +%s)
( cd "$work/AmikaCore" && REACH_OUT="$out/run.json" PATH="$SWIFT:$PATH" swift test --filter ReachDayTests/writesTheRunsWhenAsked ) > "$out/swift.log" 2>&1 \
  || { echo "swift test failed: $out/swift.log"; tail -20 "$out/swift.log"; exit 1; }
[ -s "$out/run.json" ] || { echo "the harness wrote no run: $out/swift.log"; tail -20 "$out/swift.log"; exit 1; }
echo "harness: $(( $(date +%s) - start )) s at $short"
python3 "$here/score71.py" "$out/run.json" --out "$out" --name "$short"
