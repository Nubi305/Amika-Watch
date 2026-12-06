#!/bin/bash
# fable-review-core round 20: kill the import at a random moment, N times, and check her memory each time.
# Usage: kill.sh <phone-memory worktree>/AmikaCore <scratch build path> <work dir> <N> [cap store]
# The tests must be built already (FableRound20ImportTests.swift in Tests/AmikaCoreTests).
CORE=$1; BUILD=$2; HOME20=$3; N=$4; CAP=$5
mkdir -p "$HOME20"; cd "$CORE" || exit 1
export PATH=/opt/swift/usr/bin:$PATH AMIKA_R20_KILL=$HOME20
[ -n "$CAP" ] && export AMIKA_R20_CAP=$CAP
for i in $(seq 1 "$N"); do
  rm -f "$HOME20/pid" "$HOME20/done"
  AMIKA_R20_ROLE=work swift test --skip-build --scratch-path "$BUILD" --filter "FableRound20ImportTests/killWorker" > "$HOME20/work.log" 2>&1 &
  for _ in $(seq 1 600); do [ -f "$HOME20/pid" ] && break; sleep 0.2; done
  [ -f "$HOME20/pid" ] || { echo "R20KILL $i worker did not start"; tail -5 "$HOME20/work.log"; exit 1; }
  sleep "$(python3 -c 'import random; print(round(random.uniform(0.02, 2.5), 3))')"
  kill -9 "$(cat "$HOME20/pid")"; wait
  echo "R20KILL $i imports before the kill: $(cat "$HOME20/done" 2>/dev/null || echo 0)"
  AMIKA_R20_ROLE=check swift test --skip-build --scratch-path "$BUILD" --filter "FableRound20ImportTests/killCheck" 2>&1 | grep -E "^R20KILL|✘|error:|recorded an issue"
done
