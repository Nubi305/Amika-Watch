# crash-proof: remove every crash class from the code that ships

Branch `claude/v15-crash-proof`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in progress.

## Why

The person's app crashed on a Swift 6 isolation trap (F-crash-27800). crash-hunt owns that pattern (isolation: escaping
closures not `@Sendable`, `assumeIsolated` off the main thread) and its lint. This worker owns **every other crash
class** in code that ships in the iPhone app, the Watch app, the extensions and AmikaCore.

## What to do

1. **Find them.** A Fable investigator is auditing the lead for crash classes; the lead forwards its list to you. Do your
   own sweep too: force unwraps (`!`) and `try!` on runtime paths, `fatalError` / `precondition` / `preconditionFailure`
   that can fire on input, the device or the files (not true programmer-error invariants), array and string indexing
   without bounds checks, `unowned` references, integer overflow on input sizes, `Data` slicing, unchecked casts
   (`as!`), recursion on input, synchronous waits on the main thread (`DispatchSemaphore.wait`, `sync` onto the main
   queue), file I/O and model loads on the main thread (watchdog kills), and C/C++ calls (llama.cpp, Core ML, audio)
   whose errors are ignored.
2. **Fix them**, each with a test that would crash or hang before the fix, and fail gracefully after: an honest line,
   the safe fallback, a breadcrumb (crash-shield is adding breadcrumbs; use its API once on the lead, else a log line).
3. **Lint so they can't come back.** Extend `.github/scripts/` lints (as `lint_isolation.py` does) with a crash lint:
   `try!`, `as!`, force unwraps of optionals from files, network, decoding or user input, and main-thread blocking calls,
   in non-test code, with a short allow-list where each entry says why it can't fail. Show the lint fails on the old code
   and passes after. Run it in `check_all.sh`.
4. **Report** what you changed by file and class, and anything you left with the reason.

## Done when

Every finding is fixed or listed with its reason, the lint runs in the gate, tests prove the fixes, gate exit 0, Compile
green (R-003), a Fable reviewer says MERGE.

Rules: R-002, R-003, R-004 (never force-push), R-022 (crisis paths never lose a fallback), R-97200, R-024, R-2201,
D-188, F-crash-27800. Don't touch the isolation pattern (crash-hunt's) or the runtime guards (crash-shield's); merge the
lead before each push. Push only to `claude/v15-crash-proof`.
