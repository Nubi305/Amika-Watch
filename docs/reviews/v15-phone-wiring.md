# Review: phone-wiring (v15-phone-wiring)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-phone-wiring

**Verdict: fix**

Tests: At e6503ba. Bridge: 1262 passed, 8 skipped (113 s), using the lead's venv; the branch adds no dependency. AmikaCore: `swift test` passed, 661 tests in 99 suites. macOS CI: no completed result. Runs 46944801753 and 46947501930 (e6503ba) and 46952921136 (564667c) were all cancelled; in 46947501930 the bridge and install-lint jobs passed, the apple job's iOS step was cancelled and its log is gone. `swiftc -parse` is clean on the eight changed app files and the UI test file. Probes: a throwaway pytest against the real app (lite upload, then GET /chat/history, and /debug capabilities = []), and a throwaway swift test for the two ChatCache.merged cases. Both were deleted and the worktree is removed.

## Blocking

### B1. AmikaPhone/ (Models/PhoneWiring.swift, Views/*WiringViews.swift, Views/PhoneViews.swift, Services/PhoneServices.swift), AmikaPhoneUITests/PhoneWiringUITests.swift

The iPhone code and its 14 UI tests have never been compiled or run. This is an unmet gate from the brief (judge 3: done only when macOS CI is green), not a compile error I found. All three CI runs on the branch were cancelled: 46944801753 and 46947501930 on e6503ba, 46952921136 on 564667c. In 46947501930 the apple job's 'iOS build + UI tests' step is 'cancelled' and no log is kept (404). The main app commit ad8291c was pushed with [skip ci]. My read of every new app file and `swiftc -parse` on each found no error, but that cannot check types, actor isolation or the accessibility audit.

Failure scenario: Merging puts about 1,200 lines of unbuilt SwiftUI/AVFoundation code and 14 unrun UI tests (11 new audited screens) on the lead branch. A type error, a Swift 6 isolation error or an audit failure would turn the lead branch's apple job red for every other piece. One green apple run on the merged result clears this.

### B2. AmikaCore/Sources/AmikaCore/PhoneWiring.swift (ChatCache.merged, about lines 40-54)

Loading the Bridge's chat history strips the Lite label from Lite Amika's lines. GET /chat/history has no mode field (ChatTurn is id, session_id, role, text, at). `merged` drops the local line when the Bridge holds the same words and keeps the remote copy, which is built with lite false. docs/LITE.md says every lite reply is labelled in Chat.

Failure scenario: Reproduced with a throwaway swift test: local lines 'are you there' and 'I'm here' with lite true, plus a history holding the same two turns (as the Bridge returns them after POST /chat/history, which I ran: stored 2), gives both lines with lite=false. On the phone: a Lite turn while the PC sleeps, the PC wakes and the turns upload, the user opens Chat, and the lite capsule is gone. The unlabelled copy is then saved in amika.chat.cache. LiteUITests cannot catch it because they run with no Bridge history.


## Non-blocking

- ChatCache.merged doubles every turn when the PC clock and the iPhone clock differ by more than 5 minutes (sameTurnWindow is 300 s). Reproduced: local 'hi'/'hello' at 10:00 and the same turns in history at 10:06 give ['hi','hello','hi','hello']. This is the clock-drift case the same branch warns about in Settings. Matching on the Bridge's turn id or session would avoid it.
- Mute Sender takes one tap from the long-press menu or the thread screen, with no confirmation and no way to undo it on the iPhone. MailSourcesResponse.mutedSenders is fetched but never shown, and nothing calls MuteRequest(muted: false).
- The Talk button never falls back to Lite Amika. PhoneWiring.talkRecorded calls answerWakeOnPhone, which on an unreachable Bridge returns and speaks 'Bridge offline - Check PC is on', even when Lite is available.
- A double Talk tap can start the capture twice. If Talk is tapped, cancelled and tapped again while the microphone permission alert is up, two startTalk tasks both pass the `talk.state == .listening` guard and both call capture.start(.request). Read in code, not run.
- HomeWaiting hangs two `.task(id: attempt)` on a Group around a switch, and the second sets `waited = 0` when it starts. If SwiftUI restarts the tasks when the branch changes from the skeleton to the banner, the 'Tap to retry' banner would reset itself to loading. Not run; the doc says this row has no UI test. The state is reachable only while a digest call hangs past 10 s.
- Home now calls refreshDigest whenever it shows with no digest and no error. It did not fetch before.
- Delete All can be undone by a call already in flight. wipeThisPhone clears the keys and the screen, but a loadChatHistory or refreshDigest that lands afterwards writes amika.chat.cache or amika.digest.cache again; there is no wipe generation check. Read in code, not reproduced. If the Bridge was unreachable during Delete All, the next Chat open re-downloads and re-caches its history, which the existing outcome text ('delete again when the PC is on') covers.
- Look answers and Bridge error lines that land in Chat are now kept 7 days in UserDefaults along with the rest of Chat. The spec's Save Descriptions switch is not built (the doc lists it under Not done), so nothing turns that off.
- MailDisconnect.done says '<source> disconnected' whenever success is true, even when the Bridge reports applied=false (nothing was removed).
- The UITestBridge transport ships in the release app and is switched on by the launch argument -AmikaUITestBridge, with no #if DEBUG. This matches the existing -AmikaUITest convention and I see no way to set it on a stock device.
- Opening Debug Info or Feedback runs model.testConnection() each time (loadDebug). That also pushes settings to the Watch, refreshes the persona and flushes ideas.
- After a history merge, setChat rebuilds every ChatLine with a new UUID, so the whole Chat list is re-identified and may jump when history loads.

## Claims not checked

