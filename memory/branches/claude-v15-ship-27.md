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

## F-build-3101 ship-27 round 1 pushed at d496f38: Xcode legs, store_check wiring, Xcode inventory
Commit d496f38 adds the Xcode legs and the Xcode inventory to compile.yml, runs tools/store_check.py in ipa.yml and testflight.yml, and adds docs/BUILD.md and docs/reports/ship-27.md. The Xcode 27 leg and the shipping-build switch stay blocked until a hosted image carries Xcode 27 (F-build-3100). Next: re-measure the inventory until Xcode 27 appears, then set compile.yml next and DEFAULT_NEXT to 27.

<!-- librarian {"since":"2026-12-17","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-3101 compile.yml's second Xcode leg defaults to none until a hosted image has Xcode 27
Decision: compile.yml's `next` input defaults to none; the Xcode 27 leg runs only when someone names it (for example next 27) and only after a hosted image carries Xcode 27 (F-build-3100).
Why: run 50010422080's Xcode 27 leg was cancelled unstarted after a 15-minute queue on macos-26, and the run concluded failure although the Xcode 26 deciding leg passed (the cancelled leg's result: "apple (Xcode 27, not deciding) completed cancelled").
Rejected: keeping next at 27 with continue-on-error, which still failed the run.

<!-- librarian {"since":"2026-12-17","evidence":["5b18ff6e:L605 tool","5b18ff6e:L610 agent","5b18ff6e:L637 agent"],"by":["claude-code"]} -->

## F-ci-3100 A continue-on-error leg that is cancelled unstarted still fails the whole Compile run
Compile run 50010422080 (dispatched on 4ed1598 with xcode 26 and next 27): the Xcode 27 leg, on macos-26, waited 15 minutes for a runner (created 08:28:47Z, completed 08:43:49Z) and was cancelled before its toolchain step. The Xcode 26 leg passed every step, yet the run concluded failure. A leg with continue-on-error does not save the run from a cancelled job.

<!-- librarian {"since":"2026-12-17","evidence":["5b18ff6e:L605 tool","5b18ff6e:L610 agent","5b18ff6e:L621 tool"],"by":["claude-code"]} -->

## F-tools-3100 Artifact zips cannot be downloaded in this sandbox; store_check runs through compile.yml's store_check_run
Downloading an IPA artifact with gh api .../artifacts/<id>/zip fails: Get "https://productionresultssa3.blob.core.windows.net/...": Forbidden (agent proxy: no rule or network setting allows this host). The proxy refuses the blob host (HTTP 403). What works: compile.yml with inputs store_check_run=<IPA run id> runs tools/store_check.py on the runner, which downloads the artifact there (run 50010333749 succeeded this way).

<!-- librarian {"since":"2026-12-17","evidence":["5b18ff6e:L229 tool","5b18ff6e:L474 tool","5b18ff6e:L563 tool"],"by":["claude-code"]} -->

## D-3102 iPhone app keeps HealthKit for hands-more; store_check warns on it, naming PhoneHealth.swift, until that merges
tools/store_check_known.txt lines may end '| pending <repo path>': while the file is not in the repo the finding prints as WARNING naming it (fails nothing); once it is, the finding is an ERROR again, so the first IPA after the hands-more merge must pass store_check clean. The three iPhone HealthKit lines carry 'pending AmikaPhone/Services/PhoneHealth.swift'. Rejected: dropping HealthKit from the iPhone app (F-store-3100's suggested fix).
Why: The lead, 2026-12-17: claude/v15-hands-more adds Health summaries that read HealthKit on the iPhone, so the entitlement

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
