#!/usr/bin/env bash
# pip-audit over the Bridge's requirements, skipping only the advisories listed in
# amika-watch-bridge/pip-audit-ignore.txt (docs/SECURITY.md RT-12). check_all.sh and ci.yml both run this script, so
# they read one list and cannot drift. Works from any directory. PIP_AUDIT names the command (CI: pip-audit).
set -euo pipefail
cd "$(dirname "$0")/../../amika-watch-bridge"
PIP_AUDIT="${PIP_AUDIT:-.venv/bin/python -m pip_audit}"
args=()
while read -r id _; do
  args+=(--ignore-vuln "$id")
done < <(grep -E '^[A-Z][A-Z0-9-]* ' pip-audit-ignore.txt || true)
# shellcheck disable=SC2086  # PIP_AUDIT may be a command with arguments
exec $PIP_AUDIT -r requirements.txt "${args[@]}"
