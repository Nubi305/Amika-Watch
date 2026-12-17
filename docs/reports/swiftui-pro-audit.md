# swiftui-pro audit: her iPhone and Watch apps against the top SwiftUI checklists

Branch `claude/v15-swiftui-pro`, from `docs/briefs/swiftui-pro.md`. Written 2026-12-17.

**Method.** I read AmikaPhone/, AmikaWatch/, Shared/, AmikaWidgets/ and AmikaComplication/ in three passes: concurrency
and battery, VoiceOver and Dynamic Type, and state, navigation and watchOS. The checks were written in this project's
own words, from the ideas in the public checklists the brief names (SwiftUI Pro, Swift Concurrency Pro, Swift Testing
Pro, the claude-code-apple-skills watchOS and HIG checks). No text or code was copied from them (R-017).

**What was checked (R-002).** Everything below comes from reading code. Nothing was run on a device and nothing was
timed. Every battery or frame-time cost is **not measured** unless a number is given. "Read" means I opened the lines
and confirmed the finding. "Agent" means an audit pass reported it and I have not re-read it yet.

**Ranking** is by what the person would feel: battery and smoothness every minute the apps run come first, then text
they cannot read or controls VoiceOver cannot reach, then rare hangs, then cleanups.

Fixed in round 1 is marked **R1**.

## A. Battery and frame time (felt every minute)

