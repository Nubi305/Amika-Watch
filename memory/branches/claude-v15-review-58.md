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

## F-ship-66501 Crash-intake scrub: which rules no test guards
Turning each rule off in a scratch copy (review-58, check 5): these are not covered by any failing test, so a regression there is silent: 32+ hex id (asc_crashes.py:47); IPv6/MAC (asc_crashes.py:49); bare hh:mm:ss (crash_watch.py:225); safe_model (asc_crashes.py:64); device family check (crash_watch.py:248); OS version check (crash_watch.py:249); build check (crash_watch.py:313); version check (crash_watch.py:317); the final log scrub in run_dir (crash_watch.py:500); the no-token redirect (crash_watch.py:520-522). Turned off and caught by a test: e-mail, phone, tester names, UUID, team id, serial, date to day, IPv4, other apps in Jetsam, zip path in folder, 8-16 UDID.

<!-- librarian {"since":"2026-12-21","evidence":["9972081d:L132 tool"],"by":["claude-code"]} -->

## F-tools-66500 A cloud review session cannot send a message to the lead's session
The reviewer's send_message to the lead's session (session_01E2Fzvjg9MPV57DYBrUApSA) failed: elevated_session_untrusted_device: a message from a cloud session into one that has or had one of its owner's computers attached ... is allowed only for a session that may reach its owner's other sessions, and this one may not. (unverified) Nothing was sent. What worked instead: the full report was returned as the reviewer's final message. The owner can send it from a trusted device.

<!-- librarian {"since":"2026-12-21","evidence":["9972081d:L141 agent","9972081d:L145 tool","9972081d:L153 agent"],"by":["claude-code"]} -->
