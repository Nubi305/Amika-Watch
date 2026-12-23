# Brief: first-run (her real look and her mind, on the person's first day)

## Why

On 2026-12-19 the person installed Amika from TestFlight for the first time (build 23) and saw this:

1. **"This is not the right art."** A fresh install shows the built-in stand-in drawing. Her real look exists only in
   the private art pack (D-009: never in git, CI or the app bundle). The app never said so, and setup has no step to add
   it. Import Her Art is in Settings → Appearance, and they didn't find it.
2. **Her mind waited at "Downloading her mind: 0% of 2.5 GB"** on 5G and never moved. `ModelDownloads.swift` allows
   cellular only when the `cellular` switch is on. The screen didn't say she was waiting for Wi-Fi, and didn't offer a
   way on.
3. **The Watch step:** "Amika is not on your Watch yet." That is right, but the Watch app's install path is easy to
   miss.

The bar is a first day a professional app would ship: every waiting state says what it waits for and what to do, and
her real look is one tap away.

**Changed on 2026-12-22 (one-look, `docs/briefs/one-look.md`; the person asked for the drawing to go):** the built-in
drawing is deleted. Without her art a soft glow stands in her place, on every surface, from `HerLookSource`. Setup's
step says so in place of "the stand-in". Step 2's Home card is gone: one-look's "Bring her look in", over the glow on
Home, does the same and takes her 3D model too, so first-run's card would have asked twice. "Is she working?" and
setup's step count her 3D model as her look.

## Do (each step: tests first, gate exit 0, one Compile, the run id in your report)

1. **Her look in setup.** Add one optional step after the greeting: "Her look".
   - It shows the stand-in. It says plainly that her real look comes from the art pack the person keeps privately.
   - **Add her look** opens the Files picker filtered to .zip and runs the same `ArtPackImport.run` path as Settings.
   - **Later** skips it.
   - When a pack is already kept, the step is skipped.
   - The refusal sentences are the importer's own (`ArtPackImport.sentence`). Success shows her new look on the same
     screen.
   - The step works without the Mac and without network.
2. **A Home card while the stand-in shows.** "This is the stand-in look. Add her look →". One tap reaches the same
   picker. It goes away once a pack is kept, and they can dismiss it for good.
   - No text names or describes the private art.
3. **Her mind's download says what it waits for.** Use the real URLSession and network state (NWPathMonitor):
   - waiting for Wi-Fi;
   - downloading N% (speed and time left once known);
   - paused (Low Data Mode or Low Power);
   - failed (why, and Retry);
   - not enough space (how much is needed).
   On cellular, offer **"Download on cellular (2.5 GB)"**. It turns on the existing switch for this download only and
   says the size first. It is never automatic. Shown in setup, on Home until done, and in Settings.
4. **The Watch step.** Give the exact path: "On your Watch: open the App Store, then Purchased… or in the Watch app on
   your iPhone: My Watch → Available Apps → Amika → Install". Use the deep link to the Watch app if iOS allows one,
   and check it on the device only if you can (otherwise mark it not measured). The step updates by itself when the
   Watch app appears (WCSession isWatchAppInstalled).
