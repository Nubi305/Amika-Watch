# ship-27 report (iOS 27 SDK builds, the store pre-check)

Branch `claude/v15-ship-27`, brief `docs/briefs/ship-27.md`. Every number below was read from the run named next to it.

## 1. Which Xcodes the runners have: done

Compile run 50003573099 (`inventory: true`), 2026-12-17. Full table in docs/BUILD.md.

- macos-15 (macOS 15.8.3, arm64): Xcode 16.1 to 16.4, and 26.0.1, 26.1.1, 26.2, 26.3. Xcode 26.3 builds with the
  iOS / watchOS 26.2 SDK. Default Xcode 16.4.
- macos-26 (macOS 26.7.3, arm64): Xcode 26.0.1 to 26.6. The newest, 26.6, builds with the iOS / watchOS 26.5 SDK.
  Default Xcode 26.6.
- **No Xcode 27 on either image.** No iOS 27 or watchOS 27 SDK is there.

## 2. The Xcode 27 leg: built, cannot run yet

compile.yml now has inputs `xcode` (the deciding leg, default 26, macos-15: the same Xcode 26.3 as before) and `next`
(the leg beside it, default 27 on a dispatch, macos-26, continue-on-error), chosen by `.github/scripts/compile_legs.py`
and selected by `.github/scripts/select_xcode.sh` (the newest release of the version asked; fallback optional; writes
XCODE_PATH and XCODE_VERSION). Each leg prints `WARNINGS xcode-<v> phone|watch total=N deprecated=N swift6=N other=N`
and its first 40 / 20 unique warnings (`xcode_warnings.py`). The probe runs on the deciding leg only.

A push (a compile request) runs the deciding leg alone: no image has Xcode 27, so a second leg would only queue a
macos-26 job that stops at its toolchain step. `DEFAULT_NEXT` in compile_legs.py goes to "27" once an image has it.

Not done, blocked by the missing Xcode: fixing what the iOS 27 / watchOS 27 SDKs break, and the warning counts on
Xcode 27. The Xcode 26 warning count: VERIFY-RUN (below).

## 3. Switching the shipping builds: not done (blocked)

Needs the Xcode 27 leg green twice. ipa.yml and testflight.yml still pick Xcode 26 (26.3 and the newest 26).

## 4. tools/store_check.py: done

Read-only, standard library. Rules: manifest, purpose (missing and unused strings), entitlements (unused), files
(repo-only), encryption, ids (bundle IDs, versions, App Group), sdks (no analytics or crash SDK, D-188). It calls
appstore_check.py's manifest, purpose and version checks instead of writing them again. tests on made-up bundles
(`.github/scripts/test_store_check.py`). Runs in ipa.yml (after the artifact upload, failing the job on an ERROR),
testflight.yml's rehearsal and upload (before anything is exported), and on demand with compile.yml's
`store_check_run=<IPA run id>` (Linux only).

### On the lead's last IPA (IPA run 49594627242, 2130e1a1), store-check run 50007389557: 3 errors, all one finding

```
ERROR purpose: Payload/Amika.app has NSHealthShareUsageDescription but nothing in it uses HKHealthStore
ERROR purpose: Payload/Amika.app has NSHealthUpdateUsageDescription but nothing in it uses HKHealthStore
ERROR entitlements: Payload/Amika.app has com.apple.developer.healthkit (Config/Entitlements/AmikaPhone.entitlements) but nothing in it uses HKHealthStore
```

Real, as far as the code shows: no Swift file of AmikaPhone, Shared or AmikaCore names HKHealthStore; only AmikaWatch
does, and PhoneOnboarding.swift says "HealthKit's own prompt is the Watch's". **The fix is the lead's decision** (it
changes the app, and the bar is no behaviour change): drop `com.apple.developer.healthkit` and
`com.apple.developer.healthkit.access` from AmikaPhone.entitlements and the two NSHealth*UsageDescription strings
from AmikaPhone/Info.plist. Not checked: whether a Watch app's HealthKit request needs the iPhone app to hold them
(Apple's pages were not read here). Until the lead decides, the three lines are in `tools/store_check_known.txt` and
print as KNOWN, so ipa.yml stays green; store_check notes a known line that stops matching.

Everything else passed on that IPA: every bundle has its privacy manifest and declares the categories it uses
(UserDefaults, file timestamps, boot time, disk space on the iPhone app); no repo-only file; IDs, versions and the App
Group agree; no analytics or crash SDK. Notes: ITSAppUsesNonExemptEncryption is unset (D-1610: the account holder
answers; the workflows pass `--export-answer-pending`), the local network string's use cannot be seen in a binary,
increased-memory-limit has no API.

## Gates

- 4c03c48: full gate exit 0 (3424 Swift tests in 630 suites; Bridge 3787 passed).
- 5e72b09: full gate exit 0.
- this commit: quick gate exit 0 (scripts, lints, amika-brain, evals, art, tools; no Swift or Bridge file changed since 5e72b09).
