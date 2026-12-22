---
title: Notes from branch claude/v15-release-gate
type: branch-notes
branch: claude/v15-release-gate
---
# Notes from branch `claude/v15-release-gate`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-51200 release-gate reuses crash-storm's product-bar harness
Decision: release-gate's step 1 merges origin/claude/v15-crash-storm (the product-bar harness) into claude/v15-release-gate, resolving the crash_reports.py and test_crash_reports.py conflicts, and reuses its entry point instead of writing a second harness.
Why: crash-storm's own commit says "release-gate reuses the harness" (3d9d883); the brief was to reuse it. Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L40 agent","4a4609a7:L108 agent","4a4609a7:L159 agent"],"by":["claude-code"]} -->

## F-build-51200 check_all.sh quick fails at pip-audit on pillow 13.0.0
`check_all.sh quick` exits 1 only at pip-audit: pillow 13.0.0, CVE-2026-137940, no fixed release. Other steps pass. The crash-storm worker pushed its harness fixes with this exit 1 and asked the lead to decide.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L54 tool"],"by":["claude-code"]} -->

## F-tests-51200 release-gate workflow and Storm tests: 90 passed
amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider (unverified) on the crash-storm test files plus test_ci_concurrency, test_ci_time_limits, test_macos_jobs_select_xcode26 and test_xcodegen_fetches_llama printed `90 passed in 4.97s`. lint_ui_links, lint_crash, lint_apostrophes, lint_isolation, lint_core_access and check_guards (18 guards) all reported no problems.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L148 tool"],"by":["claude-code"]} -->

## R-51200 the product bar is part of every release
The person's new rule, relayed by the lead on 2026-12-22: every release runs the product bar (the crash-storm journeys, `stability.yml` job product-bar) and gets a quality check before any TestFlight upload. Release-qa (Fable 5.2, read-only) decides SHIP or HOLD as the person would experience it, after looking at every screenshot, and the lead writes a release record docs/releases/<build>.md per release.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L68 tool","4a4609a7:L86 tool"],"by":["claude-code"]} -->

## R-51201 no drawn character anywhere; her look comes only from her art
Replaces R-015. The built-in drawn character (vector body and face used when no art is imported) is deleted from every surface: Home, floating window, Watch, widgets, Lock Screen and Live Activities, notifications, the Mac. Her look comes from one source only: her imported 3D model if there is one, else her imported, approved art pack. With neither, a neutral placeholder that is not a character. The person, 2026-12-22: "I actually want you to delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork."

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L78 tool"],"by":["claude-code"]} -->
