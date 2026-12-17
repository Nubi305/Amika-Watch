---
title: Notes from branch claude/v15-web-eyes
type: branch-notes
branch: claude/v15-web-eyes
---
# Notes from branch `claude/v15-web-eyes`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-3000 web-eyes tools live in bridge/eyes/, in mac-hands' Tool shape, not inside bridge/hands/
web-eyes (claude/v15-web-eyes) builds its eight tools (web.search, web.read, social.trending, social.feed, social.search, social.post, history.recent, news.today) in amika-watch-bridge/bridge/eyes/: tool.Tool (name, description, JSON schema, AGENT.md id, run, writes, preview, keep) and EyesHost (gates, floors, ask-first holds). Served on the Bridge at /eyes/tools, /eyes/call, /eyes/answer and in the closed grammar on /talk and /talk/stream. When mac-hands' host lands, it registers bridge.eyes.catalog.build(parts) beside its own tools; if its Tool dataclass differs, adapt EyesHost to it then. social.post is always ask first whatever AGENT.md says; history.recent defaults to ask first and is never kept in her notes.
Why: mac-hands had pushed no bridge/hands/__init__.py yet; a separate package avoids a merge conflict on that file, and Tool.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-web-eyes-3000 check_guards non_goals refuses 'instagram' anywhere in Bridge code (DM sources are v2, spec 16.16)
The web-eyes brief names Instagram as a site to read; the repository guard .github/scripts/check_guards.py non_goals (DM_NAMES) fails on the name in any amika-watch-bridge/bridge/*.py. web-eyes therefore reads X, Reddit and YouTube only; adding Instagram needs the lead to narrow the guard to DM sources (it is a feed reader, not a DM source). Recorded in docs/KNOWN_ISSUES.md, Web-eyes.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
