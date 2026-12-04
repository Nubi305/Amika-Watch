---
title: Device
type: findings
---
# Device

## F-device-01 MetricKit: iOS only (no watchOS); MXMetricManager runs to iOS 27.3, replaced by MetricManager in iOS 27
Apple's docs (read 2026-12-04): https://developer.apple.com/documentation/metrickit/mxmetricmanager lists iOS 13.0-27.3, iPadOS, macCatalyst, macOS 12.0-27.3, visionOS; no watchOS. So the Watch app has no MetricKit; its crash reports reach the Mac through the iPhone's crash folder (tools/device_logs.py). https://developer.apple.com/documentation/updates/metrickit and https://developer.apple.com/documentation/metrickit/metricmanager: in iOS 27 and macOS 27, MetricManager (an instance, AsyncSequence metricReports/diagnosticReports, Codable DiagnosticReport) replaces MXMetricManager and its subscriber protocol. device-truth uses MXMetricManager + MXDiagnosticPayload.jsonRepresentation() because CI builds with the iOS 26 SDK (Xcode 26); moving to MetricManager is for later (lead, 2026-12-04). Not run on a device: whether iOS 27 still delivers MX payloads to an app built with the 26 SDK is not measured.
Why: Read in Apple's docs on 2026-12-04 for task device-truth; the lead asked for it as a finding

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->
