---
title: Notes from branch claude/v15-checkup
type: branch-notes
branch: claude/v15-checkup
---
# Notes from branch `claude/v15-checkup`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-52700 Checkup: sealed by design and by CheckupSeal; Watch pings reuse setup_hello
Her checkup (docs/briefs/checkup.md) lives in AmikaCore/Sources/AmikaCore/Checkup (CheckupScript lines and CheckupBars, CheckupRunner with bounded CheckupWait, CheckupReport, CheckupStore) and AmikaPhone/Services/PhoneCheckup.swift + Views/CheckupViews.swift. Its turns go to her model's governor directly (PhoneHerMind.mindForCheckup, prefixCount 0), never BrainOnIPhone.turn; crisis lines go to PhoneCrisisScreen.shared read alone (CheckupCrisis: CrisisScreen.$alone). Second wall: the TaskLocal CheckupSeal.active, set for the whole run, makes MemoryStore.addTurn/learn/learnFrom/learnInferred throw, BrainLearner.turnEnded and SpeaksFirstBook.turnEnded/book return, and CrisisScreen keep no pair. Watch pings are SetupWire.hello via PhoneConnectivityManager.checkupPing (sendMessage must stay in PhoneServices.swift with an AmikaLog.sendFailed handler: ResilienceAuditTests, WatchReplyFenceTests). Report text is built only from fixed labels, numbers and fixed notes; header fields are kept only in their shape (versions, build, open-model-family names). Kept reports: Application Support/Checkups, DeleteAll.Store.checkups.
Why: The brief's item 3 asks that nothing of the checkup reach her life; two walls make a later regression keep nothing, and

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
