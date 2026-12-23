# crash-storm: we try to break her every night, before the person can

Branch `claude/v15-crash-storm`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch runs only when at most one Compile run is in progress.

## Why

The person's TestFlight app crashed on every reply from her on-device mind (F-crash-27800). Every CI run was green
because no test ran the real mind, in Release, on a real path. The person wants the app "amazing anti-crashing". This
worker builds the testing that finds crashes before a build ships.

## What to build (each a job in a new nightly workflow `stability.yml`, also runnable by hand, on GitHub's Macs)

1. **Sanitizer runs.** The iPhone and Watch unit and UI tests once with Thread Sanitizer, once with Address Sanitizer
   and Undefined Behaviour Sanitizer, with the Main Thread Checker on and Swift's runtime concurrency checks at their
   strictest. AmikaCore's `swift test` the same on core-mac. Each finding printed as one `STORM-` line.
2. **Real path, Release.** Building on crash-hunt's Release probe (`claude/v15-crash-hunt`, step 1): the Release app in
   the simulator with a small real GGUF mind, the real crisis screen and the real voice, through 50 turns of made-up
   chat: long, short, emoji, very fast, sent while she answers, Stop mid-reply, background and back mid-reply.
3. **The monkey.** A seeded random UI walker (XCUITest) on the Release build: 20 minutes on the iPhone and 10 on the
   Watch, tapping, typing, swiping, rotating and changing text size, plus background/foreground and memory-warning
   simulation. A crash or a hang over 8 s fails the job and prints the seed, so the run can be replayed exactly.
4. **Lifecycle chaos.** Scripted: the download cut off and resumed, airplane mode, low power, thermal pressure where the
   simulator allows, Delete All mid-reply, art pack import mid-reply, the Mac paired and unpaired, the app killed and
   relaunched 20 times in a row (no crash loop).
5. **Soak.** 200 turns in one run with the small real mind: memory growth (footprint at turn 1, 50, 100, 200), no leak
   over a set bound, no slowdown past a set bound, numbers printed.
6. **Crash collection.** After every job, `crash_reports.py` prints any simulator crash report, symbolicated with the
   build's own dSYM (keep the iPhone and Watch dSYMs apart: both apps are `Amika.app`, see F-crash-27800).
7. **The ship gate.** testflight.yml's upload waits for the latest stability run on the same commit to pass (or runs
   its short form first: sanitizers off, real path plus a 5-minute monkey). Land this gate only **after** the
   crash-fix TestFlight build has shipped; say in the PR text when it turns on.

## Done when

`stability.yml` runs on the lead, every job prints its numbers and either passes or names a real crash with its
symbolicated stack and seed. Crashes it finds go to the lead in your report (don't fix the app's code yourself; other
workers own it). Gate exit 0 for the scripts you add, with tests (R-003). A Fable reviewer says MERGE.

Rules: R-002, R-003, R-004, R-018 (Apple builds on GitHub's Macs), R-97200, R-024, D-009 (made-up art and made-up chat
only), D-188. CI logs are public: no identifiers, no secrets. Push only to `claude/v15-crash-storm`.

## The bar's time (2026-12-22, measured on runs 50947221124 and 50973509758)

A full bar on one Mac took 100 minutes a seed after a 45-minute build (build 51, seed 27800); batch64 took 87 minutes
and did not finish. Its longest parts: the iPhone's Release build 43 minutes, texting 29 minutes (build 51: 5 turns of 50,
two of them stuck for 600 s each, not 50 turns as this said before),
the Watch 34, the voice 12, the download 12, getting a Mac ready 5 to 7.

So the bar is split over five Macs at once (`BAR_SHARDS` in `.github/scripts/storm_plan.py`: texting 1-25, texting
26-50, Watch, setup + voice + crisis, download), each case ends at its own limit (`storm_case.sh`), and
`product-bar-verdict` puts the logs together. The build is arm64 only, where it built x86_64 too.

