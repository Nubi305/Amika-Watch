# CI's Xcodes and the App Store pre-check (ship-27)

Apple builds run on GitHub's hosted Macs (R-018). This page records which Xcodes those Macs carry, which one each
workflow builds with, and the store pre-check every shipping build runs. Building on your own Mac:
[BUILD_ON_MAC.md](BUILD_ON_MAC.md).

## Why

From April 2027, App Store Connect takes only uploads built with the iOS 27 / watchOS 27 SDKs (Xcode 27, which runs on
Apple silicon only): the person's research, 2026-12-16, in the ship-27 brief. Not checked against Apple's page by this
worker. Until a hosted Mac carries Xcode 27, every build here is made with Xcode 26.

## Which Xcodes the runners have

Measured by Compile run 50003573099 (`inventory: true`), 2026-12-17. Each line is `xcodebuild -version` and the device
SDKs of `xcodebuild -showsdks` (simulator, tvOS, visionOS, macOS and DriverKit SDKs left out). `Xcode_X.Y.0.app` and
`Xcode_X.Y.app` are symlinks to the same Xcode.

| Image | macOS | Default Xcode | Xcode 26 builds (iOS / watchOS SDK) | Xcode 27 |
|---|---|---|---|---|
| macos-15 | 15.8.3, arm64 | 16.4 | 26.0.1 (26.0), 26.1.1 (26.1), 26.2 (26.2), 26.3 (26.2) | none |
| macos-26 | 26.7.3, arm64 | 26.6 | 26.0.1 (26.0), 26.1.1 (26.1), 26.2 (26.2), 26.3 (26.2), 26.4.1 (26.4), 26.5 (26.5), 26.6 (26.5) | none |

macos-15 also has Xcode 16.1 to 16.4 (iOS 18 SDKs), which nothing here uses (the packages need Swift tools 6.2).

To measure again: `gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/dispatches -f ref=<branch>
-F 'inputs[inventory]=true'`, then read the `INVENTORY` lines of both jobs' logs. It builds nothing.

## Which Xcode each workflow uses

All selection goes through `.github/scripts/select_xcode.sh <version> [fallback]`, or the `ls -d
/Applications/Xcode_26*` line where a workflow still has it (test_macos_jobs_select_xcode26.py checks every macOS job
selects one before swift or xcodebuild). The script takes the newest release Xcode whose version starts with the one
asked (a beta only when no release of that version is there, with a warning), else the fallback with a warning.

| Workflow | Image | Xcode today | Notes |
|---|---|---|---|
| compile.yml, deciding leg | macos-15 | input `xcode`, default 26: 26.3 | the iOS / watchOS 26.2 SDK, as ci.yml |
| compile.yml, second leg | macos-26 | input `next`, default none | runs only when a dispatch names it (`-f 'inputs[next]=27'`); continue-on-error once it starts; with no Xcode 27 on the image it stops at its toolchain step with the list of Xcodes it found |
| ipa.yml | macos-26 | input `xcode`, default 26.3 | the newest an Intel Mac on Sequoia runs (D-61) |
| testflight.yml | macos-26 | input `xcode`, default the newest Xcode 26: 26.6 | |

A compile push and a dispatch with the defaults run the deciding leg only. Measured in Compile run 50010422080 (a
dispatch with `next=27`): the Xcode 27 leg waited 15 minutes for a macos-26 runner and GitHub cancelled it unstarted,
and a cancelled job fails the run whatever `continue-on-error` says, though the Xcode 26 leg passed every step. So no
default names an Xcode no image carries. When an image carries Xcode 27: set `DEFAULT_NEXT` in
`.github/scripts/compile_legs.py` and compile.yml's `next` default to `"27"`.

### Warning counts (Xcode 26.3, Compile run 50010422080)

Each once per file:line:text (`xcode_warnings.py`), the build-for-testing of each app with its test targets:

| Build | Total | Deprecations | Swift 6 concurrency | Other |
|---|---|---|---|---|
| AmikaPhone (+ tests) | 3,280 | 2 | 3,277 | 1 |
| AmikaWatch (+ tests, simulator and device) | 880 | 1 | 879 | 0 |

The deprecations are `cblas_sgemm` in CrisisScreenModel.swift:452 (deprecated since iOS 16.4 / watchOS 9.4). Most
concurrency warnings are UI tests calling main-actor XCUIApplication API from nonisolated code. The Xcode 27 count: not
measured (no Xcode 27).

### Switching the shipping builds to Xcode 27 (not done)

The brief's step: once the Xcode 27 leg is green twice, testflight.yml and ipa.yml archive with Xcode 27, with Xcode
26 written down as the fallback (`select_xcode.sh 27 26`). Blocked: no hosted image has Xcode 27 (above). The lead
dispatches those workflows; nothing here changes them until then.

## The store pre-check (tools/store_check.py)

Read-only, standard library only. Input: an .ipa, or a built .app folder; the repo for the entitlements (an unsigned
build embeds none). `python3 tools/store_check.py Amika-unsigned.ipa [--repo .] [--export-answer-pending] [--known
tools/store_check_known.txt]`. Exit 1 on any `ERROR` line. A finding already reviewed and waiting on a decision is a
line in tools/store_check_known.txt (rule, text, why): it prints as `KNOWN` and fails nothing, and a known line that no
longer matches is a note. A line may end `| pending <repo path>`: the file, on a branch not merged yet, that will use
what the finding calls unused. It prints as `WARNING` naming that file while the file is not in the repo, and as an
`ERROR` again once it is. The first ones: on IPA run 49594627242 the iPhone app holds HealthKit's entitlement and usage
strings and does not use HealthKit yet; the lead keeps them for claude/v15-hands-more's
AmikaPhone/Services/PhoneHealth.swift (docs/reports/ship-27.md). Rules (each also in the script's docstring):

- **manifest**: every app and extension has a PrivacyInfo.xcprivacy, and it declares each required-reason category
  its binary uses (UserDefaults, file timestamps, disk space, system boot time, active keyboards).
- **purpose**: every permission API used has its usage string, and no usage string is left that nothing in that
  bundle uses. A string whose use cannot be seen in a binary (the local network one) is a note.
- **entitlements**: each entitlement is used by its bundle's code; one with no API (the increased memory limit) is a
  note with the reason.
- **files**: no repo-only file ships (agent and project notes, memory/, docs/, .env, keys and profiles, private art,
  sources, scripts, test fixtures, Markdown other than THIRD_PARTY_NOTICES.md and her persona folder).
- **encryption**: ITSAppUsesNonExemptEncryption is set. D-1610 leaves it to the account holder, so the workflows pass
  `--export-answer-pending` and it is a note until they answer.
- **ids**: bundle IDs nest under the iPhone app's, the Watch app names it as companion, all versions match, and every
  bundle's AmikaAppGroup and application-groups entitlement name `group.<iPhone app's ID>`.
- **sdks**: no third-party analytics or crash SDK (D-188).

It runs in ipa.yml (after the archive and the artifact upload, failing the job on an error), in testflight.yml's
rehearsal and upload jobs (before anything is exported or uploaded), and on demand on an IPA run's artifact, on Linux:
`gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/dispatches -f ref=<branch> -f
'inputs[store_check_run]=<IPA run id>'` (the `STORE-CHECK` lines of the store-check job). appstore_check.py and
check_ipa.py keep the upload rules they had; store_check.py calls appstore_check's manifest, purpose and version
checks rather than writing them again.

The idea list is from an App Store review checklist (furkancingoz/app-store-review-skill, MIT): ideas only, no code
(R-017).
