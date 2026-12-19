---
title: Notes from branch claude/v15-memory-time
type: branch-notes
branch: claude/v15-memory-time
---
# Notes from branch `claude/v15-memory-time`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-4100 Each fact stores the turnid it came from (learnfrom takes turnid; brain.py passes turn.turnid)
Decision: each fact stores the turn_id it came from (learn_from takes turn_id; brain.py passes turn.turn_id). A contradiction closes the old fact's window (history row with valid_from, turn_id, why 'changed') instead of deleting it, so she can answer 'where did I live before?'. Why: the brief docs/briefs/memory-time.md: "A contradiction closes the old fact's window instead of deleting it, so she can still answer 'where did I live before?'". Rejected: deleting the old fact (the brief rules it out).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L61 tool","f14121cb:L394 agent","f14121cb:L436 tool","f14121cb:L439 agent"],"by":["claude-code"]} -->

## D-4101 Recall reads closed windows for 'before' questions (BEFORESTEMS from 'before used previous…
Decision: recall reads closed windows for 'before' questions (_BEFORE_STEMS from 'before used previous previously formerly former old'), and a fact matches a question at score >= 6 so that 'What was my old job?' reaches a fact about 'work'. Why: test 'What was my old job?' returned no fact at score >= 10 (assert 'No longer true (until 2026-11-10): About his work...' in 'What you remember about him:...' (unverified) failed). Rejected: keeping threshold 10.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L642 tool","f14121cb:L647 agent","f14121cb:L652 agent"],"by":["claude-code"]} -->

## F-general-4100 Running testkit/evals baseline with --brain swift (unverified) without a mind URL: every turn…
Running `testkit/evals` baseline with --brain swift (unverified) without a mind URL: every turn failed with `MindError: llama-server answered 404: 404: Not Found` (WEEK errors 60; memory-long learn-off swift run gave invented_rule 20). Adding `--mind-url echo` to the swift brain command (with `--brain-exe` pointing at AmikaCore/.build/debug/amika-phone-turn) makes the model-free run work: memory-long in_prompt 21/22, follow-up offered 8/8, week errors 0.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L287 tool","f14121cb:L305 tool"],"by":["claude-code"]} -->

## F-general-4101 swift build --build-tests in AmikaCore/ failed with error: duplicate attribute at…
`swift build --build-tests` in AmikaCore/ failed with `error: duplicate attribute` at MemoryStore.swift:712 (learn(key:kind:text:...) (unverified)) after a doc comment was added above a second `@discardableResult`. Fix: keep one `@discardableResult` line. Build complete after the fix (269 s).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L562 tool","f14121cb:L566 tool","f14121cb:L570 agent"],"by":["claude-code"]} -->

## D-4102 memory-time: facts keep a window and a source turn; closed windows in fact_history with why
Facts gain turn_id, valid_from, sure (suspected/confirmed/established), seen, used, used_at, checked_at; one SQL upsert shared word for word by memory.py FACT_UPSERT and MemoryStore.factUpsert. A correction, contradiction or nightly close writes fact_history with valid_from, replaced_at (= valid_until), turn_id and why (changed/retired/merged/settled). No valid_until column on facts and no deleting past events: an event's window is its event_on and the follow-up thread is the 'ask once, then archive'. why(key) feeds the memory screen. Details: docs/MEMORY_TIME.md.
Why: Brief memory-time: validity windows in her SQLite store, both ports in parity; no valid_until column, so recall of past

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4103 memory-time: her promises are read from her recorded replies; only id marks are stored
promises() reads her reply sentences (MemoryRules.promise / memory.py _PROMISE, at most 2 a reply) from turns of the last 30 days; promise_marks(turn_id, n, state raised|done, at) holds what became of each. due_promise: oldest open from 12 h after, none after crisis words; Swift also skips flagged turns (R-2200). The proactive gate has not landed: due_promise/mark_promise/promise_line are its API, nothing raises a promise by itself yet.
Why: So Forget, Delete All, barge-in and Undo handle promises with their turn, and no new table holds her words

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4104 memory-time: nightly pass as BGProcessingTask, settled not expired, merged copies filed under the survivor
nightly() in both ports: closes follow-ups said 30 days ago as settled (no new state), settles learned home/work facts naming a value the person changed later (drawn before the change), folds same-word said/learned facts into the first said (counts summed; the copy's history row is filed under the survivor's key so forget takes it), drops orphan promise marks, writes meta nightly_at. iPhone: MemoryNight (AmikaCore) + AmikaPhone/Services/MemoryNightTask.swift, BGProcessingTask 'amika-memory-night' from 03:00, requiresExternalPower, at most once in 20 h. Not measured: time/battery on device.
Why: A new thread state would break readers (_THREAD_STEP, the cap's order); a merged copy under its own key would survive 'f

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-memory-4100 memory-time S1+S2 pushed and merged with the lead's take sheets; parity 0 mismatches
memory-time S1 and S2 pushed at a1bed42 and merged as 24ec074 with the lead's take sheets; Compile 50501295389 succeeded. S3 (promises), S4 (nightly pass and BGProcessingTask) and S5 (memory screen) are built in both the Python and Swift ports: parity 0 mismatches (brain 1617 calls, evals 2400); model-free evals identical to the baseline in both ports. S3-S5 are not pushed yet; the gate on 8adce9a was running.

<!-- librarian {"since":"2026-12-19","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->
