# Review: claude/v15-design 9779531 (the audit fix for D-46)

Independent reviewer (read-only worktree), 2026-12-02. **Verdict: fix.** `swiftc -parse` passes on the 11 changed files;
AmikaCore 512 passed; CI run 46914506234 still queued (not measured).

## Blocking
- **B1. AmikaPhoneUITests won't compile (Swift 6).** AuditRules is @MainActor (AuditRules.swift:7) and is called from
  nonisolated test methods (LookUITests:36, DesignUITests:69, LabUITests:57); DynamicTypeUITests:73 calls a @MainActor
  closure (Key.query, line 10) from nonisolated heights(). Same error as run 46816222279 (TalkUITests:37, fixed in
  801c115). Fix: drop @MainActor from AuditRules and Key.query.
- **B2. The largest-size test can't detect truncation** (D-46 depends on it): `XCTAssertGreaterThan(l, n * 1.3)` passes
  for a truncated line (17 pt -> ~53 pt body). Fix: an unfiltered performAccessibilityAudit(for: .textClipped) at the
  largest size on each screen, plus the existence checks.
- **B3. Home dark-mode contrast not fixed:** no colour changed for "Bridge offline - Check PC is on", "No digest yet"
  (PhoneViews.swift:63-69), "Nothing to approve", "No jobs running" (HelpersRow, bordered .tint(.primary)); the commit
  relies on an unverified 2 s settle.

## The audit rules (checked with the real AuditRules.swift against stand-in issue types)
Ignored: "partially unsupported" (text match) and contrast whose frame touches the pre-audit tab-bar frame. Fail as
they should: fully unsupported Dynamic Type ("Dynamic Type font sizes are unsupported"), contrast fully visible or with
no element, Text clipped (even under the bar), missing description, hit area. Suggested: also check
auditType == .dynamicType; ignore under-bar contrast only when the element's centre is under the bar (a 43/44 pt visible
row is ignored today). The 2 s settle is a fixed sleep (flakiness risk; can't hide a persistent failure).

## Other
- Demo Mode banner: inside each NavigationStack root and Home's ScrollView inset; not on the TabView; identifier kept.
  Not shown on pushed screens (Lab, Pair, thread): accepted by the lead.
- Merging pairing 22904fb: its per-tab .demoModeBanner calls merge in silently, giving two banners on every tab: drop
  them. Pairing's own audit doesn't use AuditRules and stays red.
- ci_summary.py dropped the new AUDIT-IGNORED (...) AUDIT [..] and AUDIT-DT-SCALE lines: fixed by the lead.
- Measured from pairing run 46888557082: the CI iPhone 17 Pro tab bar frame is (0, 791, 402, 83).
