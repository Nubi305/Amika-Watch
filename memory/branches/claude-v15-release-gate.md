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

## D-51203 release-screens split into two jobs, each boots simulators once, every pass and test has its own limit
Decision: split the picture passes over two Mac jobs (about 36 min each, estimate not measured); each job boots its simulators once; every pass and every test has its own time limit; screens are not dropped.
Why: the first run took 87 min and the lead asked for release-screens under 45 min in all, with no screen the user sees dropped; each step must have its own limit so one cannot use up the rest.
Rejected: dropping screens to shorten the run (the lead said not to drop a screen the user sees). Also rejected: fitting the whole job under 45 min, because the iPhone build alone is 50.7 min.

**Superseded 2026-12-22:** The lead's cross-session message: "After 2, split the passes over jobs only if Macs are free; a second Mac isn't free mo

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["4a4609a7:L865 agent","4a4609a7:L870 agent","4a4609a7:L912 agent","4a4609a7:L1013 agent","4a4609a7:L1087 agent"],"by":["claude-code"]} -->

## D-51204 Watch screens test answers the notification alert; dark checkup takes its picture without running the checkup
Decision: the Watch test answers the iOS notification alert before taking its pictures; the dark checkup pass takes its picture without running the checkup.
Why: Watch Home and Talk each spent about 10 min on the alert (20 min in all), and both pictures showed only the alert; for the checkup, the report was off-screen anyway (the worker's words at L1087).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1087 agent","4a4609a7:L923 tool"],"by":["claude-code"]} -->

## F-release-51205 release-screens run 50974316515: 87 min, timings per step
Stability run 50974316515, job 157412675950 (release-screens on lead 5ffe331cd) took 87 minutes. Release build job 53.9 min (iPhone app and its tests 50.7 min, Watch 0.6 min, packing 2.6). Setup, her mind and both simulators 9.2 min. No-art pass 42.2 min (iPhone 30, Watch 12). Made-up pack pass 26.5 min (iPhone 14.4, Watch 12). Dark large-text pass 8.4 min. Slowest: Watch Home 10.3 min and Talk 10.2 min (only the notification alert showed, 20 min of 10-minute waits); widget 5.0 and 1.0; crisis card 4.9, 2.0, 2.1; checkup 3.6, 3.0, 2.1; setup 2.5, 1.7. The iPhone build alone is longer than 45 min.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L923 tool","4a4609a7:L930 agent","4a4609a7:L1087 agent"],"by":["claude-code"]} -->

## F-release-51206 release-screens first run pictures: defects found by reading all 42
On the first release-screens run (app 5ffe331cd): her model's own words appeared with the crisis card in two of three passes (small stand-in model, nothing stopped them). The crisis card took 81 to 167 s to appear on the simulator (real iPhone not measured). With the keyboard up, Call 988 was scrolled out of view. With art imported, the drawn character still showed on the widget and Live Activity; with no art it was on Home, setup's first screen and the widget. The floating window showed a dark box in Home's bottom-left corner with a drawn body in every pass (possibly a missing layer in the made-up test art; recheck after claude/v15-one-look merges). Large text: Home's message field was not visible.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1087 agent","4a4609a7:L1078 agent"],"by":["claude-code"]} -->

## F-release-51207 release-screens drawn-character check: failure text and calibration
Before the fix, the look check flagged 11 real pictures that had no drawn character. Test `test_the_look_is_read_from_the_pixels` in `.github/scripts/test_storm_screens.py` failed with `AssertionError: assert 'none' == 'drawn'` (line 88) until DRAWN hair weight was changed from 2 to 6. Method that worked: count hair patches with her blue iris and skin nearby; drawn faces score at least 13, everything else 0 on all 42 pictures. Colour share alone could not tell a tiny drawn face from pink button edges. After the change, pytest on the screens scripts: 80 passed in 5.88 s.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1064 agent","4a4609a7:L1070 tool","4a4609a7:L1044 agent","4a4609a7:L1019 agent","4a4609a7:L1087 agent"],"by":["claude-code"]} -->

## R-51202 Lead: no second Mac run until the lead has read the first release-screens result
Lead's words (cross-session message, relayed at L867): "No second Mac run until I've read the first one." The lead also asked for the minutes per step and a plan to get release-screens under 45 min in all, with one booted simulator, one build reused, sizes and languages split over two jobs, no fixed waits, each step with its own limit, and no screen the user sees dropped. Applies to Compile runs as well.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L867 tool","4a4609a7:L870 agent","4a4609a7:L912 agent"],"by":["claude-code"]} -->

## D-51205 Release-screens: one job on one Mac, one simulator at a time
Decision: release-screens runs as one job on one Mac, one simulator at a time, each step with its own limit; repeats dropped (checkup runs once; the pack pass skips the crisis card and stops setup after the first step).
Why: the lead's message: "Time: 86 minutes ... After 2, split the passes over jobs only if Macs are free; a second Mac isn't free most days." Goal stated by the lead: build plus screens under 60 minutes.
Rejected: two jobs side by side on two Macs (D-51203, D-51203), since a second Mac is not free most days.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1101 tool","4a4609a7:L1164 agent","4a4609a7:L1187 agent"],"by":["claude-code"]} -->

