---
title: Watch
type: findings
---
# Watch

## F-watch-01 Watch idle tick deactivates the shared audio session twice a second (read in code, not run on a Watch)
WatchViewModel.swift:127-129 ticks every 0.5 s; event(_:) 297-298 calls finishTalk() when the talk is idle or failed; finishTalk() (278-281) calls VoicePlayer.deactivateSession() and moves lastTurnAt. On a real Watch this would likely end the wake mic, her hour line and the Lab checks. Also read: reply parts dropped when the Watch is unreachable (PhoneServices.swift:60-63) and text parts carry no index (WCMessage.swift:173-185); mic is one engine tap with no watchdog; activation on the main actor at tap time. All with watch-real (docs/briefs/watch-real.md). Nothing here is measured on a device.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-watch-02 Outside sources for the gap list read at the source: Watch field report, the gateway's voice, wake, security and API pag
Read 2026-12-06 after the three hosts were added to the session's network (curl through the session proxy works; the WebFetch tool still fails on them with ENOTFOUND). Summary with quotes in docs/COMPANION_NEXT.md, section 'Read at the source'. For our Watch: one developer's engine tap on a real Watch returned all-zero audio of the right length with no error, and they record to a file; first session activation took about five seconds; one extended runtime session per app, ending one ends the other's; a player per chunk cuts at each boundary; numbered events survive wrist-down; old audio must not replay after a relaunch. For talk: a stop phrase is the whole utterance with punctuation ignored and only while a talk is open; talk-over calibrates its floor at turn start, never during playback; speech-to-text can return phantom text on silence. For approvals: no answer in 300 s is a deny, an expired prompt cannot be reopened, an approval never asks for a command that cannot be read in full (our Watch card cuts at 160 characters and still offers Approve). None of it is a measurement of this app. Sent to watch-real and talk-flow.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-watch-03 Reviewer's first read of watch-real 9d7e1869 (Round 30): the session owner holds, the reply path loses parts in 14 of 44
Owner: 371,293 call sequences, active with no holder 0, deactivate under a holder 0, category set under a running mic 0; idle hour 0 deactivations; finishTalk one call site, never from the tick. Reply parts: 30 of 44 pass. Bugs: 30-1 a failed send after her text is complete sends the whole text and an awake Watch ends the turn with 2 or 3 of 4 voice parts heard; 30-2 a hole is asked for only on a tick gap over 2 s or a reachability change, text appended in arrival order; 30-3 no age limit on a resend (voice 3,606 s old played); 30-4 the Watch relaunched mid-turn forgets the turn id (0 of 3); iPhone relaunched 0 of 3. Watchdog: engine.start() is inside the 1 s clock and the tick checks while it starts; 30-5 zero limit equals end-of-speech silence (1.5 s) so a gated quiet room could end a normal turn as a mic fault (device only); 30-6 buffers that stop after live are never caught. 30-7 holdPlayback released only from onFinished. Confirmed: no interruption-end path with a holder left, a release during an interruption activates through try?, no warm cycle, acquireNow and mic stops wait on the session queue from the main actor. All sent to watch-real with a failing test first.
Why: fable-review-app, write-up a07234fe in docs/reviews/fable-app.md; its 44 cases are the bar on the freeze sha and stay un

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-watch-04 Round 37-A (watch-real 235bc5e8): reply text whole 43 of 44; a reply that ends before its last part had no crisis card
No MUST from the reviewer. The lead ruled 37-1 MUST before the build the person installs: care rode on the last chunk only (StreamRelay), so a flagged reply cut before its last part showed text with no card; the first part must carry care. 37-2: a second watchdog check at the silent limit (side effect: a mic whose first sound comes after 1.45 s of zeros faults). 38-8: the Watch's stop ending is one bare send outside the relay (PhoneModel.swift:1607), so a lost stop ending is never resent; goes into the same fix sha. watch-real's fix 8703b5e3 (local): card shows whenever any text of a flagged turn shows in 142 of 142 scripted cases. Not measured on a Watch.
Why: Reviewer fable-review-app, read and scripted cases, nothing on a device

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-watch-05 Round 40 (watch-real 793cd494): the card is there at the end of every case, but not while a flagged reply is still arriv
Cases ending with text and no card 5 to 0; whole text with no card 1 to 0; the stop ending reaches the Watch 6 of 6; 38-8 withdrawn (PhoneConnectivityManager.send stamps every talk_reply in the ledger). 40-1 ruled MUST: the Watch shows the card only once her text is final (WatchViewModel.swift:1701), so text shows with no card for the length of her reply (2.6 s and 10.5 s in the cases). The bar is whenever any text shows; the pin must read every step of the stream, not the end state. 40-2: on a Watch Siri is the Digital Crown held, not the side button. Nothing run on a Watch.
Why: Reviewer fable-review-app, its 44 + 6 stop-ending cases on Linux; lead ruling

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-watch-06 Round 43: watch-real 1e9001d9 confirmed (40-1): text on screen with no card in 0 of 6,160 receiver steps
With the old rule put back: 416 steps in 39 cases. Longest bare time 0.0 s. Text whole 43 of 44, voice twice 0, stop ending 6 of 6. The rule sits in applyReply's defer, so it covers every return. Not measured: a real Watch. Merges when Compile 47742045645 is green.
Why: Reviewer fable-review-app round 43 with its own 44 cases and 6 stop endings

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-watch-07 A clean merge of two workers broke the Swift test build: talk-flow's StopEnding.watchMessage against watch-real's ledger
Gate full56 on 02ab15a3 failed: talk-flow bfbd0556 gave StopEnding.watchMessage a first parameter (the phrase), and watch-real's WatchRealLinkTests (2 calls) and WatchRealSourceTests (1 source-text check) still used the old form. Git merged both without a conflict. Fixed on the lead at e4c27094. The same seam hid a product gap: ReplyLedger's whole-text copy (sent by transferUserInfo after a lost send) did not carry stopPhrase, so a stop ending resent whole could not tell 'stop' from 'that's all' on the Watch; it carries it now, with a test. Rule of thumb for the lead: after merging two workers that touch the same type, build the tests before starting the 25-minute gate.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-watch-2100 Talk mode is picked on the iPhone, not the Watch
The Talk mode picker is in the iPhone app's Settings tab: Picker "Talk mode" in WatchTalkSettingsSection in AmikaPhone/Views/SettingsGroupViews.swift (accessibilityIdentifier talkModePicker). The Watch follows that setting. The first draft of the device check said to set it on the Watch; that was corrected.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2363 tool","89d01067:L2367 tool","89d01067:L2371 agent"],"by":["claude-code"]} -->

