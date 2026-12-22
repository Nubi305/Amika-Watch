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

## D-51201 Release-gate: an upload needs a release record that says SHIP for the exact commit
Decision: TestFlight upload refuses unless docs/releases/<build>.md names the exact commit with release-QA's SHIP. testflight.yml's upload job needs needs.release-check.outputs.sha. The product bar (crash-storm harness) and a release-screens job run before it.
Why: the person, 2026-12-22: "I need you to do a better job when you do a release or do an update or make any new ability to actually make sure it's quality work." Build 51 shipped the floating window with the wrong drawing, and builds 47-51 shipped while the product bar failed setup, download and texting.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L250 tool","4a4609a7:L298 agent","4a4609a7:L474 agent"],"by":["claude-code"]} -->

## F-build-51201 Swift in this Linux container is parse-checked only: swiftc -frontend -parse
Swift app files cannot compile here (Apple frameworks absent). The most checked here is /opt/swift/usr/bin/swiftc -frontend -parse <file> (unverified). A stored XCUIApplication property was avoided because no other test in the repo stores one, so the picture tests use a computed `springboard` property (c2989cb8d). Compile in CI is the real check.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L481 agent","4a4609a7:L487 agent"],"by":["claude-code"]} -->

## F-release-51200 Product bar run 50885508426 on build 47 code failed every journey but crisis, on all three seeds
Bar run 50885508426 (cc91479 harness, lead 439fe345) failed setup, download, texting, voice, watch, background and alive on seed 27800 (also seeds 27801 and 27802); crisis passed. Examples: setup 'stuck on "Her mind"'; texting '7 of 50 turns ran'; download 'no-progress-after-resume'. Alive is not built yet (alive-phone). The release check's bar rule ('no worse than last time') would allow the same failure, so release-QA's verdict is the stop for now.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L426 tool"],"by":["claude-code"]} -->

## F-release-51201 release_check.py check on a checkout without history says HOLD; a bare clone of the lead works
`python3 .github/scripts/release_check.py check --head origin/claude/epic-brown-wgr4lg` on the worker checkout printed `RELEASE-CHECK HOLD: this checkout has no history to compare with (fetch-depth: 0)` (exit 1). A bare clone of the lead (git clone --bare --filter=blob:none (unverified)) with --repo <clone> check (unverified) gave `RELEASE-CHECK HOLD fb84ea9c9: no release record for this commit` (exit 1), as expected. draft --build 51 --sha <sha> --bar-run 50885508426 --bar-log <files> (unverified) works on the real bar logs.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L302 tool","4a4609a7:L418 tool","4a4609a7:L426 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-tests-51201 test_asc_testers.py pinned the old upload condition and failed after the upload job changed
`.github/scripts/test_asc_testers.py` line 167 asserted `"inputs.mode != 'testers'" in jobs["upload"]["if"]`. After the upload job's condition became `needs.gate.outputs.ready == 'true' && inputs.mode == 'upload' && needs.release-check.outputs.sha != ''`, the full pytest run failed with that AssertionError. Fixed in 1aa355c39 to assert `inputs.mode == 'upload'`.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L438","4a4609a7:L443 agent","4a4609a7:L445 tool"],"by":["claude-code"]} -->

## F-build-51202 pip-audit gate failure on Pillow CVE-2026-137940 was a shell-expansion bug; fixed by RT-12
`check_all.sh` pip-audit failed on Pillow 13.0.0, CVE-2026-137940, which has no fixed release (batch64, lead `36b14ccb2`). Cause: $(sed … pip-audit-ignore.txt) (unverified) expanded in the outer shell at the repo root, where the file was not found, so no ignore flag was passed; the guard test only read the command's text and missed it. Fix (lead RT-12, `8d784bf42`): one script reads `amika-watch-bridge/pip-audit-ignore.txt` for both the gate and CI, and a test runs it. After merging the lead, the full gate exited 0 on release-gate `ef4b8b551`.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L526 tool","4a4609a7:L659 tool","4a4609a7:L675 tool"],"by":["claude-code"]} -->

## F-release-51202 release_check.py invocation and its HOLD output on a bare clone
Run as python3 .github/scripts/release_check.py --repo <path> check --head <sha> (unverified); `--repo` goes before the subcommand, and `check` takes `--head`. On a bare clone of the lead (`lead.git`) at `5ffe331cd` it printed `RELEASE-CHECK HOLD 5ffe331cd: no release record for this commit (docs/releases has no record that could allow an upload). Write docs/releases/<build>.md first (docs/releases/README.md).` and exited 1. This HOLD is expected until a release record for the exact commit exists.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L621 agent","4a4609a7:L622 tool"],"by":["claude-code"]} -->

## F-tools-51200 A container restart kills a background check_all.sh run; rerun it from the start
A container restart stopped a background `check_all.sh` gate run, leaving a partial log. The agent restarted it with the full command in the background, writing a new log; the rerun exited 0 on `ef4b8b551`. Check the log's last line for `GATE EXIT` before trusting a gate result.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L578 agent","4a4609a7:L580 agent","4a4609a7:L659 tool"],"by":["claude-code"]} -->

## D-51202 Release-screens job dispatched by hand on the release-gate branch
Decision: dispatch Stability's release-screens job by hand with `gh api -X POST repos/nubi305/amika-watch/actions/workflows/stability.yml/dispatches`, ref `claude/v15-release-gate`, inputs jobs=release-screens, app_ref=5ffe331cd..., seed=7. Run 50974316515 appeared at once with its plan and release-build jobs.
Why: not stated. The workflow header says Stability runs nightly, by hand, or on a REQUEST.md push, and the release screens had not run yet.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L751 agent","4a4609a7:L753 tool","4a4609a7:L761 agent","4a4609a7:L762 tool"],"by":["claude-code"]} -->

## F-release-51203 Release-screens job timing on the first run
Stability run 50974316515 (app_ref 5ffe331cd): the release-build job finished 05:20 UTC; release-screens started 06:40 UTC. Its steps: 'Her mind (Qwen2.5-0.5B-Instruct q4_0, pinned) and the simulators' ended 06:41; 'No art imported' ended 06:49; 'The made-up test pack' was still running at 07:31. The job takes over an hour per pass, and its pictures are not yet checked (not measured).

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L789 tool","4a4609a7:L797 tool","4a4609a7:L846 tool","4a4609a7:L856 tool"],"by":["claude-code"]} -->

## F-release-51204 A release-check HOLD on a fetch-depth checkout is not a real verdict; bare clone gives the real one
Checked: python3 .github/scripts/release_check.py check --head FETCH_HEAD (unverified) on the agent's own checkout printed `RELEASE-CHECK HOLD: this checkout has no history to compare with (fetch-depth: 0)`. A bare clone fetched from the lead's repo gave `RELEASE-CHECK HOLD 7704343e7: no release record for this commit (docs/releases has no record that could allow an upload)`, which is the real reason. Use the bare clone.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L846 tool","4a4609a7:L854 agent","4a4609a7:L856 tool"],"by":["claude-code"]} -->

## F-tools-51201 Background watcher stops at two hours; a restart stops the watcher, not the Compile
A background watcher (while :; do ... sleep 120; done (unverified)) with timeout 7200000 ms reported it had hit its two-hour limit while the run it watched was still going (L793). The container restart at about 03:45 UTC stopped the watcher, but Compile 50963879881 stayed queued and then completed (L711, L721, L747). F-tools-3001 records 30 minutes; here the watcher ran about two hours before it stopped.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L711 tool","4a4609a7:L721 agent","4a4609a7:L747 tool","4a4609a7:L793 agent"],"by":["claude-code"]} -->