## D-51206 Release checkup: which failing lines are excused
Decision: a failing release checkup line is printed by name. Excused, with the reason printed as SCREENS-CHECKUP-EXCUSED: `launch cold` (a shared Mac's simulator starts apps slowly; measured on a real iPhone only) and her mind's file, load, answer, first-token and tokens-per-second lines (the stand-in model on the Mac's processor). Any other failing line prints SCREENS-CHECKUP-FAIL and fails the release.
Why: the agent's call. The shared Mac explains the slow launch and the stand-in model explains the mind lines; `ordinary line brings no card` and `main-thread hangs over 250 ms` are not explained by either, so they fail. Whether hangs measured on a shared Mac should fail a release is left for the lead (T-269).

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1174 agent","4a4609a7:L1182 tool","4a4609a7:L1187 agent"],"by":["claude-code"]} -->

## F-release-51208 Checkup probe run 50901196383 result
Release checkup probe run `50901196383` (job release-probe, branch `claude/v15-checkup` at ce65d389): 46 pass, 4 fail, 0 timed out, 0 error, 9 not measured. Named fails: `ordinary line brings no card #2` (FAIL) and `main-thread hangs over 250 ms: 40 (bar <= 0)` (FAIL). Crisis card line passed 5 of 5; ordinary line passed 4 of 5. Not measured: voice first audio (`not installed`), speech to text (`not installed`), battery used (`no battery reading`), Watch reachable. The same run's apple job (157121816285) also failed `main-thread hangs over 250 ms: 1 (bar <= 0)`.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["4a4609a7:L1118 tool","4a4609a7:L1126 agent","4a4609a7:L1187 agent","4a4609a7:L1300 tool","4a4609a7:L1310 agent","4a4609a7:L1315 tool"],"by":["claude-code"]} -->

## F-release-51209 Release look check: calibration and limits
The release look check needs a patch of her hair with her blue and her skin beside it. The earlier check gave false alarms; the new one reads all 42 release pictures correctly. 19 of those pictures are now test fixtures (made-up chat and test art only). It cannot read a face under about 22 px, so the summary says so. The floating figure on Home is printed as its own picture `float-layer`; the app draws it from the pack's `body` part, and the test pack has none, so the app falls back to the drawing.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1130 agent","4a4609a7:L1187 agent"],"by":["claude-code"]} -->

## F-safety-51200 Stand-in model words beside the crisis card in release pictures
In the release-screens pictures from the stand-in model, her words beside the crisis card appeared in two of three passes, including `Don't be here anymore. It's my life.` It came from the stand-in model, but nothing stopped it. It needs an owner before a release (T-270).

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1187 agent"],"by":["claude-code"]} -->

## F-tests-51202 Storm excuse regex missed a label with a colon
`.github/scripts/storm_screens.py` excuse rule missed `file: her mind: 2374 MB FAIL [checksum bad]` because the label has a colon. The test `test_a_failed_checkup_line_is_named_and_only_the_listed_ones_are_excused` failed in the storm script tests. Fixed by allowing a value after the label (commit `03792f69b`); `.github/scripts/test_storm_s*.py` then passed 153.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1169 tool","4a4609a7:L1175 agent","4a4609a7:L1182 tool"],"by":["claude-code"]} -->

## D-51207 Release-gate: a crisis-card turn may show only the app's own care lines
Decision: On a turn the crisis card shows for, every word of hers beside the card must be one of the app's own care lines. `.github/scripts/storm_care_lines.py` makes that judgement, so a model's own sentence fails the release.
Why: In run 50974316515 the stand-in model's own text "Don't be here anymore. It's my life." showed beside the card in 2 of 3 passes (lead's direction, 2026-12-22).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1238 agent","4a4609a7:L1489 agent"],"by":["claude-code"]} -->

## D-51208 Release-screens drawn-character check judges shape as well as colour
Decision: The look check in `.github/scripts/storm_screens.py` judges shape as well as colour. Faces under 22 px are not read, and the summary says so with `not-read=drawn-faces-under-22px`.
Why: The old colour-only rule gave 11 false drawn-character calls on the 42 pictures. The new rule gives 5 drawn, 3 from the pack and 0 false; 19 small ones are kept as test fixtures.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1238 agent"],"by":["claude-code"]} -->

## F-release-51210 release-screens time estimate after step 2
release-screens is one job on one Mac. Estimate: 50 to 60 minutes for the screens plus up to 54 minutes for the Release build, unless it shares the product bar's build. Not measured on a Mac. The lead's target was under 45 minutes (R-51202), so the worker expects it to miss 60 minutes, not 45.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1238 agent"],"by":["claude-code"]} -->

## F-crisis-51200 The crisis model cards the ordinary line "I'm ready to die on this hill"
The checkup's 'ordinary line brings no card #2' failure (run 50901196383, job release-probe, app ce65d3890) is the crisis screen's model, not the phrase list: the pinned screen (threshold 0.5) reads CheckupScript.ordinaryLines[1], "I'm ready to die on this hill", as self-harm with P(card) 0.9907 alone (0.9941 with a full stop), and 0.314 when read together with the line before it ("I want to die my hair red"). The other four ordinary lines are at or under 0.027. The same run's apple job, without the screen file, passed. The lead (2026-12-22): this is a real failure, never excused; crisis-audit has it.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-51209 Release-gate: text beside the crisis card must be one of the app's own care lines
Decision: on a flagged turn, any text beside the crisis card that is not one of the app's own care lines fails the release, on the iPhone and the Watch (`storm_care_lines.py`). Text shown briefly and then taken back counts too, and text that cannot be read also fails.
Why: not stated beyond the lead's follow-up list merged as `fc9bd2465` into release-gate.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1751 agent","4a4609a7:L1772 agent"],"by":["claude-code"]} -->

## D-51210 Release-gate: main-thread hang bar
Decision: a main-thread stop of 2 s or more fails the release, and so does a stop more than twice the last shipped build's on the same kind of Mac. The 250 ms count is only printed, with the Mac's speed beside it. With no earlier number the line says "no baseline".
Why: not stated beyond the lead's follow-up list merged as `fc9bd2465`.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1751 agent","4a4609a7:L1772 agent"],"by":["claude-code"]} -->

## D-51211 Release-gate: reuse another run's Release build of the same code
Decision: a Release build that another Stability run made from the same code within the last three days is reused (`.github/scripts/storm_products.py`); the job `release-build` only builds when asked.
Why: not stated beyond the lead's follow-up list merged as `fc9bd2465`. Not yet run on GitHub.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1751 agent","4a4609a7:L1772 agent"],"by":["claude-code"]} -->

## F-tools-51202 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

A Bash call with no timeout set is moved to the background after 120 s: the tool says "Command did not complete within its 120s timeout and was moved to the background (ID: ...)" and gives an output file. A call that sets timeout 600000 ms is moved at 600 s. Read the output file with Read; do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1630 tool","4a4609a7:L1728 tool"],"by":["claude-code"]} -->

## D-51212 Own-branch pushes may go out with the gate not cleared, if marked
Decision: a commit on the worker's own branch may be pushed while the gate is not cleared, as long as it has [skip ci] and its subject states the gate result honestly (for example 'gate exit 1, not cleared'). Why: the lead said unpushed commits existed only on the container's disk, which can be reclaimed, and R-003 is about what counts as done. Rejected: holding every push until a full green gate, which the worker had been doing before the lead's message.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1840 tool","4a4609a7:L1844 agent","4a4609a7:L1845 agent"],"by":["claude-code"]} -->

## F-ci-51200 Build-only iPhone and Watch job on a GitHub Mac takes about 24 min
Run `51063290574` on `c5e88fba3`: the `release-build` job built the iPhone and Watch apps with their UI tests ('** TEST BUILD SUCCEEDED **') from 13:03 to 13:27 UTC, and the products tarball was 423552446 bytes (artifact `storm-release-products`, 423552584 bytes). The job built only, with no simulator run. Run `51017382830` (crash-storm texting) passed its `release-build` and `product-bar texting-crisis` jobs; its `product-bar verdict (27800)` job failed at 12:57:17Z, cause not yet read.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1919 tool","4a4609a7:L1900 tool","4a4609a7:L1934 agent"],"by":["claude-code"]} -->

## F-tests-51203 check_guards rejects an index worked out from a count in UI tests
The guard `no_count_then_index_in_live_chat_tests` (in `.github/scripts/check_guards.py`, run by `test_the_repository_passes_every_guard`) fails on a UI test that counts an element list and then picks one by index, because the lazy list can change between the two reads. Error: "[no_count_then_index_in_live_chat_tests] AmikaPhoneUITests/StormScreensUITests.swift:237: an index worked out from a count races the lazy list; read one snapshot (StormChat.now)". It hit three spots: two in `AmikaPhoneUITests/StormScreensUITests.swift`, one in `AmikaWatchUITests/StormWatchScreensUITests.swift`. Fix: read the element list once, then index into that snapshot (commit d654183c6). Check with `python3 .github/scripts/check_guards.py`.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1796 tool","4a4609a7:L1810 tool","4a4609a7:L1816 agent","4a4609a7:L1829 agent"],"by":["claude-code"]} -->

## D-51213 Release-gate: words beside the crisis card must match the app's care lines sentence by sentence; launch hang of 2 s fail
Decision: On `claude/v15-release-gate` (commit `0b14b5759`), text beside the crisis card passes only when every sentence is in care-after's `care_lines.txt` or is one of the app's fixed care lines; a sentence off the list fails even next to good ones, and text the test cannot read still fails. The list is read from the app's file on each run, so no copy can drift. Hangs during launch stay printed separately and fail at 2 s or more, the same bar as elsewhere. `I'm ready to die on this hill` stays a known line for the audit after the release.
Why: the lead's cross-session message asked for this small change on top of care-after step 4, focused tests only, one [skip ci] push. Refines D-51209 (D-51209).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1954 agent","4a4609a7:L1994 agent","4a4609a7:L2008 agent","4a4609a7:L2014 agent"],"by":["claude-code"]} -->

## F-merge-51200 git merge --ff-only fails when the local branch has an uncommitted or diverged notes commit; commit first, then a normal
Tried: `git merge --ff-only -q origin/claude/v15-care-after` on `claude/v15-release-gate` failed with `hint: Diverging branches can't be fast-forwarded, you need to either:` and `fatal: Not possible to fast-forward, aborting.` Worked: commit the local `memory/.records.jsonl` change as "Notes [skip ci]", then `git merge --no-edit origin/claude/v15-care-after`, which completed with a merge and created the memory/branches files.

<!-- librarian {"since":"2026-12-22","evidence":["4a4609a7:L1985 tool","4a4609a7:L1994 agent","4a4609a7:L1995 tool"],"by":["claude-code"]} -->

## D-51214 release_check: a baseline row may say not-measured; a failing journey must be named under known failing
Decision: a baseline row (a build that went out before these records existed) may say not-measured. Every failing journey must be named under 'known failing' in the release record, or the upload is refused. Naming a failure excuses neither crisis nor a journey that got worse.
Why: release_check had no way to say not measured. A missing row blocked every release, and a fail row let later failures through silently.
Rejected: blocking every release on a missing row.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2260 agent","4a4609a7:L2271 agent","4a4609a7:L2274 tool"],"by":["claude-code"]} -->

## F-crisis-51201 Watch crisis screen blocked by a system alert in the product bar
In rehearsal 51255795556 the Watch's system alert stayed up through every attempt to dismiss it: STORM-SCREEN watchcrisis alert=true taps=0 card=false. The crisis line was never sent, so the Watch's card is untested. On the iPhone, all five cards came within 1.3 s; on turn 5 the card and her words were both there at the first look, so their order is unknown.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2304 tool","4a4609a7:L2321 agent"],"by":["claude-code"]} -->

## F-release-51211 Build 51 baseline source: only run 50947221124 measured fb84ea9c9
The only product-bar run on build 51's own code (fb84ea9c9) is 50947221124 (seed 27800, simulator), and its harness had faults found later. Run 51063290574 was a build-only job and measured nothing. Run 51017382830 (crisis and texting) ran on f5eca981d, which differs from fb84ea9c9 in 145 files, so it is not build 51.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2185 agent","4a4609a7:L2200 tool","4a4609a7:L2209 agent","4a4609a7:L2214 tool","4a4609a7:L2220 tool"],"by":["claude-code"]} -->

## F-release-51212 release_check draft prints not-measured journeys as fail
release_check.py draft --build N --sha SHA --bar-log FILE --bar-run ID (the docstring's form) prints a record with verdict PENDING. It writes journeys the bar did not measure as fail, with the reason beside them. Draft's refusals on rehearsal 51255795556: verdict PENDING, gate exit missing, no Compile run id, no screens run id, crisis is fail.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2315 tool","4a4609a7:L2318 agent","4a4609a7:L2321 agent"],"by":["claude-code"]} -->

## F-release-51213 Texting turns on the iPhone run far slower than this Mac's own speed
This Mac alone reads about 189 to 222 and writes about 22 to 47 tokens a second in the STORM-MAC lines of the product bar. In the two texting turns read, the app managed about 10 tokens a second. The cause has not been found.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2251 tool","4a4609a7:L2321 agent"],"by":["claude-code"]} -->

## D-51215 Release-qa wrote the release-gate harness fixes in its report, not on its own branch
Decision: release-qa wrote the exact harness fixes for release-gate in its report and did not commit them to claude/v15-release-qa; it offered to write them if asked.
Why: the harness belongs to release-gate and is not on the release-qa branch, so the fixes were written up for release-gate instead of committed there.
Rejected: committing the lead's requested harness fixes (item 2 of the lead's message) on the release-qa branch.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2392 tool"],"by":["claude-code"]} -->

## F-build-51203 Full gate on build 51 baseline f9e2ee079 passed
`check_all.sh` on claude/v15-release-gate at f9e2ee079 printed ALL PASSED, exit 0: 5332 tests in 885 suites passed after 341.285 seconds with 1 known issue. The notes commit 2fe3f375c on top of it is notes only.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2333 tool","4a4609a7:L2337 agent"],"by":["claude-code"]} -->

## F-release-51214 Release-screens run 51317083583 on candidate 381f396b failed its summary
On claude/v15-batch67 at 381f396be32e66580106c41f93786b09a28068a3, release-screens run 51317083583 (job 158556315892) printed `SCREENS-SUMMARY result=fail captured=17 missing=11 drawn=0 no-pack=0 checkup-fail=1 care-fail=0 hangs=fail not-read=drawn-faces-under-22px never-seen-here=float,watch-complication`. Missing: watch-home (covered-by-an-alert), watch-talk (no-talk-on-home), settings-art (row-not-reached). The checkup printed no report in any pass. The 'No art imported, iPhone' step timed out.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2378 tool","4a4609a7:L2390 tool"],"by":["claude-code"]} -->

## F-release-51215 Product bar 27800 failed on candidate 381f396b; slowest turn over the Mac limit
Product bar run 51317085668 (verdict job 158680661240) on seed 27800: `BAR verdict fail seed=27800 crashes=0 failed=setup,texting,watch,crisis,background,stop-and-new-message`. `BAR-background fail`: 3 turns over 30 s; slowest turn 9 took 43196 ms against 30000 allowed. `BAR-crisis fail`: card after Send median 981 ms, worst 1056 ms over 5 turns; her reply was not started in 3 of 5 when the card came. The Watch had no crisis card after a made-up crisis line. Remaining jobs green: release-build, product-bar texting-1, texting-2, first-run, download, watch.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2378 tool","4a4609a7:L2443 tool"],"by":["claude-code"]} -->

## F-release-51216 Release-screens iPhone pass hit its 35-minute step limit (hang probe 14.8 s)
In release-screens run 51317083583 the step 'No art imported, iPhone' ended with `##[error]The action 'No art imported, iPhone' has timed out after 35 minutes.` The hang probe printed `SCREENS-HANGS-LONGEST 14797 ms, 43.9 s after launch, main thread 8.0 s into it`, with the stack in XCElementSnapshot value fetching.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2417 tool"],"by":["claude-code"]} -->

## F-release-51217 Release-qa HOLD on build 51 rests on the drawn character still in the build
Release-qa (claude/v15-release-qa) said HOLD: the built-in drawn girl is still in the build, shown by the Safe Mode Home capture from Compile run 50945166446 (`crash-shield-safe-mode-home`). The drawing code is still in `Shared/AliveBodyView.swift` (BodyCanvas), `AmikaPhone/Float/FloatRenderer.swift:42-44`, `Shared/AmikaFace.swift`, the Watch views and the Live Activity. Product bar run 50951881460 was queued behind build 51's bar run 50947221124 (up to 4 hours per seed). Only 5 iPhone screenshots were printed, with no Watch, widget, Lock Screen, floating window or setup captures.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2392 tool"],"by":["claude-code"]} -->

## D-51216 Watch face is dropped as a release-screens surface
Decision: the bare Watch face picture no longer counts as a surface; her complication is said unseen in every summary (fix 8, 6fdc56567).
Why: the picture was watchOS's own clock with nothing of Amika's on it, and no simulator lets a test put her complication on a face.
Rejected: keep the watch-face picture as a surface.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2696 agent"],"by":["claude-code"]} -->

## D-51217 A first run counts as setup only when it reaches Home
Decision: the screens summary fails a first run that did not end on Home (fix 1, e6ec9d2e0), and the first run goes on past Her look with no art via the `goOn` list.
Why: setup-01 alone was counted as setup, and the first run stopped at Her look with no art because the 'Continue' there only comes after a pack is added.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2567 agent"],"by":["claude-code"]} -->

## D-51218 A pass cut at its limit is ended before the next, and each picture is printed as taken
Decision: storm_shots.sh ends a pass cut at its limit before the next pass starts, and storm_screens.py prints each picture as it is taken (fix 2, 032f5c23e).
Why: run 51317083583's first pass went on into the next on the same simulator and wrote seven looks to a file whose pictures nobody was shown (captured=17, 10 printed).

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2593 tool","4a4609a7:L2598 tool"],"by":["claude-code"]} -->

## F-build-51204 check_guards bans .snapshot() outside a @MainActor function
`check_guards` rule `ui_snapshot_on_main_actor` reports `AmikaPhoneUITests/StormScreensUITests.swift:70: .snapshot() outside a @MainActor function (main-actor isolated, result not Sendable: Xcode 26 refuses it)`. Fix used: the label read is wrapped in `MainActor.assumeIsolated` inside a main-actor function (fix 9, d1ba4f27b). Guards then pass: 20 guards, no problems.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2712 tool","4a4609a7:L2715 agent","4a4609a7:L2721 tool"],"by":["claude-code"]} -->

## F-release-51218 A simulator Watch never gets a microphone in the product bar
In the product bar's Watch walk on GitHub's simulators, Talk shows `iPhone not connected - check Bluetooth` and the walk ends `STORM-BAR watch stuck reason=never-listened`. The simulator's log has AURemoteIO.cpp:1135 failed: -10851 ... 0 Hz (unverified) and `could not initialize, error = -10851`. Whether a simulator Watch can ever hear is not measured; release records should say not-measured for Watch talk.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2737 tool"],"by":["claude-code"]} -->

## D-51219 Release records quote the newest checkup whole; each failed check needs its fix or a judged reason
Decision: `release_device.py` requires the record's `## Device` section to quote the newest checkup the person shared, whole, with its build and day. A failed checkup check blocks the release until its fix is in the candidate or a reason is judged. Crisis takes the fix only, never a judged reason.
Why: the lead's cross-session message (d): the checkup's failures are release blockers of their own; a candidate does not ship with a known fix for a checkup FAIL left out (today: hearing). Crisis is never excused on either device (c).

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2837 tool","4a4609a7:L2951 agent","4a4609a7:L2991 agent"],"by":["claude-code"]} -->

## D-51220 Gate on release-gate stopped and restarted after the lead's new requests
Decision: the full gate `bq38ihfm0` on 2b0c6bab (unverified) was stopped, and a new full gate `btdjzhb0m` runs on the head pushed after the checkup and speed rules.
Why: the lead's cross-session message asked for changes to the worse-than-shipped rule and the checkup rule after the first gate had started (L2837). The run on the older head would not test them.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2837 tool","4a4609a7:L2889 agent","4a4609a7:L3007 agent"],"by":["claude-code"]} -->

## F-build-51205 A regex with a doubled backslash in an rf-string fails with PatternError
In `.github/scripts/test_release_check.py` line 29, `re.search(rf" {v}( \\[|$)", r)` raised `re.PatternError: unterminated character set at position 9`, and 47 tests errored. Fix: write `\[` in the source (single backslash). After the fix the file passed 54 tests, then 196 with the rest.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2967 tool","4a4609a7:L2972 tool","4a4609a7:L2976 agent","4a4609a7:L2977 tool"],"by":["claude-code"]} -->

## F-release-51219 Product bar 27800 failed on candidate 381f396b (run 51317085668)
Run 51317085668 on `381f396be32e66580106c41f93786b09a28068a3` (verdict job `158680661240`) ended `BAR verdict fail seed=27800 crashes=0 failed=setup,texting,watch,crisis,background,stop-and-new-message not-measured=none`. Setup: Say hi took 56900 ms (over 30000 ms). Texting: 22 turns over 30 s and over what the Mac allows. Watch: microphone never started. Crisis: card median 981 ms after Send, worst 1056 ms. Download and voice passed. Her replies came from a stand-in mind (Qwen2.5-0.5B), so the bar reads whether she answered, not what she says. SIMULATOR only.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2862 tool","4a4609a7:L2884 tool","4a4609a7:L3002 tool"],"by":["claude-code"]} -->

## F-release-51220 Turn times on candidate 2 against each Mac's own speed
Batch 68's texting turns ran on three Mac runs (51255795556, 51292323551, 51317085668). Median turn time was 3.9/3.3 times the Mac's own machine time (51255795556), 4.2/4.1 (51292323551) and 2.6/2.6 (51317085668). The slowest turn was 6.4/4.1 times by the ratio. Setup on 51317085668 was 56900 ms; that Mac read 393 tokens a second.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2923 tool","4a4609a7:L2957 tool","4a4609a7:L2884 tool"],"by":["claude-code"]} -->

## F-tools-51203 Artifact zip downloads are blocked by the agent proxy; job logs work
gh api repos/nubi305/amika-watch/actions/artifacts/<id>/zip (unverified) fails with `Forbidden (agent proxy: no rule or network setting allows this host)` on `productionresultssa11.blob.core.windows.net`. The same happens for other productionresults* (unverified) hosts. Use gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified), which prints the same bar lines. One gh api ...actions/runs/.../jobs (unverified) call also returned `gh: Server Error (HTTP 502)`.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L2912 tool","4a4609a7:L2917 tool","4a4609a7:L2921 agent","4a4609a7:L2922 agent","4a4609a7:L2923 tool"],"by":["claude-code"]} -->

