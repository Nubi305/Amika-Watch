---
title: Device
type: findings
---
# Device

## F-device-01 MetricKit: iOS only (no watchOS); MXMetricManager runs to iOS 27.3, replaced by MetricManager in iOS 27
Apple's docs (read 2026-12-04): https://developer.apple.com/documentation/metrickit/mxmetricmanager lists iOS 13.0-27.3, iPadOS, macCatalyst, macOS 12.0-27.3, visionOS; no watchOS. So the Watch app has no MetricKit; its crash reports reach the Mac through the iPhone's crash folder (tools/device_logs.py). https://developer.apple.com/documentation/updates/metrickit and https://developer.apple.com/documentation/metrickit/metricmanager: in iOS 27 and macOS 27, MetricManager (an instance, AsyncSequence metricReports/diagnosticReports, Codable DiagnosticReport) replaces MXMetricManager and its subscriber protocol. device-truth uses MXMetricManager + MXDiagnosticPayload.jsonRepresentation() because CI builds with the iOS 26 SDK (Xcode 26); moving to MetricManager is for later (lead, 2026-12-04). Not run on a device: whether iOS 27 still delivers MX payloads to an app built with the 26 SDK is not measured.
Why: Read in Apple's docs on 2026-12-04 for task device-truth; the lead asked for it as a finding

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-device-02 Outskirts verified: the maintained Periphery fork, MIT, built from source at f4f9fbc (3.32.0)
https://github.com/tiny-earth-moon/outskirts (checked 2026-12-04 by cloning it): LICENSE is MIT and keeps 'Copyright 2019 Ian Leitch' plus 'Copyright 2026 tiny-earth-moon (modifications of this fork)'. Its history holds Periphery's: 1,655 commits, 765 by Ian Leitch, 62 as ileitch, 689 by tiny-earth-moon, 25 by 'Xavier (tiny earth moon)'. Its README says it is the community-maintained fork of peripheryapp/periphery, which was archived in August 2026, renamed outskirts in 3.16.0 (2026-11), with a periphery alias kept. Release 3.32.0 is tag commit f4f9fbcaa2a4695edf21d6951d9a30df0463b56c (2026-12-02). Web search found no page about it, and the GitHub search API shows its action repo with 0 stars, so its popularity is unknown. .github/workflows/unwired.yml builds it from source at that commit (no binary, no tap), with contents: read and no secrets.
Why: Checked for task device-truth before running it on a runner; the lead asked for it as a finding

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-device-03 pymobiledevice3 11.69.1 CLI: crash and syslog commands, and what a missing device says
pymobiledevice3 11.69.1 (pip in a scratch venv) has: `crash flush`; crash pull {out} [remote_file] (unverified) with a regex match and an erase option; `syslog live` with a label filter. With no iPhone attached, each command fails with: Failed to connect to usbmuxd socket. Make sure it's running. The flags were checked only against this CLI's help output, not against a device.

<!-- librarian {"since":"2026-12-04","evidence":["57109e68:L217 agent","57109e68:L219 agent","57109e68:L260 tool"],"by":["claude-code"]} -->

## F-device-04 The user's iPhone and Watch are on iOS 26.1 and watchOS 26.1
User-stated 2026-12-02: iPhone iOS 26.1, Watch watchOS 26.1. Both are within Xcode 26.3's range (its SDKs go up to 26.2). Nothing has run on the real devices yet. Automatic updates should be off on both until the apps are installed. Recorded in docs/KNOWN_ISSUES.md (bee4eab3).

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L9192 person","ca86516d:L9207 agent","ca86516d:L9208 tool","ca86516d:L9212 agent"],"by":["claude-code"]} -->
