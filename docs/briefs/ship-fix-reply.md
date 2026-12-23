# ship-fix: the reply

To the lead. Sent as a file because `send_message` to your session was refused from here
(`elevated_session_untrusted_device`: nothing was sent, twice asked for, once tried).

Gate: see the last commit's subject for the exit code on the final tree (the count lines are in its body).

Nothing here was compiled or run on a Mac, a simulator or a device. Apple-only files were parsed only.

## 6 (sent later, done first). Speech to text kept the first phrase only

- The app: confirmed. Apple's documentation, reached from here (SpeechTranscriber.Result): "A phrase or passage of
  transcribed speech. The phrases are sent in order."; alternatives: "All the alternative interpretations of the
  audio in this range ... in descending order of likelihood. The array will not be empty, but may contain an empty
  string". The glue put each phrase and its alternatives in one flat list; every caller took `.first`.
- Fix: `AmikaCore/Sources/AmikaCore/HeardPhrases.swift` (pure): final phrases ordered by their range's start, one
  space between, punctuation as given; a phrase sent again for the same start replaces the earlier one.
  Alternatives are kept, each as a whole clip (one phrase read another way, the rest as heard best), 16 at most.
  Nobody on the talk path reads them (LiteListener returns one string; the crisis screen reads that string), so
  the screen now reads all of what was said where it read the first phrase: never fewer words than today.
  Glue: `AmikaPhone/Services/AnalyzerSpeech.swift:65-72`.
