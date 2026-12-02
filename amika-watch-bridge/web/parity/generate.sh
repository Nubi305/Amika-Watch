#!/usr/bin/env bash
# Regenerates web/parity/golden/*.json from the Swift implementation (AliveDirector, LipSync, ULipSync).
#
#   ./generate.sh [git ref that has AliveDirector]     default: the ref in golden/SOURCE, else origin/claude/v15-alive
#
# AliveDirector is not on the lead branch yet (it is in review on claude/v15-alive), so this checks that ref out in a
# temporary worktree, drops AliveGoldenTests.swift into its test target and runs it. Once AliveDirector is on the
# lead, move AliveGoldenTests.swift into AmikaCore/Tests/AmikaCoreTests and run it there with AMIKA_GOLDEN_OUT set.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(git -C "$HERE" rev-parse --show-toplevel)"
REF="${1:-$( (grep -s '^ref=' "$HERE/golden/SOURCE" || echo 'ref=origin/claude/v15-alive') | cut -d= -f2)}"
SWIFT="${SWIFT:-$(command -v swift || echo /opt/swift/usr/bin/swift)}"
WORK="$(mktemp -d)"
trap 'git -C "$ROOT" worktree remove --force "$WORK/wt" >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT
COMMIT="$(git -C "$ROOT" rev-parse "$REF^{commit}")"
git -C "$ROOT" worktree add --quiet --detach "$WORK/wt" "$COMMIT"
cp "$HERE/AliveGoldenTests.swift" "$WORK/wt/AmikaCore/Tests/AmikaCoreTests/"
(cd "$WORK/wt/AmikaCore" && AMIKA_GOLDEN_OUT="$HERE/golden" "$SWIFT" test --filter AliveGoldenTests)
printf 'ref=%s\ncommit=%s\n' "$REF" "$COMMIT" > "$HERE/golden/SOURCE"
ls -l "$HERE/golden"
