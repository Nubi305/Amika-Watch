---
title: Notes from branch claude/v15-one-look
type: branch-notes
branch: claude/v15-one-look
---
# Notes from branch `claude/v15-one-look`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tools-49200 is not in the notes CLI on claude/v15-one-look
On branch claude/v15-one-look, `node .context-librarian/cli.mjs show R-27806` returned `no entry R-27806`. The entry is in origin/claude/v15-batch52 at memory/branches/claude-v15-batch52.md (line 274); read it with git show on that branch.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L37 tool","b5c1150d:L51 tool","b5c1150d:L61 agent"],"by":["claude-code"]} -->

## R-49200 delete the built-in drawn artwork; only her approved art shows
Delete the built-in drawn artwork: only her approved art (or her 3D model) ever shows, never a fallback drawing. Replaces R-015's 'drawn vector for now' (the user, 2026-12-22).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L51 tool"],"by":["claude-code"]} -->