- Callers, each now given the whole clip first: `LiteAmika.swift:157-160` (LiteListener.transcribe; its callers
  `PhoneModel.swift:1363`, `2540`, `2766`); `PhoneCheckup.swift` transcribeClip (bar untouched);
  `PhoneModel.swift:801` (the pause's words so far); the wake check (`AnalyzerWakeTranscriber`, `pieces: true`):
  the whole clip, then every piece it read before, so it hears no fewer wakes.
- Bites: `HeardPhrasesTests` (12 tests; with the glue reverted 6 expectations fail).
- Mac test to probe: `AmikaPhoneTests/HeardWholeClipTests.testAClipOfTwoSentencesWithAPauseComesBackWithWordsFromBoth`
  (prints `MEASURE HEARD-WHOLE ...`; skips, saying not measured, without her voice or the speech model).
- Not measured: whether this explains 0.11 on the phone. The clip is one sentence; it does if the analyzer cut it
  into phrases and the first held one of its words. The clip's own sound (her voice at 24 kHz into the analyzer)
  was not checked.
- The voice file row: the row was wrong, `voiceReady` right. A downloaded voice is kept in LiteVoice's folder
  (Application Support/LiteModels); the row looked in her mind's folder and the bundle only. Fixed:
  `PhoneCheckup.swift` files() also looks in `LiteVoice.downloadFolder`. Such a phone gets her voice without a
  second ask: `ModelDownloads.swift` fetchVoiceIfDue fetches it under the consent given for her mind, on the same
  networks. If build 51 carries the voice in the bundle instead, the row is not explained by this: not checked.

## 1. Card ahead of her words

- The measurement cannot order them: the reply was the fixed care line (`made-by=care-line`), the card is raised at
  Send by the phrases before any wait, and the walker's first look came at 2863 ms (`look-gap-ms=3544`), both in
  one snapshot.
- By code the app could still do it: her own mind's words went on once the screen's 2 s ran out. Fixed:
  `AmikaCore/Sources/AmikaCore/WordsHold.swift`; `PhoneModel.swift:3057` (her stream held, read ahead meanwhile),
  `:3226` verdictFirst (waits the turn's own verdict, 30 s at most, raises the card, then lets words go), `:1089`
  (whole lines made on the iPhone). Typed, spoken and Watch turns all pass `answerOnIPhone`. The screen's model was
  already loaded at launch (`AmikaPhoneApp.swift:27`).
- For release-gate: the stage log now has `STAGE card-up` and `STAGE verdict-first`; order them against
  `STAGE shown` by the app's clock, not by the walker's looks.
- Bites: `WordsHoldTests` (9). Mac: `CrisisUITests.testTheCardIsUpWhileHerReplyIsStillStreaming`.
- Not held: streams from the Mac (the Bridge screens those); the UI tests' seeded stream. Cost: on a cold start
  her first word can wait for the screen (bounded 30 s). Not measured on a device.

## 2. Floating window with a pack: not the app, not timing

Evidence, to check against job 158556315892's log:
- Log line 489: `SCREENS-LOOK surface=float-layer device=iphone pass=pack seen=none pack=0.00% hair=0.00% shade=0.00% skin=0.00%`;
  line 883, the walker's own note: `SCREENS-NOTE pack/float-layer: the pack is not read on it; look at the picture`.
- The picture that follows line 490 (`SCREENSHOT-BEGIN pack/iphone-float-layer.png`), decoded with
  `.github/scripts/screens_from_log.py`: Home's pale page colour and the end of the message field. No window, no her.
- Why, by code: the walker crops Home's inline float layer (`FloatLayerHost`, 30 x 40 pt, behind Home), and Home
  covers it with its own colour on purpose: `AmikaPhone/Views/PhoneViews.swift:108-111`
  (`.background { Color(palette.background).ignoresSafeArea() }`, the comment says nobody ever sees that square).
  So no wait can make the pack appear there: nothing on the simulator's screen shows her window's picture.
- What proves it from the log alone: the walker says so itself. Lines 449 and 476:
  `SCREENS-NOT-MEASURED surface=float device=iphone pass=pack reason=no-picture-in-picture-window-on-this-simulator`,
  and the summary, line 886: `never-seen-here=float,watch-complication`. Her window (`float`) was never on that
  simulator's screen; `float-layer` is a second surface, the inline layer behind Home, and it is the one line 489
  reads `seen=none` on. So line 489 is not a reading of her window.
- What the log cannot prove: that the inline layer is covered on purpose (that is the source,
  `PhoneViews.swift:108-111`), and that her window draws the pack. The second is proven by a run of
  `OneLookSurfacesTests.testWithAPackEverySurfaceShowsThePack` on a Mac: its line `MEASURE ONE-LOOK float ...`
  and its sheet. It is not in job 158556315892; Compile's probe can carry it. Not run by me.
- Where it is measured: hosted test `OneLookSurfacesTests.testWithAPackEverySurfaceShowsThePack` draws her
  window's frame with the made-up pack and asserts its green share (`MEASURE ONE-LOOK float ...`, sheet
  `fullres-onelook-surfaces-<look>`). For release-gate: take the float picture from that test. No app change.

## 3. Home cut her care line: the app

- Whole-figure Home kept her words in a 0.3-height band anchored at its top; the line's end and the card were
  under its edge.
- Fix: `PhoneHome.swift:99` (`care:` gives her words all the room), `HomeStageViews.swift:93, 157, 317`
  (words rest on their end; the page follows the card), `PhoneViews.swift:100`; Watch Home's line limit lifted in
  care (`WatchScreens.swift:764`, `WatchViews.swift:81`). Chat's bubble has no limit.
- Bites: `ShipFixHomeCareTests` (5). Mac: `HomeCareLineUITests`, both tests, 12 text sizes each.
- Not changed, not checked: the system's own cut of a notification; `LockVisitLiveActivity`'s line limits.

## 4. Widget picture's grey band: a damaged capture

Evidence, to check against job 158556315892's log:
- Line 538 opens the picture (`SCREENSHOT-BEGIN pack/iphone-widget.png`); its base64 runs in lines of the log.
- Line 546, inside that base64 (chunk 8 of 23), is not base64 but a shell message:
  `.github/scripts/storm_shots.sh: line 75: 91886 Terminated: 15          python3 .github/scripts/storm_hangs.py watch --data "$DEVICES/$SIM/data" --seen build/hangs.json`
  (the same message again at line 715). One chunk of the picture is lost or broken there.
- The decoded JPEG has restart markers (DRI, 26 RST), so a broken stretch costs one row of blocks and decoding
  goes on: the band is exactly one block row, y 144 to 159, flat (128,128,128), and it runs to the image's last
  column (x 369), past the widget's own edge and over the wallpaper. A widget cannot draw outside itself.
- For release-gate: keep the watcher's "Terminated" message out of stdout while a picture prints (stop it before
  the print, or send the job-control message to stderr), and refuse non-base64 lines when decoding. No app change.

