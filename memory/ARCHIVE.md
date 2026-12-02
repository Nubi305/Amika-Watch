---
title: Archive
type: archive
---
# Archive

Superseded decisions and retired entries, kept for reference.

## D-002 Look vision route waits for the user's approval
OpenAmika has no describe-one-photo call. Options: V1 mimic its browser camera client (/ws/camera + poll vision /api/latest), V2 a separate Ollama vision model called by the Bridge. Look stays mocked until the user picks. docs/DECISIONS.md D-06.
Why: spec section 9 M0 says a fallback for a missing OpenAmika endpoint needs the user's approval.

**Superseded 2026-12-02:** replaced by D-004

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["person","agent"]} -->

## D-006 Amika art: code-drawn vector Amika with all pet states for now
User's answer 2026-12-02: drawn vector Amika (idle, listening, thinking, talking, working, waiting for you, happy, sad, sleeping), replaceable by real PNGs later. No image generation (Higgsfield not authorized). If image generation is used later: make ONE image, show it, wait for the user's verdict.
Why: the user picked the recommended option.

**Superseded 2026-12-02:** replaced by D-008

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-003 Swift: logic in AmikaCore tested here; app code pushed to branch, main waits for Mac xcodebuild
User's answer 2026-12-02. Swift 6.2.4 (signature verified) is installed in /opt/swift in the cloud container; AmikaCore (pure Foundation logic) is built and tested here with swift test before each push. App-target code (SwiftUI, WatchConnectivity, HealthKit, AVFoundation, WidgetKit) cannot compile on Linux: it is kept thin and pushed to the work branch marked 'not compiled yet'; main is not fast-forwarded past it until the user runs xcodebuild test on their Mac and says it passed.
Why: the user chose this over attaching their Mac or keeping code unpushed; it keeps R-003 for everything that can be tested here.

**Superseded 2026-12-02:** replaced by D-010

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-021 ipa.yml gate: branch pushes build only when ipa.yml/check_ipa.py change
A push paths filter would also filter main, so a Linux gate job decides: main and workflow_dispatch always build; a claude/** push builds only when it changes .github/workflows/ipa.yml or .github/scripts/check_ipa.py (workflow_dispatch works only for workflows on the default branch).

**Superseded 2026-12-02:** replaced by D-022

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-023 Our Story grounding v2: one fact per clause, quotes only verbatim, closed free-word list
bridge/journal.py grounded(): the sentence is NFKC + casefolded (the stored text is the checked text); tokens are Unicode letters. Each clause (split at and/but/or/punctuation) must come from ONE cited fact: every non-free word in that fact (same word or regular singular/plural only, no verb forms), every number with the same thing after it; no/none count as 0. FREE_WORDS is closed-class: articles, and/or/but/also/too, to/of/in/at/with/on, this/that/these/those/it/its, you-forms, today; be-forms except in a sentence that quotes the user; she/her only when the fact names Amika. A You said / Idea fact can only be quoted whole, in quotation marks, right after 'you said|mentioned|told amika' / 'idea', followed by the end or a clause starting with 'you'. Rejected: keeping reporting/action verbs free (lets 'You went to Paris' through); stemming (cars/caring). Honest limit, tested: one count fact's words in another order ('Amika asked you to look 1 time'). Many true sentences are dropped; the plain list is the floor. How often a real Ollama model's page falls back: not measured. This replaces the grounding part of the story branch's D-020, whose id the lead's Tailscale decision now holds.

**Superseded 2026-12-02:** docs/reviews/v15-story-r3.md B1: v2 (D-023) treated a clause as a bag of one fact's words, so reordered and chained clau; replaced by D-024

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
