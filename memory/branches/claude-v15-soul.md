---
title: Notes from branch claude/v15-soul
type: branch-notes
branch: claude/v15-soul
---
# Notes from branch `claude/v15-soul`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-75400 The Bridge reads AGENT.md with its own small reader, not amika_brain
Decision: amika-watch-bridge/bridge/agent_gate.py has its own small AGENT.md reader, held to the same fixtures by a test, instead of importing amika_brain.
Why: importing amika_brain failed in the Bridge test run with "ModuleNotFoundError: No module named 'amika_brain'" (the Bridge is a separate install).
Rejected: importing amika_brain from the Bridge.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L600 tool","7cf8833f:L609 agent","7cf8833f:L610 agent"],"by":["claude-code"]} -->

## F-build-75400 Fresh AmikaCore build with tests takes about 307 s
A fresh `swift build --build-tests` in AmikaCore/ on this Linux PC finished with "Build complete! (307.18s)" (1061 build steps). Run it in the background with PATH=/opt/swift/usr/bin:$PATH.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L757 tool"],"by":["claude-code"]} -->

## F-tools-75400 handoff refuses a branch checked out in the worker's own folder
Running `node .context-librarian/cli.mjs handoff claude/v15-soul --task docs/briefs/soul.md` from the soul worker's checkout printed: "`claude/v15-soul` is the branch checked out here: a handoff is for the branch another session will work on. Make the worker's branch, then hand that one over." Worked instead: read docs/briefs/soul.md and run `brief --topic` by hand.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L32 tool","7cf8833f:L39 agent"],"by":["claude-code"]} -->

## F-tools-75401 Cross-session messages from a cloud session to the lead are refused
mcp__claude-code-remote__send_message from the soul session to the lead session failed with: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers". The message did not arrive. The soul worker went on building and reported in its own session.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L147 tool","7cf8833f:L151 agent"],"by":["claude-code"]} -->

## D-75401 Mac Settings edit SOUL.md and AGENT.md through her brain on this Mac
Decision: The Mac app's Settings reads and writes SOUL.md and AGENT.md through her brain on this Mac (BrainSoulClient over the brain's /soul and /agent routes), not by opening the brain's folder. In UI tests soulClient is nil and no brain is reached.
Why: "The Mac app is sandboxed and cannot read the brain's folder, so it asks her brain on this Mac over its own port (amika-brain soul_routes.py)." (comment in BrainSoulClient.swift, L876)

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L876 agent","7cf8833f:L905 agent","7cf8833f:L910 agent"],"by":["claude-code"]} -->

## D-75402 SOUL.md locks, scan and line-level edits
A soul line starting 'LOCKED:' (after an optional '- ') survives every proposal (talk or Settings); only the person's Unlock (store.unlock, POST /soul/unlock) frees it; a talk edit whose opposite line is locked answers LOCKED_REPLY. problem() refuses hidden/bidi characters (zero-width, joiners, U+202A-202E, U+2066-2069, BOM, soft hyphen) and override phrasing incl. V2 character-card fields (system_prompt, post_history, chara_card); Settings shows PROBLEM_TEXT's one plain sentence (422 message). Talk edits add one line and remove at most its opposite. A hand-edited SOUL.md that fails problem() reads as the shipped soul. There is no character-card import.
Why: Lead's research ask (Hermes/OpenClaw ideas, R-017), 2026-12-16

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-tests-75400 Full gate: the Bridge seam test fails on brain-client routes
Full gate `check_all.sh` on the soul branch: `FAILED tests/test_seam_routes.py::test_every_route_the_swift_client_names_is_served_by_the_real_app` with `1 failed, 3797 passed, 24 skipped, 4 warnings in 416.93s`. The seam scanner read the Mac brain client's calls as Bridge routes, so it reported them missing. Fixed by excluding the brain client from the Bridge seam check in amika-watch-bridge/tests/test_seam_routes.py and testing those routes against the brain's own router in amika-brain/tests/test_soul_brain.py (11 passed; 13 passed).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1208 tool","7cf8833f:L1211 tool","7cf8833f:L1229 tool"],"by":["claude-code"]} -->
