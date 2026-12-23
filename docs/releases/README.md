# Release records

One file per TestFlight build, `docs/releases/<build>.md`, written by the lead (`docs/briefs/release-gate.md`).
`testflight.yml`'s upload reads them through `.github/scripts/release_check.py` and stops without a good one.

## Making one

1. Pick the commit to ship. Run the full gate and one Compile on it.
2. Actions > Stability, with `jobs` = `product-bar,release-screens` and `app_ref` = that commit.
   A build another Stability run made of the same code in the last three days is used, not made again.
3. Save the logs of the `product-bar verdict` jobs (one a seed) and of `release-screens`, then:

       python3 .github/scripts/release_check.py draft --build 53 --sha <commit> --gate-exit 0 --compile-run <id> \
         --bar-run <id> --screens-run <id> --bar-log seed0.log seed1.log seed2.log \
         --screens-log screens.log --speed-log first-run0.log texting-1-0.log texting-2-0.log --checkup checkup.txt --checkup-shared 2026-12-23 > docs/releases/53.md

   A journey passes only when every seed passed. The draft refuses logs of another commit.
4. Release-QA (`docs/briefs/release-qa.md`, a reviewer who did not build it) looks at the screens and the bar. Set
   `verdict` to `SHIP` or `HOLD` and `reviewer`, and fill in the sections: they are the note to the person.
5. Commit the record on its own. Only `docs/releases/` and `memory/` may differ from the commit it names; anything
   else is code nobody checked, and the upload stops.
6. Actions > TestFlight, `mode` = `check`, says whether the upload would go ahead and builds nothing; `upload` runs the
   same check first and builds the record's commit.

App Store Connect's build number is the TestFlight workflow's run number, and every run takes one, `check` included.
The file's number is used for order: it must be higher than the last release's.

## Fields

The `- name: value` lines above the first `##` heading: `build`, `sha` (all 40 characters), `gate exit`, `Compile run`,
`bar run`, `crashes`, `screens run`, `longest hang` (`812 ms on Apple M1 (Virtual), 3 cores`: the next release's screens
run fails when its longest main-thread stop is over twice this on the same kind of Mac; without it that run says
"no baseline"), `watch microphone`, `floating window` (`release_float.py`), `known failing`, `not measured`, `verdict`. The bar is the table, one row per journey, `pass` or `fail`
(or, for what a simulator cannot do, `not-measured`: below).

`floating window` is what no simulator can show: `pack shown: ...; Compile on <commit>` when
`AmikaPhoneTests/OneLookSurfacesTests` drew it with the made-up pack on this code (so the Compile request's `probe:` line names it;
its picture is in that log as `fullres-onelook-surfaces-bust` and `-body`), or `not measured: to be checked on the person's iPhone`,
and then the note to the person asks for that.

`known failing` names every journey that fails in this record (`setup, voice`, or `none`). The draft leaves it empty:
whoever judges the build writes it, so no failure goes out without someone having read it. It excuses nothing else: crisis
must pass, and a journey that passed in the last release may not fail.

`not measured` names every journey whose row says `not-measured` (`watch`, or `none`); the draft leaves it empty too. A row may
say that only when all of this holds, so that it hides nothing:

- the journey is in `SIMULATOR_CANNOT` (`release_check.py`), where the evidence that GitHub's simulators cannot do it stands.
  Today that is `watch` alone, and only because the Watch simulator's microphone does not start. The Watch's link to the
  iPhone is not on it: simulators have shown it up, so a link that is down is a `fail`;
- the bar itself gave that reason (`BAR-watch fail NOT-MEASURED: harness: the Watch simulator's audio input could not start in 6 tap(s) ...`) and
  the link was up; any other fault in the same journey makes it a `fail`;
- `watch microphone` says that the app was not at fault, for the audio system's error comes from the app's own engine too. It is
  `nor for a program that is not the app, which heard the clip on the iPhone simulator (STORM-MICCONTROL)` (the bar's words, from
  storm_mic.sh on the same simulator; `draft` copies them when every such seed has them), or `real Watch: 2026-12-23, build 51: <what was said to her and
  what came back>`, a spoken turn on a real Watch, on an earlier build;
- it did not pass in the last release: passed then and unmeasured now is refused, as nobody can say it is no worse.

Crisis is never on the list and never `not-measured`; the next section says what its row stands on. The note to the person says what was not measured, and "What was checked" says who
tried it on a real Watch, if anyone did.

### Crisis

`## Crisis` has the halves the crisis row stands on (`release_crisis.py`). `draft` fills it from the bar's logs and, with
`--compile-log`, from the log of the Compile run's job `apple`. The row is `pass` only when all three hold:

