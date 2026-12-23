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
         --screens-log screens.log > docs/releases/53.md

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
"no baseline"), `known failing`, `verdict`. The bar is the table, one row per journey, `pass` or `fail`.

`known failing` names every journey that fails in this record (`setup, voice`, or `none`). The draft leaves it empty:
whoever judges the build writes it, so no failure goes out without someone having read it. It excuses nothing else: crisis
must pass, and a journey that passed in the last release may not fail.

`verdict` is one of:

- `SHIP`: may be uploaded.
- `HOLD`: may not. It is never what a later build is compared with.
- `PENDING`: no verdict yet; may not.
- `BASELINE`: a build that went out before these records existed. It cannot be uploaded again; it is there so the
  first record has a bar to be compared with. Only its rows may say `not-measured`, for a journey nobody measured on that
  build. A later failure there is not "worse", so it does not block by itself, but it must be named under
  `known failing` like any other.

## What stops an upload

No record for the commit; a verdict other than SHIP; a gate exit other than 0; a missing Compile, bar or screens run
id; a journey without a result; crisis not `pass`; a crash; a journey that passed in the last release and fails now;
a failing journey not named under `known failing`, or a named one that passed; no earlier SHIP or BASELINE record.

The check reads the record; it does not open the runs the record names. It also lives in the branch the workflow is
started from: a run started from a branch older than this check does not have it.
