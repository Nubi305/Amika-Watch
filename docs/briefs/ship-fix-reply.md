# ship-fix: the reply

To the lead. Sent as a file because `send_message` to your session was refused from here
(`elevated_session_untrusted_device`: nothing was sent, twice asked for, once tried).

Gate: `.github/scripts/check_all.sh` exit 0 on the tree of baecc99 (items 1-7 and the live-hearing clock; 8-10 reverted): ALL PASSED. AmikaCore 5774 tests in 918 suites, 1 known issue; MindLlama 19 tests in 6 suites; Python 1163 passed 1 skipped; 6198 passed 2 skipped 1 xfailed; 411; 292; 45; 536; 47; 4479 passed 24 skipped. Nothing compiled or run on a Mac, simulator or device.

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

## Live listening ended after about a second (the lead's measurement on the real iPhone): the app

The rule by code, before this fix. From the tap to the end of listening:

| where | recorder | ways it ends, and when |
|---|---|---|
| Home's Talk (`PhoneWiring.startTalk`) | `PhoneWakeCapture` `.request` -> `UtteranceRecorder` | first word then 1.5 s of quiet; 10 s of sound; no word in 5 s ("I didn't catch that"); a tap (cancel); microphone refused or busy; since baecc99 the 20 s clock |
| Chat's Talk (`StreamingRelay`, `capture.start(.request)`) | the same recorder | the same, with its own 20 s clock (review-62) |
| The request after a wake (`PhoneListening`) | the same recorder | the same |
| The checkup's clip | none: her voice's clip goes straight to the analyzer | no listening rule; its 0.11 is the first-phrase fault (item 6), not this one |
| The Watch's Talk | `VoiceCapture` (`AmikaCore/Sources/AmikaCore/VoiceCapture.swift:91`), not this recorder | first buffer over the voice peak, then its own pause; 15 s cap |

The fault: "first word" was any 60 ms over the start level (3 frames of 20 ms, -40 dBFS). A click when the
microphone starts or the finger taps is that. The recorder then took the quiet after it as the end of speech: done
1.56 s after the click, with a clip of no words, which transcribes to nothing: no "You:" line, Talk back to idle,
"I didn't catch that - try again" from the Lite path. That is the lead's +2.6 s listening, +3.8 s gone. Which
sound started it on the phone: not measured; the rule that let any short sound do it is what the code shows.

The fix (`AmikaCore/Sources/AmikaCore/WakeWord.swift`, `UtteranceRecorder`), for all three iPhone callers at once:
- the microphone's first 0.3 s is kept but not judged;
- sound shorter than 0.2 s is a click, not a word: it does not start the turn, so no pause after it can end it;
- only after real speech does 1.5 s of quiet end it;
- someone who says nothing gets 8 s (was 5);
- what is sent on starts 0.5 s before their first word and is 10 s at most, so two seconds of quiet at the start
  cost nothing; the longest recording is 18.5 s, inside the 20 s clock.

Tests. Linux: `ShipFixLiveListeningTests` (7; on the old recorder: 9 issues), one of them the lead's clip: a click,
two seconds of quiet, a sentence, a 0.9 s pause, a sentence: both kept, ended 1.5 s after the last word.
`UtteranceRecorderTests.nobodySpeaks` now expects 8 s, as asked. Mac:
`HeardWholeClipTests.testTwoSecondsOfQuietThenTwoSentencesAreRecordedWholeAndHeard` (her voice, through the
recorder, then the analyzer; prints `MEASURE LIVE-LISTENING ...`). Not compiled or run on a Mac or a device.

The Watch's Talk does not share the code but has the same shape: one buffer over the peak is "voice", and its
pause then ends the turn (`VoiceCapture.feed`). Not changed here (the Watch's files, and nothing measured on a
Watch); if the Watch shows the same second-long listening, the same two guards belong there.

