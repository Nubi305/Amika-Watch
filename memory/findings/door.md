---
title: Door
type: findings
---
# Door

## F-door-01 The turn door: a macOS-only compile error, a contaminated branch, and round 32
1) phone-turn's door (9b597030, d2e028a8, 0c7dd355, a39f7ffb) passed the Linux gate and failed Compile 47707734792: stored properties in an extension of PhoneModel (onScreened, door). Linux cannot see app-target errors; phone-turn added a Linux test that reads PhoneModel.swift for a var or let with no body in an extension (2cc8e9b5). 2) phone-turn's branch carries true-word's deed rule (not cleared for the lead), so the door reaches the lead by cherry-pick only, in order: 9b597030, d2e028a8, 0c7dd355, a39f7ffb, a58c0a78, 156dce0d, 2cc8e9b5. ways-in merged that branch before the stop arrived (merge, revert, revert of the revert): its work comes over as a net diff of its own files, never a merge. 3) Reviewer round 32 on a39f7ffb (read, plus a model of the wait): 'clear' is reported when the model screen did not run (file missing or bad: the phrase screen's nil counts as clear); a Watch turn's re-queue raises phoneTurnActive only inside its Task so a door caller can get in first; a cancelled caller makes the wait a hot loop and its turn still runs; a Watch turn has no flag up until it streams; for a typed turn the report comes before her words by timing only; kind is 'kept' from the route alone; the door accepts neither, blank, or both of text and pcm. Held by reading: one report per typed turn on every path, every door line carries its turn id, Delete All gives nil.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-door-02 Door round 36 (re-read of round 32's fixes): no MUST; words typed before Delete All can return during the screen's wait
32-1, 32-2, 32-3, 32-4, 32-7, 32-8 and 32-9 hold; TurnDoor.Holds keeps one entry per id, is cleared at Delete All before any await, and past 300 s counts as not busy. 36-1: round 32-5 awaits the screen before connectivity.began(id) and before their Chat line, so a Delete All during the screen (up to 2 s) is over when began runs and the turn counts as current: their words reach Chat and her brain after the wipe. Ruled must-fix before a build goes on a phone: a wipe check after every await in the turn, pinned (0 Chat lines, 0 transcript rows, 0 learn calls, no reply). 36-2: Chat shows nothing for the screen's time after Send. 36-3: a Look typed on the Watch holds no door. Sent to phone-turn as one sha.
Why: fable-review-app Round 36 at phone-turn d0c79956, by reading only

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-03 Round 38-A (ways-in's intents on f2bd43ef): no path past the crisis screen by reading; a turn queued behind another is n
Her line reaches Siri only on a model-read clear; flagged gives the fixed reply with the first number; unknown opens the app. 38-1 ruled MUST before the build the person installs: the door queues before any read, so crisis words to Ask/Tell behind a running turn get no screen and no card when the turn is dropped after 30 s or cancelled; the phrase backstop must read before the queue for every source (phone-turn). 38-2 the crisis dialog waits behind continueInForeground; 38-3 'opened with the numbers' said before the card is on screen, and the Mac path's failed reply shows no card on a model-only flag (phone-turn); 38-4 an amika://talk link from outside starts the mic; 38-5 an intent's turn is also spoken by the app when Voice is on; 38-6 with no model screen every Ask/Tell is unknown; 38-7 nits. Compile probe 47730681989 (1f899bdf): Ask ran once on the simulator, flagged line → the fixed crisis reply, plain line → the unknown line. Her reply reaching Siri on a clear: not measured (needs the model screen on a real iPhone).
Why: Reviewer fable-review-app, read only; lead rulings

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-04 Round 39 (phone-turn 9d57259d): 36-1/2/3 fixed by reading; words waiting in the door's queue survive Delete All
Delete All during the screen's 2 s leaves nothing for a turn already begun, any source. 39-1 ruled MUST before the build the person installs: turn() queues with no fence, Delete All clears Send's queue but not doorWaiters, so an Ask, a notification Reply or a wake waiting behind a running turn starts after the wipe and is shown, sent and filed. Goes into phone-turn's round 38 sha with 38-1 (phrase backstop before the queue), 38-3b and the Delete All order. The model screen before the queue is deferred: it would move TurnVerdicts' newest and weaken the running turn's late card; words dropped after 30 s in the queue are read by the phrase list only (KNOWN_ISSUES).
Why: Reviewer fable-review-app, read only; lead ruling

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-05 Round 42 (phone-turn 171a948b): 38-1, 38-3b, 39-1, 39-3 hold; 42-1 MUST: her mind can be remade during the now-async Del
Making Delete All await the learner's wipe opened a window: prepareIfReady can remake her mind on the memory being deleted. Ordered as one sha: lettingGo set for the whole wipe, turns refused while wipingAll, a wipe marker so a relaunch mid-wipe finishes the wipe, 42-2 (typed Send's queue left unread), 42-4 nit. 42-3 (a flagged turn the door drops shows nothing: the door's global hook has no listener) is ways-in's once both are on the lead. Compile 47740572042 on 171a948b was green; the fix sha needs its own.
Why: Reviewer fable-review-app round 42; lead ruling

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-06 Round 43: ways-in a16aa8ae confirmed by reading, no MUST; 43-3 the crisis sheet can wait behind another open sheet
38-2, 38-3a, 38-4, 38-5 and the international reply hold. 43-3 (SHOULD, not measured): the crisis sheet is one of two sheets on the root, so with another sheet open amika://crisis may show the card only after that one closes. 43-4 (nit): a flagged intent's card sheet is in memory only. Both go to ways-in's next sha with 42-3, after phone-turn's door fixes are on the lead. The lead's Compile 47740230639 on 0b2b93a6 ran the WaysInUITests probe: both tests passed.
Why: Reviewer fable-review-app round 43

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-07 Round 46 (phone-turn 21fa0760): 42-1 fixed by reading; 46-1 MUST: crisis words during the Delete All wipe get no card an
The new guards in phoneTurn, answerText, answerAudio and the Watch arrivals return before any screen: Send has cleared the field so the words vanish, the Watch waits out its turn. Window: all of deleteAllMyData (two waits up to 20 s, the wipe, the Mac's answer) and a launch that finishes a wipe. Ruled MUST: at each guard the phrase backstop reads typed words (stores nothing), a flag shows the card on the iPhone or sends the Watch a care-only reply; a spoken turn and an ordinary typed line get a fixed deleting line, never silence. 46-2 MUST: two Delete Alls at once, the first to return clears wipingAll and the marker while the other still wipes. 46-3 nit. One more sha, merged with the lead by phone-turn (1 hunk in TurnDoorTests, 7 in PhoneModel.swift where phone-hands' turnId and 3-tuple and ways-in's intentTurns meet its guards; the lead's resolution was sent as a suggestion and is kept in scratch as resolve_phone_turn.py). Compile 47745924745 on 21fa0760.
Why: Reviewer fable-review-app round 46; lead ruling

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-08 Round 48: phone-turn 1e2eabf8 merged (no worse than the lead on any path); the hand-over build waits for one more sha
fable-review-app read 1e2eabf8 (nothing run): 46-1, 46-2, 46-3 fixed. Open: 48-1 MUST: the Delete All notice is replaced whole, so a crisis card shown during the wipe goes when they send another line or hold Talk in the same wipe. 48-2 MUST (crisis half): a Watch line stamped before wipeStartedAt is dropped with no reply, and the launch run that finishes an unfinished Delete All, or a second run, move that stamp after their words; the Watch has no phrase screen of its own, so no Watch line may be met with silence: a dropped line is still screened and answered, care in the same message. 48-3: the notice still says she is deleting after the wipe ended. 48-6: KNOWN_ISSUES for spoken crisis words during the wipe (fixed line, no card: nothing is transcribed mid-wipe; the lead's ruling). 48-4, 48-5 written down. Bounded by reading: idea relay and lite uploads 20 s each, Mac delete 130 s idle timeout, local wipes no timer (not measured). Merged at ecdd9b8c because the lead before it showed no card at all in that window; gate full58 exit 0 (Swift 2785 in 503); pushed; lead Compile 47764085693. Also for the fix sha: a gone guard after talk-flow's awaited stop-phrase read in PhoneModel.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-door-09 Round 49: phone-turn 63db1f8b on the lead (no MUST); ways-in 61e9d73a not merged; watch-real c28ae11e no finding
phone-turn 63db1f8b fixes 48-1 (DeleteAll.Notice keeps a crisis card through the wipe), 48-2 (no Watch line met with silence: Busy.lateLine, refuseDuringWipe, droppedTalks, a gone-guard after the stop-phrase await), 48-3 and 48-6; merged at 74768ae5, pushed in e57f47fa. Open: 49-1 seam for ways-in (busyNotice is no longer optional: busyNotice.care?.showsCard); 49-2 a line refused or dropped in a wipe is read by the phrase backstop only, not the model screen (KNOWN_ISSUES sentence owed by phone-turn); 49-3 nit (droppedTalks ids never removed; a talk whose last chunk came before the wipe gets no reply); 49-4 ways-in counts the notice's card as on screen though only Chat's composer draws it; 49-5 CrisisCardWindow over keyboard, system alert and VoiceOver not measured. ways-in's Compile 47768291697 was red on its own new UI test testTheCrisisLinkShowsItsCardOverASheetAlreadyUp. watch-real c28ae11e (the ledger keeps the stop phrase from any part) merged at 685d2c71.
Why: fable-review-app round 49, read 2026-12-12 after a five-day stop

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-door-10 Round 51: ways-in's crisis cover does not confirm the card is on screen (51-1 MUST, by reading); phone-turn cb1bbe9a no
ways-in fec81f20: CrisisCardCover presents the card full screen from the screen in front, keyboard down first, Done dismisses only the card; 49-1 moot, 49-4 fixed, D-447 holds. 51-1 MUST candidate (UIKit's rules, not measured): show takes top.present(host) as done and sets shownId; the card never shows when the front screen is itself still animating in (cold launch by amika://crisis with the crash prompt; memory-file link then crisis link) or when a sheet or alert is on its way out, and it goes when the app closes a sheet under it. Fix asked: confirm the host is presented, retry while crisisCard is set, shownId only once confirmed, a card dismissed by anything but Done comes back, a UI test per moment. 51-2: CrisisSheetRule's comment claims Delete All while it waited gets the cover; it does not. phone-turn cb1bbe9a (49-2 sentence; 49-3 wipe goes through the assemblers; sendFixedLine sends the late line past WatchReplyFence): the fence is not reopened. 51-3 SHOULD: sendFixedLine takes any chunk with any text, only its single caller keeps it to the fixed lines: make it take the id and the line's case. 51-4: the late line's kept copy is written after PhonePrivateFiles.deleteAll, so Delete All can end with the kept-reply file on disk (fixed line and turn ids, none of their words). Not merged until 51-3 and 51-4 are in. easy-setup 2ebd6137: Compile 49017790121 red on its own testLaterWithNoMacIsLiveOnLiteNotDemo (the Digest tab shows the labelled demo with no Mac).
Why: fable-review-app round 51 B and C, read only, 2026-12-12

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-door-12 Round 57 (ways-in 070c3602): CAN MERGE; the link lint passes 19 of 27 real open calls; D-447 holds by reading, two of it
fable-review-app round 57 (74ae0861) on ways-in 070c3602, by reading plus the lint on 27 snippets, a trial merge into 8b45e99c and the log of Compile 49044898314; no Swift built there. No MUST. D-447: a link never starts the microphone (AmikaLink.action gives a tab and a card flag only; takeTalk only takes a request PhoneTalkIntent wrote) and the card shows before first run: both hold by reading and are pinned by AmikaLinkTests, but no UI test opens amika://talk and asserts she is not listening (57-2a) and none has first run under the card (57-2b); nothing under the card is pinned by two green UI tests. 57-1: lint_ui_links.py flagged 6 of 27 shapes; 19 real XCUIApplication.open calls pass (constructor with arguments, a line break before .open, ?. and !., casts, subscripts, extensions and others): make it an allow-list. 57-4: AppLinks.pid answers '?' when no pid line is found, and '?' passes both checks. 57-5: the two audit tests open the link with no process check. 57-3 (read only): the cover hides from VoiceOver only the windows present when it is made. Not checked: amika://crisis with the crisis card switched off. The branch carries the card as its own window (5 app files, 2 AmikaCore sources): a behaviour change the lead has not compiled; the green Compile was of ways-in alone. Lead 2026-12-13: ways-in folds 57-1, 57-2a, 57-2b, 57-4, 57-5 and the lead merge into one push; the lead merges, gates and requests its own Compile of the merged tree with the full probe.
Why: The reviewer's verdict before the merge, and what the merge still owes

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-door-2400 XCUIApplication.open(URL) starts a new app process at every link; the crisis card's sheet 'losses' were the harness
Replaces F-door-11.

Compile 49037406572 on ways-in ac4aa3f5 printed the app's pid before and after each link. Every link opened with XCUIApplication.open(URL) gave a new pid: over a sheet already up, over the keyboard, the app closing the sheet under the card, a sheet coming in, one going, and from the background. There was no AmikaPhone crash report since the job's start, and no termination line in the simulator's log. The same link opened with XCUIDevice.shared.system.open, the app left running, kept the pid: the card over a sheet already up, then Done, the sheet still there, the keyboard back, a character typed, all passed. So round 51's and 54's 'Done takes the sheet' and 'the card goes when the app closes the sheet' were a fresh process with no sheet, not the card. F-door-11 read Compile 49023911059 (the presented card) the same way; that run had no pid check, so whether the presented card really took the sheet is NOT MEASURED. ways-in's WaysInUITests now open every link through the system (link(_:)). Other UI tests that use XCUIApplication.open over a state they built (KeepMemoryUITests' Open in Amika with the export sheet up) may be testing a relaunch too: not checked.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-door-13 phone-turn sha 2 (fb4eb843), reviewer round 59: a Talk can get the Delete All fixed line twice; fixed before its Compile
An id can sit in assemblers and in refusing at once: wipeAssemblers answers it (the late line) without clearing refusing, and refusedDue answers it again 5 s later. Way in with no odd clock: a Talk waits for a missing chunk, Delete All begins, the Watch's resend (stamped with its own send time) arrives between wipeBegins and wipeAssemblers. The seeded replay missed it because its resent chunk carried the Talk's first time. No MUST on the brief's scale; the lead ruled it fixed before the Compile, with the replay's resend taking its own time and KNOWN_ISSUES saying the whole of what is unmeasured: PhoneModel's glue is run by no test anywhere (Linux runs the door and a hand-written replay, and pins lines as text); the 5 s line and the 60 s age hang on the app's 0.5 s timer, which does not fire while the app is suspended; said-before compares the Watch's clock with the iPhone's; the new times use the wall clock; what the Watch shows for a fixed line after it gave up is not checked.
Why: fable-review-app part 2, 2026-12-13, reproduced on Linux with two failing tests (78 tests in 8 suites: 76 pass, its 2 fa

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-door-14 Round 63: a pre-wipe Talk's resent chunk landing after the wipe ended is taken by the door and handed out; the app's own
59-1 is fixed (the reviewer's two one-line tests pass; a property over 3000 seeds). 63-1: the Watch's resend carries the resend's time, wipeEnds empties the dropped ids, so chunk() takes it as a new assembler and after about 6 to 7 s the door hands the audio out as proceedWithGaps (320 bytes in the test). phone-turn's replay says answerAudio then stops at its gone(id) check because the wipe fenced every turn heard before it (64 ids remembered), so nothing is transcribed, answered or stored, but the busy notice ends and the turn reports begin and end. The reviewer read the last step only. Ruling: the door itself must refuse: dropped ids stay dropped past wipeEnds for droppedFor (what the comment already says) so the late line is still given, and answerAudio returns before turnTaken when the id is gone; the reviewer's two tests are the judge, before phone-turn's Compile. How often the window opens on real devices: not measured.
Why: fable-review-app's two failing tests on phone-turn e3f59b79 (docs/reviews/tests-on-lead/fable_round61_resend_after_wipe.

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-door-15 Round 65: phone-turn's resend-after-a-wipe fix (afda0c3d) holds; it was a door bug with the fence behind it, not a priva
On afda0c3d the reviewer's two resend-after-wipe tests pass (both failed at e3f59b79) and 67 tests in 11 suites pass on Linux. The fix: a Talk the wipe dropped stays dropped for giveUpAfter + 20 = 60 s after the last run ends; it gets the late line and never .take, is not moved into finished; poll skips dropped ids and wipeEnds clears their assemblers; answerAudio returns on gone(id) before busyNotice.turnTaken() and reports.begin (held by a source-text test: nothing on Linux runs answerAudio). Correction to round 63: WatchReplyFence.heard begins an id at its first talk_request chunk, so a Talk half arrived before Delete All was already fenced and its words would not have been transcribed or answered; what ran was the door's .take, a new assembler, asks to the Watch for gaps and answerAudio's first two lines. After 60 s a resend of a pre-wipe Talk would be taken as new and the reply fence stops the answer; by reading the Watch code its own wipe clears talkId, so such a resend cannot come; a Watch clock ahead by more than the gap is the not-measured case already in KNOWN_ISSUES. phone-turn's ONE Compile follows (probe DeleteAllUITests).
Why: fable-review-app's rerun of its two failing tests and its correction of round 63's severity

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-door-17700 WatchTurnDoor interleaving test (sha 2): two finds, a lost last chunk during a wipe and droppedTalks refilled after the
`WatchTurnInterleavingTests` (draft in the scratchpad, not committed; waiting on the lead's ruling) drives the real `WatchTurnDoor`, `Round52KeptReplyTests.Link` (WatchReplyFence + ReplyKeeper on a file) and `DeleteAll.Notice`, with PhoneModel's glue replayed in app order. 17 scripted runs (13-a, 13-c, 36-1, 42-1, 46-1, 46-2, 48-1/2/3, 49-3, 51-4, 52, 53-C) and the 10,000-step bound pass. Seeded runs: 6 of 4000 seeds fail (from 0x5EED0000, 60 steps each); 2000 seeds in the gate take 10.7 s.
- Find 1 (a): a Talk begun during Delete All whose LAST chunk is lost is never answered. talk_start during the wipe makes no assembler or clock, so nothing asks for the chunk or times it out. The Watch gives up after `TalkMachine.giveUpAfter` (40 s). Seed 5eed0a1c.
- Find 2 (e, at rest): late chunks of a pre-wipe Talk put its id back into `dropped` after `wipeEnds` cleared it. The id stays until the next Delete All ends; this is bounded. Seed 5eed04f6.
Model rules learned: the Watch sends Talk, Text and Stop by `sendMessage` (no queue), so messages in flight at an iPhone kill are lost. The Watch resends a chunk only when the iPhone asks. "Before the wipe" means before the first overlapping run's start (48-2). `FinishedTalks` and `wipeStartedAt` are memory-only across a relaunch. Also: `door` is already PhoneModel's `DoorTurn?`, so the moved property is named `watchDoor`.
Why: Finds of the lead-approved interleaving test, reported to the lead before any fix

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-door-17701 The Watch's Talk, Text and Stop messages are sent with sendMessage and never queued, so they cannot survive an iPhone re
WatchConnectivityManager.send(_:onError:) calls session.sendMessage with an errorHandler and no queue. Only sendOrQueue queues (sendToPhone, approvals, health samples). The Watch's talkRequest, talkStart, talkInterrupted (Stop) and textRequest go through send. A Linux interleaving test must not let such a Watch message survive an iPhone relaunch.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L18888 tool","722d2df1:L18896 tool","722d2df1:L18900 agent","722d2df1:L18915 agent"],"by":["claude-code"]} -->

## F-door-17702 The 2,000-seed interleaving run misses the 59-1 double line once the replay is realistic; 10,000 seeds found a different
With the replay following the Watch's talkId rule, the default 2,000 seeds no longer hit the double line; the named tests and the random door test catch it. `AMIKA_INTERLEAVINGS=10000` found a (b) failure, shortest script [.talk(chunks: 1), .wipe, .arrive(5), .again(6), .swap(1)]: a made-up first part from before a wipe reached the Watch after it. Adding `for id in droppedAt.keys { finished.insert(id) }` fixed (b) but broke r49_3_theDroppedTalksGoWhenTheLastRunEnds (texts(0) was []), so that line was removed. The final version passes 10,000 seeds in about 39 s.

<!-- librarian {"since":"2026-12-13","evidence":["722d2df1:L19844 tool","722d2df1:L19888 tool","722d2df1:L19902 agent","722d2df1:L19912 agent","722d2df1:L19948 agent","722d2df1:L19949 tool"],"by":["claude-code"]} -->
