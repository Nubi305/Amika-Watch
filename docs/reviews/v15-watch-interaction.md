# Review: claude/v15-watch-interaction at 595ee86

Independent review by the lead's reviewer (read-only, tests re-run at that commit). Findings were reproduced
with a probe or read in the code, as each one says. Fix the blocking ones on your branch, each with a test that
fails before the fix; say for each non-blocking one whether you fixed it, and why not if not.

**Verdict:** fix

**Tests re-run:** Bridge at 595ee86 with the pinned venv: `pytest -q` gave 84 passed. AmikaCore with Swift 6.2.4 on Linux: `swift test` gave 103 tests in 15 suites passed. CI run 46817956147 for 595ee86 was cancelled: the iOS step was cancelled; the watch step passed, including InteractionUITests.testHoldToTalkAndQuickIdea. CI run 46819939888 for 04daeec, which has the same hold-to-talk code, failed InteractionUITests.swift:31 ('listening must stop when the finger is up'); its iOS failure is the lead's LookUITests accessibility audit. PhoneInteractionUITests passed in both runs. My probes were throwaway files in /tmp/rev-watch-interaction, a worktree I have since removed. ReviewProbes.swift (swift test --filter ReviewProbes) reproduced the scroll re-arm (4 mic starts), low-battery haptic repeats (6), Character vs code point lengths (1000 vs 2000; 599 vs 1499), handoff size (16,183 bytes), and 6 misrouted Talk lines. tests/test_review_probe.py reproduced Bridge 422 on both Watch-made ideas, ZWJ/ZWNJ stripping, since-paging loss, and 500 on out-of-range times. The worktree has been removed; /home/user/Amika-Watch is unchanged.

## Blocking

### B1. `AmikaWatch/Interaction/HoldToTalk.swift`

Hold-to-Talk never gets its release when SwiftUI cancels the DragGesture. Lines 37-44 send `.release` only from `.onEnded`, and SwiftUI skips `onEnded` when a gesture is cancelled: the system takes the touch, the Home ScrollView takes over the drag, or XCUITest's long press. After a cancel, `pressedAt` stays set, the mic stays on, and `.silenceDetected` is ignored because `TalkModeController` treats the finger as still down.

**Failure scenario:** CI run 46819939888 (commit 04daeec, which has the same HoldToTalk gesture and WatchViewModel code as 595ee86) failed `AmikaWatchUITests/InteractionUITests.swift:31`. After `press(forDuration: 1.2)` the area label was still "Listening, double-tap to send" ("listening must stop when the finger is up"). The same test passed in the watch step of run 46817956147 (595ee86), so it is flaky, not fixed. On a device, a cancelled hold keeps recording until the 15 s cap and then sends that audio. The author's later commit d086946 adds a GestureState reset, which is not in the reviewed commit. CI was never green at 595ee86: that run was cancelled during its iOS step.

### B2. `AmikaWatch/Interaction/HoldToTalk.swift`

A touch that turns into a scroll is not thrown away; it restarts the mic. After `.pressCancelled` (line 41) clears `pressedAt`, the next `onChanged` sees `!model.isHolding` and sends `.pressDown` again (line 38-39). Because the translation is measured from the start of the drag, the next event cancels again. The mic flips on and off for the rest of the drag. d086946 does not fix this.

**Failure scenario:** Probe: I replayed the gesture closure and `talkInput` against the real `TalkModeController` and `TalkMachine` with drag translations 0,6,12,18,30,40,50,60,70,80. Log: `click, MIC ON, click, discard, click, MIC ON, click, discard ...`, which is 4 mic starts and 8 click haptics for one scroll gesture. Home is a ScrollView (WatchViews.swift:42), so scrolling up or down from the avatar triggers this. On a device each restart calls `stop()`, which sends `talk_interrupted` over WatchConnectivity.

### B3. `AmikaCore/Sources/AmikaCore/TalkModes.swift`

`TurnRoute.route` (line 322-327) reuses `LookIntent.camera`, which does substring matching for "take a look", "look at this", "look around", "what do you see", "look at me" and "selfie". Before this branch nothing in the app called `LookIntent`. Now every spoken transcript (PhoneModel.swift:248) and every typed Watch text (PhoneModel.swift:170) goes through it. A match turns the request into a camera Look, and the Bridge's Talk answer, already generated, is thrown away.

