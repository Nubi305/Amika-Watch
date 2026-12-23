# Third-party code added by the crash shield

The full list of what the apps ship, with every licence, is `THIRD_PARTY_NOTICES.md` at the repository's root: it is
the copy bundled in the iPhone app (Settings > About > Licenses), and `.github/scripts/notices_coverage.py` checks it
names every package. This page records the crash shield's one addition, as decision D-27808 asked.

## KSCrash 2.6.1 (MIT)

- What: https://github.com/kstenerud/KSCrash, pinned with `exactVersion: 2.6.1` in `project.yml` (tag 2.6.1, commit
  c3882b4db5e810a8ed4148b79cab29a173d4c5c5). Linked into the iPhone app and the Watch app, product `Recording` only.
- Why: what MetricKit and the shield's own guard do not give: out-of-memory, thermal and CPU kills worked out at the
  next launch, and the crashed thread's stack with the symbols found on the device (`Shared/NativeCrashCatcher.swift`,
  `AmikaCore/Sources/AmikaCore/NativeCrash.swift`).
- Local-only: no network reporting and no upload. KSCrash's Sinks, Installations and Filters (its senders) are not
  linked; `check_guards.py` fails the build if one is linked or imported. No other crash or analytics SDK is allowed
  (no Sentry, Bugsnag or Firebase; the same guard). A report reaches Settings > About > Crashes and Hangs and leaves
  the device only through the share sheet, by the person's tap.
- The freeze probe (`AmikaPhone/Services/PhoneFreezeProbe.swift`, iPhone) uses its backtrace call
  (`KSCrashRecordingCore`, part of the same product) to say what the main thread was doing when it stopped.
- Not used: its watchdog monitor (in 2.6.1 it suspends every thread and then allocates, which can deadlock the app), memory introspection (it would copy
  strings near the crash) and its console log.
- Files: `Application Support/CrashShield/Native`, out of backups. Its reports are deleted once read at the next
  launch, and by Delete All; older runs' records go too (`cleanupOrphanedRunSidecars`), the current run's stays.
- Watch: KSCrash 2.6.1 has no Mach or signal monitor on watchOS, so there it records exceptions and kills only.
- Size: the `.ipa` stays under 200 MB (`check_ipa.py`); KSCrash's share of it is not measured yet.

```
MIT License

Copyright (c) 2012 Karl Stenerud

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Ideas taken, no code

- **woora** (https://github.com/zaffre001/woora, MIT): a head in one drawing treated as a rounded volume, so it turns
  without a drawing for each angle. Her head turn (`AmikaCore/Sources/AmikaCore/BodyBend.swift`, the face's dome) is
  that idea with our own arithmetic, written from scratch; none of its code, art or files is here.
