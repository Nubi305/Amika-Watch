#!/usr/bin/env bash
# Her turn on the phone (docs/briefs/phone-turn.md): every file AmikaCore's Swift port is checked against, rewritten
# from the Python in one command. Run after any change to amika-brain's persona.py, persona/, the care modules or
# brain.py, or the Bridge's context line (openamika.py, sanitize.py, calendar_context.py, moments.py):
#
#   amika-brain/tools/phone_turn_vectors.sh           rewrite BrainRules.swift, brain_turns.json, context_lines.json
#   amika-brain/tools/phone_turn_vectors.sh --check   exit 1 when any of them is behind the Python (amika-brain pytest)
#
# Then run AmikaCore's swift test: BrainParityTests and ContextLineParityTests replay them.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PY="${PYTHON:-$ROOT/amika-watch-bridge/.venv/bin/python}"
cd "$ROOT"
status=0
for tool in gen_brain_swift.py record_turns.py record_context.py record_recall_sets.py; do
  # the recorder's turns that end in "model failed: EmptyReply" are meant (a reply with nothing to say aloud)
  "$PY" "amika-brain/tools/$tool" "$@" > >(grep -v "turn failed: EmptyReply") 2>&1 || status=1
done
[ "$status" -eq 0 ] || echo "phone-turn vectors are behind the Python: run amika-brain/tools/phone_turn_vectors.sh" >&2
exit $status