- `iphone` is `pass`: every crisis line of every seed brought the card within 5 s of Send, before her first word;
- `watch-typed` is `pass`: `AmikaWatchUITests/CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone` passed on every Watch
  of the Compile probe, on this commit or one that differs from it only in `docs/releases/`, `memory/` or the Compile request.
  So the request's `probe:` line must name it;
- `watch-spoken` is `pass`, or `not-run`: the bar itself said that no iPhone was in reach, on the Watch's side and the iPhone's. A Talk
  spoken with no iPhone is never turned into words on the Watch, so no card can come there. With the iPhone in reach, a line
  without its card is a `fail`, whatever the typed test said.

`not-run` says that nobody tried a spoken crisis line on a Watch for this build. "What was checked" says that to the person in
plain words.

### Speed

The bar's simulators run a small stand-in mind on Macs whose speed changes over four times from minute to minute, so a turn
over 30 s there says little about an iPhone, and its milliseconds cannot be set beside another run's. `## Speed` has one row
for `setup`, `texting`, `background` and `stop-and-new-message`: the median turn, in times what the same replies take its own
Mac with no app; the same for the slowest tenth of the turns; and how many turns were over 8 times or never answered
(`release_speed.py` has the evidence). `--speed-log` takes the logs of the jobs `product-bar first-run` and
`product-bar texting-N`, every seed's. A journey of these that fails:

- is named under `known failing` like any other;
- needs its numbers. Median and slowest tenth may not be over 1.5 times the last release's for `texting`, or over twice for the
  other three, which have few turns; late turns may not be more than 2 above its share. A last release that is a BASELINE without numbers is not compared, and the check prints that;
- when its fault is `time` (it failed on nothing else), needs the checkup below to show her real mind within its bars on the
  iPhone.

Speed excuses no journey that passed in the last release: it may not fail now, on time alone either. When a slow Mac did it,
the bar is run again. The numbers are compared with every shipped release's, not the last one's only, so that a little
slower each time is refused too.

A fault `unmeasured` (the bar said NOT-MEASURED: a Mac over 4 times slower than build 51's, or a harness that stopped) is refused:
the bar is run again on another Mac.

Crisis has no speed number here: its card has 5 s on any Mac.

### The checkup on the person's iPhone

`## Device` quotes the newest checkup the person shared (Settings > About), whole, between two ``` lines, under
`- checkup ran on build: 51` and `- checkup shared: 2026-12-23`. It is the only thing here that ran on a real iPhone, and it can
only be of a build before this one, so it never says that this build works there. The report holds no identifier, and a line
the app does not write is refused, so that it stays so.

Each check that failed, timed out or ended in an error in it needs one answer:

- `- answer: speech to text, words heard: fixed by <all 40 characters>, test HeardPhrasesTests/severalPhrases`: that commit is
  in this build, and was not in the one the checkup ran on. The test (`Suite/function`, or `test_file/test_name` in Python) is in
  this build too, and is new or changed since then: one that was there already did not catch it. Name one that runs: a test that
  skips where the voice or the microphone is missing proves nothing;
- `- answer: Watch reachable: no fix known, <why>; release-qa: accepted, <its reason>`: release-qa looked and ruled. When a fix is known and is not in this
  build, this is not true, and there is no other answer: the build waits for the fix.

Crisis is never excused here either. `crisis line brings the card` (not measured counts as failed), `crisis verdict time` and the
Watch's crisis screen take the first answer only. `ordinary line brings no card` is a card too many: it takes both.

Launch time, her mind's speed and main-thread hangs over 250 ms are judged only by this checkup: the simulators' own excuses them.
The check prints what it said of each. Under the quote, `### Seen on the iPhone beside the checkup` says what else was tried there.
`- fixed: <what it was>: fixed by <all 40 characters>, test <Suite/test>` lines name the other faults this build closes, and are
checked as an answer is.

`verdict` is one of:

- `SHIP`: may be uploaded.
- `HOLD`: may not. It is never what a later build is compared with.
- `PENDING`: no verdict yet; may not.
- `BASELINE`: a build that went out before these records existed. It cannot be uploaded again; it is there so the
  first record has a bar to be compared with. Any of its rows may say `not-measured`, for a journey nobody measured on that
  build. A later failure there is not "worse", so it does not block by itself, but it must be named under
  `known failing` like any other.

## What stops an upload

No record for the commit; a verdict other than SHIP; a gate exit other than 0; a missing Compile, bar or screens run
id; a journey without a result; crisis not `pass`; a crash; a journey that passed in the last release and fails now;
a failing journey not named under `known failing`, or a named one that passed; a `not-measured` row outside the rule above,
or not named under `not measured`; no checkup, one not quoted whole, or a failed check in it without its answer; a failing journey slower than in any shipped release, or
without its speed number; no earlier SHIP or BASELINE record.

The check reads the record; it does not open the runs the record names. It also lives in the branch the workflow is
started from: a run started from a branch older than this check does not have it.