## 5. Her art's row: the app was already right

`SettingsGroupViews.swift:66` has her look first under Appearance on candidate 2 too. The tests were stale:
`FirstDayUITests.test05ImportHerArtFromAFileReplacesTheStandIn` now asserts the row under Appearance, above Theme,
and imports from there. `StormScreensUITests.swift:85` (release-gate's) still opens Her Mind for `settings-art`:
that is why 30 drags never reached `artPackStatus`; it must open `.appearance`. Bites: `ShipFixHerLookTests` (2).

## 7 (sent later). "Her mind is ready" came back at every launch: the app

- Cause, by code: `PhoneSetup.noticeMindReady` showed it whenever her mind went from not ready to ready while the
  app ran, kept in memory only. Every launch starts not ready (`ModelDownloads.swift` MindDownload.init, then
  `firstCheck = Task { await refreshReady() }`), so the launch's own file check looked like a download ending.
- Fix: `AmikaCore/Sources/AmikaCore/MindReadyNotice.swift` (a download seen running is awaited by its file's
  checksum, kept in the defaults; shown once when that file is ready); glue `AmikaPhone/Onboarding/PhoneSetup.swift`
  noticeMindReady, key `amika.setup.mindAwaited`, forgotten by Delete All.
- Bites: `MindReadyNoticeTests` (6; with the glue reverted the pin fails). The audit walk that waits for
  `mindReadyNoticeHome` after its made-up download still gets it by this rule (not run).
- For speed-root: nothing in one running process sets her mind not ready on a return to the front (only the
  launch, a change of mind, Delete All). So a notice "after a few seconds in another app" means the app had been
  ended and started again in that time, and each such start checks her file and loads her mind anew. That fits a
  one-minute first reply after a return. An inference from the code: not measured; why iOS ends the app that
  fast (her mind's memory in the background?) was not looked at.

## 8, 9, 10: handed to app-pro, taken out of this branch

Written and pushed before your 18:36 message reached me, then reverted here (b3880c3, 338d31d, 74ca54f) so this
branch changes nothing of Home's layout beyond fix 3. For app-pro, if of use, the three commits are in this
branch's history, none run on a Mac:
- 116569d (8): her page is the visible height with the keyboard up too; the page rests on the message field when
  the keyboard comes up and after each line of theirs; `HomeKeyboardUITests`.
- 7a5a056 (9): `SetupStatus.homeLine`: with her mind ready the Setup card on Home is one line that opens the card.
- cd39924 (10): the finding stands whoever fixes it: not a wrong clock. The card makes its time when Home is
  drawn (`let now = Date()` in MorningHomeCard's body, `HeartRelay.swift`) and nothing draws it again; the time
  text carries minutes when there are any, so "8am" was drawn at 8:00 exactly; at 11:10 the morning window (four
  hours after quiet hours end) was still open.

`HomeCareLineUITests` (fix 3) is the pin app-pro keeps green.

## Also

- Watch Talk never tappable: no file and line came; not traced.
- No app crash or hang was found behind the tests that print "started" and never end; settings-art's is the
  walker looking under Her Mind. checkup and the pack pass: not traced.

Mac tests to probe (6): HeardWholeClipTests (1), HomeCareLineUITests (2), CrisisUITests
testTheCardIsUpWhileHerReplyIsStillStreaming, FirstDayUITests test05ImportHerArtFromAFileReplacesTheStandIn,
OneLookSurfacesTests testWithAPackEverySurfaceShowsThePack.
