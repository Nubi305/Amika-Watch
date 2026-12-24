#!/usr/bin/env bash
# crash-storm: runs StormRealPathUITests for TURNS turns and goes on past a crash. XCTest ends the test at its first
# query after the app crashes (run 50689331689), so this starts it again from the turn after the one under way
# (STORM_FIRST_TURN; each turn has its own seeded generator), up to three crashes. A crash is a new crash report of
# the app's bundle, waited for up to STORM_GATE_WAIT s (default 90) after a failed test, whatever turn it was on.
#   storm_turns.sh NAME TURNS SEED [FIRST]   turns FIRST (1) to TURNS (env: SIM, BUNDLE, JOB_START; the products in build/dd/Build/Products)
# Prints STORM-CRASH / STORM-STOPPED lines and `STORM-TURNS NAME crashes=N`; exits 1 on a crash, a failed test, or
# a test that never printed its end line.
# STORM_LIMIT (seconds, default none): the script ends its own test run then, before the step's time limit cuts the
# step and leaves this loop running into the next steps (run 50973509758; storm_clear.sh).
set -u
NAME="$1"; TURNS="$2"; SEED="$3"
WAIT="${STORM_GATE_WAIT:-90}"
XCTESTRUN=$(ls build/dd/Build/Products/AmikaPhone*.xctestrun | head -1)
MARK="${STORM_DIR:-/tmp/amika-storm}/turn"
mkdir -p "$(dirname "$MARK")" build
: > "build/$NAME.log"
# An error in the reader is not "no crash" (Fable review): it counts as one, so the run fails and says why.
count() { python3 .github/scripts/crash_reports.py --since "${JOB_START:-0}" --bundle "${BUNDLE:-}" --count || { echo "STORM-TURNS the crash reports could not be read" >&2; echo 999; }; }
STOP="build/$NAME.limit"; rm -f "$STOP"; watchdog=""
if [ "${STORM_LIMIT:-0}" -gt 0 ]; then
  ( while [ "$SECONDS" -lt "$STORM_LIMIT" ]; do sleep 1; done
    touch "$STOP"
    pkill -TERM -f "build/$NAME-from-[0-9]"; sleep 20; pkill -KILL -f "build/$NAME-from-[0-9]" ) > /dev/null 2>&1 &
  watchdog=$!
fi
# Who takes this Mac's processor while she writes: the app, the simulator's drawing, or the test itself.
python3 .github/scripts/storm_cpu.py "build/$NAME-cpu.log" --watch "$$" > /dev/null 2>&1 &
cpu=$!
first="${4:-1}"; crashes=0; status=0; seen=$(count)
while :; do
  echo 0 > "$MARK"
  TEST_RUNNER_STORM_RUN=1 TEST_RUNNER_STORM_TURNS="$TURNS" TEST_RUNNER_STORM_SEED="$SEED" TEST_RUNNER_STORM_FIRST_TURN="$first" \
  xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "id=$SIM" \
    -resultBundlePath "build/$NAME-from-$first.xcresult" -only-testing:AmikaPhoneUITests/StormRealPathUITests/testRealPathTurns \
    2>&1 | tee -a "build/$NAME.log" | grep --line-buffered -E "STORM-|error:|Test Case|Restarting after|\*\* TEST" | awk 'NR<=1500 { print; fflush() }'
  rc=${PIPESTATUS[0]}
  turn=$(cat "$MARK" 2>/dev/null || echo 0)
  [ "$rc" = 0 ] && break
  [ -e "$STOP" ] && WAIT=0
  now=$(count); waited=0
  while ! [ "$now" -gt "$seen" ] 2>/dev/null && [ "$waited" -lt "$WAIT" ]; do sleep 5; waited=$((waited + 5)); now=$(count); done
  if [ "$now" -gt "$seen" ] 2>/dev/null; then
    crashes=$((crashes + now - seen)); seen=$now
    if [ "$turn" -ge 1 ] 2>/dev/null; then
      echo "STORM-CRASH $NAME turn $turn seed=$SEED: the app crashed (replay: STORM_SEED=$SEED STORM_FIRST_TURN=$turn)"
    else
      echo "STORM-CRASH $NAME seed=$SEED: the app crashed; the test saw it and ran on (its STORM-CRASH line names the turn)"
    fi
    [ "$crashes" -ge 3 ] && { echo "STORM-TURNS $NAME stopping after $crashes crashes"; break; }
  else
    echo "STORM-STOPPED $NAME turn $turn: the test failed with no crash report (exit $rc)"
    status=1
  fi
  if [ -e "$STOP" ]; then
    echo "STORM-STOPPED $NAME turn $turn: the time limit of $STORM_LIMIT s was reached"
    status=1; break
  fi
  [ "$turn" -ge 1 ] 2>/dev/null || break  # the test reached its end (or never began a turn): nothing to go on with
  first=$((turn + 1))
  [ "$first" -gt "$TURNS" ] && break
done
kill "$cpu" 2>/dev/null
python3 .github/scripts/storm_cpu.py "build/$NAME-cpu.log" || true
[ -n "$watchdog" ] && kill "$watchdog" 2>/dev/null
echo "-1" > "$MARK"
grep -q "STORM-REALPATH end" "build/$NAME.log" || { echo "STORM-STOPPED $NAME: no run reached its end line"; status=1; }
echo "STORM-TURNS $NAME crashes=$crashes"
[ "$crashes" -eq 0 ] && exit "$status"
exit 1