- Every new app file is headed 'judged by the macOS CI (D-07)', but no CI run on this branch finished its iOS step, so none has been judged yet.
- The ExportFile comment says the export is 'never written to disk by this app'. Whether ShareLink with a DataRepresentation writes a temporary file is not checked.
- docs/PHONE_WIRING.md decision 4 says a greyed control 'fails the contrast audit'. No audit run on this branch shows that.
- The camera code is unmeasured on a device: upright capture from RotationCoordinator(previewLayer: nil) read straight after startRunning, the maxPhotoDimensions pick, and the 300 KB result. The doc's 'Not measured' section says so honestly.
- The Gmail disconnect text says the Bridge 'asked Google to revoke it'. I only saw that bridge/messages.py imports revoke_google; I did not trace the disconnect route's call.
- Checked and true: Microsoft's OpenID metadata lists no revocation endpoint (fetched today: token, userinfo, authorization, device_authorization, end_session, kerberos only).
- Checked and true: the three new UserDefaults keys (amika.chat.cache, amika.digest.cache, amika.camera.log) are removed by DeleteAll.keysToRemove, which removes everything except keptKeys.
- Checked and true: the bug report holds no account address; DebugReport.mailStatus cuts the detail before ' - ' and BridgeError.userMessage has no URL in it. Read in code. The .insecureURL reason text was not checked.

## Merge notes

- The trial merge of e6503ba into local claude/epic-brown-wgr4lg (9d5d5f7) has one conflict: AmikaPhone/Views/PhoneViews.swift, in CameraView. The lead's side rebuilt the Camera tab as cards (no Form sections); this branch added CameraPermissionRow(looking:) and DeskModePlaceholder() to the old 'Toggles' Section. Take the lead's layout and put both views back inside the Toggles card. testCameraDeniedOffersOpenSettings needs cameraOpenSettingsButton and deskModePlaceholder, and its audit will then run on the new layout for the first time.
- The branch tip is now 564667c, not e6503ba. The commits after e6503ba look like merges of the lead branch only (D-61 Xcode 26.3, notes); I did not review them.
- My `git fetch origin claude/v15-phone-wiring` in /home/user/Amika-Watch moved that remote-tracking ref from e6503ba to 564667c. No files or local branches changed, and the review worktree is removed.
- PhoneModel.swift edits that crisis-b and voice-b will touch: `chat` gained a didSet (wiring.chatChanged); `let wiring = PhoneWiring()` with wiring.attach(self) at the end of init; client() picks PhoneWiring.uiTestBridge as transport; testConnection calls wiring.connectionChecked in all three paths; refreshDigest calls wiring.digestArrived; lookNow uses `cameraLog = wiring.photoTaken()`; wipeThisPhone calls wiring.wipe(); a new extension adds setChat, setDigest and setCameraLog. Any new code that appends to `chat` is saved to UserDefaults automatically.
- The Talk button goes through PhoneModel.answerWakeOnPhone and PhoneVoice.say. crisis-b's iPhone backstop (D-60) and voice-b's deafness while she speaks (D-56) must cover that path or the Talk button skips them. It reuses PhoneWakeCapture in request mode and is hidden while PhoneListening.shared.phoneEnabled.
- PhoneThreadView is deleted and replaced by ThreadScreen in DigestWiringViews.swift. Any branch that still references PhoneThreadView will not compile. PhoneModel.sendReply stays because Notifications.swift uses it.
- Shared-file edits in PhoneViews.swift that onboarding, resilience and the digest views of bridge-ops-b may touch: Home (PhoneTalkButton, HomeWaiting replaces the skeleton row), ChatView (searchable, refreshable, task), PhoneDigestView (source picker, DigestProblemBanners replaces the error banner, contextMenu, DigestMoreRow, sheet), PhoneDigestRow (ItemBadges), and Settings (ConnectionHelpRows, QuietHoursLink, the Accounts link replaces the iMessage toggle, Debug Info and Feedback links).
- Bridge: bridge/ops.py adds CAPABILITY_ROUTES and capabilities(app); bridge/schemas.py adds DebugResponse.capabilities; the debug.json fixture and DebugInfo.capabilities change with them. This will likely conflict with bridge-ops-b. For Export My Data to appear, bridge-ops must register GET at exactly '/export'; the iPhone picks .zip or .json from the Content-Type. BridgeClient gains an internal raw().
- PhoneServices.swift CameraManager changed: CaptureParts gains `device`, stopRunning moved into a defer, maxPhotoDimensions and the rotation angle are set, and shrink() uses PhotoBudget. This conflicts with any other camera edit.
- No new Info.plist keys, entitlements, project.yml changes or migrations. New UserDefaults keys: amika.chat.cache, amika.digest.cache, amika.camera.log. I did not check that NSMicrophoneUsageDescription is present for the Talk button; Always Listening already uses the microphone.
- New launch arguments: -AmikaUITestBridge, -AmikaUITestKeepCaches, -AmikaUITestResetCaches, -AmikaUITestGmailDisconnected, -AmikaUITestExport, -AmikaUITestReplyFailsOnce, -AmikaUITestClockAhead, -AmikaUITestCameraDenied.
- isDemoMode now sees a cached digest restored at launch as a real digest, so the Demo Mode banner no longer shows when the Bridge is unreachable but a digest under 7 days old is cached.
- docs/PHONE_WIRING.md lists decisions for the lead to number: Export behind a /debug capability, Outlook not revoked at Microsoft, tap-to-talk instead of hold, Desk Mode as a labelled line, the in-app UI-test Bridge, and what is kept on the iPhone. The Outlook revoke gap is recorded only in that doc, not in docs/KNOWN_ISSUES.md.
- No images, base64 blobs, real names or personal details in the diff. The only addresses are example.com and example.org; the names in the test data are made up.
