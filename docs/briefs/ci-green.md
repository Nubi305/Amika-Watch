# Brief: ci-green (the lead's full CI goes green so main can move)

Branch `claude/v15-ci-green`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`. You may dispatch `ci.yml` on your branch once per fix round, and only when at most one macOS run is
queued or in progress repo-wide.

## Why

`main` moves only by fast-forward to a fully green full CI run on the lead (R-004). The last two full runs on the
lead were red:

- **Run 50387419750** (f0512acdd, batch47):
  - **apple-watch:** `AmikaWatchUITests.StreamingUITests testAStreamedReplyShowsAsItArrives` failed twice (62.9 s
    and 46.2 s), and the step "watchOS build + UI tests" hit its 55-minute timeout. Exit 65; the two screenshot
    steps after it failed too.
  - **apple (rest):** cancelled. Find out why: timeout, concurrency or a runner loss.
  - **phone-memory:** "recall and filing with 10,000 facts and 5,000 turns: CPU p95 at most 20 ms each (release
    build)" failed with recall CPU p95 23.49 ms (passes 28.43, 23.49, 24.23) on ubuntu-24.04. The lead re-ran
    that job alone (job 155456367092); read its result first.
- **Run 50223094197** (af95167d0, batch46): apple-watch failed as well, and apple (rest) was cancelled.

`python3 .github/scripts/ci_summary.py --run <id>` reads a run. Job logs come from
`gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`.

## What to do

1. **Watch streaming test.** Find why `testAStreamedReplyShowsAsItArrives` fails. Read the test, the Watch
   streaming path, and what batch46 and batch47 changed near it.
   - Fix the cause, not the test, unless the test is wrong; say which. Waits poll for their event, bounded at
     600 s (R-97200).
   - If the 55-minute step timeout comes from the suite simply growing, measure it and propose sharding the
     Watch tests as the iPhone tests are sharded. Don't just raise the limit.
2. **apple (rest) cancelled.** Read the job's own log and annotations, then report the cause. Fix it if it is ours.
3. **phone-memory speed.** If the re-run passes, the bar is flaky on hosted Linux. In that case:
   - measure the spread over at least 5 passes in one job;
   - propose a measurement that is stable without loosening what it protects (best of N, or a ratio to a
     baseline timed in the same job);
   - leave the 20 ms bar for the lead to rule on.

   If the re-run fails too, find the regression between af95167d0 and f0512acdd (`git log`; mac-hands and
   web-eyes came in).
4. **Prove it green.** Run `ci.yml` on your branch and report the run id. Everything must be green, or exactly
   what isn't and why.

## Rules

R-002 (say "not measured"), R-003, R-004, R-011, R-024, R-97200, R-1900 (a check that never ran goes in the
known-issues list, not a wider rule), R-28900 (commit subject = step + gate exit code). Gate:
`bash .github/scripts/check_all.sh`. End each round with your report as your final message; send_message to the
lead is refused from your side.
