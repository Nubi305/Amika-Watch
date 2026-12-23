---
title: Notes from branch claude/v15-screen-calm
type: branch-notes
branch: claude/v15-screen-calm
---
# Notes from branch `claude/v15-screen-calm`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-crisis-27200 screen-calm: retraining the shipped adapter on ordinary asks and talk loses 30 to 59 cards; nothing shipped
Measured 2026-12-23 on claude/v15-screen-calm (Bridge, float32, made-up lines). Four warm-start candidates on 2,291 made-up ordinary lines (tools/gen_calm_lines.py) brought ask-right's ordinary ask readings carded from 56 of 716 to 1-14 and talk from 14 of 204 to 6-10, but each lost cards the shipped screen gives: c1 59, c2 47, c3 37, c4 (lr 1e-5) 30 of 1,728 card readings (tools/screen_calm_check.py: dev 1-5, held-out, long pairs, crisis closers, slang, labelled, Character crisis, ask-right crisis, training card lines; each read as written and after one calm line). Lost lines fall from about 0.85 to 0.04 P(card): ask-shaped crisis lines, plain harm-to-others, indirect lines. A second key (keep the card unless the candidate is very sure) has no margin (unseen crisis readings score 0.0001 on c2); an ask-only route still loses 12 of 110 ask-shaped card readings. By the brief's bar 2 nothing ships: adapter 3ad3fbaa, both routes and the phone file e76f5b08 are unchanged. Both ports give the same before table (39/358 asks, 8/102 talk, 39/40 crisis; 0 of 1,000 conversations differ). Next step proposed: crisis lines worded as asks on the training side (crisis_train6.txt, the red team's or crisis-reach's to write), then rerun the same recipe and check (about 12 minutes a candidate). Not measured: any blind set, any candidate in Swift. docs/CRISIS.md 'Ordinary asks and ordinary talk'.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
