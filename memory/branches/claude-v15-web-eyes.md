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

**Superseded 2026-12-17:** Lead's Opus security review of 8f2e60f76: 5 MUSTs (self-approval, yes not tied to preview, args unscreened, no care epis; replaced by D-3002

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-web-eyes-3000 check_guards non_goals refuses 'instagram' anywhere in Bridge code (DM sources are v2, spec 16.16)
The web-eyes brief names Instagram as a site to read; the repository guard .github/scripts/check_guards.py non_goals (DM_NAMES) fails on the name in any amika-watch-bridge/bridge/*.py. web-eyes therefore reads X, Reddit and YouTube only; adding Instagram needs the lead to narrow the guard to DM sources (it is a feed reader, not a DM source). Recorded in docs/KNOWN_ISSUES.md, Web-eyes.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3001 web-eyes reads X, Reddit and YouTube only; Instagram is held out of the code
Decision: web-eyes' social readers cover X, Reddit and YouTube. Instagram, which the brief names, is not in bridge/eyes/ and is listed as held back in docs/WEB_EYES.md and docs/KNOWN_ISSUES.md.
Why: the gate's check_guards non_goals rule refused 'instagram' anywhere in Bridge code: `[non_goals] amika-watch-bridge/bridge/eyes/grammar.py:14: instagram (DM source is v2, spec 16.16)`. The rule is about DM sources, so the lead may narrow it; that is the lead's call.
Rejected: renaming the site or working around the guard in the code.

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L609 agent","f1e513cd:L611 tool","f1e513cd:L629 agent","f1e513cd:L641 tool"],"by":["claude-code"]} -->

## F-build-3000 A new Bridge table must be exported or listed as not exported; contract fixtures change with each talk response
`test_every_table_in_the_database_is_exported_or_says_why_not` failed with `decide in bridge/export.py whether GET /export holds: ['eyes_notes']` when the web-eyes table was added. Fix: add the table to QUERIES in bridge/export.py (`eyes_notes`). Then test_contract failed on the talk response fixtures (the new `"eyes": null` key). Fix: `UPDATE_FIXTURES=1 pytest tests/test_contract.py`, then rerun the suites.

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L692 tool","f1e513cd:L706 agent","f1e513cd:L720 agent","f1e513cd:L733 tool"],"by":["claude-code"]} -->

## F-hands-3000 mac-hands' tool host names must have no dots; web-eyes registers through bridge/eyes/hands_tools.py
mac-hands' host (bridge/hands/__init__.py: Tool, Registry, Hands; MCP server in bridge/hands/mcp.py, merged at 09b39bc) takes MCP names with no dots. web-eyes' tools are registered there as web_search, social_post and so on, with their AGENT.md ids as `policy`, by bridge/eyes/hands_tools.py register(registry, parts). Tests: tests/test_eyes.py (hands host section).

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L661 agent","f1e513cd:L740 agent","f1e513cd:L749 agent","f1e513cd:L753 tool"],"by":["claude-code"]} -->

## F-tests-3000 'find me ...' is a web search now, so it cannot be used as a plain talk line in tests
test_helper_jobs_and_parked_calls_show_up_while_she_works sent 'find me a cafe', which bridge/eyes/grammar.py now answers as a web search, so the test failed. The test now sends 'help me pick a quiet cafe'. Any test that uses a plain line starting with 'find me' must check bridge/eyes/grammar.py first.

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L715 tool","f1e513cd:L720 agent","f1e513cd:L728 agent"],"by":["claude-code"]} -->

## D-3002 web-eyes runs on the mac-hands tool host; EyesHost removed
Every web-eyes tool is registered on bridge/hands (hands_of) via eyes/hands_tools.py; /eyes/* routes are gone (use /hands/tools, /hands/call, /hands/answer, /mcp). /talk answers the grammar through the same host as origin typed (/talk) or voice (stream); a yes on /talk runs only the hold id + digest /talk itself showed (state eyes_shown). Crisis: answer_turn screens turn + every string arg (held_for_care); CrisisScreen.on_flag and the phrase backstop (eyes_routes.note_turn) start the host's care episode; in care she says CARE_HOLD, a fixed line. Fetcher pins the checked IP (Host + sni_hostname kept, trust_env off), 15 s whole-fetch deadline. Posting is X only; browser closed after every post. history.recent's line is kept in chat history as a placeholder. logout removes only default_profile().

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-merge-3000 Merging origin/claude/v15-mac-hands into a branch that added tool lists conflicts in six files
Merging `origin/claude/v15-mac-hands` into `claude/v15-web-eyes` conflicted in AmikaCore/Sources/AmikaCore/AgentPolicy.swift, AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/agent_cases.json, amika-brain/amika_brain/agent_policy.py, amika-brain/tests/test_soul.py, amika-watch-bridge/bridge/agent_gate.py and amika-watch-bridge/tests/test_agent_gate.py. Both sides' tool entries were kept (web-eyes and mac-hands); the fixture was regenerated with `../tools/soul_fixtures.py` run from amika-watch-bridge. The conflict is in the tool lists, not the logic, so check the defaults after the merge (mac-hands tools ask first).

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L872 tool","f1e513cd:L876 tool","f1e513cd:L884 tool","f1e513cd:L939 agent","f1e513cd:L945 tool","f1e513cd:L1337 tool"],"by":["claude-code"]} -->
