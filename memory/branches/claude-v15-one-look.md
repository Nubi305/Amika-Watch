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

## D-49200 One look for every surface: her approved art only, no drawn fallback
Decision: AmikaCore's HerLook.swift picks her look in one place for every surface: her imported 3D model, else her imported art pack, else a neutral glow placeholder that is not a character. Shared/HerLook.swift's HerLookSource is the apps' one caller, and no view decides for itself. The built-in drawn artwork is removed.
Why: the user, 2026-12-22: only her approved art (or her 3D model) ever shows, never a fallback drawing (rule R-49200).
Rejected: not stated.
Not measured: nothing compiled or run yet.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L364 agent","b5c1150d:L397 agent","b5c1150d:L416 tool"],"by":["claude-code"]} -->

## F-tools-49201 Bash output over about 39 KB is saved to a file, not shown inline
Tried: `cat` and `sed` of large Swift files and grep output (L285, L286, L351, L355) returned "Output too large (50.7KB). Full output saved to: /root/.claude/projects/-home-user-Amika-Watch/b5c1150d-bf8b-5078-b01b-c8fa0f662473/tool-results/bv1ple55n.txt" with only the start and end shown. Outputs of 39.3KB, 43.8KB, 52.5KB were saved the same way.
Worked: grep or sed on the saved file path (L365 grep on bdovzowpp.txt). Keep each Bash read small enough to show inline.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L285 tool","b5c1150d:L286 tool","b5c1150d:L351 tool","b5c1150d:L355 tool","b5c1150d:L365 agent"],"by":["claude-code"]} -->
