# Brief: swiftui-pro (her iPhone and Watch apps at a top SwiftUI developer's standard)

Branch `claude/v15-swiftui-pro`, from the lead. Opus builds; a reviewer reads before the merge (R-013).

## Why

R-025: a real product, not a prototype. The person's research, 2026-12-16, names the checklists top Swift developers
give agents for the mistakes LLMs make in SwiftUI: twostraws/SwiftUI-Agent-Skill ("SwiftUI Pro"), Swift Concurrency
Pro and Swift Testing Pro (MIT), rshankras/claude-code-apple-skills (watchOS, HIG checks; MIT),
Dimillian's SwiftUI patterns and AvdLee's concurrency skill (via twostraws/Swift-Agent-Skills). Read them on GitHub
and take their checks as ideas (R-017). Copy no text or code.

## What to do

1. **Audit, then report.** Go over AmikaPhone/, AmikaWatch/, Shared/, the widgets and the complication with those
   checklists. Write docs/reports/swiftui-pro-audit.md: each finding with its file:line, the rule, the risk (crash,
   VoiceOver, Dynamic Type, battery or frame time, deprecated API, data race) and the fix. Rank by what the person
   would feel. Areas:
   - deprecated or iOS-18-era APIs on iOS 26/27 and watchOS 26/27;
   - VoiceOver: labels, traits, grouping, focus order, hidden decorative art;
   - Dynamic Type up to AX5 (this project has had several DT failures);
   - frame time and battery: TimelineView and Canvas at 60 fps (AliveBodyView, the face), body recomputation, Watch
     Always-On / luminance reduced, timers left running in the background;
   - Swift concurrency: @MainActor isolation, Sendable, unstructured Tasks without cancellation, continuations;
   - state ownership (@State/@Observable misuse that recreates models), navigation, sheets presented from the
     background (the errands review found one);
   - watchOS: complication timelines, WatchConnectivity on the main thread, extended runtime.
2. **Fix in small rounds.** At most about 15 findings a round. Each round requests one Compile and keeps every UI test
   green. A fix changes no behaviour the tests pin, apart from the bug it fixes.
3. **Measure what you claim.** Where you say faster or lighter, add a probe or a number from the Compile's test run
   (the frame probes BodyFrameProbe and the existing perf tests). Otherwise write "not measured" (R-002).
4. **Optional, if it fits:** swift-snapshot-testing (MIT, test target only, no app size) for Home, Settings and the
   Watch face at three text sizes, light and dark, so later rounds can't change a screen by accident. Reference
   images come from the runner via the screenshot-in-log path (.github/scripts/screens_from_log.py).

## Bars

- Compile green on each round. No new AUDIT failures.
- App size not up (the IPA is near its 200 MB budget).
- Gate exits 0; subject "swiftui-pro: round N, gate exit N".

## Not in scope

New features, redesigns of screens the person approved, her art (alive-body), the brain.
