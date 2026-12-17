---
title: Notes from branch claude/v15-mac-hands
type: branch-notes
branch: claude/v15-mac-hands
---
# Notes from branch `claude/v15-mac-hands`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2900 Mac tool host: every tool through one Hands gate; only voice/typed turns act; MCP calls read-only unless --as-person
bridge/hands (docs/MAC_HANDS.md): Tool(name, policy=AGENT.md id, schema, kind, confirm) in a Registry; Hands.call gates by AGENT.md (refuse/ask/run), holds send/capture/delete for a yes even when on (messages.send alone may skip it when on, WARN_ON), runs nothing on a flagged turn, and lets only origins voice/typed act or answer a hold; any other origin (message, mail, web, app_intent, listen_ahead, tool, mcp) runs only reads that are on. Stop-recording tools (stops=True) always run. MCP over HTTP (/mcp) is localhost-only and origin mcp; stdio --as-person makes the client's calls typed turns with a confirm tool. 13 new AGENT.md ids (messages.*, mail.read, apps.open, shortcuts.run, files.*, notes.*, capture.*, presence) in agent_policy.py, agent_gate.py, AgentPolicy.swift and soul fixtures. Rejected: per-tool gating (a tool could skip a floor).
Why: The brief's floors (ask first holds for a plain yes from the person's own turn; read content never starts an action) mus

**Superseded 2026-12-17:** The lead's security review of 95a0501 (6 MUSTs): a yes could run another held call, an MCP client could approve itself, ; replaced by D-2901

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-ci-2900 check_all quick fails on a worker that has not fetched the lead ref
On a worker branch where `origin/claude/epic-brown-wgr4lg` was not fetched, `bash .github/scripts/check_all.sh` (quick) printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` at the app-files-parse step. Fetch the lead ref first (`git fetch -q origin claude/epic-brown-wgr4lg:refs/remotes/origin/claude/epic-brown-wgr4lg`); the step then diffs against it.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L414 tool","610063b1:L423 agent","610063b1:L432 agent"],"by":["claude-code"]} -->

## D-2901 Mac tool host: one Hands gate; a yes names its hold; only voice/typed turns act; MCP read-only with its own key; care ep
bridge/hands (docs/MAC_HANDS.md): every tool through Hands.call. Holds carry an id and digest; /hands/answer must name the id; a second call while one is held drops both. Send/capture/delete/launch always confirm, even on. Origin defaults to unknown (untrusted); only voice/typed act or give a yes; a turn that read untrusted content acts as untrusted after. MCP (stdio and /mcp) is never the person: reads that are on only, no yes over MCP (--as-person removed); /mcp has its own key hands-mcp.key beside AGENT.md, X-API-Key doesn't reach it, local_browser_problem checks locality and Origin. A flagged turn on any device drops all holds and starts a 60-minute care episode (no act/send/capture/launch); every string argument is screened. osascript values go behind a fixed mark so none starts with '-'. apps.open is ask first, by name from the app folders only; files_open checks the resolved target. Captures in ~/Library/Application Support/Amika/Captures, 30-day retention, deleted by Delete All.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
