---
title: Notes from branch claude/v15-review-58
type: branch-notes
branch: claude/v15-review-58
---
# Notes from branch `claude/v15-review-58`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-ship-66500 Crash-intake f2ccd268c review (review-58): NOT YET, three MUSTs on what reaches the public log and issues
Review-58 (read-only, Fable) of claude/v15-crash-intake at f2ccd268c: verdict NOT YET.
M1: free text from the crash log reaches the public job log, and some reaches the issue. Termination reasons, `asi` text, exception reason, subtype, codes and queue are printed as they come (asc_crashes.py:128-136, 183-185, 260-265, 304-308; printed at 364-372; crash_watch.py:436-437). The issue title and body take exception type, signal, image names and frame text verbatim (crash_watch.py:194-198, 277-278). Probe: 'she said her sister Maria is sick', "Rodny's iPhone" and '9:41 AM' in `asi` all reached the log.
M2: crash_watch.py:212-214 stores sha256(build@createdDate)[:16] in the state marker, so the time of day is recoverable in at most 86,400 guesses (the probe got 10:00:00Z in 36,001).
M3: no cap on issues opened per run (plan_issues crash_watch.py:306-334; apply_issues :381-384). Ten new signatures gave ten issues in one run; --newest accepts up to 999 (crash-watch.yml:89).
SHOULD: S1 a build string that fails the check is counted again every run (crash_watch.py:309, 313-315); S2 a frame can carry a fake key marker and a backtick-filled frame closes the code fence (:45, 302, 261, 276-281); S3 any issue labelled crash with a key marker is adopted and its body rewritten unchecked (:300-304, 287-295, 284).
What passed: the 58 tests in test_asc_crashes, test_crash_formats, test_crash_watch and test_testflight_workflow; the testflight.yml job conditions; least privilege (contents read; ke…

<!-- librarian {"since":"2026-12-21","evidence":["9972081d:L49 agent","9972081d:L58 tool","9972081d:L60 tool","9972081d:L62 tool","9972081d:L104 tool","9972081d:L118 tool","9972081d:L127 tool","9972081d:L132 tool","9972081d:L141 agent","9972081d:L153 agent"],"by":["claude-code"]} -->

## F-ship-66501 Crash-intake scrub: which rules no test guards (round 6, a2066e88f)
Round 6 mutation run (each rule turned off in a scratch copy): silent, so no test fails, for the reader's e-mail, UUID, 8-16 UDID and IPv4 patterns (`asc_crashes.py:45-52`); `_DIGITS` and the underscore UDID pattern (`crash_watch.py:287`, :263 (unverified)); the final scrub in `render` (`asc_crashes.py`); issue_scrub in the reader's run and the reader's scrub inside issue_scrub (`crash_watch.py:294`); the day in a folder report's crash id (`crash_watch.py:248`). IPv6/MAC and 32+ hex are now caught by `test_the_readers_scrub_blanks_long_hex_and_mac_addresses`. Every other rule turned off fails at least one test. Round-1 list superseded.

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["9972081d:L132 tool","9972081d:L228 tool","9972081d:L246 agent"],"by":["claude-code"]} -->

## F-tools-66500 A cloud review session cannot send a message to the lead's session
The reviewer's send_message to the lead's session (session_01E2Fzvjg9MPV57DYBrUApSA) failed: elevated_session_untrusted_device: a message from a cloud session into one that has or had one of its owner's computers attached ... is allowed only for a session that may reach its owner's other sessions, and this one may not. (unverified) Nothing was sent. What worked instead: the full report was returned as the reviewer's final message. The owner can send it from a trusted device.

<!-- librarian {"since":"2026-12-21","evidence":["9972081d:L141 agent","9972081d:L145 tool","9972081d:L153 agent"],"by":["claude-code"]} -->

## F-ship-66502 Crash-intake round 6 (a2066e88f) review: MERGE, no MUSTs; SHOULDs S-a to S-c and S8 still open
Read-only review-58 of `claude/v15-crash-intake` at `a2066e88f` (round 6, supersedes the round-1 NOT YET in F-ship-66500). Verdict: MERGE, no MUSTs. M1 closed: a planted sentence, "Rodny's iPhone" and "9:41 AM" in every free-text field and an own frame reached neither the issue nor the log, except S-b. M2 closed: the createdDate guess over all 86,400 seconds finds nothing; the mark is a hash of the submission id (`crash_watch.py:242-248`). M3 closed: 10 signatures open 3 issues a run (3, 6, 9, 10, then steady). Open SHOULDs: S-a no app record raises ValueError (`crash_watch.py:97`, `:536`) instead of printing TFCRASH-ERROR; S-b frame symbols still pass one plain word or words joined by punctuation (`asc_crashes.py:113-122`); S-c mixed-case opaque ids, 11-digit numbers and bare names still pass; S8 `testflight.yml` still uploads no artifact, so symbolication from runs cannot happen yet. A probe also leaked the mangled team id `$s5Amika4teamZ9Y8X7W6V5Vv`. The 101 tests in six crash and workflow files pass. Not checked: the real API's fields and limit ceiling, and the symbolizer on ubuntu-latest.

