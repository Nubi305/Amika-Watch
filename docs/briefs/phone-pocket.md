# Task: phone-pocket (branch claude/v15-phone-pocket)

The goal (docs/PHONE_FIRST.md): he talks to her on the Watch while his iPhone is locked in a pocket and the app is
not in front, with no Mac.

What is known (F-phone-01):
- A Watch `sendMessage` wakes the iOS app in the background, for an undocumented window. `beginBackgroundTask` gives
  "up to 30 seconds, not guaranteed".
- iPhone apps get no GPU in the background.
- iOS 27: the Neural Engine in the background needs `com.apple.developer.background-tasks.continued-processing.inference`.
- A suspended app over 150-200 MB is a prime jetsam target, so her 2.5 GB model must expect to be reloaded.
- Foundation Models works in the background but is rate-limited.
- Today the iPhone's WatchConnectivity delegate has no background handling (`PhoneServices.swift:179-197`). Info.plist
  has `UIBackgroundModes` audio and fetch.

## What to build

1. **The wake.**
   - A Watch Talk that arrives while the app is in the background, or relaunched, holds a background task from its
     first chunk to its last reply chunk. It ends the task in time, never leaving one open.
   - The chunks and the reply flow work with the phone locked (files readable after first unlock).
2. **The engine by state, in an AmikaCore policy tested on Linux.** Inputs: foreground or background, thermal state,
   available memory (`os_proc_available_memory`), entitlements present, model loaded, battery.
   - Foreground: GPU.
   - Background: CPU (the same model, reloaded from the memory-mapped file and the saved prefix).
   - The Neural Engine only if the entitlement is present and a backend exists.
   - Foundation Models "lite", labelled, last.
   - Threads drop at `.serious`.
   - phone-mind builds the engines: drive them through its `Mind` protocol, with a fake until it lands.
3. **The reload path:** after eviction, the first Watch turn loads the model and the prefix as fast as the phone
   allows, and the Watch shows she is thinking meanwhile (the existing status message).
4. **Entitlements, checked for real:**
   - which of `increased-memory-limit` and the background-inference entitlement a free Apple Developer account
     (personal team) can sign, and which need the paid program;
   - Apple's docs plus a signing attempt in CI if possible.
   - The user's account choice is pending: report, don't decide it.
5. **The Lab's "pocket day"** (Settings > Debug > Lab, docs/LAB.md). On his phone it measures, per Talk:
   - first sound from his last word, phone locked or not, which engine, and whether the app was relaunched;
   - wake success, tokens/s, thermal state, battery level over the day, and peak memory footprint.
   - It exports a JSON of numbers only: never his words, her replies or anything personal.
   - It gives the B7-B10 numbers (docs/PHONE_FIRST.md).

## How it is checked (the judge)

- AmikaCore tests: the policy in every case, and the background task always ended (a fake clock).
- A simulator UI test: a Talk delivered while the app is in the background gets its reply. Use the existing
  WatchConnectivity test seams. The simulator's WatchConnectivity pairing is flaky in CI (wc-pair):
  - use the app's seams, not a real pairing;
  - if you can't, say "not measured".
- The Lab screen: a UI test that it shows and exports the JSON without any text of his.
- `check_all.sh`, `check_guards.py`, `swiftc -parse` on app files you touch.
- **Not measured** until his phone runs the Lab: B7 locked, B8, B9, B10 peak.

## Files you own

- New AmikaCore `Pocket*.swift` with tests.
- New AmikaPhone `Services/PhonePocket*.swift`.
- New Lab views.
- Info.plist `UIBackgroundModes` and the entitlements file (ask before adding a mode).
- docs/LAB.md's pocket section.

In `PhoneServices.swift` and `PhoneModel.swift` add calls only. phone-amika works on iPhone screens: ask the lead
before touching any other view.