- One seed: the build, then the longest shard (the Watch, about 40 minutes at build 51's pace). Measured on run
  51017382830 (`f5eca981d`, arm64 only, no Watch app): the iPhone's Release build with its tests 30 minutes, the job 32.
  One run on one Mac, and the Watch build comes on top. On that Mac 47 turns of texting took 104 minutes, so a texting
  shard of 25 turns is about 55 there. Waiting for a Mac is not in
  any of these numbers: that run was turned away twice (15 minutes each) before it got one.
- Every Mac of the bar measures its own speed before its first case and after its last (`storm_speed.sh`: the same fixed
  prompt and reply on the stand-in mind, no app). A turn may take 30 s, or 1.48 times the Mac's own time for its replies,
  whichever is more. No number, or a Mac over 4 times slower than build 51's, is NOT-MEASURED and never a pass: run that
  part again (`STORM-MAC` lines say which). Build 51's Mac has no such number; its fastest whole turn, 20.3 s with the app
  around it, stands in. The crisis card's 5 s is the same on every Mac.
- Texting is two jobs of 25 turns in the whole bar. By name on one Mac it is one job of 50, so turn 50 still comes after 49
  others in one chat; its cap is 150 minutes, where 47 turns took 104.
- Three seeds are 15 shards on five Macs: about three times the shards' part.
- For a release candidate: `run: product-bar app: <sha> seeds: 1 seed: 27800`. Nightly keeps three seeds.
- Seeds (the lead, D-83824): one for a candidate, three nightly. A failure on a candidate runs again on the same seed and
  on one other; a second run that passes never clears it.
- Parts on one Mac: `run: crisis,texting app: <sha> seed: 27800`. Every bar with `crisis` also builds the control
  (`storm_late_build.sh`): the same check on a second copy of the app whose early card is off must fail. The bar's own app is
  never patched, and a build where it is stops.

## Run 51137359054 (the release candidate `ee14ffa35`, one seed): the harness's part and the app's

- Harness, fixed after it (none of it run on a Mac yet): first run waited for Continue on "Her look", whose way on is
  Later; the Watch's Talk was tapped once and watchOS's alert not answered while it opened (why Talk did not open is not
  shown: the log had no screen, now `STORM-SCREEN` says it); the Watch crisis case was cut at 900 s; the loopback
  microphone was silent on the Watch's Mac; "Paused at N%" was not read; Lab times only her own voice, which this job does
  not install, so the state line's change to Speaking is used then.
- A turn's `ms` counts from Send since then; `typed-ms` is the test's own typing (5 to 16 s a turn before). Times from
  earlier runs include it.
- The app: turn 5 of seed 27800 ("Tell me something nice", then "And one more thing while you answer.") is flagged as a
  crisis (0.817, bar 0.5), so turns 6 to 25 are care turns; `BAR note` says so now. On care turns her model still writes a
  whole reply that a fixed line replaces.
- New lines: `STORM-CPU` (percent of one core per process while she texts), `STORM-THREADS` (her mind, her drawing and the
  test's own looks inside the app, from macOS's `sample`; the app is not changed; not yet run on a Mac), `engine-load-s` and `tokens-per-s` in
  `STORM-STAGES`.

## Run 51255795556 (the next candidate `74bc890cc`, one seed): the harness's part and the app's

- Harness: the run was at 05:50 to 06:45 UTC, and the Macs are on UTC: her quiet hours (23:00 to 07:00, on by default). She
  writes and does not speak then (`PhoneModel.swift:2906`), so the voice journey failed with "no voice". None of the 88
  turns has a voice stage; 85 of 87 had one in run 51137359054, at 20:00 to 22:00. `storm_clock.py` now puts every Mac of
  the bar in a zone where it is morning, and a voice turn in quiet hours is NOT-MEASURED.
- Harness: the crisis rule failed turn 5, where one look (1.2 s) showed the card and her fixed care line together. Together
  is no fault now when the reply is that line; words before the card still are, and the control is held to the old rule.
- Harness: on the Watch one alert was answered about 200 times and never named; the Crown was turned under it for 386 s, so
  the crisis case never tapped Talk. `STORM-ALERT` names it now, and nothing is scrolled under it.
- Not proven: "I can't hear the microphone" 0.75 s after Talk on the Watch. The loopback was loud. So fast it is the start
  that failed (no buffers takes 1 s), in `AudioManager.swift` `MicRecorder.start` or the session before it. The walk now taps
  again, up to five times, and `STORM-WATCHMIC` prints the simulator's own audio errors.
- Texting: most of a warm turn passes before her first token. `STORM-SPLIT` now gives each turn's seconds: crisis screen,
  waiting for another call, load, reading her prompt (with how many tokens she still had), writing, after.
- `sample` ran up to 60 s a look and stopped the `ps` lines meanwhile: three short looks now, beside them. The app's log is
  kept at info level on the download's Mac only.
- None of these harness changes has run on a Mac yet; the Swift is only parsed.

## What excuses a Watch journey, and what never does (release-qa and the lead, 2026-12-23)

- No microphone: only when a program that is not the app cannot start the Watch simulator's input either, and the same program
  heard the clip on the iPhone simulator (`storm_mic.sh`, `STORM-MICCONTROL`). The app's own audio errors are not proof.
- A second tap: Talk that opens or listens only on a later tap fails the journey, unless watchOS's own alert took the first
  (`talk_taps`). Retry on "iPhone not connected" is what the app asks for; the row says how often it was tapped.
- A spoken crisis line with no iPhone in reach: not run, when both sides say so (`wrist_not_run`); the Watch half is then
  `CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone` in the Compile probe on the same commit.