| # | Where | Rule | Risk | What the person feels | Fix | Status |
|---|---|---|---|---|---|---|
| A1 | AmikaWatch/ViewModels/WatchViewModel.swift:459 (`event`), :1218 (`screensTick`) | A mutating call on an `@Observable` stored struct notifies even when nothing changed | battery, frame time | Watch Home and her face re-render twice a second for as long as the app runs, Companion Mode included | Tick a copy and write it back only when it differs (`TalkMachine` made Equatable) | **R1**, Read |
| A2 | AmikaPhone/Onboarding/PhoneSetup.swift:124 | same | battery | iPhone Home re-renders every second for the life of the app (`showsOnHome` reads `hello`) | Same copy and compare | **R1**, Read |
| A3 | AmikaPhone/Services/ModelDownloads.swift:372 | Throttle high-rate model writes | frame time | While her mind downloads, every tab rebuilds on each URLSession callback (`showsLiteBanner` reads `done`) | Kept only when the progress moves 0.1% (AmikaCore `MindProgressStep`) | **R1**, Read |
| A4 | AmikaWatch/Views/ApprovalCard.swift:113 | same as A1 | battery | The card redraws 20 times a second for its whole 10 s, untouched | Copy and compare; it redraws only while the ring moves | **R1**, Read |
| A5 | AmikaPhone/Views/HomeStageViews.swift:456, PhoneViews.swift:56 | `@State` default values run on every view init | frame time | A throwaway `AVCaptureSession` on every Home re-init | `box` made lazy | **R1**, Read |
| A6 | Shared/AmikaFace.swift:494-501 | No lookups in a per-frame body | frame time | An asset-catalog lookup up to 20 times a second (PNG avatar path only) | Results cached by name | **R1**, Read |
| A7 | AmikaPhone/Views/ChatStatusBar.swift:17 | Pause timelines that draw nothing new | battery | Under Reduce Motion the streaming bubble redrew 4 times a second for a still cursor | `.animation(paused: reduceMotion)`, as the Watch's StreamingTextView | **R1**, Read |
| A8 | WatchViewModel.swift:172, AlwaysListeningEngine.swift:328 (started at WatchViewModel.swift:1157 even with Listen off), Views/LabView.swift:74, HealthKitManager.swift:93 | Timers stop when nothing needs them; set a tolerance | battery | Five wake-ups a second on the Watch, wrist down, through Companion Mode's workout session | One ticker with tolerance; the listening timer only while Listen is on; the Lab timer only during a run | **R2** in part: 10% tolerance on 8 repeating timers (iPhone and Watch); the Watch Lab's 1 s tick writes `wake` only on a change. Stopping the listening timer when Listen is off is not done: its tick is how the switch is read |
| A9 | AmikaPhone/Views/HelpersRow.swift:44-51, SparksView.swift:71,158 | Poll only while active; push only on change | battery | Home polls the Bridge every 30 s and pushes approvals to the Watch each time, also in the background with no Mac | Pause on `scenePhase != .active`; push on change | **R2**: written and pushed to the Watch only on a change. The poll itself stays (the Watch can be open while the iPhone is in the background) |
| A10 | AmikaPhone/Pet/Live2DStage.swift:191 | A display timer stops when idle | battery | 30 Hz poll while she is silent (only with Live2D on, off by default) | Start and stop with `VoiceMouth.on` | Agent |
| A11 | AmikaPhone/Views/HandsUndoButton.swift:15 | Bound a periodic timeline | battery | 1 Hz ticking for as long as Chat shows her last line, long after Undo's 10 s | `.explicit([deadline])`, or remove the view after the window | Agent; round 2 (beside the errands worker's files) |
| A12 | AmikaPhone/Models/PhoneModel.swift:161 (0.5 s), :1590 (100 ms turn door) | Event-driven over polling; tolerance | battery | Wake-ups while the audio session holds the app in the background | Tolerance now; events later | Agent |
| A13 | Shared/AliveAvatar.swift:202-206 | Read environment-like system state from an observed source | wrong frame rate | Turning on Low Power does not slow her face until something else redraws | Low Power in the environment, from PhoneResilience's observer | Agent |
| A14 | AmikaComplication/AmikaComplication.swift:24-28, AmikaWidgets/AmikaWidgets.swift:83-87, Shared/DayStore.swift:21 | Timeline reload budget | battery | About 24 forced reloads a day per kind, plus a calendar reload even when nothing changed | `.after(now + 6h)`; reload DayStore only on a change; relevance when replies wait | R3 in part: DayStore reloads only on a change; the hourly policy is the spec (17.7) |
| A15 | AmikaPhone/Services/DayContextRelay.swift:27-35 | No synchronous store queries on main | hitch | A hitch on every `EKEventStoreChanged` | `events(matching:)` off main | R3 |
| A16 | Shared/ArtPackDisplay.swift:141-149 | Decode images before first draw | hitch | A hitch on her first words after a pack lands | `preparingForDisplay()` off main when the library loads | Agent |
| A17 | Shared/AliveBodyView.swift:67-90 (owned by alive-body) | No per-frame allocation | frame time | Sprite lists rebuilt up to 60 times a second | Cache per (manifest, pose) | Agent; for alive-body |

## B. Text the person cannot read, controls VoiceOver cannot reach

