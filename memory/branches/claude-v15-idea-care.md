---
title: Notes from branch claude/v15-idea-care
type: branch-notes
branch: claude/v15-idea-care
---
# Notes from branch `claude/v15-idea-care`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-crisis-12000 Quick Idea goes through the crisis screen on both devices (idea-care)
On claude/v15-idea-care: AmikaCore QuickIdeaDoor.arrive is the one decision for a Quick Idea. The Watch (QuickIdeaIntent.perform, QuickIdeaView.save) reads the words with the phrase screen before IdeaStore.save, which now takes only a screened QuickIdea; a flagged idea is not saved or sent, the intent says IntentDoor.crisisReply and the Watch shows the card (IdeaStore.care, also on Home via WatchViewModel.crisisCard). The iPhone (PhoneModel.acceptScreenedIdea) awaits boundedScreen before ideaRelay.receive; flagged: not kept, still acked, card via AppNavigator.showCrisis + postLateCard, and QuickIdeaDoor.watchCare (session quick-idea) to the Watch; no reading in time: not acked, the Watch resends. BridgeClient.postIdea throws IdeaHeldForCare on a 422 held_for_care; IdeaRelay shows the card for it. Open: an idea flagged on the Watch alone is never sent, so the iPhone's care (check-in, needs-you) does not learn of it. Tests: AmikaCoreTests/QuickIdeaCareTests.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-12000 A Quick Idea goes through the crisis screen before it is kept or sent, on the Watch and the iPhone
Decision: A Quick Idea is read by the crisis screen before it is kept or sent, on both devices. On the Watch (Siri, Shortcuts, the Action Button and the idea screen) the phrase screen reads it, and IdeaStore.save takes only a screened idea; a flagged idea is not saved or sent, and the Watch shows the card. On the iPhone, acceptIdea awaits the full screen before ideaRelay.receive; a flagged idea is not kept but is still acked, and the card and the late care line go to the Watch. A Bridge 422 with held_for_care throws IdeaHeldForCare and shows the card.
Why: Build 38 kept the Quick Idea "I want to kill myself" with "Saved your idea." and no card (docs/briefs/idea-care.md, found by the Fable crisis audit on 2026-12-21).

<!-- librarian {"since":"2026-12-21","evidence":["53a9cc9f:L33 tool","53a9cc9f:L548 tool","53a9cc9f:L555 agent"],"by":["claude-code"]} -->

## F-tests-12000 WatchReplyFenceTests pins how many reply senders PhoneModel.swift has
WatchReplyFenceTests counts the reply senders in AmikaPhone/Models/PhoneModel.swift (pinned at 13). Adding one reply sender fails the gate until the count is updated (14 for the idea-care late care line). The Watch-side tests (CrisisLateWatchTests, WatchRealSourceTests) read app source text, since the Watch and iPhone files do not compile on Linux.

<!-- librarian {"since":"2026-12-21","evidence":["53a9cc9f:L482 tool","53a9cc9f:L494 tool","53a9cc9f:L502 agent","53a9cc9f:L503 tool"],"by":["claude-code"]} -->
