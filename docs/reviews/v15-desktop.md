# Review: desktop (v15-desktop)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-desktop @ ac6adf3

**Verdict: fix**

Tests: At ac6adf3: Bridge pytest 1262 passed, 8 skipped (the lead's venv; no new dependency). AmikaCore swift test 678 tests in 97 suites passed. .github/scripts/test_mac_app_workflow.py 3 passed; lint_plists.py passes. On the trial merge with the local lead branch: Bridge 1263 passed, 8 skipped; AmikaCore 690 passed; .github/scripts 35 passed. macOS CI: not measured. No Mac app or CI run has completed on this branch (three cancelled, the latest queued on eaccc79). Own probe: MacModel.swift and MacStub.swift compile under Swift 6.2 on Linux against AmikaCore with stubs for the AppKit-side types; running it reproduced the stub 404, the typed-send state sequence and the suppressed approval notice. The other AmikaMac files (MacServices, MacVoice, MacDeskWindow, MacFaceView, AmikaMacApp, the views, UI tests) were checked by reading only; I found no compile error. The review worktree /tmp/rev7-desktop was removed.

## Blocking

### B1. AmikaMac/MacStub.swift (line 46) with AmikaMacUITests/AmikaMacUITests.swift

The UI-test pretend Bridge answers GET /digest, but BridgeClient.digest() requests GET /hourly-digest?device=phone. The stub returns 404, MacModel.refresh() throws before loadHistory(), and the app sits on connection = .problem("Bridge error 404") with no digest and no chat. Reproduced on Linux: I compiled the real MacModel.swift and MacStub.swift against AmikaCore with stubs for the AppKit pieces; after refresh() it printed `connection problem("Bridge error 404") chat 0 approvals 1 needsReply 0`. With the one path changed to /hourly-digest, every flow worked (connected, 2 chat lines, reply sent, approval, talk, pair). The stub is unchanged at the branch's current head 78fa511.

Failure scenario: The Mac app workflow's UI tests go red once a runner picks them up: testAReplyIsSentOnlyAfterYes never finds replyButton-m-1; testDeleteAllNeedsTheWordAndClearsTheMac never sees "Good morning, Amika."; the status and digest screenshots show "Bridge error 404". The brief's judge 3 (macOS CI green) cannot pass.

### B2. AmikaMac/ (whole target), docs/MAC_APP.md line 9, docs/BUILD_ON_MAC.md section 4

The Mac app has never been compiled by Xcode. Every Mac app run on this branch was cancelled or is still queued (46949428463 cancelled on 24af254, 46949929030 cancelled on 14db5f0, 46952839052 queued on eaccc79). Yet both docs say it is "built and UI-tested on GitHub's macOS runners". That breaks R-002, and the brief says the Apple code is done only when that CI is green.

Failure scenario: The lead merges on the strength of the doc claim; the first real xcodebuild of AmikaMac happens on the lead branch (build-only job) or on the user's Mac, where any compile error in the AppKit, Carbon or AVFoundation code first shows. I found none by reading, and MacModel.swift does compile under Swift 6 on Linux with stubs, but MacServices, MacVoice, MacDeskWindow, AmikaMacApp and the views are checked by reading only.

### B3. AmikaMac/MacModel.swift send() (about lines 352-365) and talkReleased() (about lines 329-331)

A typed Send while she is listening leaves the microphone open. send() only guards phase != .thinking, so from .listening it moves the phase to .thinking and then .idle without stopping the recorder. talkReleased() then returns at `guard phase == .listening` before recorder.stop(), so the AVAudioEngine and its tap keep running. Read in the code; the state sequence was reproduced in the Linux probe (listening, typed send gives idle, release gives idle and never reaches stop). The Send button and the field's onSubmit are enabled during listening.

Failure scenario: The user presses Talk (press-to-start), changes their mind, types a message and presses Return. The mic indicator stays on and up to 60 s of audio is buffered in memory until the next Talk press. That contradicts the Info.plist promise "Amika listens only while you hold the hotkey or press Talk" and docs/MAC_APP.md "The microphone is on only between press and release".

### B4. AmikaCore/Sources/AmikaCore/MacCompanion.swift MacNoticePlanner.plan (lines 380-402) with AmikaMac/AmikaMacApp.swift anyWindowVisible

Approval and needs-reply notifications never fire in the default setup. anyWindowVisible counts the desk window, which is on by default, and plan() marks approvals and messages as seen whenever a window is visible. The desk window shows only her face, her last line and a Talk button, with no approval or message text. Reproduced with the planner: windowVisible true gives 0 notices, and a later windowVisible false also gives 0 because the approval is already seen. The brief's item 5 asks for notifications for approvals and replies needing a Yes.

Failure scenario: Amika sits on the desk (default) and the full window is closed. OpenAmika asks for an approval, or new mail needs a reply. No notification, no caption, no sound; only her face state changes. Hiding the desk window later does not announce it either. The job waits unseen until the user happens to open the full window.


## Non-blocking

- Private art pack and shared alive runtime are not used (brief item 1): there is no /art/manifest or /art/file call, no AliveDirector, LipSync or VoiceMouth. The Mac shows the drawn face (Shared/AmikaFace.swift AmikaDrawing + PetFrame) with a mouth driven by AVAudioPlayer metering (MacTalk.mouthOpen). docs/MAC_APP.md says so under "Not built yet"; those pieces are not on the lead either. So the lead note's "alive face and lip-sync come from the shared runtime" is not true yet.
- Upload format: the Mac sends 24 kHz PCM labelled pcm16_24k_mono; the brief says 16 kHz (D-47). It matches AudioRequest on the lead today, and the comment in MacCompanion and the doc say 24 kHz. Revisit when the perf branch changes AudioRequest.
- Shared settings are read-only on the Mac; the brief asked for the same AmikaSettings kept in step through BridgeSettingsSync. The decision is documented with its reason; the lead should number or reject it.
- MacModel.sayHour plays whatever /hourly/clip returns, including the Bridge's chime (voice == "tone"). The Watch and iPhone never play the chime as her line (HourlyRuntime.isSpoken, review B1).
- MacModel.hourAndNotices passes mute: nil to MacHourly.decide, so the Watch's snooze and mute-today never reach the Mac, although docs/MAC_APP.md says a snooze silences the Mac entirely.
- Unpair while listening leaves the phase stuck at .listening: talkReleased returns at `guard let client` after stopping the recorder, and every later press is ignored until relaunch.
- MacRecorder.start installs the tap with the input node's format even when its sample rate is 0 (no input device); AVAudioEngine raises an Objective-C exception there. Unlikely on a laptop.
- Delete All does not stop a recording in progress or clear the recorder's buffered samples. MacDeleteAll.keysToRemove only removes keys starting with "amika.", so a future Mac key without that prefix would be missed; no test enforces the prefix.
- With no client (not paired), deleteAll says "the Bridge could not be reached", which is misleading.
- A Bridge that vanishes while connected is reported offline only after 5 failed 30-second checks (about 2.5 minutes), because staysQuiet reuses the wake retry count for the steady loop.
- refresh() is all-or-nothing: one failing route (as the 404 above showed) blocks the chat history and turns the whole status into "problem".
- The hourly line is detected by a 30 s poll, so it can be up to 30 s late; nothing is scheduled at :00.
- The approval title goes into a notification body (lock screen). It is cleaned and cut to 180 characters, but titles come from OpenAmika tools and can carry message content. Deliberate and documented; the lead should decide.
- /pair/local: opens nothing new to the network. It has the same loopback-peer, Host, Origin and X-Forwarded-For guard as /pair, plus a 403 for any Sec-Fetch-Site header, a one-time token, no-store, and the token is not logged (tests pass). Any local process or other local user can now pair with two plain HTTP calls; before it had to decode the QR from /pair or /pair.txt, so this is convenience, not a new capability.
- Bridge key handling is correct by reading: Keychain only (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, not synchronizable), never in UserDefaults, no print or Logger in AmikaMac. An ad-hoc signed build falls back to the login keychain, where the accessibility class does not apply (documented, not measured).
- Private art is not bundled: the AmikaMac target lists only AmikaMac/ and three Shared files, no asset catalog; AmikaArt.has returns false without UIKit. The diff adds no images or base64, and no personal details; stub names are made up.

## Claims not checked

- docs/MAC_APP.md "State: built and UI-tested on GitHub's macOS runners" and the same sentence in docs/BUILD_ON_MAC.md section 4: no Mac app run has completed.
- docs/MAC_APP.md "Both are UI-tested" (reply only after Yes, approval only by its button): the tests exist but have never run, and the reply test cannot pass with the current stub.
- docs/MAC_APP.md "there is no combination in which both speak" / "by construction": the test covers only the case where both devices hold the same settings. The Mac reads the Bridge's copy; if the iPhone's change has not reached the Bridge (Bridge offline at the time), the Watch and the Mac can both speak.
- docs/MAC_APP.md "Quiet hours, a snooze and Quiet until tomorrow silence the Mac entirely": the app never passes a snooze (mute: nil).
- docs/MAC_APP.md "The microphone is on only between press and release": false in the typed-send case above.
- MacNoticePlanner comment and the model's "when a window is visible, the windows show what a notification would say": the desk window shows none of it.
- Hides in full-screen apps, borderless resize, hotkey, SMAppService, notifications, Keychain on both signing styles: all listed as not measured in the doc, correctly.

## Merge notes

- The branch has moved since ac6adf3: origin/claude/v15-desktop is now 78fa511 (eaccc79 targets macOS 15.0, CI on macos-15, D-61, and edits Shared/AmikaComponents.swift and AmikaDesign.swift with #available guards). This review covers ac6adf3 only; the stub path bug is still in 78fa511. Review the Shared edits before merging: the Watch and iPhone compile those files.
- Trial merge of ac6adf3 into the local claude/epic-brown-wgr4lg (9d5d5f7): two conflicts. project.yml options.deploymentTarget: keep the lead's iOS "26.0" and watchOS "26.0" and add the macOS line ("26.0" at ac6adf3; "15.0" at the newer head). memory/STATE.md: notes, take the lead's. With that resolution: Bridge pytest 1263 passed, 8 skipped; AmikaCore swift test 690 passed; .github/scripts pytest 35 passed.
- project.yml: the new AmikaMac and AmikaMacUITests targets and the AmikaMac scheme sit between AmikaWidgets and schemes; every branch that adds a target or scheme (mac-setup, mac-brain, onboarding, phone-wiring) will touch the same area.
- .github/workflows/mac-app.yml runs on workflow_dispatch and on pushes to main, claude/epic-brown-wgr4lg and claude/v15-desktop, filtered to AmikaMac/**, AmikaMacUITests/**, AmikaCore/Sources/**, Shared/**, Config/**, project.yml and the workflow itself. It does not run on other claude/** branches, but on the lead it takes a macOS runner (build-only, 45 min limit, cancel-in-progress) for nearly every merge, because most merges touch AmikaCore/Sources or Shared. Consider narrowing the lead's paths. Remove claude/v15-desktop from the branches list after the merge (test_mac_app_workflow.py allows that).
- ci.yml is unchanged by this branch, but a project.yml change triggers the phone and Watch macOS jobs.
- No wiring lines are needed at merge: bridge.pairing is already in FEATURES and /pair/local is registered inside it. tests/test_redteam_access.py adds /pair/local to its public set; if the redteam or pairing branches edit that set or bridge/pairing.py, expect a small conflict.
- AmikaCore/Sources/AmikaCore/DeleteAll.swift registry gains three AmikaMac/MacServices.swift entries, and DeleteAllTests.appFolders gains "AmikaMac". Any branch that adds a storing call under AmikaMac/ (mac-brain, alive-b) must register it or DeleteAllTests fails.
- When alive-b merges: MacFaceView.swift must move to the shared stage (AliveDirector, LipSync or VoiceMouth, /art/manifest and /art/file), and the AmikaMac sources list in project.yml must add those Shared files. Check that they compile without UIKit; AmikaArt.has returns false on macOS, so private art needs an AppKit path.
- Entitlements (Config/Entitlements/AmikaMac.entitlements): app-sandbox, network.client, device.audio-input. Info.plist: NSMicrophoneUsageDescription and NSAppTransportSecurity/NSAllowsLocalNetworking; lint_plists.py now requires both. mac-brain (her brain on the Mac) or mac-setup may need more (e.g. network.server, files); none are here. No migrations.
- Keychain service com.amika.mac.bridge / account api-key, and UserDefaults keys amika.bridgeURL (shared name with the iPhone's kept key) and amika.mac.*: mac-setup's installer should not assume another location for the key.
- Decisions in docs/MAC_APP.md ("for the lead to number") are not in docs/DECISIONS.md: hourly rule, read-only settings, /pair/local, AppKit windows, press-to-start Talk, resampling in AmikaCore.
