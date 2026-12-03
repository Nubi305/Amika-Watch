---
title: Apple docs
type: findings
---
# Apple docs

## F-apple-docs-01 performAccessibilityAudit and Glass availability from Apple's docs JSON
Finding: Apple's docs JSON gives XCUIApplication performAccessibilityAudit as watchOS 10.0, macOS 14.0, Xcode 16.3; Glass and scrollEdgeEffectStyle as iOS 26.0 and watchOS 26.0. Fetching the performAccessibilityAudit(for:_:) JSON path failed with 'json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0)'; the xcuiautomation path worked.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L113 tool","a6386375:L293 tool","a6386375:L294 agent","a6386375:L518 tool"],"by":["claude-code"]} -->
