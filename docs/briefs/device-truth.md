# Task: device-truth (branch claude/v15-device-truth)

The user is about to run her on a real iPhone 17 Pro Max (iOS 27) and Watch. When something breaks there we see
nothing: no crash reports, no logs. Third-party crash SDKs are out (they send data off the device; check_guards
`no_remote_packages_or_analytics` fails the build on Sentry, Crashlytics, Bugsnag). Also, the spec audit found tested
AmikaCore logic that no screen uses (docs/SPEC_STATUS.md section 1), found by hand.

## What to build

1. **MetricKit on the device**: the iPhone app (and the Watch app, if watchOS offers it: check, R-002) subscribes to
   MXMetricManager and keeps crash, hang and launch diagnostics on the device, shown in the Debug screen in plain
   words, shared only when he taps Share, cleared by Delete All. Nothing leaves the device by itself.
2. **Logs from his devices to his Mac**: `tools/device_logs` (Python) on the Mac uses pymobiledevice3 (already used by
   resideload.sh to install) to pull Amika's crash reports (the Watch's come through the iPhone) and follow her log
   lines live, filtered to her bundle ids, into a folder on the Mac. Tested here with a fake pymobiledevice3.
3. **What no screen uses**: run Outskirts (the maintained Periphery fork; check that it exists and its licence before
   use) once on a macOS runner over the apps, and write docs/UNWIRED.md: the AmikaCore API and app code nothing
   reaches, each with the screen or feature it was meant for (from the notes and docs). Don't delete code: the list is
   for the lead.

## How it is checked (the judge)

- AmikaCore tests for the diagnostic store (decode real MetricKit JSON payload shapes from Apple's docs, made-up
  values; Delete All clears; nothing sent); a UI test that opens the Debug screen and finds the diagnostics row.
- tools/device_logs pytest with a fake pymobiledevice3: filters to her bundle ids, names files by date, never uploads.
- The Outskirts run's id and its raw count, and UNWIRED.md's count of items checked by hand against the code.
- `check_all.sh` green; the guards still pass (no remote package or analytics).

## Files you own

A new AmikaCore diagnostics file and its tests, the Debug screen rows for it (AmikaPhone SettingsWiringViews.swift
DebugScreen; the Watch's debug view if any), `tools/device_logs*` and tests, a new workflow for the Outskirts run
(dispatch it at most twice), docs/UNWIRED.md, the device-logs part of docs/INSTALL.md.

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
