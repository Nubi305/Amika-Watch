# Brief: ship-27 (iOS 27 SDK builds, an App Store pre-check, a clean pipeline)

Branch `claude/v15-ship-27`, from the lead. Opus builds; a reviewer reads before the merge (R-013).

## Why

The person's research, 2026-12-16: from April 2027, App Store Connect uploads must be built with the iOS 27 /
watchOS 27 SDKs (Xcode 27, Apple silicon only). Our workflows pick `Xcode_26*` (compile.yml, testflight.yml, ipa.yml)
on GitHub's hosted Macs (R-018). The person's iPhone runs iOS 27.2.1, so the iOS 27 SDK also opens iOS 27 APIs to her.
The research also names an App Store review checker (furkancingoz/app-store-review-skill, MIT): take its ideas, not
its code (R-017).

## What to build

1. **Which Xcodes the runners have.** A small `workflow_dispatch` job (or a step in compile.yml) that prints
   `/Applications/Xcode_*` on macos-15 and macos-26 images, with the SDK versions (`xcodebuild -showsdks`). One run;
   record the result in docs/BUILD.md (or the nearest build doc).
2. **An Xcode 27 leg.** compile.yml gets an `xcode` input (default: today's pick). A second leg with the newest
   Xcode 27 runs, non-blocking at first. Fix what the iOS 27 / watchOS 27 SDKs break (deprecations become errors
   under strict settings, Swift 6.x language-mode changes). Every fix must still build on Xcode 26. Report the
   warning count on each.
3. **Switch the shipping builds.** Once the Xcode 27 leg is green twice, testflight.yml and ipa.yml use Xcode 27, with
   Xcode 26 as a written fallback. The lead dispatches; you don't push to the lead.
4. **Store pre-check (`tools/store_check.py`).** Python, standard library, read-only. Input: a built `.app` or `.ipa`
   (and the repo). Checks:
   - every target bundle has a PrivacyInfo.xcprivacy, and its required-reason API entries cover what the code calls
     (UserDefaults, file timestamps, disk space, system boot time, active keyboards);
   - every permission API the code uses has its usage-description string, and no string is left that nothing uses;
   - every entitlement is used;
   - no repo-only files ship in a bundle (CLAUDE.md, AGENTS.md, memory/, docs/, .env, *.md notes, test fixtures,
     private art);
   - export compliance (ITSAppUsesNonExemptEncryption) is set;
   - bundle ids, versions and the App Group agree across the app, the Watch app, widgets and the complication;
   - no third-party analytics or crash SDK (D-188).
   Run it in ipa.yml and testflight.yml after the build, failing on an error. Tests on made-up bundles.

## Bars

- No change to app behaviour. The Xcode 26 build stays green on every commit.
- store_check runs on the last IPA the lead built (ask the lead for a run id) with 0 errors, or a list of real fixes.
- Gate exits 0; [skip ci] on pushes that don't request a Compile; subject "ship-27: gate exit N".

## Not in scope

Signing changes (the person's App Group step is pending), paid services (Xcode Cloud, fastlane match), local Mac
tooling.
