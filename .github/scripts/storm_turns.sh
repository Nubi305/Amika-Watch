#!/usr/bin/env bash
# crash-storm: runs StormRealPathUITests for TURNS turns and goes on past a crash. XCTest ends the test at its first
# query after the app crashes (run 50689331689), so this starts it again from the turn after the one that crashed
# (STORM_FIRST_TURN; each turn has its own seeded generator), up to three crashes. A crash is a new crash report of
# the app's bundle; a test that stopped with none is said as such.
#   storm_turns.sh NAME TURNS SEED      (env: SIM, BUNDLE, JOB_START; the products in build/dd/Build/Products)
# Prints STORM-CRASH / STORM-STOPPED lines and `STORM-TURNS NAME crashes=N`; exits 1 on a crash or a failed test.
set -u
NAME="$1"; TURNS="$2"; SEED="$3"
XCTESTRUN=$(ls build/dd/Build/Products/*.xctestrun | head -1)
MARK=/tmp/amika-storm/turn
mkdir -p /tmp/amika-storm build
: > "build/$NAME.log"
first=1; crashes=0; status=0; reports_before=0
while :; do
  echo 0 > "$MARK"
  TEST_RUNNER_STORM_TURNS="$TURNS" TEST_RUNNER_STORM_SEED="$SEED" TEST_RUNNER_STORM_FIRST_TURN="$first" \
  xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "id=$SIM" \
    -resultBundlePath "build/$NAME-from-$first.xcresult" -only-testing:AmikaPhoneUITests/StormRealPathUITests/testRealPathTurns \
    2>&1 | tee -a "build/$NAME.log" | grep --line-buffered -E "STORM-|error:|Test Case|\*\* TEST" | awk 'NR<=1500 { print; fflush() }'
  rc=${PIPESTATUS[0]}
  turn=$(cat "$MARK" 2>/dev/null || echo 0)
  [ "$rc" = 0 ] && break
  if ! [ "$turn" -ge 1 ] 2>/dev/null; then
    echo "STORM-STOPPED $NAME: the test failed outside a turn (exit $rc)"
    status=1; break
  fi
  reports=$(python3 .github/scripts/crash_reports.py --since "${JOB_START:-0}" --bundle "$BUNDLE" --count 2>/dev/null || echo 0)
  if [ "$reports" -gt "$reports_before" ] 2>/dev/null; then
    crashes=$((crashes + 1)); reports_before=$reports
    echo "STORM-CRASH $NAME turn $turn seed=$SEED: the app crashed (replay: STORM_SEED=$SEED STORM_FIRST_TURN=$turn)"
    [ "$crashes" -ge 3 ] && { echo "STORM-TURNS $NAME stopping after 3 crashes"; break; }
  else
    echo "STORM-STOPPED $NAME turn $turn: the test ended with no crash report (exit $rc)"
    status=1
  fi
  first=$((turn + 1))
  [ "$first" -gt "$TURNS" ] && break
done
echo "-1" > "$MARK"
echo "STORM-TURNS $NAME crashes=$crashes"
[ "$crashes" -eq 0 ] && exit "$status"
exit 1
