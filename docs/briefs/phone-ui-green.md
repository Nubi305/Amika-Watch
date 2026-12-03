# Task: phone-ui-green (branch claude/v15-phone-ui-green)

Make the iPhone UI test suite pass on GitHub's macOS runner (Xcode 26.3, the `apple` job of ci.yml). It is the last
thing between the lead and `main` on the iPhone side. The first full run of every merged piece is run 47009983251
(4f82c48c): 35 passed, 19 failed. Read it with `python3 .github/scripts/ci_summary.py --run 47009983251` (job apple)
and its screenshots with `.github/scripts/screens_from_log.py`.

## The 19 failures, grouped

1. Accessibility audits (XCUIApplication.performAccessibilityAudit): contrast, Dynamic Type unsupported, text clipped,
   in CrisisUITests (the crisis card's own lines fail contrast: these must be readable), DesignUITests dark mode,
   LookUITests, PairingUITests ("contrast nearly passed"), PhoneLabUITests (text clipped), PhoneWiringUITests,
   OnboardingUITests demo mode. The drawn face's sleeping "z" letters fail contrast and Dynamic Type on Home.
   Fix the app (colours from the design tokens, scalable fonts, layouts that wrap), never by widening the ignore
   list; an exception needs a written reason in the style of D-25 and D-46 in docs/DECISIONS.md, and the "z"
   letters are decoration: hide them from accessibility rather than exempt them.
2. DynamicTypeUITests: key texts not reachable on Amika, Chat, Settings, Lab, Pair at default size and at
   accessibilityXXXL (AUDIT-DT-SCALE shows 0.0 for some screens: find out whether the test cannot find them or
   the screens do not scale).
3. Functional: DesignUITests theme picker missing; DigestReplyUITests "Send must ask for a confirmation first";
   DeleteAllUITests "the confirmation must be D-29 word for word"; OnboardingUITests deleteAllForceButton not
   reachable; PhoneWiringUITests (debug info, digest badges, feedback/export, mark done, quiet hours pickers,
   accounts) six tests; ResilienceUITests failed Watch Connectivity activation on Debug.
   Find for each whether the app or the test is wrong. iOS 26 changes to know: the tab bar minimizes on scroll
   (.tabBarMinimizeBehavior in PhoneViews.swift; art-proof's Tabs.open helper scrolls back), and a keyboard tip
   can cover taps (art-proof turns tips off in its workflow).

## Files you own

The iPhone UI tests (AmikaPhoneUITests/), and the iPhone app's views where a failure needs an app change. Many
screens belong to sessions that are still working (design, phone-wiring, onboarding, resilience, crisis-b): in
shared files add or change only what a failure needs, and tell the lead which file and line you changed so the
owner is told. Keep the Watch out of it: other sessions are fixing the Watch failures.

## How it is checked

- Your own runs: `ci.yml` by hand on your branch (workflow_dispatch runs the apple job); one run at a time, and
  never push to your branch while your run is going (a push cancels it). Report each run's id and counts.
- Linux before each push: `.github/scripts/check_all.sh` (every Linux check CI runs).
- Done when your branch's `apple` job passes with no UI test failing, or every remaining failure is named with
  its cause and why it cannot be fixed here.
