---
title: Notes from branch claude/v15-ship-27
type: branch-notes
branch: claude/v15-ship-27
---
# Notes from branch `claude/v15-ship-27`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-3100 No Xcode 27 on GitHub's hosted macos-15 or macos-26 images (2026-12-17)
Compile run 50003573099 (inventory): macos-15 (macOS 15.8.3) has Xcode 16.1-16.4 and 26.0.1-26.3 (26.3 builds with the iOS/watchOS 26.2 SDK); macos-26 (macOS 26.7.3) has Xcode 26.0.1-26.6 (26.6: iOS/watchOS 26.5 SDK, the image default). No Xcode 27 and no iOS 27 / watchOS 27 SDK on either. Xcode_X.Y.0.app entries are symlinks. ship-27's Xcode 27 leg and the shipping-build switch are blocked until an image carries it; docs/BUILD.md has the table and how to measure again.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-store-3100 store_check on IPA run 49594627242: iPhone app holds HealthKit entitlement and strings, never uses HealthKit
tools/store_check.py (ship-27) on the lead's IPA run 49594627242 (store-check runs 50007389557, 50010333749): 3 errors, one finding: Payload/Amika.app has com.apple.developer.healthkit and NSHealthShare/NSHealthUpdateUsageDescription, and its binary imports no HKHealthStore (no AmikaPhone, Shared or AmikaCore Swift file names it; only AmikaWatch does). Everything else passed (manifests, files, ids, App Group, no analytics SDK). Not checked: whether the Watch's HealthKit request needs them on the iPhone app. Held as KNOWN in tools/store_check_known.txt until the lead decides.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3100 store_check: reviewed findings go in tools/store_check_known.txt; export answer stays a note (D-1610)
ipa.yml, testflight.yml and compile.yml's store_check_run pass --known tools/store_check_known.txt and --export-answer-pending. A known line (rule | text | why) prints KNOWN and fails nothing; one that no longer matches is a NOTE. Rejected: making store_check report-only (continue-on-error), which would hide a new error.
Why: Wiring store_check into ipa.yml with the HealthKit finding as an ERROR would fail every free IPA build, the person's ins

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
