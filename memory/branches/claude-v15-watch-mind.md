---
title: Notes from branch claude/v15-watch-mind
type: branch-notes
branch: claude/v15-watch-mind
---
# Notes from branch `claude/v15-watch-mind`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-25900 watch-mind design waits for two research reports before any verdict
Decision: the watch-mind research (branch claude/v15-watch-mind) writes its design and verdict only after two background agents report: a8199a065465fc88d (Apple Foundation Models on watchOS pages) and abb93cf429dcff131 (free models that fit a Watch).
Why: the steal-sweep row 12 claim that Foundation Models lists watchOS 27.0 was not yet verified; the search snippets disagreed on OS versions, so the agent chose to check Apple's pages first.

<!-- librarian {"since":"2026-12-21","evidence":["715b826a:L52 agent","715b826a:L53 agent","715b826a:L54 agent","715b826a:L66 agent","715b826a:L67 agent","715b826a:L122 agent"],"by":["claude-code"]} -->

## F-watch-25900 Foundation Models on watchOS 27 is unverified; search snippets only
Steal-sweep row 12 says Apple's Foundation Models lists watchOS 27.0. The two WebSearch passes (Dec 2026) returned snippets saying Foundation Models supports iOS, macOS, visionOS and watchOS, and a page noting `.appleIntelligenceNotEnabled` in OS 26. The search summary said to check the live pages. One result, huggingface/AnyLanguageModel issue #248, has the title 'AnyLanguageModel does not build for watchOS with Xcode 27'. Not opened or measured. A third-party table lists 'web: 27.3 beta' for SystemLanguageModel and could not be verified. A blog's list of supported Watches (Series 9+, Ultra 2+, SE 3) was not confirmed by Apple. A web-fetch agent was sent to read Apple's pages; no result yet.

<!-- librarian {"since":"2026-12-21","evidence":["715b826a:L60 tool","715b826a:L61 tool","715b826a:L66 agent","715b826a:L122 agent"],"by":["claude-code"]} -->

## F-watch-25901 watchOS 27 has no on-device Apple model: Foundation Models on the Watch is Private Cloud Compute only
Read on Apple's pages 2026-12-21 (watch-mind research, `docs/research/WATCH_MIND.md`):
- `SystemLanguageModel` lists iOS, iPadOS, Mac Catalyst, macOS, visionOS 26.0+, no watchOS. WWDC26 session 8014: "you're not going to have models running on the device"; the Watch "uses PCC over the network", not the iPhone's model.
- `PrivateCloudComputeLanguageModel` is watchOS 27.0+: 32K context, needs a network, the managed entitlement `com.apple.developer.private-cloud-compute` (a prompt without it is a fatal error), free to developers in the Small Business Program under 2M downloads, a per-person daily quota with no published number, paid expansion announced. It is a cloud model: the person's words leave the Watch.
- Apple's sources disagree on whether the paired iPhone must have Apple Intelligence on (the Detecting page says yes; 8014 says no iPhone connection is needed). Not resolved.
- watchOS apps: 75 MB uncompressed cap, no On-Demand Resources, no Background Assets. The crisis screen file (77,266,688 bytes) cannot ship in the Watch app; it would have to come from the iPhone by `transferFile`.
- llama.cpp's official build, MLX Swift, ExecuTorch, LiteRT and Apple's `coreai-models` do not target watchOS. Core ML and the Core AI framework do.
- MCP Swift SDK: `.watchOS("11.0")`; its Foundation Models integration needs watchOS 27 at run time (so only in front of the cloud model there).
Not measured: anything on a real Watch (memory limit, the crisis screen's memory and speed). Hobbyist reports of 135M-350M GGUF models at about 15 tokens/s on a Watch were not opened (unverified).
Design verdict: no generative Watch brain now; first step is measuring whether the full crisis screen runs on a Watch.
Why: steal-sweep row 12 read "Foundation Models lists watchOS 27.0" as an on-device model on the Watch; it is not.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-tools-25900 Research sandbox: which hosts answer for Apple and Watch sources
Read in the watch-mind research (2026-12-21): developer.apple.com documentation JSON, Apple help pages, WWDC transcripts and raw.githubusercontent.com are readable. Apple Developer Forums threads return HTTP 429 or a bot check. apple.com, support.apple.com, macrumors.com, note.com, betterstack.com, smartwatchlife.jp and apple.github.io are blocked, so anything taken from them is unverified (known only from search summaries). Related: F-tools-2000 (Apple support pages cannot be fetched).

<!-- librarian {"since":"2026-12-21","evidence":["715b826a:L137 subagent","715b826a:L168 subagent"],"by":["claude-code"]} -->
