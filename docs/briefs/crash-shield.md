# crash-shield: she protects herself when something goes wrong

Branch `claude/v15-crash-shield`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; one Compile (workflow 441901642) per step, only when at most one Compile run is in progress.

## Why

The person's TestFlight app crashed whenever her on-device mind answered (F-crash-27800: a Swift 6 isolation trap;
crash-hunt is fixing that one). The person said: "make this an amazing anti-crashing and if it crashes we need a way to
report it and fix it ... detailed and working". This worker makes the app survive and recover from crashes it does not
know about yet, and makes reporting one tap. No third-party crash or analytics SDK (D-188): Apple's own tools only.

## What to build (one step each, with tests)

1. **Breadcrumbs.** A small on-device ring buffer (last 200 events, about 32 KB, in the app's own container) of what the
   app was doing: screen shown, subsystem started/finished (mind load, crisis screen load, voice, download, art pack,
   3D look, Watch session, Bridge), turn begun/ended, memory warnings, thermal state, background/foreground. **Never the
   person's words, her replies, names, places or any personal content**: event names and numbers only. Written with a
   lock, cheap (no main-thread file I/O per event), flushed on background and on a memory warning. Tests prove no
   personal text can enter it (a made-up turn's words never appear in the buffer).
2. **Did the last run end badly?** A "running" marker written at launch and cleared on a clean background/terminate;
   with MetricKit's diagnostic payloads (already saved by `DeviceDiagnostics`) and the breadcrumbs, the app knows at the
   next launch that the last run crashed or was killed, and in which subsystem (the last unfinished one).
3. **Crash-loop safety.** Two bad endings within 60 s of launch in a row: the next launch starts in **Safe Mode**:
   her mind, voice, 3D look and art pack are not started; Chat works through whatever is safe (Lite if available, the
   Mac if paired, else an honest line); the crisis card and helplines always work (R-022); a calm banner says what
   happened and offers "Try everything again" and "Send report". One clean run leaves Safe Mode by itself.
4. **Subsystem guards.** Generalise crash-hunt's `MindCrashGuard` (step 3 on `claude/v15-crash-hunt`; merge it in)
   into one `SubsystemGuard`: when a run ended badly inside a subsystem (from the breadcrumbs), that subsystem steps
   down for this build (her mind GPU to CPU, then off; voice to text; 3D look to her drawn look; art pack to the
   stand-in), says so once in plain words, and comes back with the next build or "Try again".
5. **Hangs.** A main-thread watchdog in the iPhone app (the Watch has `MainStallWatch`): a stall over 2 s is a
   breadcrumb; over 8 s it is recorded as a hang with the subsystem that was running.
6. **One-tap report.** After a bad ending, a gentle card at the next launch: "Amika closed unexpectedly. Send a report?"
   It builds a report (app build, device model family, OS version, the MetricKit crash and hang payloads, the
   breadcrumbs, which guards stepped down) with **no personal content**, shows it to the person before anything is sent,
   and sends it only by their tap: the share sheet, or TestFlight's own feedback when the app runs from TestFlight
   (whatever Apple's API allows; say plainly if the app cannot open it). The Crashes and Hangs screen (Settings > About,
   crash-hunt step 2) lists past reports and can send any of them.
7. **The Watch.** The same breadcrumbs and bad-ending check on the Watch app; its reports reach the iPhone over the
   existing WatchConnectivity link and are sent from the iPhone's screen.

## Done when

- Tests for every step, including a forced crash in a test-only subsystem that proves: the bad ending is seen at the next
  launch, the right guard steps down, two in a row start Safe Mode, the crisis card still works there, and the report
  holds no personal text.
- Gate exit 0, Compile green (R-003), a Fable reviewer says MERGE.

Rules: R-002, R-003, R-004 (never force-push), R-022 (crisis works in every mode), R-024 (no real date in tests),
R-97200 (test waits poll, bounded at 600 s), R-2201, D-009 (no private art in tests), D-188 (no third-party SDK; nothing
sent without the person's tap), F-crash-27800 (no `@MainActor` closure called off the main thread: mark escaping closures
`@Sendable`). Push only to `claude/v15-crash-shield`.
