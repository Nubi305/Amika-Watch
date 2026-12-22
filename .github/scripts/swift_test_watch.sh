#!/usr/bin/env bash
# Runs AmikaCore's `swift test` and watches its output. When no line arrives for SWIFT_TEST_QUIET_SECONDS and the test
# processes use under a second of CPU in each 5 s of it, while the run is still going, it prints a stack sample of each test process (macOS `sample`) and ends the run, so a stalled
# run shows where it stands and not a bare timeout (ci.yml run 47668427792: the tests went silent 78 s in and the
# step ran into its 15 minutes). On Linux there is no `sample`: it prints the threads' states from /proc.
# CPU counts as progress because swift test's output reaches the log in 4096-byte blocks, not lines (ci-green: on Linux
# a motion-only run's log stood at 8374 bytes from 114 s to 154 s while its tests ran; under load the motion part went
# 150 s without a byte, its test thread running). A run that keeps the CPU busy and never ends meets SWIFT_TEST_DEADLINE.
# Lines it prints: SWIFT-TEST-PART, SWIFT-TEST-BUILD, SWIFT-TEST-STALLED, SWIFT-TEST-DEADLINE, SWIFT-TEST-RUNNING,
# SWIFT-TEST-RUN, SWIFT-TEST-SAMPLE, SWIFT-TEST-THREADS, SWIFT-TEST-END.
# SWIFT_TEST_PART: all (the default), motion or others. ci.yml runs the two parts on two shards (ci-green: lead run
# 50629755956 ran out of its 15-minute step; on macOS the whole run took 947 s, Compile 50651509568).
# Tests that hold a pool thread on CPU for 5 s or more run only beside each other, in runs of their own (ci-green,
# Compile 50986832529: swift-testing counts a test's time, and its time limit, from when it is scheduled, so in a run
# whose three pool threads are held by such tests a quick test is charged their minutes; aTaskBesideAnEndlessFill...
# ran into its 60 s limit after 462 s and a test with one #expect was charged 455 s). On Linux at 3 threads the run
# without them took 81 s and charged those two 67 s and 61 s; with them, 256 s and 170 s and 204 s.
#   motion: the MotionDirector acceptance suites and the holders in HOLD_A, one run;
#   others: every other test, one run, then the holders in HOLD_B, one run.
# HOLD_A and HOLD_B: measured serially on Linux (CPU time over wall time 0.85 or more, 5 s or more; 23 tests, 579 s),
# split so the two parts take about the same time. Together the patterns run the whole suite once.
set -u
QUIET="${SWIFT_TEST_QUIET_SECONDS:-150}"
LOG="${SWIFT_TEST_LOG:-${RUNNER_TEMP:-/tmp}/swift-test.log}"
cd "$(dirname "$0")/../../AmikaCore" || exit 2

MOTION='AmikaCoreTests\.(MotionSpecTests|MotionPartsTests)'
HOLD_A='AmikaSimTests\.ReviewFindingsInTheLab/B1aLateResendNoLongerStartsASecondTurn\(|'\
'AmikaCoreTests\.CrisisBackstopNonASCIITests/everyPlacedLineGetsTheBridgesVerdict\(|'\
'AmikaSimTests\.GapRequestCountTests/threeRequestsAndTheEndProbeLoseLessSpeechAndWaitLess\(|'\
'AmikaCoreTests\.LiteDraftTests/whatTheClosedSideCostsOnOrdinaryStreams\(|'\
'AmikaCoreTests\.DeedCareParityTests/everyLineOfEverySetIsTheSameInSwift\(|'\
'AmikaCoreTests\.LiteDraftTests/theBarHoldsOnSeededStreams\(|'\
'AmikaCoreTests\.HandsRound22Tests/aResidueCancelsNothing\(|'\
'AmikaCoreTests\.HandsRound18aTests/whatIsCancelledIsAlwaysWhatSheListed\(|'\
'AmikaCoreTests\.FableRound15KeepTests/whatTheCheckpointCosts\(|'\
'AmikaCoreTests\.CrisisScreenTests/aLongPasteReadFromItsEndsHasTheSameWindowsAsTheWholeText\(|'\
'AmikaCoreTests\.MotionLipSyncTests/noMouthWeightGoesAbove08AndTheJawNeverJumpsWideOpen\('
HOLD_B='AmikaCoreTests\.MemoryParityTests/evalScripts\(|'\
'AmikaSimTests\.UploadFormatTests/endOfSpeechToBridge\(|'\
'AmikaCoreTests\.DeedCareTimingTests/theCheckPerSentenceIsQuick\(|'\
'AmikaCoreTests\.HeadingOnePropertyTests/property\(|'\
'AmikaCoreTests\.AppGroupResolverTests/noTargetReadsTheGroupNameOutsideTheOneLookup\(|'\
'AmikaCoreTests\.MemoryParityTests/brainTests\(|'\
'AmikaCoreTests\.MemoryStoreTests/speed\(|'\
'AmikaCoreTests\.BrainParityTests/everyRecordedTurnIsEqual\(|'\
'AmikaCoreTests\.AliveBodyTests/herHeadIsNeverCutOffAndHerHandsStayInFrame\(|'\
'AmikaSealTests\.CryptoMemorySealerTests/speed\(|'\
'AmikaCoreTests\.BrainPhoneTurnTests/everyRecordedTalkThroughTheScreen\(|'\
'AmikaCoreTests\.CrashProofAuditTests/longRuns\('
# Each run: its own arguments for swift test, then "$@" (extra arguments, a --filter for one).
case "${SWIFT_TEST_PART:-all}" in
  all) RUNS=("") ;;
  motion) RUNS=("--filter|$MOTION|$HOLD_A") ;;
  others) RUNS=("--skip|$MOTION|$HOLD_A|$HOLD_B" "--filter|$HOLD_B") ;;
  *) echo "SWIFT-TEST-PART unknown: ${SWIFT_TEST_PART}"; exit 2 ;;
