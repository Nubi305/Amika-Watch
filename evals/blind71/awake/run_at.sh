#!/usr/bin/env bash
# review-71, step 3: runs the reviewer's 20 days and awake-2's own 200-day tests at one sha of the builder's work.
#   evals/blind71/awake/run_at.sh <sha> [scratch-root]
# The sha is extracted with `git archive` into a scratch folder: the builder's branch is never checked out or changed.
# Everything it writes (the build, results, the table) stays in that scratch folder; nothing is written to this repo.
# Re-running on the same sha keeps the folder (and its build) and only refreshes the adapter.
set -euo pipefail
sha="${1:?usage: run_at.sh <sha> [scratch-root]}"
root="${2:-${BLIND71_SCRATCH:-/tmp/claude-0/s/929755578435/scratchpad}}"
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(git -C "$here" rev-parse --show-toplevel)"
export PATH="/opt/swift/usr/bin:$PATH"
command -v swift >/dev/null || { echo "no swift on PATH or at /opt/swift/usr/bin" >&2; exit 2; }

full="$(git -C "$repo" rev-parse --verify "$sha^{commit}")"
dir="$root/awake-${full:0:7}"
out="$dir/blind71"
if [ ! -d "$dir/AmikaCore" ]; then
  mkdir -p "$dir"
  git -C "$repo" archive "$full" | tar -x -C "$dir"
fi
mkdir -p "$out"
cp "$here/BlindDaysTests.swift.txt" "$dir/AmikaCore/Tests/AmikaCoreTests/BlindDaysTests.swift"
export BLIND71_DAYS="$here/days.json"

cd "$dir/AmikaCore"
started=$(date +%s)
echo "== building the tests at ${full:0:7} (the first build takes many minutes)"
swift build --build-tests >"$out/build.log" 2>&1 || { grep -E "error:" "$out/build.log" | head -40; echo "BUILD FAILED: $out/build.log"; exit 3; }
built=$(date +%s)

echo "== the reviewer's 20 days"
set +e
swift test --skip-build --filter BlindDaysTests >"$out/blind.log" 2>&1; blind_exit=$?
echo "== awake-2's own simulated days (AwakeSim)"
swift test --skip-build --filter AwakeSim >"$out/awakesim.log" 2>&1; sim_exit=$?
set -e
ended=$(date +%s)

for tag in BLIND71 BLIND71-OLDFIX BLIND71-NOCARE BLIND71-NOFACTS; do
  grep "^$tag " "$out/blind.log" | sed "s/^$tag //" >"$out/results-$tag.jsonl" || true
done

{
  echo "# awake-2 at ${full:0:7}: the reviewer's 20 days beside its own"
  echo
  echo "Build $((built - started)) s, tests $((ended - built)) s. BlindDaysTests exit $blind_exit; AwakeSim tests exit $sim_exit."
  echo
  python3 "$here/score.py" "$out/results-BLIND71.jsonl" --md
  echo
  echo "## Guards off, one at a time (the reviewer's days)"
  echo
  python3 "$here/score.py" "$out/results-BLIND71.jsonl" --guards \
      oldNoFixRule="$out/results-BLIND71-OLDFIX.jsonl" ignoreCare="$out/results-BLIND71-NOCARE.jsonl" ignoreFacts="$out/results-BLIND71-NOFACTS.jsonl"
  echo
  echo "## Its own AwakeSim tests"
  echo
  echo '```'
  grep -E "Test run with|✘|recorded an issue|Suite .* (passed|failed)" "$out/awakesim.log" | head -40 || true
  echo '```'
} >"$out/table.md"
cat "$out/table.md"
echo
echo "table: $out/table.md"
