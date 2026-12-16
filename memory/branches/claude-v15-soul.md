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
