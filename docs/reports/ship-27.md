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
(a newer Xcode beside it on macos-26, continue-on-error), chosen by `.github/scripts/compile_legs.py` and selected by
`.github/scripts/select_xcode.sh` (the newest release of the version asked, optional fallback; writes XCODE_PATH and
XCODE_VERSION). Each leg prints `WARNINGS xcode-<v> phone|watch total=N deprecated=N swift6=N other=N` and its first
unique warnings (`xcode_warnings.py`). The probe runs on the deciding leg only.

Compile run 50010422080 (4ed1598, dispatched with xcode=26, next=27):
- apple (Xcode 26): every step green, Xcode 26.3 with the iphoneos26.2 / watchos26.2 SDKs; core-mac green.
- apple (Xcode 27): queued 15:02 for a macos-26 runner, cancelled by GitHub unstarted. A cancelled job fails the run
  whatever continue-on-error says, so the run reads `failure` with the Xcode 26 leg passing. Hence `next` now defaults
  to none (push and dispatch); set it and compile_legs.py's DEFAULT_NEXT to "27" once an image carries Xcode 27.
- Warnings on Xcode 26.3, unique: phone 3,280 (2 deprecations, 3,277 Swift 6 concurrency, 1 other); Watch 880
  (1 deprecation, 879 concurrency). The deprecations: `cblas_sgemm`, CrisisScreenModel.swift:452.

Not done, blocked by the missing Xcode: what the iOS 27 / watchOS 27 SDKs break, and the Xcode 27 warning count.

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

Real, as far as the code on this branch shows: no Swift file of AmikaPhone, Shared or AmikaCore names
HKHealthStore; only AmikaWatch does. **The lead's decision, 2026-12-17: keep them.** claude/v15-hands-more (under
review) adds Health summaries that read HealthKit on the iPhone (AmikaPhone/Services/PhoneHealth.swift, which names
HKHealthStore on that branch). So the three lines in `tools/store_check_known.txt` carry `pending
AmikaPhone/Services/PhoneHealth.swift`: while that file is not in the repo they print as WARNING, naming it, and fail
nothing; once it is merged, the same findings are ERRORs again, so the first IPA built after the merge must pass
clean (and the three lines then match nothing and store_check notes them for removal).

hands-more's share extension (AmikaShare, read on origin/claude/v15-hands-more 050f522): its own PrivacyInfo.xcprivacy,
AmikaAppGroup and application-groups `group.$(AMIKA_BUNDLE_PREFIX).amikawatch`, bundle ID
`$(AMIKA_BUNDLE_PREFIX).amikawatch.share` (nests under the iPhone app's). Whether its binary uses the App Group: not
checkable until it is built.

Everything else passed on that IPA: every bundle has its privacy manifest and declares the categories it uses
(UserDefaults, file timestamps, boot time, disk space on the iPhone app); no repo-only file; IDs, versions and the App
Group agree; no analytics or crash SDK. Notes: ITSAppUsesNonExemptEncryption is unset (D-1610: the account holder
answers; the workflows pass `--export-answer-pending`), the local network string's use cannot be seen in a binary,
increased-memory-limit has no API.

## Gates

- 4c03c48: full gate exit 0 (3424 Swift tests in 630 suites; Bridge 3787 passed).
- 5e72b09: full gate exit 0.
- 4ed1598: quick gate exit 0 (scripts, lints, amika-brain, evals, art, tools; no Swift or Bridge file changed since 5e72b09).
- d496f38 (next defaults to none, this report): quick gate exit 0.
- the commit after (pending warnings for HealthKit): see its subject.

## For the lead

1. HealthKit kept (your decision). After hands-more merges, the next IPA's store pre-check must be 0 errors and 0
   warnings; then remove the three HealthKit lines from tools/store_check_known.txt (store_check notes them as
   stale). Dispatch `store_check_run=<that IPA run>` on this branch, or read ipa.yml's step.
2. Nothing to dispatch for ship-27 now: ipa.yml and testflight.yml gain the store pre-check step and will run it on
   the next IPA you dispatch; it passed on run 49594627242's .ipa (0 errors; the 3 HealthKit findings now print as warnings).
3. Xcode 27: re-measure with `inputs[inventory]=true` from time to time; items 2 (fixes) and 3 (switch) wait on it.
