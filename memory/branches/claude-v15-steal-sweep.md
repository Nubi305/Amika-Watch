---
title: Notes from branch claude/v15-steal-sweep
type: branch-notes
branch: claude/v15-steal-sweep
---
# Notes from branch `claude/v15-steal-sweep`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-apple-apis-19900 Foundation Models watchOS availability as listed by Apple and the MCP Swift SDK
Apple's Foundation Models documentation page (read with curl) lists watchOS 27.0 alongside iOS 26.0 and macOS 26.0. The MCP Swift SDK README says its Foundation Models integration needs macOS 26, iOS 26, visionOS 26 or watchOS 27 at run time. Not checked against an SDK build, so watchOS use of the on-device model is unverified.

<!-- librarian {"since":"2026-12-21","evidence":["1ce968a8:L149 tool","1ce968a8:L174 tool"],"by":["claude-code"]} -->

## F-tools-19900 Research network from the cloud session: which hosts answer
From the cloud session, curl returned 200 for api.github.com (repository search and the rate-limit endpoint), raw.githubusercontent.com (READMEs, LICENSE files), huggingface.co/api and developer.apple.com documentation. It returned 403 (CONNECT tunnel failed or the agent proxy refused) for github.com pages, arxiv.org, agentskills.io, modelcontextprotocol.io, docs.rive.app, news.ycombinator.com and html.duckduckgo.com, so papers, blog write-ups and general web search are not readable here. Use the API and raw hosts for research.

<!-- librarian {"since":"2026-12-21","evidence":["1ce968a8:L49 agent","1ce968a8:L78 agent","1ce968a8:L80 tool"],"by":["claude-code"]} -->
