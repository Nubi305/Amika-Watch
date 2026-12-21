---
title: Notes from branch claude/v15-her-messages
type: branch-notes
branch: claude/v15-her-messages
---
# Notes from branch `claude/v15-her-messages`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-46500 her-messages step 1: a send waits for the crisis screen's own verdict
Decision: a reply she sends, or holds for sending, runs only after the crisis screen's own verdict on the incoming message and on her draft. If the screen does not answer in time, nothing is sent and the reply is held.
Why: the agent's design, in its words: "A send never runs before the screen's own verdict, so there is never a late flag to undo. If the screen doesn't answer in time, nothing is sent." This avoids the late-flag undo path that the brief's D-67001/D-67002 (D-27801/D-27802 in the lead's numbering) describes.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L210 agent","a9cf9f7b:L341 tool"],"by":["claude-code"]} -->

## D-46501 her-messages step 1: drafts come from Apple's on-device model for now
Decision: step 1 drafts her replies with Apple's on-device model (SystemLanguageModel), through the drafter in AmikaPhone/Services/LiteAmika.swift. Her own mind replaces it in step 5.
Why: not stated in the transcript beyond the step plan; the agent said her own mind comes first in step 5.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L485 agent","a9cf9f7b:L493 agent"],"by":["claude-code"]} -->

## F-build-46500 A test helper parameter that stores a closure must be @escaping
Tried: a test helper taking `draft: HerMessages.Drafter` (a closure stored by the helper) in AmikaCoreTests/HerMessagesTests.swift. `swift test --filter HerMessagesTests` failed with `error: passing non-escaping parameter 'draft' to function expecting an '@escaping' closure` at HerMessagesTests.swift:52:57. Worked: declare it `draft: @escaping HerMessages.Drafter`; the 30 tests then pass.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L333 tool","a9cf9f7b:L340 agent","a9cf9f7b:L341 tool"],"by":["claude-code"]} -->

## F-guards-46500 check_guards.py bans LanguageModelSession outside the Lite files
`check_guards.py` non_goals check fails on any `LanguageModelSession` outside the Lite files: `[non_goals] AmikaPhone/Services/PhoneHerMessages.swift:113: LanguageModelSession (on-device LLM session outside Lite (spec 18.2))`. Its base run without the change returned 1 as well. Worked: the on-device drafter moved into AmikaPhone/Services/LiteAmika.swift, after which `check_guards: 18 guards, no problems`.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L464 tool","a9cf9f7b:L487 tool"],"by":["claude-code"]} -->

## F-notes-46500 The her-messages brief cites rule and decision numbers that are not in memory/
The brief docs/briefs/her-messages.md and its handoff cite D-67001/D-67002, R-27801 and F-crash-27800. The lead's numbers are D-27801 and D-27802, and AmikaCore/Sources/AmikaCore/LateFlag.swift says so. `node .context-librarian/cli.mjs show D-27801 D-27802 R-27801 F-crash-27800` returned `no entry` for each on claude/v15-her-messages. Flagged to context-librarian as id 2202.

<!-- librarian {"since":"2026-12-21","evidence":["a9cf9f7b:L43 tool","a9cf9f7b:L49 tool","a9cf9f7b:L521 tool"],"by":["claude-code"]} -->
