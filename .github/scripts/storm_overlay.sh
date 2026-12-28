#!/usr/bin/env bash
# crash-storm: lays the Storm harness (its UI tests and scripts, from the run's own commit) over the app code of
# another commit, so the same harness runs on the lead before a fix and on the fix after it.
#   storm_overlay.sh APP_REF HARNESS_SHA
set -euo pipefail
APP_REF="$1"; HARNESS="$2"
git fetch --no-tags --quiet origin "$APP_REF" 2>/dev/null || true
APP_SHA=$(git rev-parse --verify --quiet "$APP_REF^{commit}" || git rev-parse --verify --quiet "origin/$APP_REF^{commit}") \
  || { echo "STORM-APP no commit or branch named $APP_REF"; exit 1; }
git checkout --quiet --detach "$APP_SHA"
FILES=$(git ls-tree -r --name-only "$HARNESS" -- AmikaPhoneUITests AmikaWatchUITests .github/scripts \
  | grep -E '(/Storm[A-Za-z]*\.swift|/storm_[a-z_]+\.(py|sh)|/crash_reports\.py)$' || true)
for f in $FILES; do git checkout --quiet "$HARNESS" -- "$f"; done
# Build 51 and older have no CareReply, and one line of the harness reads it, only to name who made a reply. There, and only
# there, that line says so instead; what is measured or judged does not use it (the lead, 2026-12-27).
if ! git grep -q "public enum CareReply" "$APP_SHA" -- AmikaCore/Sources; then
  LINE='StormChat.now(app).madeBy(mind: env["STORM_MIND"] ?? "her-mind", fixed: { CareReply.isFixed($0) })'
  FILE=AmikaPhoneUITests/StormRealPathUITests.swift
  [ "$(grep -cF "$LINE" "$FILE")" = 1 ] || { echo "STORM-APP the harness's CareReply line is not where it was"; exit 1; }
  python3 - "$FILE" "$LINE" <<'EOF'
import sys
path, line = sys.argv[1:]
text = open(path, encoding="utf-8").read()
open(path, "w", encoding="utf-8").write(text.replace(line, '"not-known (no CareReply in this app)"'))
EOF
  git add "$FILE"
  echo "STORM-APP who made a reply is not read on this app: it has no CareReply"
fi
echo "STORM-APP $APP_SHA harness $HARNESS ($(echo "$FILES" | wc -w | tr -d ' ') files laid over)"
echo "APP_SHA=$APP_SHA" >> "${GITHUB_ENV:-/dev/null}"
