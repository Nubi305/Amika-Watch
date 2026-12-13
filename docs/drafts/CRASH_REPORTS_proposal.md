# Crash reports for a phone-only person (proposal, not built)

Nothing third-party (D-188; `check_guards.py` fails the build on a crash SDK). Apple's own pages, read 2026-12-06
(developer.apple.com, through their documentation JSON); what a page doesn't say is marked **not stated**.

## What exists today

- **The iPhone already keeps Apple's reports.** `AmikaPhone/Services/DeviceDiagnostics.swift` subscribes to MetricKit
  at launch and saves each diagnostic payload in `Application Support/Diagnostics`, out of backups. Settings > Debug
  Info > **Crashes and Hangs** lists them, with **Share Diagnostics** (the share sheet: the only way they leave) and
  **Delete Diagnostics**. Nothing is sent.
- What Apple says about MetricKit: "MetricKit provides on-device app diagnostics and power and performance metrics
  the system captures." "Diagnostic reports arrive immediately in iOS 15 and later." (documentation/metrickit).
  `MXMetricManager` and `MXDiagnosticPayload`: iOS 13 / 14 and later, **deprecated in iOS 27.3** ("Use MetricManager
  instead" / "Use DiagnosticReport instead"); "In iOS 27 and later ... `MetricManager` delivers `MetricReport` and
  `DiagnosticReport` values through asynchronous sequences." "To test MetricKit in your app, run your app on a
  physical device" (documentation/metrickit/mxmetricmanager).
- Whether MetricKit delivers to an app installed with a free Apple ID (Xcode, Personal Team), or needs the person's
  "Share with App Developers" setting: **not stated** on those pages. Not measured here.

## What each account allows (Apple's pages)

| | Free Apple ID (Personal Team) | Paid Apple Developer Program |
|---|---|---|
| On-device MetricKit reports, shared by the person | Works on any install as far as the pages say (no requirement stated); not measured | Same |
| The device's own log: Settings > Privacy & Security > Analytics & Improvements > **Analytics Data**, the log named `<AppBinaryName>_<DateTime>`, Share > Mail ("ask the customer to e-mail you the crash report from their device"; "Crash reports from watchOS are available on the paired iPhone") | Yes: the steps don't depend on the account | Yes |
| Xcode's Crashes organizer | No: "TestFlight and the App Store collect crash reports for every submitted version of your app"; a free account can't submit. Also needs a Mac. | Yes, from customers who share diagnostics; "TestFlight users of your app automatically share crash reports with you, regardless of the device settings" |
| TestFlight crash feedback (the tester adds a comment; the developer downloads "the crash report and associated comments" from App Store Connect for 120 days) | No (TestFlight needs App Store Connect) | Yes |

(documentation/xcode/acquiring-crash-reports-and-diagnostic-logs; help/app-store-connect/test-a-beta-version/view-tester-feedback;
the free account's limits on developer.apple.com/support/compare-memberships: "You can install up to 3 apps per device",
devices "expire after 7 days"; crash reports are not mentioned there.)

## The smallest thing that works (proposal)

1. **One row a person can find**, outside Debug: Settings > Privacy & Data > **Send a problem report**. It opens
   the existing Crashes and Hangs list with Share Diagnostics; nothing new is collected. Debug Info stays as it is.
2. **After a crash, once:** at the next launch, if a new payload arrived (MetricKit says "immediately", iOS 15+),
   one line on Home: "Amika closed unexpectedly. Send the report?" with **Share** and **Not now**. Share opens the
   share sheet with the report's plain text and the payload; the person picks Mail, Messages or Files. Nothing is
   sent without that tap. Not now hides it until the next new report.
3. **Fix two lines that are wrong for this person:** `DiagnosticsText.note` says reports come "usually within a
   day" (Apple: immediately on iOS 15+, daily for metrics only), and `DiagnosticsText.watchNote` sends Watch crashes
   to "the Mac ... tools/device_logs.py"; for a phone-only person: "Watch crashes: iPhone Settings > Privacy &
   Security > Analytics & Improvements > Analytics Data" (Apple's path above).
4. **Before iOS 27.3:** move `DeviceDiagnostics` to `MetricManager`'s asynchronous sequences, keeping the
   `MXMetricManager` path for older iOS (the target device runs 27.2.1).
5. **Paid account:** TestFlight crash feedback and the Crashes organizer come for free once builds go through
   TestFlight; nothing to build.

Where the developer's address comes from: nowhere in the app. The share sheet asks the person where to send it; the
TestFlight pack's Feedback Email is a placeholder ([docs/TESTFLIGHT_EXTERNAL.md](../TESTFLIGHT_EXTERNAL.md)).
