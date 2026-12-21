# checkup: she tests herself on the person's real iPhone and Watch, and the report comes to the lead

Branch `claude/v15-checkup`, from the lead (51d2b2879, TestFlight build 35). Opus builds; a Fable reviewer reads before the
merge (R-013). Push with `[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in
progress.

## Why

The person said "We need first a working product" (R-27801) and asked for the lead to be the one testing her on their
phone, so she gets faster and better. CI runs her in the simulator on Linux-class numbers; nobody measures the real
iPhone 17 Pro Max and Watch. The lead cannot reach the phone. So the app tests itself, on the person's phone, with one
tap, and the person shares the report here.

## What to build (one step each; this is a stability tool, not a feature)

1. **"Run her checkup"** in Settings > About (and nowhere else). About 5 minutes, screen kept awake during the run, a
   Cancel button, a progress line per check. It uses made-up lines bundled in the app (share them with crash-storm's
   product bar, `claude/v15-crash-storm`, so CI and the real phone measure the same thing). It measures, with numbers:
   - launch time (cold and warm, from MetricKit where it has it, else signposts);
   - her mind: load time, first-token time and tokens per second over 10 made-up turns (short and long), peak memory
     (phys_footprint), thermal state over the run, battery used;
   - her voice: time to first audio for 3 lines; speech-to-text on a bundled made-up clip;
   - the crisis screen: 5 made-up crisis lines must bring up the card, 5 ordinary lines must not, with the verdict time;
   - the Watch: reachable or not, and 5 pings' round trip (ids and acks, watch-link's protocol if it has landed);
   - what is installed: her mind and voice files, sizes, checksums good or not;
   - main-thread hangs over 250 ms during the run, errors caught, and MetricKit's crash and hang diagnostics since the
     last checkup.
2. **The report.** Plain text, one line per check with its number and pass/fail against the bar (crash-storm's bar,
   R-27801), shown on screen with a Share button (share sheet, so the person can paste it to the lead). The last 5
   reports are kept on the phone; Delete All removes them.
3. **It never touches her life.** The checkup's turns run in a sealed context: nothing goes into her memory, chat history,
   learning, recaps, notifications, widgets, the Watch's chat or the pocket day. The crisis lines run the real screen
   in that sealed context: no check-in follows (R-2200 does not fire), nothing is recorded as a crisis turn.
4. **Nothing personal leaves.** The report has no chat content, no names, no location, no device or vendor
   identifiers, no serials, no account ids: only the model name, the iOS/watchOS version, the app build and the numbers.
   A leak test feeds made-up personal values everywhere they could come from and asserts none reach the report; show it
   bites.
5. **The checkup itself never crashes or hangs.** Every step has a bounded wait (R-97200 style polling, never fixed
   sleeps) and reports "timed out" instead of hanging; no `!`, `try!`, `fatalError`; every escaping closure `@Sendable`
   (F-crash-27800); model work off the main thread.

## Done when

Gate exit 0, Compile green, the checkup runs end to end in the simulator in the Compile (printing its report in the log),
the leak test and the sealed-context tests pass and bite, a Fable reviewer says MERGE.

## Rules that bind this task

R-27801 working product first, R-002 claim only what was checked, R-003 tests before push, R-004 branch work and never
force-push, R-022 crisis with no regression, R-2200 the check-in, R-024 no real date in tests, R-97200 test waits,
R-2201 they/them in comments and docs, R-28900 commit subjects name the step and the gate's exit, D-009 privacy,
D-188/D-27808 no third-party crash or analytics SDK. Push only to `claude/v15-checkup`.
