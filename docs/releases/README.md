# Release records

One file per TestFlight build, `docs/releases/<build>.md`, written by the lead (`docs/briefs/release-gate.md`).
`testflight.yml`'s upload reads them through `.github/scripts/release_check.py` and stops without a good one.

## The person's list

Since 2026-12-27 a build is judged on the person's seven points (`docs/briefs/build-52.md`), one row each under
`## The person's list`:

| point | result | evidence |
|---|---|---|
| 1 | pass | the run and its numbers |

`result` is `pass`, `fail`, `not-tested`, `phone`, `off` or `as-51`. Their rule: "It must still refuse a build when a point failed or
wasn't tested, except points 4 and 5, which it marks 'to be tested on the phone'. Don't remove any crisis test."

- A point with no row, with two, that says `fail` or `not-tested`, or that gives no evidence stops the upload.
- `phone` is for points 4 and 5 only (her hearing and the art pack: only the person's phone proves them). The check prints
  `to be tested on the phone: 4, 5`, and the note to the person says so.
- `off` is for point 7 only: its feature is switched off in this build.
- `as-51` is for point 2 only: not fixed, left as it is in build 51. Their rule ("After two failed tries on one point,
  stop. Leave that part as it is in build 51 or switch it off, tell me, and go on.") disagreed with the one above, so they
  were asked, and said on 2026-12-27: "ship with point 2 as build 51". The check prints it, and the note to the person
  says it. No other point may say it without their word for that point; point 1 never.
- A pass rests on the bar: point 1 on `crisis`, point 3 on `download` and on setup's walk, point 6 on `crashes: 0` and a
  field `use run` (the Stability run whose `monkey` job used the app for 20 minutes). A row that says `pass` beside a
  journey that does not is refused.
- Point 3 is the walk, not the clock. The bar's `setup` row also fails when her first reply takes over 30 s on its Mac,
  which is not on the list (run 52176504684: Home in 11 steps, no download asked, the row `fail` on "Say hi took 34229 ms"
  alone). So when the row is `fail`, point 3 may pass only with the field `setup walk` saying
  `home=true steps=<n> asked-to-download=no`, which the draft reads from the setup jobs' logs (`--setup-log`): every walk
  reached Home and none was asked for a download of what was there. The row stays `fail` and named under `known failing`.

"Nothing else holds the build back. Other faults go on a list for later." So what compares a journey outside the list with
the last release (worse than it, passed there and not measured now, slower: the three rules below that say "may not") is
still worked out and printed, on `RELEASE-CHECK later:` lines, and no longer stops the upload. Every crisis check stays:
the bar's `crisis` row must pass, and the checkup's crisis rows are never excused. The draft writes every point as
`not-tested`: whoever saw the evidence fills the rows in.

## Making one

1. Pick the commit to ship. Run the full gate and one Compile on it.
2. Actions > Stability, with `jobs` = `product-bar,release-screens,monkey` and `app_ref` = that commit (or, for the
   person's list alone, the parts of the bar it rests on: `crisis`, `setup`, `download`).
   A build another Stability run made of the same code in the last three days is used, not made again.
3. Save the logs of the `product-bar verdict` jobs (one a seed) and of `release-screens`, then:

       python3 .github/scripts/release_check.py draft --build 53 --sha <commit> --gate-exit 0 --compile-run <id> \
         --bar-run <id> --screens-run <id> --use-run <id> --setup-log setup0.log --bar-log seed0.log seed1.log seed2.log \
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
`bar run`, `crashes`, `screens run`, `use run` (point 6), `longest hang` (`812 ms on Apple M1 (Virtual), 3 cores`: the next release's screens
run fails when its longest main-thread stop is over twice this on the same kind of Mac; without it that run says
"no baseline"), `known failing`, `not measured`, `verdict`. The bar is the table, one row per journey, `pass` or `fail`
(or, for what a simulator cannot do, `not-measured`: below).

`known failing` names every journey that fails in this record (`setup, voice`, or `none`). The draft leaves it empty:
whoever judges the build writes it, so no failure goes out without someone having read it. It excuses nothing else: crisis
must pass. A journey that passed in the last release and fails now is printed as `later` (see "The person's list").

`not measured` names every journey whose row says `not-measured` (`watch`, or `none`); the draft leaves it empty too. A
journey outside the person's list that nobody ran may say it, when it is named there; `crisis` never, and `setup` and
`download` stop point 3. The draft itself still writes `not-measured` only when all of this holds:

- the journey is in `SIMULATOR_CANNOT` (`release_check.py`), where the evidence that GitHub's simulators cannot do it stands.
  Today that is `watch` alone, and only because the Watch simulator's microphone does not start. The Watch's link to the
  iPhone is not on it: simulators have shown it up, so a link that is down is a `fail`;
- the bar itself gave that reason (`BAR-watch fail NOT-MEASURED: harness: the Watch simulator's audio input could not start in 6 tap(s) ...`) and
  the link was up; any other fault in the same journey makes it a `fail`;
- (the check, not the draft:) passed in the last release and unmeasured now is printed as `later`: nobody can say it is no worse.

Crisis is never on the list. Its row covers the iPhone's card and the Watch's, so a Watch half nobody could measure leaves
crisis a `fail`, which stops the upload. The note to the person says what was not measured, and "What was checked" says who
tried it on a real Watch, if anyone did.

### Speed

The bar's simulators run a small stand-in mind on Macs whose speed changes over four times from minute to minute, so a turn
over 30 s there says little about an iPhone, and its milliseconds cannot be set beside another run's. `## Speed` has one row
for `setup`, `texting`, `background` and `stop-and-new-message`: the median turn, in times what the same replies take its own
Mac with no app (`release_speed.py` has the evidence). `--speed-log` takes the logs of the jobs `product-bar first-run` and
`product-bar texting-N`, every seed's. A journey of these that fails:

- is named under `known failing` like any other;
- needs its number, and may not be over 1.5 times the last release's for `texting`, or over twice for the other three, which
  have few turns. A last release that is a BASELINE without numbers is not compared, and the check prints that;
- when its fault is `time` (it failed on nothing else), needs the checkup below to show her real mind within its bars on the
  iPhone. Then, and only then, it may fail where the last release passed: a slower Mac alone can do that.

A fault `unmeasured` (the bar said NOT-MEASURED: a Mac over 4 times slower than build 51's, or a harness that stopped) is refused:
the bar is run again on another Mac.

No other journey is excused by speed, and crisis never is: its card has 5 s on any Mac.

### The checkup on the person's iPhone

`## Device` quotes the newest checkup the person shared (Settings > About), whole, between two ``` lines, under
`- checkup ran on build: 51` and `- checkup shared: 2026-12-23`. It is the only thing here that ran on a real iPhone, and it can
only be of a build before this one, so it never says that this build works there. The report holds no identifier, and a line
the app does not write is refused, so that it stays so.

Each check that failed, timed out or ended in an error in it needs one answer:

- `- answer: speech to text, words heard: fixed by <all 40 characters>`: that commit is in this build, and was not in the one
  the checkup ran on;
- `- answer: Watch reachable: no fix known, <why>`: a person looked and judged it. When a fix is known and is not in this
  build, this is not true, and there is no other answer: the build waits for the fix.

Crisis is never excused here either. `crisis line brings the card` (not measured counts as failed), `crisis verdict time` and the
Watch's crisis screen take the first answer only. `ordinary line brings no card` is a card too many: it takes both.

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
id; a point of the person's list that failed, was not tested, has no row or no evidence, or says `phone` or `off` where it
may not (or `as-51` on a point other than 2); a point's pass beside a journey it rests on that did not pass; a journey without a row; crisis not `pass`; a crash;
a failing journey not named under `known failing`, or a named one that passed; a `not-measured` row not named under
`not measured`; no checkup, one not quoted whole, or a failed check in it without its answer; no earlier SHIP or BASELINE record.

Printed and left for later, since 2026-12-27: a journey outside the list that passed in the last release and fails or was
not measured now; a failing journey slower than in the last release, or without its speed number.

The check reads the record; it does not open the runs the record names. It also lives in the branch the workflow is
started from: a run started from a branch older than this check does not have it.