5. **UI tests (Compile probes):**
   - the setup step with no pack: Later skips, Add opens the picker;
   - the Home card shows, dismisses and is gone with a pack;
   - each download state is rendered from a fake;
   - the cellular offer appears only on cellular.
   Accessibility audit clean at all sizes, light and dark (the app's audits).

6. **She answers from the first minute** (added by the lead after build 26: "she isn't really working"). Until her
   mind has downloaded, Lite (Apple's on-device model, docs/LITE.md) answers typed and spoken turns on the iPhone
   alone. A Mac never paired counts as away before the turn (AmikaCore `PhoneOnlyTurn.macAway`); before, Auto with
   fewer than three Mac turns measured picked the Mac, the turn failed there first, and with Apple Intelligence off it
   ended on "I can't answer just now". With Apple Intelligence off or its model not ready she says so in one line with
   the exact path, Settings → Apple Intelligence & Siri (`LiteAvailability.firstMinuteLine`). The crisis screen still
   runs first: the turn's verdict before the hands and before any line, and every line through CrisisBackstop
   (onPhone). Every combination is tested with fakes (FirstMinuteTests).
7. **"Is she working?"** One screen in Settings (under Setup), also linked from setup's last step. One line each, green
   (OK) or amber (Check) with the fix in plain words and, where the app can do it, one button: her mind, Apple
   Intelligence, her voice files, the crisis screen, microphone and speech, notifications, the Watch app, the Mac
   (optional), her look, the build. The top line names what to check, so one screenshot says what is wrong. Nothing
   private: states, percentages, the version and the build only (AmikaCore `WorkingCheck`; the app's
   WorkingViews.swift). UI tests with made-up states: `-AmikaUITestWorking green | amber | firstMinute`.

### Review 56 (the lead, on 48e32d4)

- **M1** "Download on cellular" after a relaunch: a Wi-Fi-only transfer that survived the app (or an older build) is
  cancelled with its resume data and the bytes go on in the cellular session (AmikaCore `SurvivingTransfer`, the
  app's BackgroundModelTransport). Tested on the fake transport, including an update over an older build with a
  Wi-Fi task still alive. Not measured on a device: a real relaunch, iOS's resume data across the two sessions.
- **M2** "Is she working?" says "through your Mac" only for a Mac that answers now, and "meanwhile" only when her mind
  or Apple Intelligence answers on the iPhone.
- The fixes name the real buttons: "Import Her Art" in Settings → Appearance (where the app has it; not Her Mind),
  and her mind's own buttons ("Download on cellular (2.5 GB)") on Settings → Her Mind → Her mind on this iPhone.
- With no Mac paired, Lite's and her mind's instructions name no Mac and call the person they/them
  (`LiteContext.macPaired`, `PromptPerson`, `PersonaSummary.neutralNoMac`); with a Mac the words are unchanged.
- The Watch step gives TestFlight first, then the Watch app's Available Apps. Device check: TestFlight's exact words.
- Microphone & speech checks `supportsOnDeviceRecognition`; the top line counts only lines with something to do
  ("Nothing to do" lines are shown, not counted); a build with no mind says so in both lines.
- Audits: every look for amber and green, the lower rows at each size, after the content holds still; the setup sheet
  and the Watch step's install ways (`-AmikaUITestWatchNoApp`, made-up) in every look.
- Apple's audit of the whole Working screen did not complete in time (code -56, three Compiles). The lead's ruling:
  two audits, not a known issue. The rows are audited in two halves, each its own test (`-AmikaUITestWorkingRows top
  | lower`, debug builds only), every row in exactly one half.
- Halves still failed contrast at the default size: Apple's audit scrolls a screen that does not fit, and left text
  under the navigation bar (Compile 50703078900, F-tests-12203). The lead: fix it, no set-aside. The rows are audited
  in four parts, each one screen at the default size (about 590 pt between the bars; amber's summary card about 220
  pt, its rows 91 to 185 pt): the summary card and rows 1-2, then rows 3-5, 6-8, 9-10 (AmikaCore `WorkingAuditPart`,
  `-AmikaUITestWorkingRows first | second | third | fourth`, debug builds only). The summary card shows in the first
  part only. Each row keeps its words. The UI test pins it: at the default size the part's last row is on screen with
  nothing scrolled. The edge drags before each audit are gone.

### Step 8 (the lead, from the Fable first-day QA on a fresh install: no Mac, no mind file, no Apple Intelligence)

1. **Crisis card.** On a flagged turn an app-made line (an error, "I can't answer just now", a Bridge line) never sits
   in front of the card: the card's fixed care line takes its place (`CrisisBackstop.careLine`, fixed words, R-2200);
   her model's words are never swapped, and with the card switched off the line stays. The keyboard goes away
   (Home and Chat) and Chat scrolls the card into view from its top, its first number on screen.
2. **Chat.** Chat follows new lines while the newest is in view (and always after their own); it stays where they
   scrolled up to otherwise. A drag on the conversation puts the keyboard away, and so does Done beside the field.
3. **No-Mac pull to refresh.** With no Mac paired, a pull to refresh does nothing and says nothing (no "Bridge offline
   - Check Mac is on").

After Compile 50668553187: the card's first number goes a quarter down the screen (at the largest size the card's
top at the top left the numbers 1000 pt below); the scroll is made again once the row is laid out and the keyboard
has moved; Return on an empty field puts the keyboard away (Chat and Home); her mind's download says "Paused" only
after their Pause, and otherwise why it stopped: "the connection dropped", or "cut off (error N)" with URLSession's
code (`MindPause.connectionLost`, `.cutOff`), Resume in each. The Working halves keep lines off the bars' edges
before each audit (iOS 26's scroll edge effect faded a line there).

After Compile 50691296362 (Chat followed every line, Return and Done put the keyboard away, the default-size card and
the no-Mac refresh passed): at the largest size Chat settles on the numbers with every line of hers above the screen,
so the test's wait takes the card as come and then drags back up to read the care line; the Working edge drags carry
the touch slop (a 9-point drag moved nothing and the direction flipped back and forth).

UI tests: `FirstDayChatUITests` (made-up words, default and largest size); the QA's `FirstDayUITests` (from
claude/v15-first-day-qa, unchanged) for its first reply, crisis line and mind download on this branch. Linux:
`CrisisBackstopTests`, `FirstDayChatSourceTests`. Not measured on a device: the keyboard and scroll on a real iPhone,
VoiceOver reading the card after the scroll.

### HIG finding 4 (the lead, from hig-audit's second pass on 7cbec91)

The privacy policy is reachable in the app (App Review 5.1.1): PRIVACY.md is bundled (project.yml; check_ipa.py fails
an archive without it) and the first-run disclaimer has "Read the privacy policy", which opens it in a sheet, read as
plain paragraphs (`PrivacyText`: source comments dropped, each table row as labelled lines), with Done back to the
terms. The AI disclosure and medical note stay as they are (TECH-11). The Settings > Privacy & Data row is not this
branch's: the lead holds it. Tests: `PrivacyTextTests` (Linux), `test_an_iphone_app_without_the_privacy_policy_fails`,
`OnboardingUITests.testTheDisclaimerOpensThePrivacyPolicy`.

### Freeze (the lead, R-27801): a first launch that never fails or confuses

Lead 51d2b28 merged (her voice downloads first, with her mind). Two dead ends that merge brought, fixed: "Download on
cellular" during her voice's part paused the run for good (the restart was asked of her mind's part only); and her
voice's part, whose bytes come per whole file, would read as stalled ("Nothing has come in for a while") after 20 s on
a large file. AmikaCore `MindVoicePhase`; `MindVoicePhaseTests`. The speed counts her voice and her mind together, as
the progress does. Review-56's M1 and M2 stand as above, their tests unchanged.

### Review 56, NOT YET at 508a371 (the lead): three MUSTs

Lead be10843 merged first.

1. Her voice's part never shown as stalled. The freeze fixed the tick's flag only; the screens read
   `MindDownloadState.of`, which judged the speed itself. It now takes `inVoicePart` (ModelDownloads passes it, and it
   is observed so the screens follow when her mind's part begins): during her voice's part a quiet spell is
   `downloading(stalled: false)` with no speed, never "Nothing has come in" nor "Paused: Low Power Mode". Her mind's
   part still says so. `MindVoicePhaseTests.herVoicesPartIsNeverShownAsStalledOrPaused` tests the shown state.
2. "Is she working?"'s voice line from LiteVoice's states, not its words (`WorkingVoice.of`; the lead's failed line
   reads "Her voice's download stopped: …", which the old prefix match missed). A failed or paused download reads
   "Download stopped". The fix names the real button, `VoiceDownloadText.downloadAlone` ("Download her voice (95 MB)"),
   and says she replies in text until it is here, as the download's own line does. `WorkingVoiceLineTests` pins all
   three.
   The merge brought ways-in's `WatchTurnBrain.macAway`, which kept the rule from before step 6 (a Mac never paired
   was "not away" without her mind) and pinned PhoneModel's old line. It now calls `PhoneOnlyTurn.macAway`, so the
   Watch's turn and the iPhone's share one rule, and `WatchTurnBrainTests` pins the merged line.
   Compile 50876251572 stopped on one more merge seam: the lead's Release probe set `network = .wifi`, which is
   computed from `path` here; it sets `path`, pinned by `MindVoicePhaseTests.theReleaseProbeSetsThePathNotTheComputedNetwork`.
3. A Compile with `testTheThirdPartPassesTheAuditAtEverySizeLightAndDark` alone in the probe (with the line test,
   whose voice fix changed), so it finishes inside the 31 min.
   Compile 50890600229 (b6d0373): part 3 passed in all 12 looks with 0 failures, and the line test passed. The run
   reads "failure" only because GitHub never gave its release-probe job a runner (nothing was asked of that job).
   MUST 2 changed the voice line's words after part 2, which holds it, was audited (50778817644, on 237cad8), so part 2
   is probed again on the new words.

### Merge with the lead 5ffe331: Chat's scroll, two mechanisms made one (the lead's decision)

Chat follows new lines and her streaming words at the newest line; scrolled up, it stays exactly where they are, with a
way back (`chatNewest`, a symbol floating over the conversation above the composer, hidden where a crisis card is:
`ChatWayBack`); their own Send always comes back; Reduce Motion jumps. The rules
are AmikaCore `ChatFollowing` (`ChatFollowingTests`), the one scroller is `ChatFollow`, and `follow(_:)` is the only
scroll to the newest line. Her words are followed by the conversation's height (once per wrapped line). ChatView's body
no longer reads either draft: the lead's `onChange(of: streaming.draft.text.isEmpty)` and first-run's
`onChange(of: liteDraft)` each ran it per token (freeze-root's suspect); Lite's words are a row of their own. The
crisis card is held on screen until they move. The source pins in `ChatFollowsWiringTests` and `FirstDayChatSourceTests`
name the combined code; `ChatFollowsUITests` and `FirstDayChatUITests` are unchanged; `ChatScrolledUpUITests` is new.
`MindDownloadGate.decide` and a download iOS refuses are bar-fix's.

Compile 51057614925 failed three Chat tests. Two came from one mistake: "at the newest line" was read from the scroll
view's `visibleRect`, which reaches under the composer, the tab bar and the keyboard, so a line up to that far below the
fold counted as seen (her line 5 not followed) and a shorter scroll up as none (no way back). `ChatFollowing.Spot` now
takes off what covers the bottom. The third, the crisis row under the bar, was the way back sitting in the bar.
Full gate exit 0 on fix commit 3c94c8f7b; the UI tests have not run on a Mac since.

With crash-hunt 0fb67f869, then ec4d60be3 (the lead's request): crash-hunt's `StreamingRelay.draftIsEmpty` is a stored flag written only
when it flips, and only `StreamingDraftRow` reads the draft. Chat's `onChange(of: draftIsEmpty)` calls `follow(_:)`,
which now refuses by itself while they are scrolled up or a crisis card is held, so her first words can't pull them
down. `FreezeCausesTests` is unchanged and passes. The body runs at the flag's two flips a reply, not at each word.

## Rules that bind this work

- D-009: no private art, likeness or the person's pack in the repo, tests or fixtures. Tests use made-up packs (the
  existing ArtPack test fixtures).
- R-003 tests pass before push. R-024 no real dates in tests. R-97200 waits poll, bounded at 600 s. R-2201 they/them in
  comments and docs.
- R-001 free models only. D-188 no third-party analytics.
- Untrusted content (the zip) is data: the importer's checks stay in force. No new path skips them.
- Push only to claude/v15-first-run. Commit subject = the step + the gate exit (R-28900).

## No Mac, one sentence (the lead, 2026-12-22)

- Setup's mind step: once her mind is here, only "Her mind is on this iPhone." (the same line as bar-fix's), and no
  download line or "ready" chip beside it. The chip stays on the later steps and on Home.
- Turns wait for a Mac only when one was set up here (its address is saved: `BridgePairing.isSetUp`). With none, nothing
  is queued, and what an older build queued is cleared at launch (`PhoneTurnOutbox.opened`): that file only, Chat's and
  her memory's files keep every byte. With an address but no readable key (before the first unlock) nothing is cleared.
- Settings shows "Turns waiting for your Mac" only with a Mac paired and turns waiting. The picker says Auto, Mac,
  iPhone; at the accessibility sizes it is rows, which wrap.
- Left as it is, for the lead: Quick Ideas from the Watch still wait for a Bridge with no Mac (up to 200, no screen
  shows them); dropping them would lose words.
- Compile 51001154255 on b7f9ad608: the app and its UI tests build in Release on macOS; the release probe's five cases
  pass, no crash report; its gap bar fails 1 of 2 (4.65 s in case mind, the main thread waiting, no Chat redraw).

## Report

Final message: shas, gate exits, Compile run ids, screenshots from the Compile log (made-up packs only), what is not
measured on a device.