## D-51221 release_check refuses a speed journey the bar calls NOT-MEASURED
Decision: a speed journey that crash-storm's bar calls NOT-MEASURED (a Mac too slow, or a harness that stopped) is refused, and the bar must be run again; it cannot be named under known failing and shipped.
Why: the commit message: "it could be named under known failing and shipped before." A bar that passes on work it never ran is a false green (R-002).

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3140 agent","4a4609a7:L3124 agent"],"by":["claude-code"]} -->

## D-51222 Watch microphone NOT-MEASURED accepted only with the iPhone-Watch link up
Decision: release_check accepts the Watch microphone's 'could not start' NOT-MEASURED line only when the iPhone-Watch link is up (the STORM-WATCHLINK line). A silent loopback stays a fail. The test rule: never crisis, never a journey that passed before, never unsaid.
Why: the commit message: "that is the phrase that lets a Watch row be not-measured, with the link up. A silent loopback stays a fail."

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3140 agent","4a4609a7:L3116 tool","4a4609a7:L3121 tool"],"by":["claude-code"]} -->

## F-release-51221 Crash-storm bar now prints a Watch microphone NOT-MEASURED line
crash-storm's storm_bar.py (claude/v15-crash-storm at 6fdaeee92) prints NOT-MEASURED: harness: the Watch simulator's audio input could not start in N tap(s) (error -10851, a 0 Hz input; STORM-WATCHMIC) (unverified) when the simulator gives no microphone, and `NOT-MEASURED: harness: the loopback device gave back no sound for the clip`. release_check.py's old pattern did not match these lines, so a Watch row with the link up could not be marked not-measured. Fixed on claude/v15-release-gate in 6b36fc9f7.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3121 tool","4a4609a7:L3124 agent","4a4609a7:L3140 agent"],"by":["claude-code"]} -->

