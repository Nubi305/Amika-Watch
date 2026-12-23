#!/usr/bin/env bash
# Every check CI's Linux jobs run, in one command, for sessions in this container before they push (R-003).
# The macOS jobs (the apps' compile and UI tests) cannot run here: `swiftc -parse` on the app files you changed is
# the most this does for them. test_check_all.py keeps this list in step with .github/workflows/ci.yml.
#
#   .github/scripts/check_all.sh            all of it (about 10 minutes)
#   .github/scripts/check_all.sh quick      everything but the Bridge's full pytest and AmikaCore's swift test
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
PY=amika-watch-bridge/.venv/bin/python
SWIFT=/opt/swift/usr/bin
fails=()
# A half-filled venv gives dozens of collection errors that hide the real result: stop first, with the fix.
if ! $PY -c "import cryptography, bandit, pip_audit, pytest, fastapi" 2>/dev/null; then
  echo "The Bridge venv lacks packages. Run:"
  echo "  cd amika-watch-bridge && .venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt"
  exit 2
fi
step() { local name="$1"; shift; echo "== $name"; if ! ( "$@" ); then fails+=("$name"); fi; }

step "lint_plists"          python3 .github/scripts/lint_plists.py
step "lint_isolation"       python3 .github/scripts/lint_isolation.py
step "lint_unwrapped_self"  python3 .github/scripts/lint_unwrapped_self.py
step "lint_crash"           python3 .github/scripts/lint_crash.py
step "lint_core_access"     python3 .github/scripts/lint_core_access.py
step "lint_shared_names"    python3 .github/scripts/lint_shared_names.py
step "lint_ui_helpers"      python3 .github/scripts/lint_ui_helpers.py
step "lint_test_waits"      python3 .github/scripts/lint_test_waits.py
step "lint_ui_links"        python3 .github/scripts/lint_ui_links.py
step "lint_apostrophes"     python3 .github/scripts/lint_apostrophes.py
step "lint_section_headers" python3 .github/scripts/lint_section_headers.py
step "lint_reflection_names" python3 .github/scripts/lint_reflection_names.py
step "lint_int32_literals" python3 .github/scripts/lint_int32_literals.py
step "lint_intent_text"     python3 .github/scripts/lint_intent_text.py
step "lint_one_look"        python3 .github/scripts/lint_one_look.py
step "check_guards"         python3 .github/scripts/check_guards.py
step "scripts pytest"       $PY -m pytest -q -p no:cacheprovider .github/scripts
step "bandit"               bash -c "cd amika-watch-bridge && .venv/bin/python -m bandit -q -r bridge main.py -b bandit-baseline.json"
# pip-audit skips only the advisories in amika-watch-bridge/pip-audit-ignore.txt, each with its reason and a test
# that fails when the reason stops holding (docs/SECURITY.md RT-12); ci.yml runs the same script.
step "pip-audit"            bash .github/scripts/pip_audit.sh
step "amika-brain pytest"   bash -c "cd amika-brain && ../$PY -m pytest -q -p no:cacheprovider"
# The Character workflow's tests (character.yml): a lead merge once broke one that nothing here ran (F-tools-23).
# Before the evals pytest: its swift-brain test runs the newest amika-phone-turn build, and fails on one older than
# AmikaCore's sources (F-build-89). An incremental debug build, the one swift test below makes anyway.
# An incremental build carried across a merge has killed swift test with a corrupt heap (F-build-103, F-ci-148):
# the build folder remembers the commit it was checked at, and a merge since then that changed the package's
# sources means a clean build, here, before the first Swift build (about ten minutes more, on merges only).
step "swift build folder"   python3 .github/scripts/swift_build_fresh.py
step "amika-phone-turn build" bash -c "cd AmikaCore && PATH=$SWIFT:\$PATH swift build --product amika-phone-turn >/dev/null"
# The swift-crypto pin must build on every container's Swift, 6.2.0 too (review round 15-1); after the build above,
# which makes its checkout.
step "swift-crypto pin"     python3 .github/scripts/check_swift_pin.py
step "evals pytest"         $PY -m pytest -q -p no:cacheprovider testkit/evals/tests .github/scripts/test_character_workflow.py
# The art pack tests (ci.yml bridge job): they hold the iPhone and Watch ArtProofCheck.swift to one text, which a
# merge broke unseen here (lead run 47296620287, F-ci-69).
step "art pytest"           $PY -m pytest -q -p no:cacheprovider art
# phone-pocket's Device day report parser and the memory vectors recorder (tools/); the 3D track's placeholder model
# (tools/live3d, ci.yml's bridge job runs it too).
step "tools pytest"         $PY -m pytest -q -p no:cacheprovider tools/test_device_day_report.py tools/test_memory_vectors.py tools/live3d
# The memory-parity vectors are what memory.py, its tests and the eval scripts record now (about 30 s: two pytest runs).
step "memory vectors"       $PY tools/memory_vectors.py --check
# A file the diff names but the tree lacks (deleted here, or added on the lead and not merged yet) is skipped, not a
# failure: "[ -f ] && swiftc || exit 1" stopped check_all on a branch that had fetched the lead and not merged it.
step "app files parse"      bash -c 'for f in $(git diff --name-only origin/claude/epic-brown-wgr4lg -- "*.swift" | grep -v "^AmikaCore/"); do [ -f "$f" ] || continue; '"$SWIFT"'/swiftc -parse "$f" || exit 1; done'
if [ "${1:-}" != "quick" ]; then
  step "Bridge pytest"      bash -c "cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q -p no:cacheprovider"
  # Pass only on swift test's own exit code 0, a passing summary and no failing one: a failed run's last lines can
  # still hold a suite that "passed after" (a grep of the tail alone let a failing test through, F-ci-21).
  # A failed run keeps its log and prints what swift_test_evidence.py finds in it: the failing lines, and for a
  # run that died on a signal the crashed thread's frames, which the last lines never hold (F-ci-148).
  step "AmikaCore swift test" bash -c "cd AmikaCore && out=\$(mktemp) && PATH=$SWIFT:\$PATH swift test >\"\$out\" 2>&1; rc=\$?; tail -3 \"\$out\"; bad=0; [ \$rc -eq 0 ] || bad=1; grep -qE 'Test run with .* failed|with [1-9][0-9]* failures?' \"\$out\" && bad=1; grep -qE 'Test run with .* passed after|Executed [0-9]+ tests?, with 0 failures' \"\$out\" || bad=1; if [ \$bad -eq 0 ]; then rm -f \"\$out\"; else python3 ../.github/scripts/swift_test_evidence.py \"\$out\"; echo \"the whole log: \$out\"; fi; exit \$bad"
  # The live 3D look's spring bones and the test rig's expressions on VRMKit 0.12.0 (tools/live3d/springcheck,
  # docs/briefs/live-3d.md step 3): about a minute of simulated drive after the build. The tuner runs on the
  # script-made placeholder only; the test rig's whole re-tune is ci.yml's (LIVE3D_FULL_TUNE, review-52).
  # Its cached build description lists AmikaCore's files by name, and a file added to AmikaCore since is not in it
  # ("cannot find 'TurnStages' in scope"): the description is dropped first, so the build reads the folder again.
  step "live3d springcheck"  bash -c "cd tools/live3d/springcheck && rm -f .build/*/debug/description.json && out=\$(mktemp) && PATH=$SWIFT:\$PATH swift test >\"\$out\" 2>&1; rc=\$?; tail -2 \"\$out\"; bad=0; [ \$rc -eq 0 ] || bad=1; grep -qE 'Test run with .* failed' \"\$out\" && bad=1; grep -qE 'Test run with .* passed after' \"\$out\" || bad=1; [ \$bad -eq 0 ] && rm -f \"\$out\" || echo \"the whole log: \$out\"; exit \$bad"
fi
if [ ${#fails[@]} -gt 0 ]; then
  echo "FAILED: ${fails[*]}"
  exit 1
fi
echo "ALL PASSED"
