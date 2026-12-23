---
title: Ui tests
type: findings
---
# Ui tests

## F-ui-tests-41700 A DEBUG probe Text that reads a static inside body goes stale while the view's inputs stay equal; pass the value in
HomeWanderProbe read AliveTouchProbe (a static) in body; in care her walk input never changed, so SwiftUI skipped the body and the probe read none 0 for 600 s (Compiles 50766469509, 50782303153). Passing the line in as an input each TimelineView tick fixed it (50809686770: 9/9). Also: in care her face's TimelineView is paused, so no frame answers a touch; the calm answer is recorded where the touch arrives.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ui-tests-41701 A made-up art pack one UI test installs stays on the simulator; launch with -AmikaUITestNoPack
A pack installed by one UI test (-AmikaUITestFullBodyPack) stays on the simulator, so HomeArtCardUITests' no-pack case saw the card hidden (Compile 50766469509: 'the card test found a made-up pack'). The DEBUG launch argument `-AmikaUITestNoPack` removes it on a fresh launch (ArtPackSync.installUITestFullBodyPack); the card tests pass it on fresh launches that do not install the full-body pack. Passed in Compile 50809686770.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L3011 agent","81242ab8:L3025 agent","81242ab8:L3037 agent","81242ab8:L3175 tool","81242ab8:L3272 tool"],"by":["claude-code"]} -->

## F-ui-tests-33600 A DisclosureGroup row in the crash card does not open on a UI-test tap
A UI test that taps a DisclosureGroup ('Review the report') never showed the report text: CI run 50728165119 failed with 'XCTAssertTrue failed - the report must be shown before it is sent' at AmikaPhoneUITests/CrashShieldUITests.swift:31. Fix that worked: a plain Button that opens the text (ead186b). The test passed in run 50739026996.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1545 tool","f944ee1c:L1666 agent","f944ee1c:L1733 tool"],"by":["claude-code"]} -->

## F-ui-tests-33601 CrashShieldUITests: Not now is off-screen while the report stack is open in the card's Form
A tap on crashCardNotNow failed with: Failed to tap "crashCardNotNow" Button: No matches found for Elements matching predicate '"crashCardNotNow" IN identifiers' (Compile 50866924079). The card is a lazy SwiftUI Form: with the report's stack expanded, Not now sits below the fold. Fix: fold the report before tapping Not now (f9b4e3050). Compile 50880928753 passed.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2962 tool","f944ee1c:L2994 agent","f944ee1c:L3097 agent"],"by":["claude-code"]} -->

## F-ui-tests-33602 testAForcedFreezeIsNamedInAReport may pass without the probe working
`AmikaPhoneUITests/CrashShieldUITests.swift` `testAForcedFreezeIsNamedInAReport` freezes the app for 3 s. The reviewer found it can pass with dead observers, because the launch pass's 8 s sample lands in the forced 6-9 s freeze. Also unchecked: whether the app under test is `P_TRACED` under xcodebuild; if it is, the probe is off and the test fails. Not measured until a Compile runs.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3437 subagent","f944ee1c:L3482 subagent"],"by":["claude-code"]} -->