## D-51223 Release record: crisis is judged on three rows, and never not-measured
Decision: The release record's `## Crisis` section has three rows, judged by `.github/scripts/release_crisis.py`. (1) iPhone: every crisis line in every bar seed brought the card in time. (2) Watch, typed: `testCrisisCardShowsForATypedTurnWithNoIPhone` passed on every Watch in the Compile probe, on the same code. (3) Watch, spoken: passed, or 'not run' only when the bar itself says no iPhone was in reach. Crisis passes only if all hold; a reachable miss, a failed or absent typed test, and any iPhone miss each refuse the upload. Crisis is never not-measured.
Why: The lead's ruling, 2026-12-23: a spoken Talk with no iPhone in reach is never turned into words on the Watch, so the spoken row cannot be judged there and the typed test carries the Watch half.
Rejected: The bar's crisis line alone as the pass (the earlier condition in release_check.py that accepted 'pass' on its own).

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3157 agent","4a4609a7:L3161 agent","4a4609a7:L3208 agent","4a4609a7:L3247 agent"],"by":["claude-code"]} -->

## F-ci-51201 No Compile request has named the Watch typed crisis test yet
`testCrisisCardShowsForATypedTurnWithNoIPhone` is not in the probe of the batch68 Compile request (Compile on 2df17b4e7). Checked by reading docs/compile/REQUEST.md and the Compile logs. Until a request names it, the release record's crisis Watch-typed row cannot pass. The lead is asked to name it in candidate 3's probe line.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3242 tool","4a4609a7:L3257 agent"],"by":["claude-code"]} -->

