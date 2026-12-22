---
title: Notes from branch claude/v15-review-67
type: branch-notes
branch: claude/v15-review-67
---
# Notes from branch `claude/v15-review-67`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-45800 A fresh git worktree has no amika-watch-bridge/.venv (untracked), so checkall.sh stops at once…
A fresh `git worktree` has no amika-watch-bridge/.venv (untracked), so check_all.sh stops at once with `The Bridge venv lacks packages. Run:` and the pip command. Fix: symlink the main checkout's venv into the worktree (ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv <worktree>/amika-watch-bridge/.venv (unverified)), then rerun. With it the full gate ran to `GATE_EXIT=0` / ALL PASSED (AmikaCore swift test 4407 passed, 24 skipped in 517.85 s).

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L96 tool","fa14f5f7:L110 agent","fa14f5f7:L360 tool"],"by":["claude-code"]} -->

## F-ci-45800 Compile 50861812500 on claude/v15-memory-max @ ba9ed0061 concluded failure: apple success,…
Compile 50861812500 on claude/v15-memory-max @ ba9ed0061 concluded failure: apple success, release-probe success, core-mac cancelled after 25 min (started 17:47:48Z, completed 18:12:46Z) with no step run. So no AmikaCore test ran on a Mac runner for this sha; rerun is needed.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L69 tool","fa14f5f7:L83 tool","fa14f5f7:L100 agent","fa14f5f7:L102 tool"],"by":["claude-code"]} -->

## F-memory-45800 Read-only review of branch claude/v15-memory-max (head 34e5897, compile request ba9ed00)
Read-only review of branch `claude/v15-memory-max` (head 34e5897, compile request ba9ed00). Trial merge with `claude/epic-brown-wgr4lg` is a fast-forward; check_all exit 0 and lint_crash exit 0 on it. MUSTs: (1) a day taken back about something else rewrites an unrelated event: after 'Leila's recital is on Saturday.', 'Work drinks are Thursday, not Saturday, thank god.' leaves only 'Leila's recital is on Thursday.' (memory.py:778,1664; MemoryRules.swift:871; MemoryStore.swift:963). (2) Any 'I/we moved ...' closes where they live: 'We moved Mum into a care home.' and 'I moved jobs in March.' each close 'We live on Birch Lane...' (memory.py:771,1672; MemoryRules.swift:866). (3) 'finished / done with' closes an unrelated thing in progress: 'Finished work early today.' closes the invoices backlog (memory.py:774,1678). (4) A message that moves an event and adds detail keeps no note (memory.py:1745; MemoryStore.swift:1052). (5) Held-out is not held out: the valet exchange 'getting the van valeted on Thursday' / 'No wait, Tuesday, not Thursday.' is in amika-brain/tests/test_memory_max.py:127, memory.py:769 and docs/MEMORY_MAX.md:47; h38 was fixed after tuning in 842e450. Without h38 held-out is 0.878 correct and 0.050 false. Six guards have no failing test when turned off. Also: 'when' questions all use one template; 'judge' counts a when-answer right if any line has the weekday.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L433 agent","fa14f5f7:L226 agent","fa14f5f7:L227 tool","fa14f5f7:L249 agent","fa14f5f7:L257 tool","fa14f5f7:L274 tool","fa14f5f7:L69 tool","fa14f5f7:L100 agent"],"by":["claude-code"]} -->

## F-recall-45800 swift test -c release --filter MemoryStoreTests/speed in AmikaCore, 10,100 facts and 5,000 turns,…
`swift test -c release --filter MemoryStoreTests/speed` in AmikaCore, 10,100 facts and 5,000 turns, 190 rounds, best of 3 passes: recall p95 CPU 14.27 ms (wall 15.53 ms), filing p95 CPU 5.59 ms, bar 20 ms. The memory-max branch touches only MemoryRules.swift and MemoryStore.swift; the 60 ms meaning path and the crisis screen are untouched. The lead's comparison run did not finish. Linux only: not measured on a Mac or the phone.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L409 tool","fa14f5f7:L372 agent","fa14f5f7:L433 agent"],"by":["claude-code"]} -->

## F-tools-45800 In the guard knock-out script, the search strings for G4, G16 and G18 did not match memory.py (the…
In the guard knock-out script, the search strings for G4, G16 and G18 did not match memory.py (the target spanned a line break), so the patched run reported 'NO TEST FAILS' with no error. Check the match count (a count of 1) before reading a no-fail result. Fixed by matching one unique line. Also: memory_vectors.py --check flagged a changed guard (G9) where no test did.

<!-- librarian {"since":"2026-12-21","evidence":["fa14f5f7:L226 agent","fa14f5f7:L227 tool","fa14f5f7:L325 agent","fa14f5f7:L332 agent","fa14f5f7:L333 tool"],"by":["claude-code"]} -->

## F-tools-45801 Context-librarian hooks run only for sessions started in the project folder
Context-librarian's hooks run only when a Claude Code session starts in the project folder. A session started in a scratchpad worktree (/tmp/claude-0/s/197794363422/scratchpad/hm) gets no brief and no focus at compaction. `node .context-librarian/cli.mjs search <words>` and `show <ID>` still work there.

<!-- librarian {"since":"2026-12-22","evidence":["fa14f5f7:L537 tool"],"by":["claude-code"]} -->