<!-- librarian {"since":"2026-12-21","evidence":["9972081d:L178 agent","9972081d:L184 tool","9972081d:L194 tool","9972081d:L200 tool","9972081d:L210 tool","9972081d:L219 tool","9972081d:L246 agent"],"by":["claude-code"]} -->

## D-66500 crash-shield: KSCrash 2.6.1 through its Recording product only, local-only (D-27808)
Decision: KSCrash 2.6.1 (MIT) is linked only through its Recording product, in the iPhone app and the Watch app (project.yml, compile condition AMIKA_NATIVE_CRASH). Nothing is sent anywhere; the crash report stays in the ShieldReport the person sees first and shares by their own tap.
Why: not stated in the transcript; the code comments cite D-27808 as the local-only rule.
Rejected: not stated.
Status: the reviewer is still checking that the Recording product has no sender (T-268).

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L320 tool","9972081d:L346 tool","9972081d:L353 tool"],"by":["claude-code"]} -->

## F-crash-66500 KSCrash 2.6.1 source and products
git clone --depth 1 --branch 2.6.1 https://github.com/kstenerud/KSCrash.git (unverified) worked from this session. Its Package.swift products are Reporting, Filters, Sinks, Installations, Recording, RecordingCore, DiscSpaceMonitor, BootTimeMonitor, DemangleFilter, Profiler, Monitors and Report. The reporter records crashes but sends none unless a sink is set (KSCrash.h: 'will not send any crash reports unless a sink is set').

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L329 tool","9972081d:L346 tool","9972081d:L353 tool"],"by":["claude-code"]} -->

## D-66501 Crash-shield review verdict: MERGE claude/v15-crash-shield 95c69ab6e into the lead
Decision: MERGE claude/v15-crash-shield 95c69ab6e (code 444286d8b) into lead fb84ea9c9 as a fast-forward (0 behind). Six SHOULDs stay open: S1 scrub lets non-code text through (NativeCrash.swift:109-124); S2 import guard skips every second import line (check_guards.py:313); S3 no test for re-cleaning freezes from the wire or a file; S4 no test pins the two config lines that keep memory contents and console text out of KSCrash's report (NativeCrashCatcher.swift:40-41); S5 no guard on the exact KSCrash pin; S6 probe wakes when idle. Why: no MUST found; the gate failed only at pip-audit, which fails on the lead's own pin too (see the pip-audit finding), so the merge waits for the pillow bump, not for this branch.

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L667 agent"],"by":["claude-code"]} -->

## F-crash-66501 Crash-shield plant test: personal text in symbol and image names gets through, glued
Planted made-up personal text in every KSCrash field the app does not read (exception reason and userInfo, thread and queue names, user and system sections, console log, diagnosis, object_path, notable addresses): none reached ShieldReport text or JSON. Planted in a symbol or image name, text does get through glued, e.g. `shesaidhersisterMarisolissick…`, `1(305)555-0142`, `marisol.qexample.com`, `UsersmarisolqLibrary…`. Bare UUID, UDID, long hex and IPv4 become `<id>`. Images are the last path component only (AmikaPhone/Services/PhoneFreezeProbe.swift:187 (unverified), KSCrash `object_name`). Test run: 10 issues, `plantedTextNeverReachesTheReport()` at ZZPlantTests.swift:69:17 (scratch copy only, removed afterwards). Open as SHOULD S1 (NativeCrash.swift:109-124).

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L544 tool","9972081d:L552 agent","9972081d:L560 agent","9972081d:L565 agent","9972081d:L667 agent"],"by":["claude-code"]} -->

## F-crash-66502 KSCrash watchdog monitor left off; freeze probe reading
Reviewer's reading (not measured): the KSCrash watchdog monitor suspends every thread (KSCrashMonitor_Watchdog.c:284) and then notify reaches calloc (KSCrashMonitor.c:175); a suspended thread holding the allocator lock would stop the app for good, so the monitor stays off and the app's freeze log covers stops instead. The freeze probe (iPhone only; no Watch probe) times each main run-loop pass and samples the main thread's stack at 0.25, 0.5, 1, 2 s into a stop. KSCrash's unwinder takes no lock and allocates nothing (KSBacktrace.c:190-214); names are looked up after resume. Not measured: CPU and battery; the thread wakes four times a second for the app's whole life at user-interactive priority (S6: could wait on the pass-begin observer instead).

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L472 tool","9972081d:L523 tool","9972081d:L561 tool","9972081d:L612 tool","9972081d:L667 agent"],"by":["claude-code"]} -->

