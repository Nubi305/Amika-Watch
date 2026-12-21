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
