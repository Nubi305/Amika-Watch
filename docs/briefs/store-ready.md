# store-ready: the app passes Apple's review on what it says and shows

Branch `claude/v15-store-ready`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; one Compile (workflow 441901642) per step, when at most one Compile run is in progress.

## Why

A Fable audit of the iPhone and Watch apps against Apple's Human Interface Guidelines (hig-audit, on the lead
7cbec9104) found items App Review rejects or flags. Two are marked critical. TestFlight builds for the person's own
testing skip review; an App Store build or external testers do not. Fix them now, while they are small.

## What to fix (one step each, with tests)

1. **Permission prompts say why (HIG 2, critical).** `AmikaPhone/Info.plist:38` ("Amika needs mic to hear you"),
   `AmikaWatch/Info.plist:24`, the local-network string (`:44`) and the health-write string (`:42`) are vague. Write each
   like the camera and calendar strings already are: what she uses it for, when, and that it stays on the device
   (only claim what the code does; read the code paths first). Add a test that reads every `*UsageDescription` in each
   Info.plist and fails on any shorter than a floor you justify, or one that has no "when" clause.
2. **No developer tools in a store build (HIG 3, critical).** Debug and Lab sections ship in Release Settings
   (`SettingsGroupViews.swift:70, :365-378`, `WatchViews.swift:386-389`, `AlwaysListeningViews.swift:50-59`). Inventory
   each item first. Sort it into one of two kinds:
   - **Developer tools** (Lab screens, Debug Info): compiled out of App Store builds by a build setting. In TestFlight
     builds, reachable only under About > Developer, behind a switch that is off by default.
   - **Things the person uses** (any switch they rely on, e.g. Always-On (R-016) or crash-shield's one-tap report, which
     lives on `claude/v15-crash-shield`): move to the right Settings group with a plain name. Never remove one.
   Show the inventory in your report. Add tests: a UI test that a default TestFlight build shows no Debug/Lab rows, and
   one that the Developer switch reveals them.
3. **A privacy policy row (HIG 4, second half).** Settings > Privacy & Data gets a row that opens the project's
   PRIVACY.md (the repository is public). first-run owns the first-run disclaimer half; don't touch that.
4. **Small ones.** HIG 11: the app icons get a dark and a tinted look, made from the current icon (no new art direction).
   HIG 12: "Stop Companion Mode" is not destructive (`VoiceViews.swift:19`): a plain button.

## Not yours

- HIG 9 (Companion Mode keeps the app awake with a workout session, `CompanionMode.swift:418`, D-015) is an App Review
  risk and the person's decision before a store submission. Don't change it. Write it up in docs/KNOWN_ISSUES.md as an
  open store question.
- Watch approval and send buttons and Watch titles (HIG 6, 7, 8) are watch-link's.

## Done when

Each step: gate exit 0, Compile green, its tests pass and are shown to bite (turn the fix off, see the test fail).
Report the Debug/Lab inventory and each new purpose string in full.

## Rules that bind this task

R-002 claim only what was checked, R-003 tests before push, R-004 branch work and never force-push, R-016 Always-On is
a switch the person controls, R-022 crisis with no regression (nothing here touches the screen; if a change would, stop
and report), R-024 no real date in tests, R-97200 test waits, R-2201 they/them in comments and docs, R-28900 commit
subjects name the step and the gate's exit, D-009 privacy. Push only to `claude/v15-store-ready`.
