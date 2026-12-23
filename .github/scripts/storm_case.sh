#!/usr/bin/env bash
# crash-storm: one UI test case of the product bar, ended at its own limit, so a stuck case never takes the simulator
# or the time of the next one (run 50973509758: one step cut at its limit spoiled the seven after it).
#   storm_case.sh NAME LIMIT_S LOG XCTESTRUN DEVICE TARGET/CLASS[/TEST]
# Ends whatever an earlier case left (storm_clear.sh), runs the case, appends its log to LOG, and at LIMIT_S ends its own
# test run and prints `STORM-STOPPED NAME: the time limit of N s was reached` with the last line the case printed.
# Prints `STORM-CASE NAME s=N exit=N`. Exits 0: storm_bar.py judges the lines, not this script.
set -u
NAME="$1"; LIMIT="$2"; LOG="$3"; XCTESTRUN="$4"; DEVICE="$5"; ONLY="$6"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p build "$(dirname "$LOG")"
"$HERE/storm_clear.sh"
OUT="build/case-$NAME.log"; STOP="build/case-$NAME.limit"; BUNDLE_PATH="build/case-$NAME.xcresult"
rm -rf "$STOP" "$BUNDLE_PATH"; : > "$OUT"
began=$SECONDS
( while [ $((SECONDS - began)) -lt "$LIMIT" ]; do sleep 1; done
  touch "$STOP"
  pkill -TERM -f "$BUNDLE_PATH"; sleep 20; pkill -KILL -f "$BUNDLE_PATH" ) > /dev/null 2>&1 &
watchdog=$!
TEST_RUNNER_STORM_RUN=1 xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "id=$DEVICE" \
  -resultBundlePath "$BUNDLE_PATH" -only-testing:"$ONLY" 2>&1 \
  | tee "$OUT" | grep --line-buffered -E "STORM-|error:|Test Case|Restarting after|\*\* TEST" | awk 'NR<=400 { print; fflush() }'
rc=${PIPESTATUS[0]}
kill "$watchdog" 2>/dev/null
if [ -e "$STOP" ]; then
  last=$(grep -Eo "STORM-[A-Z]+ .*" "$OUT" | tail -1 | cut -c1-160)
  # On its own line even when the run was cut in the middle of one.
  printf '\nSTORM-STOPPED %s: the time limit of %s s was reached; its last line: %s\n' "$NAME" "$LIMIT" "${last:-none}" | tee -a "$OUT"
fi
cat "$OUT" >> "$LOG"
echo "STORM-CASE $NAME s=$((SECONDS - began)) exit=$rc"
exit 0