## F-watch-2400 A control's intent opens the app only as an OpenIntent in both targets
Finding: Apple's controls article (widgetkit/creating-controls-to-perform-actions-across-the-system) says a control can perform app actions from Control Center, the Lock Screen and the Action button; for it to open the app the intent must be an OpenIntent compiled into both the app and the extension. A plain intent's request stays in the extension's memory, so the Watch's Talk control could not start the app (ways-in found this on 2026-12-06).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L140 agent","8bf8fdb8:L342 agent"],"by":["claude-code"]} -->

## F-watch-2600 Several default-style Buttons in one List row can all fire on one tap
Review finding on the Watch needs-you list (AmikaWatch/Views/NeedsYouWatchView.swift:90-94): several default-style Buttons in one List row, so one row tap can fire Done and Later, or Dismiss and Open on iPhone. Round 2b gives each answer its own button. Not measured on a Watch.

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L1450 subagent","1417de36:L1490 agent"],"by":["claude-code"]} -->

## F-watch-08 WatchApprovalUITests.testApprovalCardWalkThrough fails on the lead's first Xcode 26.3 run
Run 46957712756 (4af8f5e, Xcode 26.3): WatchApprovalUITests testApprovalCardWalkThrough fails with "XCTAssertTrue failed - the next approval did not appear". The other 11 Watch UI tests pass. From the screenshots the approval card is see-through and holding to approve does nothing. Sent to the Watch screens owner.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L9356 tool","ca86516d:L9384 agent","ca86516d:L9385 tool","ca86516d:L9386 agent","ca86516d:L9398 agent"],"by":["claude-code"]} -->

## F-watch-09 Watch streaming reply UI test: main thread froze for 30 s after the first partial text
On the Watch simulator (40 mm), the StreamingUITests reply test froze the main thread in 3 of 4 runs (runs 47061241966 on 6d4d166b and earlier). WATCH-STALL lines showed the main thread stopped answering just after the first partial text appeared (face=thinking, stream open, chars=15) and never recovered. The same test had passed on run 47035232161 (a9c3f0e3, with the 60 s .any query), so the query alone does not explain it. The fix on claude/v15-watch-ui-green replaced the manual scroll with the Watch's built-in bottom anchor; run 47069135932 passed all 26 Watch tests. Not yet merged: needs one more passing run. The debug-only watchdog is AmikaWatch/Interaction/MainStallWatch.swift, enabled by -AmikaStallWatch.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L13458 agent","ca86516d:L14027 agent","ca86516d:L14086 tool","ca86516d:L14097 agent","ca86516d:L14142 agent","ca86516d:L14207 agent"],"by":["claude-code"]} -->

## F-watch-10 The Watch UI froze when her reply first wrapped to a second line (not fixed as of 2026-12-03)
As of 2026-12-03 the Watch froze when her reply's text first wrapped to a second line, on both layouts. Removing the auto-scroll did not stop it. A guess was that on the 40 mm Watch the reply area was squeezed to zero height; this was not confirmed. The freeze cleared after 20 s once. The next run was to capture the main thread's stack.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L14357 agent","ca86516d:L14377 agent"],"by":["claude-code"]} -->

## F-watch-32900 Re-sent quick ideas: the link gate's quick_idea dedupe is the regression; mutation tests fail when it is restored
With the lead's merged watch-link step 9 (439fe3452), a re-sent quick idea is deduped only after the iPhone's crisis screen has read it. Putting back the old gate (isAcked(type: type) && type != "quick_idea" (unverified)) made 3 WatchReplyLinkTests fail: anUnreadIdeaIsScreenedWhenTheWatchSendsItAgain (L188 to L189), aTakenIdeaIsAckedAgainAndNotScreenedAgain (L199), theLinkGateLetsQuickIdeasThroughAndDedupesTheRest (L217, L225). Restored from git; 18 of 18 pass on the merged tree.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L971 tool","065c717f:L976 agent","065c717f:L982 tool","065c717f:L989 tool","065c717f:L993 agent"],"by":["claude-code"]} -->
