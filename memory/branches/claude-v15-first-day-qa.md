---
title: Notes from branch claude/v15-first-day-qa
type: branch-notes
branch: claude/v15-first-day-qa
---
# Notes from branch `claude/v15-first-day-qa`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-82500 First-day QA walks launch without -AmikaUITest where they can
Decision: the first-day QA walks in AmikaPhoneUITests/FirstDayUITests.swift launch the app without `-AmikaUITest` where possible, so a new person's first run is what gets tested.
Why: the brief says to find every failure a real person meets on day one (docs/briefs/first-day-qa.md). `-AmikaUITest` answers the permission prompts and keeps the Bridge off, so it would hide what a real first run shows.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L31 agent","baf4e155:L84 tool","baf4e155:L312 agent"],"by":["claude-code"]} -->

## F-install-82500 Her mind's pinned Hugging Face URL redirects to a CDN; its size matches the manifest
The pinned URL https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf returns HTTP 302 with a location on us.aws.cdn.hf.co and `x-linked-size: 2489757856`, which matches the `size` in PhoneModels/phone_models.json for the mind entry (checked by curl -sI, 2026-12-20).

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L153 tool","baf4e155:L147 tool"],"by":["claude-code"]} -->

## F-tests-82500 Launch arguments for a fresh install and the test Bridge
`-AmikaUITest` answers the permission prompts without the system alerts and keeps the Bridge test off the network. `-AmikaUITestBridgeOK` makes the Bridge answer. `-AmikaResetOnboarding` is the fresh install: first-run is off in the simulator without it. Source: the header of AmikaPhoneUITests/OnboardingUITests.swift.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L84 tool"],"by":["claude-code"]} -->

## F-setup-82500 First-day QA probe 1 on the simulator with no Apple Intelligence and no mind file: Lite fallback text reaches the user
Compile 50577062735 (claude/v15-first-day-qa): setup walks to Home with no Mac (test01 passed). On the simulator (no Apple Intelligence, no mind file): setup's 'Say hi' shows 'Lite: I can't answer just now. Try me again in a moment.' because OnboardingScreens.swift:113 takes the fallback line as a reply, so the better line at :123 never shows. Chat's 'hi' gets the same line (PhoneModel.swift liteUnavailable ~1160, TalkFlow.swift:14). A typed crisis line gets that error line in front of the crisis card (card and numbers do show). Reminder and timer asks work with no Mac.

<!-- librarian {"since":"2026-12-20","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->
