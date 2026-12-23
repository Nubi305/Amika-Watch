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
echo "STORM-APP $APP_SHA harness $HARNESS ($(echo "$FILES" | wc -w | tr -d ' ') files laid over)"
echo "APP_SHA=$APP_SHA" >> "${GITHUB_ENV:-/dev/null}"
