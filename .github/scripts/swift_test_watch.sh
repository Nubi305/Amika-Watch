#!/usr/bin/env bash
# Runs AmikaCore's `swift test` and watches its output. When no line arrives for SWIFT_TEST_QUIET_SECONDS while the
# run is still going, it prints a stack sample of each test process (macOS `sample`) and ends the run, so a stalled
# run shows where it stands and not a bare timeout (ci.yml run 47668427792: the tests went silent 78 s in and the
# step ran into its 15 minutes). On Linux there is no `sample`: it prints the threads' states from /proc.
# Lines it prints: SWIFT-TEST-PART, SWIFT-TEST-BUILD, SWIFT-TEST-STALLED, SWIFT-TEST-SAMPLE, SWIFT-TEST-END.
# SWIFT_TEST_PART: all (the default), motion or others. ci.yml runs the two parts on two shards (ci-green: lead run
# 50629755956 ran out of its 15-minute step; on macOS the whole run took 947 s, Compile 50651509568). "motion" is the
# MotionDirector acceptance suites, which simulate minutes of frames on five seeds (38 tests, 169 s on Linux, 4 cores);
# "others" is every other test (4271 tests, 200 s there). The same pattern filters one and skips the other, so the two
# parts always run the whole suite between them.
set -u
QUIET="${SWIFT_TEST_QUIET_SECONDS:-150}"
LOG="${SWIFT_TEST_LOG:-${RUNNER_TEMP:-/tmp}/swift-test.log}"
cd "$(dirname "$0")/../../AmikaCore" || exit 2

MOTION='AmikaCoreTests\.(MotionSpecTests|MotionPartsTests)'
case "${SWIFT_TEST_PART:-all}" in
  all) ;;
  motion) set -- --filter "$MOTION" "$@" ;;
  others) set -- --skip "$MOTION" "$@" ;;
  *) echo "SWIFT-TEST-PART unknown: ${SWIFT_TEST_PART}"; exit 2 ;;
esac
echo "SWIFT-TEST-PART ${SWIFT_TEST_PART:-all}"

start=$(date +%s)
if ! swift build --build-tests > "$LOG.build" 2>&1; then
  grep -E "error:" "$LOG.build" | head -60
  tail -5 "$LOG.build"
  echo "SWIFT-TEST-BUILD failed after $(( $(date +%s) - start )) s"
  exit 1
fi
echo "SWIFT-TEST-BUILD done in $(( $(date +%s) - start )) s"

# "$@": extra arguments for swift test (a --filter, for one).
swift test --skip-build "$@" > "$LOG" 2>&1 &
pid=$!
last=-1
quiet=0
start=$(date +%s)
while kill -0 "$pid" 2>/dev/null; do
  sleep 5
  size=$(wc -c < "$LOG" | tr -d ' ')
  if [ "$size" = "$last" ]; then quiet=$((quiet + 5)); else quiet=0; last=$size; fi
  if [ "$quiet" -ge "$QUIET" ]; then
    echo "SWIFT-TEST-STALLED no output for ${quiet} s, $(( $(date +%s) - start )) s into the run; the log's last lines:"
    tail -25 "$LOG" | cut -c1-220
    for p in $(pgrep -f "swiftpm-testing-helper|AmikaCorePackageTests|xctest" | grep -v "^$$\$"); do
      echo "SWIFT-TEST-SAMPLE pid $p: $(ps -o command= -p "$p" | cut -c1-160)"
      if command -v sample > /dev/null 2>&1; then
        sample "$p" 5 -mayDie 2> /dev/null | sed -n '/^Call graph:/,/^Total number in stack/p' | cut -c1-260 | head -900
      else
        for t in /proc/"$p"/task/*; do
          echo "  thread $(basename "$t") $(cut -d' ' -f2,3 "$t/stat" 2> /dev/null) $(cat "$t/wchan" 2> /dev/null)"
        done | sort | uniq -c | sort -rn | head -40
      fi
    done
    kill "$pid" 2> /dev/null
    pkill -f "swiftpm-testing-helper|AmikaCorePackageTests" 2> /dev/null
    echo "SWIFT-TEST-END stalled"
    exit 1
  fi
done
wait "$pid"
rc=$?
grep -E "^✘|error:|Test run with|Executed [0-9]+ tests" "$LOG" | cut -c1-300 | tail -60
echo "SWIFT-TEST-END exit $rc after $(( $(date +%s) - start )) s"
exit "$rc"