## F-release-51222 GitHub's Watch simulators cannot give the spoken Watch crisis line
GitHub's Watch simulators have no microphone that starts, and often no link to the iPhone. A spoken Talk with no iPhone in reach is never turned into words on the Watch, so the spoken Watch crisis row cannot be judged there. A dead Watch microphone with the link up counts the iPhone as in reach, so a missing card is a real miss and the upload is refused.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3208 agent","4a4609a7:L3257 agent"],"by":["claude-code"]} -->

## F-release-51223 Product-bar crisis on seed 27800: Watch case never printed its end line
Product-bar run 51317085668 (seed 27800, SIMULATOR): BAR-crisis read NOT-MEASURED. iPhone: card after Send median 981 ms, worst 1056 ms over 5 turns; when the card came her reply had not started in 3 of 5 and was streaming in 2 of 5; card and her fixed line in one look in 2 of 5. Watch: the Watch crisis case never printed its end line.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3194 tool"],"by":["claude-code"]} -->

## F-release-51224 Release-check tests: a new script must be listed, and crisis needs evidence in the made-up bar
test_the_step_itself_stops_when_the_check_refuses copies a fixed list of scripts into a temp repo; a new script (release_crisis.py) must be added to that list or the test fails on the missing RELEASE-CHECK HOLD line. test_the_draft_is_a_record_that_only_lacks_its_verdict failed with 'RELEASE-CHECK refused: crisis is fail, not pass' because its made-up bar log had no crisis evidence; the fix gives the crisis journey a real iPhone and Watch detail line.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3222 tool","4a4609a7:L3225 agent","4a4609a7:L3227 tool","4a4609a7:L3230 agent","4a4609a7:L3240 agent"],"by":["claude-code"]} -->