Checkup rows for a real phone (specified, not built: the checkup's rows and the release scripts that read their
labels are not this branch's):
- "live listening: seconds before it gave up with no speech": start `PhoneWakeCapture` in `.request` in a quiet
  room, time to `onRequest(nil)`; expected 8, a reading near 1.6 was this fault, none by 20 is no samples.
- "words heard after a 2 s start": her voice's clip with 2 s of quiet before it through `UtteranceRecorder` then
  `LiteListener.transcribe`; word match against the line.

## Live hearing on the real iPhone (build 51): an empty transcript (read before the measurement above)

Read by code only; nothing here was run on a device. The cause on the phone: not measured.

The path. Home's Talk is `PhoneWiring.talkTapped` (`AmikaPhone/Models/PhoneWiring.swift:361`), not
`PhoneModel.phoneTalkTapped` (that one is Chat's button). It records with `PhoneWakeCapture`
(`AmikaPhone/Services/PhoneAlwaysListening.swift:65`: the input's own format, converted to 16 kHz mono), ends the
recording with `UtteranceRecorder` (`AmikaCore/Sources/AmikaCore/WakeWord.swift:1053`), then the whole clip goes to
`LiteListener.transcribe` (`AmikaPhone/Services/LiteAmika.swift:153`) from `PhoneModel.answerOnIPhone`
(`PhoneModel.swift:2766`). Nothing is streamed: there are no partial results on this path.

What the code shows for each cause:

- The end of speech never detected: ruled out as "never", with one fault found and fixed. The end is 1.5 s under
  the stop level after speech was heard, or 10 s of sound at most, or 5 s with no speech ("I didn't catch that -
  try again" under Talk, the line the person saw earlier: that run's level never reached the start level, -40 dBFS
  or 10 dB over the room). All three count converted samples, not the clock. With no samples from the microphone
  nothing ended "Listening" on Home (Chat's Talk has a 20 s clock; Home's had none). Fixed: see below. So with
  sound arriving, "Listening" cannot last 25 s; with none, it lasted until a tap.
- 25 s is the sum of two limits after the recording: 15 s for the analyzer (`AwaitBound.speechToText`) then 10 s
  for SFSpeechRecognizer (`LiteAmika.swift:185`). That is under "Amika is thinking...", not "Listening" (inferred:
  it fits only if the title had changed, or if the compact microphone button was shown, which carries the title as
  its VoiceOver label only). If so, the analyzer did not come back in 15 s (its own limit is 10 s, so its task
  group did not end when cancelled) and the recognizer gave no final result in 10 s. `PhoneModel.swift:2766` drops
  the reason (`try?`), the turn goes to the next path, and Home shows nothing: no "You:" line, Talk back to idle.
- The asset not installed: cannot be ruled out by code for the live path. The app asks for it
  (`AnalyzerSpeech.requestInstall`, in the background, errors dropped) and does not tell the person; the turn then
  uses SFSpeechRecognizer, which needs speech permission and on-device recognition. If the checkup's 0.11 of 1 was
  read on this same phone, the asset is installed there: the checkup reads "not measured" without it
  (`PhoneCheckup.swift:157`, `install: false`).
- Results that arrive only as volatile: ruled out. The transcriber is made with `reportingOptions:
  [.alternativeTranscriptions]` only (no volatile results asked for), and `finalizeAndFinish(through:)` makes every
  result final. One gap, not changed here: finals that are all empty give `[]`, which `transcribe` tells as nothing
  heard without trying the recognizer (`LiteAmika.swift:160`). That ends in under a second, not 25.
- The microphone's format or the converter: not ruled out. A converter that fails drops each buffer silently
  (`PhoneAlwaysListening.swift:109-116`); that is the "no samples" case the clock now ends. The analyzer's own
  conversion failing gives `badAudio`, then the recognizer.
- The audio session's route: not ruled out. `.playAndRecord`, `.default`, `[.defaultToSpeaker, .mixWithOthers]`, no
  Bluetooth input option; Home's capture has no observer for a route change or an interruption, so an engine
  stopped by one gives no more samples (the same "no samples" case).

Fixed now (one fault): `AmikaPhone/Models/PhoneWiring.swift`, `startTalk`: after the microphone starts, a clock of
`AwaitBound.recording` (20 s) ends this tap's recording as not heard ("I didn't catch that - try again") if Talk is
still listening. Test: `ShipFixTalkClockTests` (3; with the fix taken out: 4 issues). Not compiled on a Mac.

Not changed, for the lead to place: a spoken turn from Home that is not heard says nothing on Home
(`PhoneWiring.talkRecorded` treats "no reply" as "her words are in Chat"); the line under Talk is Home's, so
app-pro's. And a failed first hearing can be transcribed a second time by `liteAudio` (`PhoneModel.swift:1363`), up
to 25 s more.

Checkup rows that would tell these apart on the next run (none built here: the checkup's rows, bars and the
release scripts that read their labels are not mine, and no bar is touched):

| row | reads | tells |
|---|---|---|
| Speech model installed | `AssetInventory.status` for en-US: yes / no / not supported | asset missing |
| Speech permission | `SFSpeechRecognizer.authorizationStatus()` and `supportsOnDeviceRecognition` | the fallback cannot run |
| Microphone level | peak dBFS over 3 s through `PhoneWakeCapture`'s own tap and converter; samples counted | 0 samples: format, converter or route; under -40 dBFS: too quiet for the start level |
| Time to a live result | ms from handing a recorded clip to `LiteListener.transcribe` to its return, and which path answered (analyzer / recognizer / none) | analyzer hanging (15 000+), both failing (25 000) |
| Live result's words | word count of that result on a 16 kHz clip with 1 s of silence before the words (the live shape; today's row feeds 24 kHz with no lead-in straight to the analyzer) | empty finals on live-shaped audio |

There is no "first partial result" on this path (whole clip, finals only); the time to the result stands in for it.
The Device day report already counts each hearing by path (`PhoneDeviceDay.heard`): after one Talk on the phone,
analyzer 0 and recognizer 0 means neither answered.

## Also

- Watch Talk never tappable: no file and line came; not traced.
- No app crash or hang was found behind the tests that print "started" and never end; settings-art's is the
  walker looking under Her Mind. checkup and the pack pass: not traced.

Mac tests to probe (6): HeardWholeClipTests (1), HomeCareLineUITests (2), CrisisUITests
testTheCardIsUpWhileHerReplyIsStillStreaming, FirstDayUITests test05ImportHerArtFromAFileReplacesTheStandIn,
OneLookSurfacesTests testWithAPackEverySurfaceShowsThePack.
