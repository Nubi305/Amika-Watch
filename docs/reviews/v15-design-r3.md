# Review 3: claude/v15-design f248378 (lead, 2026-12-02)

The independent reviewer stopped at the account's usage limit; the lead reviewed the commit line by line and ran its
tests. **Verdict: merge** (merged as part of 9c3717a, with pairing 22904fb).

- B1 (compile): @MainActor removed from AuditRules and DynamicTypeUITests.Key; the remaining calls are XCUITest APIs
  already called from nonisolated test methods in tests that compiled on CI. The audit handler collects into a final
  class marked @unchecked Sendable because the closure is `sending`.
- B2 (truncation): at accessibilityXXXL every screen runs performAccessibilityAudit(for: .textClipped) at the top and at
  its key text, with no ignore rules; every issue fails the test. Key texts must be reachable at both sizes.
- B3 (Home dark contrast): helper buttons use AmikaCardButtonStyle (palette text on the opaque palette surface);
  DesignTokensTests checks every text/surface pair at 4.5:1 with WCAG reference values. The banner was already on
  palette colours; the settle now waits for "Loading" skeleton rows to go (at most 15 s) plus 0.5 s.
- AuditRules: the D-46 ignore also requires auditType == .dynamicType; tab-bar contrast is ignored only when the
  element's centre is under the bar.
- Tests at f248378: AmikaCore 549 passed; `swiftc -parse` on the 4 changed Swift files.
- Risk, not measured: at the largest size the clipped-text audit may flag system tab-bar labels; CI will show it.

At merge the lead also moved PairingUITests' audit onto AuditRules (its own rule ignored every issue touching the
navigation bar or tab bar) and kept design's banner placement (dropping pairing's per-tab calls, which would have shown
two banners).
