---
title: Notes from branch claude/v15-web-act
type: branch-notes
branch: claude/v15-web-act
---
# Notes from branch `claude/v15-web-act`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-76700 web-act: the tool host's one exception after an untrusted read (Tool.after_untrusted)
Worker's decision on claude/v15-web-act (2026-12-22), not yet approved by the lead: bridge/hands Tool.after_untrusted lets the person's own turn call web-act's in-site steps (web_click, web_type, web_pick, web_back, web_submit) after that turn read a page. web_open does not have it, a caller that is not the person is still refused, and a yes still needs a turn that read nothing. Rejected: giving each step a fresh turn id (hides the same exception), and one host call per whole job (cannot hold a press for a yes). Floors that bound it are in bridge/eyes/act.py; tools/web_act_bites.py shows 27 of 27 floor tests bite. AGENT.md ids (web.open, web.look, web.step, web.submit) and the Bridge wiring are not done: they need AmikaCore's AgentPolicy.swift and a Compile.
Why: A browsing job reads the page between its steps, so without it no job of more than one step can exist; the worker's choi

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->
