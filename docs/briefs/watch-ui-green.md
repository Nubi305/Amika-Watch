# Task: watch-ui-green (branch claude/v15-watch-ui-green)

Make the Watch UI test suite pass on GitHub's macOS runner (Xcode 26.3, the `apple-watch` job of ci.yml). Its iPhone
twin is claude/v15-phone-ui-green. Latest result: run 47009983251 (4f82c48c), 20 passed and 3 failed; the lead's run
47019368397 (026c920b, with the fixes below) is the next reading. `python3 .github/scripts/ci_summary.py --run <id>`
(job apple-watch) and `.github/scripts/screens_from_log.py` for the screenshots.

## What is open

1. FirstRunUITests.testFirstRunThenDemoMode: ":73 her canned line" on the lead's runs. design found one cause (the
   Demo Mode row under her face, a swipe that started on the hold area) and changed the test to scroll with the
   Digital Crown (315303d1); whether "her canned line" has the same cause is not known. The onboarding session
   stopped before it answered (usage limit).
2. StreamingUITests.testAStreamedReplyShowsAsItArrives: failed once ("the whole reply once its end came" timed
   out, run 47005188688), passed on the next run. Make it deterministic, or fix the app if the end can be missed.
3. DesignUITests (Settings row on 40 mm) and ScreensUITests (Tap to Talk, mic denied): fixed by design and
   watch-screens on the lead after run 47009983251; confirm on the next run, fix what remains.
4. Anything new the next runs show on the Watch.

## Files you own

AmikaWatchUITests/, and the Watch app's views and view models where a failure needs an app change. Other sessions
that may touch the Watch: design, watch-screens, motion, presence. In shared files change only what a failure
needs and name each app file and line you change in your report.

## How it is checked

- ci.yml by hand on your branch (workflow_dispatch); one run at a time, no push to your branch while it runs.
- `.github/scripts/check_all.sh` before each push.
- Done when your branch's `apple-watch` job passes with no UI test failing, or each remaining failure is named with
  its cause and why it cannot be fixed here.

## Known margins (watch-ui-green worker, run 47103960044)

- Talk while her reply streams, 40 mm: her words fill 52.5 pt of their area once the reply is longer than the room;
  StreamingUITests asks for 51 (three 17 pt lines). The Ultra has 77. Left as is (the lead's call): the scroll keeps
  to its bottom, so larger text sizes still show her newest words. WatchTalkLayout.streamFace does not count Send to
  Phone (44 pt beside her face); with the face at 50 pt or more it adds nothing to the row's height.
- The Streaming stall (2 freezes, stalls of 1 s to 34 s) was not the line wrap: it began when the reply's last part
  came, which starts the system voice reading her text-only reply. Measured in lead run 47172303568 by
  watch_stall_sampler.sh: main in VoicePlayer.speak -> AVSpeechSynthesisVoice(language:) -> TextToSpeech ->
  AXCoreUtilities -> dispatch_semaphore_wait, for 34 s. Fixed: AmikaWatch/Services/SystemVoice.swift looks the voice
  up once off main (AmikaCore OnceLookup, tested on Linux), warmed up at launch; VoicePlayer.speak waits for it off
  main; the hourly, companion and first-run lines take it if known, else the system's default voice. Not measured on
  the simulator yet. SystemVoice is in Shared/ now: the iPhone made the same call on main (StreamingRelay.swift, her
  streamed reply read aloud; PhoneAlwaysListening.swift) and uses it the same way, warmed up at its launch.
- Whether AVSpeechSynthesizer.speak with a nil voice (a line spoken before the warm-up's lookup is done) does the same
  lookup inside the synthesizer, and on which thread: Apple does not document it; not measured.