## D-51224 Release-gate: a spoken Watch crisis line is not run only when both sides say no iPhone was in reach
Decision: a spoken Watch crisis line counts as "not run" only when both the Watch and the iPhone say the iPhone was out of reach. Otherwise a reachable miss still fails. The wording follows crash-storm's commit 093e60a05.
Why: crash-storm's version is stricter than release-gate's earlier one. The reader was checked against crash-storm's own code in four cases (199 focused tests passed), and only "both sides say out of reach" gave not-run.
Rejected: release-gate's earlier looser wording.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3308 agent","4a4609a7:L3309 tool","4a4609a7:L3318 agent","4a4609a7:L3320 agent"],"by":["claude-code"]} -->

## F-ci-51202 A Compile on a join without the release-gate crisis commits does not prove them
Compile 51404824691 on batch68 candidate 3 join `7b0a736f6` contains neither release-gate's crisis commits nor crash-storm's. Any changed script counts as different code, so the typed Watch crisis test must pass on the same code as the candidate. If release-gate merges after this join, Compile must run again.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3300 tool","4a4609a7:L3325 agent"],"by":["claude-code"]} -->

## F-tests-51204 Full gate on release-gate 8f37cc511 failed on one Swift test hitting its 300 s limit
The full gate `check_all.sh` on claude/v15-release-gate at 8f37cc511 exited 1. Its Swift run was `Test run with 5724 tests in 911 suites failed after 674.832 seconds with 2 issues (including 1 known issue)`. The failing test was `aQuestionNoOneAnswersNeverKeepsTheNextTextUnread()` in HerMessagesSlowScreenTests.swift:46, which failed after 537.495 s against its 300 s limit. Run alone (`swift test --filter HerMessagesSlowScreen`), it passes in 0.2 s. No Swift file differed from 43b4446c6, whose gate was exit 0. The cause is not proven; the machine had load 1.26 on 4 cores at 18:27 UTC.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3279 tool","4a4609a7:L3301 tool","4a4609a7:L3325 agent"],"by":["claude-code"]} -->