| # | Where | Rule | Risk | What the person feels | Fix | Status |
|---|---|---|---|---|---|---|
| B1 | AmikaWatch/Interaction/StreamingText.swift:28 | Scale every text | Dynamic Type | Her reply, the most important text on the Watch, stays 15 pt at any text size | `@ScaledMetric(relativeTo: .body)`; the least height stays three base lines and larger text scrolls with the Crown | **R1**, Read |
| B2 | AmikaWatch/Views/WatchLiteBadge.swift:12 | same | Dynamic Type | The Lite badge stays 11 pt | Its 11 pt semibold rounded look through `@ScaledMetric(relativeTo: .caption2)` | **R1**, Read |
| B3 | AmikaWatch/Views/NeedsYouWatchView.swift:103 | No one-line cut on text the person acts on | Dynamic Type | They answer an item they can read only the start of | `lineLimit(3)` | **R1**, Read |
| B4 | AmikaPhone/Views/ChatStatusBar.swift:76-89 | Stack rows at accessibility sizes | Dynamic Type | At AX5 the queued message is a few letters wide, beside Send Now and Cancel | VStack at accessibility sizes, no line cap | **R1**, Read |
| B5 | AmikaPhone/Views/ChatStatusBar.swift:98-113 | same | Dynamic Type | Chat's field is a sliver beside a large Talk button at AX5 (Home's composer already stacks) | `AnyLayout` H/V, so the field keeps focus | **R1**, Read |
| B6 | Shared/CrisisCardView.swift:22,30 | The heading trait goes on the title only; announce what appears out of focus | VoiceOver | In a crisis turn the helplines appear silently, and the whole paragraph is read as one heading | Title is the heading; the fixed title is announced once per reply at queued priority (CrisisAnnouncer, keyed by the chat line or the Watch's flagged reply; never model text, R-2200) | **R1**, Read |
| B7 | AmikaWatch/Views/WatchScreens.swift:73 | Use the plural-aware label | VoiceOver | "Digest, 1 need reply", "0 need reply" | `AccessibilityText.digestButton` ("1 needs reply", "all caught up") | **R1**, Read |
| B8 | Shared/AmikaComponents.swift:227 | A custom label must not drop visible facts | VoiceOver | The time shown on a bubble is never read | Time as the accessibility value | **R1**, Read |
| B9 | AmikaPhone/Views/HandsUndoButton.swift:15, PhoneHands.swift:128 | Timed controls allow for assistive tech | VoiceOver, Switch Control | Undo is often gone before VoiceOver reaches it | Longer window while VoiceOver or Switch Control runs, plus an announcement. The 10 s is the lead's rule: the lead's call | Agent; needs lead |
| B10 | AmikaWatch/Views/ApprovalCard.swift:323-327 | A double-tap must do something | VoiceOver | "Hold to approve, button" does nothing on double-tap; Approve is only in the Actions rotor | Hint naming the action (a default approve is a safety choice for the lead) | **R2**: hint "Swipe up or down for Approve, then double-tap." (a default approve stays the lead's call) |
| B11 | AmikaPhone/Views/PhoneViews.swift:384-413, HomeStageViews.swift:369 | Announce results that arrive out of focus | VoiceOver | A Look's answer appears silently | Announce `lastLook` | **R2**: `Announce.queued` after both Look paths |
| B12 | ChatStatusBar.swift, AmikaWatch/Interaction/StreamingText.swift | same | VoiceOver | With her voice off, nothing says when her reply is complete | Announce on `isFinal`, only when her voice is off (else it talks over her) | **R2**: iPhone Chat (a line that just came, never history) and the Watch stream, only with her voice off |
| B13 | AmikaPhone/Views/HomeStageViews.swift:117 | Offer only actions that work | VoiceOver | The face's "Talk" action does nothing when hold is off | Offer the action only when `canHold` | **R2** |
| B14 | AmikaWatch/Interaction/HoldToTalk.swift:46 | Hints match how VoiceOver activates | VoiceOver | The hint says "hold", but VoiceOver activates with a double-tap | VoiceOver-specific hint | **R2**: AmikaCore `TalkMode.voiceOverHint`, tested |
| B15 | AmikaWatch/Views/ApprovalCard.swift:260,296 | No needless caps; scale fixed frames | Dynamic Type | Approval title cut at 3 lines inside a scroll view; "Hold" overflows its 60 pt ring | Drop the cap; `@ScaledMetric` ring | **R2**: title whole; ring `@ScaledMetric`, capped at 84 pt |
| B16 | Shared/AmikaComponents.swift:286-302 | Stack at accessibility sizes | Dynamic Type | Banner text squeezed beside Retry on iPhone at AX5 | Action under text at AX sizes (as the Watch branch) | **R2** |
| B17 | AmikaWatch/Views/WatchViews.swift:77,106,108 | same | Dynamic Type | Watch Home: her line capped at 2, the date cut to 1 line even in the stacked fallback | Larger caps at AX sizes | **R2** in part: her line gets twice the lines at accessibility sizes; the date stays one line |
| B18 | Whole project | Respect Increase Contrast | contrast | Increase Contrast changes nothing; secondary text and chip tints stay as they are | A high-contrast palette from `colorSchemeContrast`, added to the AmikaCore contrast proof | Agent; a design round |
| B19 | WatchViews.swift:86,172, WatchScreens.swift:80 | Instructions go in hints, not labels | VoiceOver | "Talk, double-tap to talk to Amika" is long and repeated | Label "Talk" plus a hint. About 15 UI-test lookups use these labels: they change with it | Agent; deferred |
| B20 | AmikaComplication/AmikaComplication.swift:59-66,100-106 | No meaning by colour alone | colour | On tinted faces, replies and approvals look the same | A glyph for approvals | R3 |
| B21 | AmikaCore Live2DSwitch.swift:70-110, AmikaPhone/Pet/Live2DStage.swift:51 | Respect Reduce Motion | motion | Live2D idle motion runs under Reduce Motion (only with Live2D on) | `?still=1` and no mouth timer | Agent |
| B22 | AmikaWatch/Views/ApprovalCard.swift:229 | A modal moves focus to itself | VoiceOver | The approval cover is modal, but focus stays where it was | `@AccessibilityFocusState` on its title | R3 |

## C. Rare hangs, races and wrong UI

| # | Where | Rule | Risk | What the person feels | Fix | Status |
|---|---|---|---|---|---|---|
| C1 | AmikaPhone/Services/PhoneAlwaysListening.swift:60 (reached from :502); AmikaWatch/Services/AlwaysListeningEngine.swift:72 | State shared with a real-time audio tap is locked | data race | A rare crash just after the wake phrase | `converter` and the callbacks under the lock, or stop before re-start | **R2**: `converter` and the callbacks under the lock, read once per buffer (iPhone and Watch) |
| C2 | AmikaPhone/Services/PhoneServices.swift:449-499 | One continuation per request | hang | "Looking..." that never ends when a Watch Look overlaps an iPhone Look | Refuse a second Look in flight, plus a timeout | **R2**: a second Look while one is in flight is refused (`unavailable`); no timeout added |
| C3 | AmikaPhone/Services/ModelDownloads.swift:119-124, :135-140 | Register a waiter before the event can fire | hang | Her mind's download stuck until relaunch | Check `landed` and a finished flag under the lock | **R2**: both races closed under the lock |
| C4 | AmikaPhone/Views/HomeStageViews.swift:462-498 | Check for cancellation after each await | battery, privacy | The camera can start after its window closed (green dot) | `Task.isCancelled` checks and a generation counter | **R2**: a generation counter; a start that resumes after its stop starts nothing |
| C5 | AmikaPhone/Services/PhoneHands.swift:76-78, PhoneHandsAlarmKit.swift:44 (errands worker's files) | No permission prompt from the background | wrong UI, stalled turn | A Watch question about the calendar, with the iPhone in a pocket, can wait on a prompt nobody sees | Foreground guard and a fixed line | Agent; for the errands worker |
| C6 | AmikaPhone/Services/PhoneNeedsYou.swift:184, HelpersRow.swift:42 | One sheet route at the root; present on active | wrong UI | "Open on iPhone" can do nothing when another sheet is up | Root `.sheet(item:)` with a pending value | Agent |
| C7 | AmikaWatch/Views/MorningView.swift:71-75, AmikaPhone/Views/MemoryViews.swift:1141 | `.sheet(item:)` for optional content | wrong UI | The moment sheet goes blank mid-dismiss; it is hosted off screen when Talk is pushed | `.sheet(item:)` at Home's root | R3 |
| C8 | AmikaPhone/Pet/PhonePet.swift:97-107 | Order matters: no detached tasks per update | stale UI | Lock Screen face stuck on "talking" | One ordered stream | R3 |
| C9 | AmikaWatch/Views/WatchScreens.swift:57,132 | One navigation source of truth | wrong UI | Digest pushed twice | `NavigationStack(path:)` | R3 |
| C10 | AmikaWatch/Services/SpeechRouteGuard.swift:83-86 | Alert bindings honour their setter | wrong UI | A system-dismissed alert leaves `asking` true | Setter calls `stopTapped()` | Agent. Not done: whether SwiftUI clears the binding before or after a button's action runs is not documented, so the setter could stop her voice before Continue |
| C11 | AmikaPhone/Services/PhoneMind.swift:117 | Invalidate a timer on its own thread | low | none felt | Invalidate on main | Agent |
| C12 | AmikaPhone/Services/DeviceDiagnostics.swift:25-45 | Lock shared writes | low | none felt | Lock in `keep` | R3 |
| C13 | AmikaPhone/Services/LiteAmika.swift:164 | Cancel a timeout task when the result comes | low | none felt | Keep and cancel the task | R3 |

## D. Deprecated APIs (iOS 26/27, watchOS 26/27)

A grep sweep found none of the usual ones: no NavigationView, `foregroundColor`, `cornerRadius`, one-argument
`onChange`, `ObservableObject`/`@Published`, `PreviewProvider`, `Timer.publish`, ClockKit, `WKExtension`,
`UIScreen.main`, `keyWindow`, `Task.sleep(nanoseconds:)` or `AVAudioSession.recordPermission`. That is a better
starting point than most projects.

Left to tidy: the view-argument `.overlay(X)` and `.background(X)` forms at AmikaPhone/Views/DigestWiringViews.swift:140,
SparksView.swift:255, LiteViews.swift:15, AmikaWatch/Views/WatchLiteBadge.swift:14, Shared/AmikaComponents.swift:186 and
AmikaComplication/AmikaComplication.swift:64,103. Also `String(format:)` in one Text, in the debug DesignShowcase only.

## Checked and fine

- All 9 `MainActor.assumeIsolated` sites run on main (background-task expiry handlers, `queue: .main` observers, a
  main-queue metadata delegate, a Timer scheduled on main, a `DispatchQueue.main.async`).
- Every `withChecked(Throwing)Continuation` resumes exactly once (ResumeOnce, Once/Cancel, LocationOnce and the rest).
- WatchConnectivity delegates on both sides are `nonisolated` and hop to the main actor.
- The smart-alarm extended runtime session is invalidated on every path; the hourly refresh books the next one first.
- Phone text uses text styles and Watch text uses `@ScaledMetric`, apart from B1 and B2. Avatars are one labelled image
  and go still under Reduce Motion and on Always-On.
- The errands compose sheet the brief names (F-review-02) is not on this branch: `git log --all -S HandsCompose` and
  `-S PhoneCompose` are empty here. Its foreground guard is the errands worker's.

## Rounds

- **Round 1** (A1-A7, B1-B8: 15 fixes). Pure rules got tests in AmikaCore (QuietTickTests: `TalkMachine` Equatable,
  idle ticks change nothing; `MindProgressStep`). The apps' parts are judged by the Compile. Faster or lighter is
  **not measured**: the fixes remove writes that SwiftUI re-renders on, and no frame probe was run.
  Compile run 50004582235 on aee72745: apple (iPhone and Watch with every test target, and the arm64_32 Watch device
  build) and core-mac both succeeded. The Compile builds the UI tests but does not run them: they run in the lead's
  deciding run.
- **Round 1 review follow-up** (the lead's Opus review: no MUST). SHOULD: the crisis card's announcement repeated on
  every appear (Chat, Home and three Watch screens). It is now said once per reply key, at low (queued) priority, and
  never for a card with no key (one the person opened, a queued or busy notice). NIT: the Lite badge keeps its old
  11 pt semibold rounded look, scaled. Probe: AmikaPhoneUITests/CrisisUITests. The Watch's CrisisUITests and
  AccessibilityOrderUITests cannot run in a Compile probe (iPhone tests only).
  Compile run 50090542615 on cd7d3559: apple and core-mac succeeded (the first dispatch, 50087106338, was cancelled
  after 15 minutes queued for a runner and built nothing). Probe AmikaPhoneUITests/CrisisUITests: all 4 tests passed
  (the card beside her reply with its audit, the low-contrast line counted, the country screen, the Settings rows).
  The Watch's CrisisUITests and AccessibilityOrderUITests did not run here.
- **Round 2** (15 fixes: A8 in part, A9, B10-B17, C1-C4). Pure rules got tests in AmikaCore (`TalkMode.voiceOverHint`:
  a double-tap in hold mode starts, then sends). The races are closed by reading: no stress test reproduces them here.
  Faster or lighter is **not measured**.
  Compile run 50114728557 on 261635cf: the build succeeded (apple, the Watch device build, core-mac); the probe
  failed. Passed: DynamicTypeUITests 3 of 3, LookUITests 3 of 3. Failed:
  MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit, on one named "Contrast failed" for the
  'Keep downloaded model files' switch at the largest size. The audit rules measured that same text at 21.00:1 over
  4 lines, fully in view. This is the unexplained case already in finding F-general-97201 (it varies between runs on
  the same code). Round 2 did not touch that card (ModelDownloadViews.swift) or the Demo Mode banner above it. The
  probe's 31-minute stop came during MindDownloadUITests' second test, so SparksUITests, StreamingUITests and
  PhoneHomeUITests never started. Re-probed: that one test plus the three classes that never started.
  Re-probe run 50132019832 on d4facb3c (50128893142 before it was cancelled after waiting for a runner): the build
  succeeded; PhoneHomeUITests 6 of 6 and SparksUITests 2 of 2 passed; StreamingUITests started and was cut by the
  31-minute stop. The mind-ask test failed again at the largest size, on two named contrast flags, 'Amika's mind is
  a 2.5 GB download.' and 'Keep downloaded model files', which the audit rules measured at 20.24:1 and 21.00:1. Same
  as F-general-97201 (pre-existing, on a card no round touched). StreamingUITests goes into round 3's probe.
- **Round 3** (9 findings, A14 in part). C8: the Live Activity's updates and its end wait for the one before, so
  the Lock Screen cannot be left on "talking" after a turn ended. C9: the Watch's Digest and Settings buttons go
  through `model.route`, the one path the swipes and "Open Digest" use, so a tap during a swipe cannot push the Digest
  twice. C7: the Watch's moment sheet and the iPhone's learned-card forget sheet are `.sheet(item:)` and keep their
  content while they slide away (`MomentPush` is now Identifiable, by its push id, tested in AmikaCore). A14 in part:
  the Watch's calendar line reloads the complication only when the events changed (the hourly timeline is the spec,
  17.7, and stays). A15: EventKit's query runs off the main thread, and a read finished after Calendar was turned
  off keeps nothing. B22: VoiceOver goes to an approval's title (a heading) when its card comes up. B20: on the
  complications an approval count carries a hand glyph, so a tinted face does not tell it from replies by colour
  alone. C12: MetricKit's payloads are kept under the lock that start() holds. C13: Lite's 10-second recognition
  timeout is cancelled when the answer comes.
  Left: C6 (needs one sheet route at the iPhone's root, a structural change), C11 (a timer invalidated in deinit;
  nothing felt, and a main-thread hop from deinit fights Swift 6's checks), A10, A13, A16 and B21 (Live2DStage,
  AliveAvatar and ArtPackDisplay are in alive-body's commits), B18 (a design round). Faster or lighter is
  **not measured**.
  Compile run 50147997330 on a9267fed (50144898399 before it was cancelled after 15 minutes waiting for a runner,
  having built nothing): apple (iPhone, Watch, every test target, the Watch device build) and core-mac succeeded.
  Probe: all 4 passed: StreamingUITests (round 2's leftover), MemoryUITests' learned-card forget and its audit (the
  sheet by item), PhonePetUITests (every pet state on Home). The Watch's tests (approval focus, Digest route, the
  moment sheet, complications) run in the lead's apple-watch job, not here.