**Failure scenario:** Probe (swift test): "Can you take a look at my calendar for tomorrow?" routes to look(back). "Look at this email from my boss..." routes to look(back). "Should I post a selfie for her birthday?" routes to look(front). "What do you see as the best option..." routes to look(back). "Remind me to look around for a cheaper flight" routes to look(back). "Don't look at me like that, I just want the weather" routes to look(front). `manualLook` defaults to true. With the iPhone app in front, the phone takes a photo the user did not ask for and sends it to the vision model. With the app in the background, the user gets "Tap notification on phone to let Amika look" (no notification is posted) instead of the answer.

### B4. `AmikaPhone/Interaction/IdeaRelay.swift`

The Watch and the Bridge measure idea length in different units, and the relay never gives up on a rejected idea. `QuickIdea.make` (Ideas.swift:27) caps at 1000 Swift Characters (grapheme clusters). `bridge/ideas.py:45` caps at 1000 Python code points with `max_length=1000`. A 422 becomes `BridgeError.badStatus(422)`, and `flush` (lines 42-53) returns on the first failure without dropping the idea. Every later flush stops at the same idea, so all newer ideas are stuck. `lastError` is never shown anywhere; the only UI line is "N ideas waiting for the Bridge".

**Failure scenario:** Probe: `QuickIdea.make` on 1200 copies of "👍🏽" gives 1000 Characters and 2000 scalars. 300 copies of the Hindi "क्षि " give 599 Characters and 1499 scalars, so the Watch accepts them without truncating. I encoded both with `IdeaRequest` and POSTed them to the Bridge test client: both returned 422 "String should have at most 1000 characters". From then on, no Quick Idea from that iPhone reaches the Bridge until 200 newer ideas push the stuck one out of the outbox, and that drop is silent.

### B5. `AmikaCore/Sources/AmikaCore/TalkModes.swift`

Voice Chat promises interrupting by voice, but nothing implements it. The `voiceChat.detail` text at line 43 says "Talk over Amika to interrupt her.", and the user sees it in iPhone Settings and as the Watch hold area's accessibility hint. The V15_DESIGN.md section 7 contract and spec 23.5 ("Watch must detect mic input while TTS playing") require it. But no code in AmikaWatch/ or AmikaPhone/ ever produces `TalkInput.speechWhileSpeaking` (grep finds no call sites), and the mic is stopped before she speaks (`stopListening` calls `recorder.stop()`). Only a tap or press interrupts her. This breaks R-002: a claim that was not checked.

**Failure scenario:** The user picks Voice Chat on the iPhone, reads "Talk over Amika to interrupt her", and speaks while Amika is answering. Nothing happens: the mic is off and no event reaches `TalkModeController`, so she keeps talking.

## Non-blocking