## F-ship-66503 pip-audit gate step fails on pillow 13.0.0 (CVE-2026-137940) on the lead
The gate step `pip-audit` (in .github/scripts/check_all.sh) runs `cd amika-watch-bridge && .venv/bin/python -m pip_audit -r requirements.txt` and fails with `Found 1 known vulnerability in 1 package`, `pillow 13.0.0  CVE-2026-137940`, with an empty Fix Versions column. The crash-shield branch does not touch amika-watch-bridge/, so the lead's own pin fails the same step now. An earlier gate run that passed was before this advisory. Fix: bump pillow in amika-watch-bridge/requirements.txt on the lead.

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L640 agent","9972081d:L642 tool","9972081d:L648 tool"],"by":["claude-code"]} -->

## F-tests-66500 Crash-shield hand flips: six guard and test gaps are silent
Flips made one at a time in a scratch copy of the crash-shield tree. Caught: identifier keeps every character; id scrub off; exception reason read instead of name; thread name added to frames; cleanFrame returns frame as given; ShieldReport keeps native as given; Delete All leaves freezes.json; old generation's log accepted; freeze file read whatever the launch; watchdog monitor on; catcher uses deleteAllReports; Sinks product, sink or send call, Sentry, URLSession, extra Thread.sleep. Silent (no test fails): FreezeSample.cleaned does nothing; ShieldReport keeps freezes as given; enableMemoryIntrospection = true; addConsoleLogToReport = true; `import KSCrashSinks` on the line after another import (check_guards.py:313 misses every second import line, S2); exactVersion: 2.6.1 changed to from: 2.6.1 (no guard on the pin, S5).

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L617 tool","9972081d:L626 tool","9972081d:L642 tool","9972081d:L667 agent"],"by":["claude-code"]} -->

## D-66502 Crash-shield review verdict: MERGE 854d2c3f8 onto the lead 7704343e7
Decision: MERGE claude/v15-crash-shield 854d2c3f8 (tested code 7baf84789) into the lead 7704343e7 (batch65). No MUSTs. Gate on the trial merge ALL PASSED, exit 0.
Why: each S1–S6 guard turned off was caught by a test (see the S1–S6 flip finding), and the trial merge's gate passed. The scrub limit on code-shaped joined words is documented in KNOWN_ISSUES and is not a MUST.
Rejected: NOT YET (no MUST found; the freeze probe's cost was judged from code only, not measured on a device).

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L831 tool","9972081d:L842 agent"],"by":["claude-code"]} -->

## F-crash-66503 Crash-shield S1–S6 guard flips: which turned-off guards a test catches
Crash-shield (claude/v15-crash-shield 854d2c3f8, tested code 7baf84789) trial-merged onto the lead 7704343e7. Each guard was turned off in turn. Python: with the old import regex `^\s*(?:@\w+\s+)?import\s+(?:\w+\s+)?(\w+)` the suite gave 16 failed, 85 passed in 162.68 s; with the KSCrash pin off, `test_kscrash_is_pinned_to_the_version_that_was_read` failed. Swift: of the reported flips, all failed a test except #4 (S1 non-ASCII allowed), which is redundant with the shape rule. Plant test: 12 made-up personal strings in 15 forms, as symbol and as image, 362 frames; all gone except words already joined the way code joins them (`Marisol_Quintavalle`, `MarisolsiPhone`, `marisolq`, `she_said_her_sister_Marisol_is_sick`, `marisol_qexample_com`). About 700 crafted long names read in 0.096 s.

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L747 agent","9972081d:L796 tool","9972081d:L806 tool","9972081d:L814 tool","9972081d:L770 tool","9972081d:L789 tool"],"by":["claude-code"]} -->

## F-merge-66500 Crash-shield into the lead 7704343e7 conflicts on docs/compile/REQUEST.md
Merging claude/v15-crash-shield 854d2c3f8 into the lead 7704343e7 (in a scratch worktree) gave `CONFLICT (content): Merge conflict in docs/compile/REQUEST.md`; both sides rewrote the file. Other files, including memory/.records.jsonl, auto-merged. The trial resolved it with git checkout --ours docs/compile/REQUEST.md (unverified) (the lead's side), then ran the gate, which passed.

<!-- librarian {"since":"2026-12-22","evidence":["9972081d:L700 tool","9972081d:L705 agent","9972081d:L831 tool"],"by":["claude-code"]} -->
