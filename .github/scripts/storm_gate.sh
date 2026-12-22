#!/usr/bin/env bash
# crash-storm: a job's verdict, after its tests. Fails when the app left a crash report during the job (polled for up
# to STORM_GATE_WAIT seconds, default 90: a report is written some seconds after the crash; run 50689331689's came 25 s
# after the test failed), or when the test log lacks any of the lines that say the test ran to its end (xcodebuild
# exits 0 when -only-testing matches nothing, and a skipped Storm test is green).
#   storm_gate.sh LOG 'pattern' ['pattern' ...]     (env: BUNDLE, JOB_START)
set -u
LOG="$1"; shift
WAIT="${STORM_GATE_WAIT:-90}"
fail=0
for pattern in "$@"; do
  if grep -qE -- "$pattern" "$LOG" 2>/dev/null; then echo "STORM-GATE ran: $pattern"
  else echo "STORM-GATE FAIL no line '$pattern' in the log: the test did not run to its end"; fail=1; fi
done
count=0; waited=0
while :; do
  # An error in the reader is not "no crash" (Fable review): it fails the gate.
  if ! count=$(python3 .github/scripts/crash_reports.py --since "${JOB_START:-0}" --bundle "${BUNDLE:-}" --count); then
    echo "STORM-GATE FAIL the crash reports could not be read"; exit 1
  fi
  [ "$count" -gt 0 ] 2>/dev/null && break
  [ "$waited" -ge "$WAIT" ] && break
  sleep 5; waited=$((waited + 5))
done
if [ "$count" -gt 0 ] 2>/dev/null; then echo "STORM-GATE FAIL the app left $count crash report(s) in this job"; fail=1
else echo "STORM-GATE no crash report in this job (waited ${waited} s)"; fi
exit "$fail"
