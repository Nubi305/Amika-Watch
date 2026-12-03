#!/bin/bash
# Samples the Watch app's threads while its main thread is stalled (watch-ui-green).
# Usage: watch_stall_sampler.sh SIMULATOR_UDID OUT_DIR   (run in the background during the UI tests; kill it after)
# The app's watchdog (AmikaWatch/Interaction/MainStallWatch.swift, -AmikaStallWatch) logs "WATCH-STALL main has not
# answered" once main is over 1 s late. Those lines say what the app was doing, not where main is stuck: macOS `sample`
# of the simulator's app process does (run 47092278555: a 20 s stall at the first line wrap of her streamed reply).
# At most 6 samples, 2 s each, 8 s apart. Never fails the step: it only adds evidence.
SIM="$1"; OUT="$2"
mkdir -p "$OUT"
taken=0
while [ "$taken" -lt 6 ]; do
  sleep 2
  if xcrun simctl spawn "$SIM" log show --last 3s --style compact \
      --predicate 'eventMessage CONTAINS "WATCH-STALL main has not answered"' 2>/dev/null \
      | grep -q "Amika\[.*WATCH-STALL main has not answered for"; then  # the app's line, not `log`'s own command line
    PID=$(pgrep -f "Devices/$SIM/.*/Amika.app/Amika" | head -1)
    if [ -n "$PID" ]; then
      taken=$((taken + 1))
      sample "$PID" 2 -file "$OUT/stall-sample-$taken.txt" >/dev/null 2>&1
      echo "WATCH-SAMPLE $taken of pid $PID at $(date -u +%H:%M:%S)"
      sleep 8
    else
      echo "WATCH-SAMPLE a stall was logged but no Amika.app process on $SIM was found"
      ps -axo pid,command | grep "Devices/$SIM/" | grep -v grep | cut -c1-200 | head -5
      sleep 8
    fi
  fi
done