esac
echo "SWIFT-TEST-PART ${SWIFT_TEST_PART:-all}"

# SWIFT_TEST_DEADLINE (seconds, build included): the step ends itself before its own and the job's limits, so a run that
# keeps printing but never ends, or a build that hangs, still leaves a named red line and its threads in the log
# (ci-green, Compile 50992992223: core-mac cancelled after 37 min, no failed step and no log kept). Unset: no deadline.
DEADLINE="${SWIFT_TEST_DEADLINE:-0}"
step_start=$(date +%s)
past_deadline() { [ "$DEADLINE" -gt 0 ] && [ $(( $(date +%s) - step_start )) -ge "$DEADLINE" ]; }

# The tests that started and have not ended, from swift-testing's own lines ("◇ Test x() started." and its
# "✔/✘ Test x() passed/failed ..."); a parameterized test is one name.
still_running() {
  awk '
    /◇ Test / && !/◇ Test (case|run) / && / started\.$/ {
      n = $0; sub(/^.*◇ Test /, "", n); sub(/ started\.$/, "", n); open[n] = 1; order[++k] = n }
    /[✔✘] Test .* (passed|failed) after / && !/[✔✘] Test (case|run) / {
      n = $0; sub(/^.*[✔✘] Test /, "", n); sub(/( with [0-9]+ test cases?)? (passed|failed) after .*$/, "", n); delete open[n] }
    END { for (i = 1; i <= k; i++) if (order[i] in open && !(order[i] in seen)) { seen[order[i]] = 1; print "  " order[i] } }
  ' "$LOG" 2> /dev/null | head -40
}