1. DeviceState.swift:15-18: the comment says Water Lock 'cannot be read' by an app. That is false: WKInterfaceDevice.isWaterLockEnabled exists since watchOS 6.1 (checked against Apple's documentation JSON). conditions() (line 25) never sets waterLock, so TalkGate can never return .waterLock in the app, and spec 23.5 'Water Lock ON - Unlock to talk' never appears, although the commit message claims a Water Lock gate. One-line fix. I could not check whether Siri, Shortcuts or Double Tap can start a turn while Water Lock is on.
2. WatchViewModel.swift:337 / HoldToTalk.swift:38: the 5% battery gate clears pressedAt through .turnFailed, so every following onChanged sends pressDown again. Probe: 6 small finger moves at batteryLevel 0.04 gave 6 failure haptics plus 6 banner writes, on a watch at 5%. Also, the message says 'Amika voice OFF, text only' but voice output is not turned off; only starting Talk is blocked.
3. Ideas.swift:115: 'Keeps the WC message well under the 10 KB sendMessage limit' is false for non-ASCII text. Probe: PhoneHandoff with 4000 emoji is 16,183 plist bytes and fitsInSendMessage() returns false (spec line 375: sendMessage under 10 KB). 4000 CJK characters is 8,183 bytes, which fits.
4. bridge/ideas.py:94-97 clean_idea drops every Unicode category C character, which includes Cf: zero-width joiner and zero-width non-joiner. Probe: a family emoji came back split into 3 emoji and the ZWNJ was removed from Persian text. This contradicts the docstring 'kept as dictated, minus control characters'. Keep Cf or use bridge/sanitize.py's rules.
5. bridge/ideas.py:145: GET /ideas?since= compares received_at at whole-second precision with a strict '>'. Probe: 3 ideas in the same second, page limit=2, then since=<last received_at> returns [], so i-2 is lost. Nothing calls GET yet, but the contract describes it as a cursor.
6. bridge/ideas.py parse_time: created_at '0001-01-01T00:00:00+05:00' or since '9999-12-31T23:59:59-05:00' raises OverflowError, which is not caught, so the server returns 500 instead of 422 (probe). Requires an authed client; the response body is generic.
7. Phone IdeaRelay.receive ignores the idea dropped when the outbox passes 200, so ideas are lost silently. IdeaOutbox's own doc says 'and the app says so'. lastError is set but never shown.
8. IdeaRelay.flush returns at once if a flush is already running (flushing guard), so an idea that arrives during a flush waits for the next testConnection (5 min).
9. Send to Phone appends the reply to the iPhone Chat a second time: relay() already appended it. Cosmetic.
10. StreamingTextView: the TimelineView ticks every 0.5 s even after isFinal, while TalkView is open. Battery cost not measured.
11. TalkToAmikaIntent uses `.onChange(of: IntentInbox.shared.talkRequests)`, which does not fire for the value present when the view first appears. If perform() runs before Home appears on a cold launch, the app opens without starting a turn. Not measured.
12. A Look queued during a Voice Chat turn starts at the same moment talkInput(.replyFinished) reopens the mic, so her spoken Look answer can be recorded into the user's next turn. Found by reading the code; not measured.
13. Shared files were not edited purely additively, as the brief asked: Home's avatar NavigationLink to TalkView was replaced by the hold area, the tapTalk() body was replaced, and recorder.onSilence was rewired. The changes are needed for the feature; TalkUITests still passed in the watch step of run 46817956147.
14. The UI test's holdTrace is written at press-down (WatchViewModel.beginListening), so 'held: Listening...' shows that listening started, not that it was still listening mid-press.
15. Delete All gaps for the M6 app work: the Watch's 'amika.ideaOutbox', the iPhone's 'amika.phoneIdeaOutbox' (UserDefaults), delivered 'send-to-phone' notifications and the clipboard copy have no wipe hook. No app-side Delete All exists at this commit. The Bridge ideas table is covered by the StoreSpec wipe (tested).
16. The brief said Quick Idea should use OfflineQueue; the branch uses IdeaOutbox plus transferUserInfo instead. The choice is recorded in the notes; I judge it reasonable (OfflineQueue's limit of 5 would drop ideas).
17. Rules: no paid APIs added; no images, base64 blobs or reference photos in the diff; no real-person names in art prompts (the diff contains no art prompts).

## Claims not checked (R-002)

- DeviceState.swift: 'Water Lock ... cannot read it. Proxy: none'. Checked and false: isWaterLockEnabled exists, watchOS 6.1+.
- Ideas.swift PhoneHandoff: 'well under the 10 KB sendMessage limit'. Checked and false for emoji text (16,183 bytes).
- HoldToTalk.swift header: 'a touch ... that turns into a scroll, is thrown away'. Checked and false (scroll probe).
- TalkMode.voiceChat.detail and TalkModes.swift header: 'speaking while she talks stops her' / 'Talk over Amika to interrupt her'. Checked and false: no producer of .speechWhileSpeaking.
- bridge/ideas.py docstring: 'kept as dictated, minus control characters'. Checked and inaccurate: format characters (ZWJ, ZWNJ) are stripped too.
- IdeaOutbox doc: 'past it the oldest is dropped (and the app says so)'. True on the Watch, false on the iPhone.
- Commit 595ee86 message: 'Water Lock / 5% battery gate'. Only the battery half works.
- AppIntents.swift: 'Apple's App Shortcuts page names no Siri capability requirement'. I did not verify it. Siri and Action Button reach on a free Apple ID is honestly marked NOT MEASURED.
- Watch and iPhone code compiles: shown only by CI. The watch step of run 46817956147 (595ee86) built and passed. That run's iOS step was cancelled. Run 46819939888 (04daeec) built both apps.
