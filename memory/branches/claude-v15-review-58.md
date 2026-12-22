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