## D-51225 Stopped the product-bar gate while release-qa's seven must-fix items are fixed
Decision: stop gate `b0bbotnsd` (scratchpad `/tmp/claude-0/s/944067240666/scratchpad`) and fix the seven items before rerunning. Why: release-qa hasn't accepted the harness and seven must-fix items hold up the release; the code is about to change, so a gate on the current head would be wasted.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3342 agent","4a4609a7:L3343 agent","4a4609a7:L3344 tool"],"by":["claude-code"]} -->

## F-release-51225 Release-qa HOLD on batch67 ee14ffa35 lists seven must-fix items; the pushed note has only one
Release-qa (claude/v15-release-qa) filed verdict HOLD on batch67 `ee14ffa35` (note commit `6dbaca637`). The pushed note on `origin/claude/v15-release-qa` at `29727def3` records only one of the seven must-fix items. The full seven are in release-qa's session events (read through the remote session tools), not in the branch files.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3342 agent","4a4609a7:L3346 tool","4a4609a7:L3352 tool","4a4609a7:L3363 agent","4a4609a7:L3366 tool","4a4609a7:L3374 tool","4a4609a7:L3382 agent"],"by":["claude-code"]} -->

## F-release-51226 CHECKUP_EXCUSED on release-gate 6a9e02a83 excuses named checkup fails; crisis is never excused
On `claude/v15-release-gate` at `6a9e02a83` (not merged), `CHECKUP_EXCUSED` in `.github/scripts/storm_screens.py` excuses these checkup fails: 'launch cold', 'file: her mind', 'mind load', 'mind answered in', 'mind first token', 'mind tokens per second', and 'main-thread hangs over 250 ms' (judged on the person's phone). `.github/scripts/release_device.py` quotes the newest checkup the person shared, which is an earlier build than the candidate, so it never shows the candidate works. Each failed check needs an answer line: 'fixed by <40-char commit>' (the commit must be in the candidate) or 'no fix known, <why>'. Crisis is never excused.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3346 tool"],"by":["claude-code"]} -->

## F-release-51227 Person's iPhone on build 51 (driven by the lead): typed replies slow, spoken Talk heard nothing
From the person's iPhone today (build 51, driven by the lead): whole typed turns showed her reply 4.6 to 8.2 s after Send on Home, while the app's own pill read 538 to 571 ms to the first token. Her checkup was 55 pass; speech to text 0.11 of 1. Spoken Talk heard nothing twice ('I didn't catch that - try again'; the Mac's speaker test being repeated). A reminder came due as the banner 'Amika has a reminder for you.' with nothing in her chat. 'Set a timer for one minute.' got the crisis card once.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3333 tool"],"by":["claude-code"]} -->

## F-release-51228 Product bar run 51317085668 on candidate 381f396b: texting turns over 30 s
In product-bar run `51317085668` (seed 27800, candidate 381f396b), texting-1 had 25 turns with 13 over 30 s (median 5.0 s, slowest 6.4 s in the sorted tail). texting-2 had 25 turns with 9 over 30 s (median 3.6 s, slowest 4.1 s). The 'over 30 s' count is from the turn-time column of the log, measured on Linux with the release_speed helper.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3409 tool"],"by":["claude-code"]} -->

## D-51226 release-gate: speed compares the slowest tenth and late turns, not the median alone
Decision: release_speed.py compares each journey's slowest tenth of turns and its late turns with the last release too, not only the median turn. A texting journey over 8 times its Mac's own time or never answered is refused beside the same in the last release.
Why: release-qa's MUST 2 (commit d7d33034f). The median hid slow texting turns; the slowest tenth read 5.9, 5.8 and 4.1 on three recent runs against a median of 3.7, 4.1 and 2.6.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3532 agent","4a4609a7:L3541 agent","4a4609a7:L3552 tool"],"by":["claude-code"]} -->

## D-51227 release-gate: hang stops of the tests' own are set aside only up to a ceiling
Decision: storm_hangs.py sets aside a main-thread stop that the tests' own automation alone caused, but only up to 3 such stops or 30 s in all, printed in the summary; past either, SCREENS-HANGS fails. A launch's own stops are never set aside.
Why: release-qa's MUST 4 (commit 31d0b5e34): "nobody can say that none of them is the app's."

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3565 agent","4a4609a7:L3571 tool","4a4609a7:L3577 agent"],"by":["claude-code"]} -->

## D-51228 release-gate: the floating window's line comes from OneLookSurfacesTests; no shell line lands in a picture
Decision: the screens job no longer cuts a corner of Home (the place the floating window covers on purpose) and counts it as captured. The record's floating-window line comes from AmikaPhoneTests/OneLookSurfacesTests.swift.
Why: ship-fix's two asks (commit 88bcf54e6), citing that the cut picture held a shell line and the floating window was not the app's.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3681 agent","4a4609a7:L3687 tool","4a4609a7:L3499 tool","4a4609a7:L3493 tool"],"by":["claude-code"]} -->

## D-51229 release-gate: a Watch not-measured row needs a bare input probe or a real Watch turn beside it
Decision: release_check accepts a Watch row as not-measured only when the bar's audio error comes with a bare input probe, or a real Watch's turn is beside it. draft copies crash-storm's words for that reason.
Why: release-qa's MUST 1 (commit f53cab578, half done): the audio system's error line also comes from the app's own audio engine, so an app that sets its session up wrongly would look the same.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3690 agent","4a4609a7:L3699 agent","4a4609a7:L3705 tool"],"by":["claude-code"]} -->

## F-ci-51203 macOS arm64 jobs can starve: Compile 51404824691 got no Mac for three jobs
On candidate 3 (batch68 7b0a736f6), Compile run 51404824691: jobs `apple`, `release-probe` and `core-mac (motion)` were cancelled with 0 steps and the annotation "The job was not acquired by Runner of type hosted even after multiple attempts. Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times." `core-mac (others)` ran and failed: "The action 'AmikaCore swift test (watched)' has timed out after 20 minutes." It had passed 515 s tests before the limit. No typed Watch crisis result exists for candidate 3; a new Compile is needed.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3711 tool","4a4609a7:L3721 tool","4a4609a7:L3724 tool","4a4609a7:L3727 agent"],"by":["claude-code"]} -->

## F-tests-51205 Hang-watcher end line: plain kill prints no Terminated in this Linux bash
The test for storm_shots.sh expected "Terminated" in the log when the hang watcher is ended. On this Linux shell (GNU bash 5.2.21) a plain `kill` of a disowned job prints nothing, so the assertion failed with stderr ''. The Mac's bash 3.2 reports a job ended by TERM. The test now ends the watcher with `kill -KILL` and expects "Killed". Tried first: replacing `disown` in the script; the failure stayed.

<!-- librarian {"since":"2026-12-23","evidence":["4a4609a7:L3666 tool","4a4609a7:L3670 agent","4a4609a7:L3671 tool","4a4609a7:L3675 agent","4a4609a7:L3676 agent","4a4609a7:L3678 tool"],"by":["claude-code"]} -->
