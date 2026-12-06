---
title: Notes from branch claude/v15-phone-hands
type: branch-notes
branch: claude/v15-phone-hands
---
# Notes from branch `claude/v15-phone-hands`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-26800 llama.cpp on iOS: no GitHub release; a pinned script assembles the XCFramework in CI
phone-mind asked to host a self-built llama.cpp XCFramework (ios-sim + ios-device + macOS) as a GitHub release asset on nubi305/amika-watch. Rejected. Chosen: a pinned script (fetch or build) writes a git-ignored xcframework that project.yml references by path. The device and macOS slices come from the official release zip, pinned by SHA-256 (what ships to the phone is upstream's bytes); the simulator slice is built from the same pinned commit and is test-only, never shipped. If combining them proves fiddly, all three slices may be built from the pinned commit. CI caches the result with actions/cache keyed by the pin and the script's hash; the lead branch is the default branch, so its cache reaches every branch. The worker adds the step to ci.yml's apple job; the lead adds it to ipa.yml and unwired.yml at integration (phone-ship owns ipa.yml). Also rejected: fetching from a workflow artifact (expires) and a device-only framework with no llama.cpp in simulator builds (no simulator run of the real engine).
Why: The official llama-b13004 XCFramework has no iOS simulator slice, so linking it breaks every simulator build in ci.yml.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-26801 The phone runs one crisis screen per turn, before her hands and her brain
On the iPhone path the turn calls BrainCrisisScreen once with his words alone, before anything else. The verdict goes to both: Hands books nothing on a flagged turn, and her brain answers with CRISIS_NOTE in her context, as /talk does. crisis-reach's Swift screen conforms to BrainCrisisScreen; BrainPhraseScreen (today's phrase backstop) is the fallback conformer. The lead wires Hands to take the verdict at integration; HandsCrisisScreen stays only as the hands' phrase-backstop fallback. The iPhone becomes her default mind only after crisis-reach's screen conforms (F-phone-hands-02: without it, harm to others is not flagged on the phone).
Why: phone-hands (HandsCrisisScreen, a sync Bool) and phone-turn (BrainCrisisScreen, an async CareNotice?) each made a protoc

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-26802 Delete All wipes the iPhone first; the Mac is asked after, only if paired; waiting words live in backup-excluded files
What was done (phone-hands round 3):
- DeleteAll.run(macPaired:wipeHere:askMac:) runs the steps in order: wipe this iPhone, tell the Watch, then DELETE /data only when DeleteAll.macPaired (a saved amika.bridgeURL and an API key, or a UI-test Bridge). The app holds a background task (DeleteAllBackgroundTask) for the whole run.
- The lines: noMac ('All Amika data deleted from this iPhone and the Watch. No Mac is paired, so there is nothing else to delete'); the Bridge's own userMessage; bridgeUnreachable.
- PrivateFile/PrivateFiles (AmikaCore) and PhonePrivateFiles (app) keep these in Application Support/Private: the PhoneBrain outbox, Chat's cache, the HandsLedger and PhoneMemoryCache. The folder is excluded from backup and completeUntilFirstUserAuthentication. A value in UserDefaults moves to its file once (migrate) and the key is removed. DeleteAll.Store.privateFiles covers it.
- PhoneTurnOutbox has maxAge 7 days (append, restore, prune). A time that does not read counts as now. The cap of 50 is unchanged.
- WipeFence in PhoneBrain: file() drops a turn that started before a wipe; brain.current(id) is there for the turn path.
- DiagnosticPayloadReader.deletedAtKey (kept by Delete All) holds the delete time. Payloads that ended before it are not saved again; one whose time does not read is kept.
- HandsBooking.lockScreenText: an alarm shows 'Alarm', a timer shows her own line only, a reminder keeps its words (as the Bridge's ReminderPlan does).
Rejected: hiding reminder words too. A reminder that says only 'Reminder' is useless; the lead can overrule.
Not measured: iOS applying the class or the backup exclusion; the MetricKit timestamp format on a real payload; the background task holding on a device.
Why: Review fable-app items 12, 14 and 16: a suspended app kept her memory, Chat and the outbox; UserDefaults is backed up; n

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
