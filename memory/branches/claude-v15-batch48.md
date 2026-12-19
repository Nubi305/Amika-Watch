---
title: Notes from branch claude/v15-batch48
type: branch-notes
branch: claude/v15-batch48
---
# Notes from branch `claude/v15-batch48`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-review-10100 review-48: errands merges (no MUST); hands-more holds for a care-episode race and a contacts.read bypass on the Mac rout
hands-more 007cc070f: MUST 1 PhoneHands.swift :70 and :117 read ledger.careEpisode(at: Date()) when the hands act, so a clear verdict that cancels the check-in lets a shortcut run mid-episode (errands fixed the same race in 8a57bc9); fix with book.careEpisode(turn:at:) in the app's real order. MUST 2 MacNeed.of (BrainChoice.swift:237) checks only the intent's tool, so 'text Sam ...' goes to the Mac whatever contacts.read says and bridge/hands/imessage.py reads the Mac's Contacts ungated. MUST 3 five AGENT.md conflicts with web-eyes, resolve as a union and regenerate soul fixtures. errands 1d9a9824: no MUST; HandsMeansCareTests pins PhoneHands' exact text (pin meaning instead). batch48 = lead + errands with the reviewer's resolutions (a769a35f6). check_all.sh on both branches takes over 30 min.
Why: Independent reviewer session, trial merge of lead + hands-more + errands, gate steps run

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ship-10100 TestFlight: signed .ipa needs check_ipa --signed; App Store Connect refuses audio in the Watch's WKBackgroundModes (ITMS
Run 50416736434 archived and signed every target with extension_app_group=off (so automatic signing with the API key works once the extensions skip the group) but check_ipa.py refused the four embedded.mobileprovision files a signed build carries; --signed now allows exactly <bundle>.app|appex/embedded.mobileprovision in the upload job. Run 50419674578 then reached App Store Connect, which refused the Watch app: WKBackgroundModes value invalid (code 90362). Apple's list for WKBackgroundModes is workout-processing, self-care, mindfulness, physical-therapy, alarm, underwater-depth (one session type, plus workout-processing); background audio is UIBackgroundModes audio. Fixed on the lead 76d87443b; run 50423450271. Warnings, not blockers: built with the iOS 26.5 SDK (iOS 27 SDK required from April 2027); no dSYM for llama.framework.
Why: TestFlight runs 50416736434 and 50419674578

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-10100 First TestFlight upload succeeded (lead 76d87443b)
Uploaded from the lead 76d87443b (batch47 + TestFlight fixes) with extension_app_group=off: widgets and watch face show defaults until their identifiers get the App Group. Build number = the run number. Warnings only: no dSYM for llama.framework; built with the iOS 26.5 SDK. Next: the person adds themselves as an internal tester and installs from TestFlight (docs/TESTFLIGHT_DAY.md steps 10-11); following builds come from batch48 once its gate and Compile are green.
Why: TestFlight run 50423450271: EXPORT SUCCEEDED, Upload succeeded, package processing

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-10100 AliveBodyUITests' full-body accessibility audit is flaky on slow runners: no failure text, green on re-run
testAccessibilityAuditWithHerFullBody passed in 75.8 s (batch46), 43.1 s (batch47), then on batch48 attempt 1 started and never reported, TEST EXECUTE FAILED (exit 65), no crash report; attempt 2 passed in 107.4 s. Errands touches no body view. Treat one red with no failure text as a runner flake: re-run once; a second red is real. Its duration is creeping toward whatever bound ends it; worth a look by alive-body.
Why: Compile 50421908218 on batch48 a769a35: attempt 1 TEST EXECUTE FAILED with no case line for the audit; attempt 2 passed

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
