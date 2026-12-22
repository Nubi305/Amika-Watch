#!/usr/bin/env bash
# crash-storm: ends test runs an earlier step left behind. A step cut at its time limit leaves its shell and xcodebuild
# running, and they take the simulator from every later step: run 50973509758's texting loop went on through setup,
# voice, the Watch and the download, whose test runners died with no failure line. Prints STORM-LEFTOVER for what it ended.
set -u
for what in 'storm_turns\.sh ' 'xcodebuild test-without-building'; do  # the loop first, or it starts another run
  n=$(pgrep -f "$what" | wc -l | tr -d ' ')
  [ "$n" = 0 ] && continue
  echo "STORM-LEFTOVER ended $n process(es) of an earlier step: ${what//\\/}"
  pkill -TERM -f "$what"
  for _ in $(seq 20); do pgrep -f "$what" > /dev/null || break; sleep 1; done
  pkill -KILL -f "$what"
done
exit 0