# Each test process's threads: on macOS a `sample`, every thread's own AmikaCore and test frames first (Compiles
# 50966845757 and 50956552280: the call graph's first 900 lines held one pool thread of three), then the graph's start.
threads() {
  for p in $(pgrep -f "swiftpm-testing-helper|AmikaCorePackageTests|xctest|swift-build|swift-frontend" | grep -v "^$$\$"); do
    echo "SWIFT-TEST-SAMPLE pid $p: $(ps -o command= -p "$p" | cut -c1-160)"
    if command -v sample > /dev/null 2>&1; then
      sample "$p" 5 -mayDie 2> /dev/null | sed -n '/^Call graph:/,/^Total number in stack/p' > "$LOG.sample"
      echo "SWIFT-TEST-THREADS each thread's own frames:"
      awk '/^ +[0-9]+ Thread_/ { print; n = 0; next } /AmikaCore|Tests|\.swift:[0-9]/ { if (n++ < 40) print }' "$LOG.sample" | cut -c1-260 | head -600
      echo "SWIFT-TEST-THREADS the call graph's start:"
      head -300 "$LOG.sample" | cut -c1-260
    else
      for t in /proc/"$p"/task/*; do
        echo "  thread $(basename "$t") $(cut -d' ' -f2,3 "$t/stat" 2> /dev/null) $(cat "$t/wchan" 2> /dev/null)"
      done | sort | uniq -c | sort -rn | head -40
    fi
  done
}

# CPU seconds used so far by the run started as pid $1 and every process under it (swift test and its test
# processes; another run on the machine does not count). ps's time is [dd-]hh:mm:ss on Linux and m:ss.cc on macOS.
test_cpu() {
  ps -A -o pid= -o ppid= -o time= 2> /dev/null | awk -v root="$1" '
    { parent[$1] = $2; t = $3; d = 0
      if (index(t, "-")) { split(t, p, "-"); d = p[1]; t = p[2] }
      n = split(t, f, ":"); s = 0
      for (i = 1; i <= n; i++) s = s * 60 + f[i]
      cpu[$1] = d * 86400 + s }
    END {
      for (q in cpu) { a = q; for (hop = 0; hop < 64 && a != "" && a != root && a > 1; hop++) a = parent[a]
                       if (a == root) sum += cpu[q] }
      printf "%d\n", sum }'
}

# Ends the run red with its name: STALLED (no output) or DEADLINE (the step's own limit).
give_up() {
  echo "$1"
  tail -25 "$LOG" 2> /dev/null | cut -c1-220
  echo "SWIFT-TEST-RUNNING the tests still running:"
  still_running
  threads
  kill "$pid" 2> /dev/null
  pkill -f "swiftpm-testing-helper|AmikaCorePackageTests" 2> /dev/null
  echo "SWIFT-TEST-END $2"
  exit 1
}

start=$(date +%s)
: > "$LOG"
swift build --build-tests > "$LOG.build" 2>&1 &
pid=$!
while kill -0 "$pid" 2> /dev/null; do
  sleep 5
  if past_deadline; then
    tail -15 "$LOG.build" | cut -c1-220
    give_up "SWIFT-TEST-DEADLINE the build ran past ${DEADLINE} s (SWIFT_TEST_DEADLINE); its last lines above" "deadline"
  fi
done
if ! wait "$pid"; then
  grep -E "error:" "$LOG.build" | head -60
  tail -5 "$LOG.build"
  echo "SWIFT-TEST-BUILD failed after $(( $(date +%s) - start )) s"
  exit 1
fi
echo "SWIFT-TEST-BUILD done in $(( $(date +%s) - start )) s"

# One watched run of `swift test`: its first argument is "--filter|PATTERN" or "--skip|PATTERN" (or ""), then "$@".
watch_run() {
  local how="$1"; shift
  local args=()
  [ -n "$how" ] && args=("${how%%|*}" "${how#*|}")
  swift test --skip-build ${args[@]+"${args[@]}"} "$@" > "$LOG" 2>&1 &  # bash 3.2 (macOS): an empty array under set -u
  pid=$!
  last=-1
  last_cpu=$(test_cpu "$pid")
  quiet=0
  start=$(date +%s)
  while kill -0 "$pid" 2>/dev/null; do
    sleep 5
    size=$(wc -c < "$LOG" | tr -d ' ')
    cpu=$(test_cpu "$pid")
    if [ "$size" = "$last" ] && [ $((cpu - last_cpu)) -lt 1 ]; then quiet=$((quiet + 5)); else quiet=0; fi
    last=$size
    last_cpu=$cpu
    if [ "$quiet" -ge "$QUIET" ]; then
      give_up "SWIFT-TEST-STALLED no output and no test CPU for ${quiet} s, $(( $(date +%s) - start )) s into the run; the log's last lines:" "stalled"
    fi
    if past_deadline; then
      give_up "SWIFT-TEST-DEADLINE the run reached the step's ${DEADLINE} s (SWIFT_TEST_DEADLINE), $(( $(date +%s) - start )) s into the tests, still going; the log's last lines:" "deadline"
    fi
  done
  wait "$pid"
  run_rc=$?
  grep -E "^✘|error:|Test run with|Executed [0-9]+ tests" "$LOG" | cut -c1-300 | tail -60
}

rc=0
n=0
BASE_LOG="$LOG"
for how in "${RUNS[@]}"; do
  n=$((n + 1))
  [ "$n" -gt 1 ] && LOG="$BASE_LOG.$n"  # each run keeps its own log
  echo "SWIFT-TEST-RUN $n of ${#RUNS[@]}: ${how%%|*} (log $LOG)"
  watch_run "$how" "$@"
  [ "$run_rc" -ne 0 ] && rc=$run_rc
done
echo "SWIFT-TEST-END exit $rc after $(( $(date +%s) - step_start )) s"
exit "$rc"
