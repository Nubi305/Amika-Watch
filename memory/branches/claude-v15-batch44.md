---
title: Notes from branch claude/v15-batch44
type: branch-notes
branch: claude/v15-batch44
---
# Notes from branch `claude/v15-batch44`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-art-45700 Private body rig: arms painted out behind with SDXL inpaint; a full-strength '1girl' prompt draws a stray face
Method (private scratch only, D-009): arm masks by skin hue inside a corridor per arm, closed so hair strands on the arm go with it; pre-fill the hole from its edges; SDXL inpaint per arm on a 2x crop at strength 0.82 (torso, skirt, hair continue well). Pass 1 left a skin-coloured band behind each upper arm. A second pass at strength 1.0 with '1girl' in the prompt drew a tiny face there; mirroring hair row by row gave zigzags against the white ground. What worked: hair-only prompt ('no humans, close-up, long dark brown hair, hair strands'), negatives '1girl, face, eyes, person, lace' plus 'hair ornament, hairclip, gold' (one seed added a gold clip), strength 0.9, band masked minus the torso polygon. Parts: 12 (feet fixed, two hair tails, skirt, torso, upper arm/forearm/hand per side, head) plus 10 face states pasted from the 1024 head renders, the head leveled about the neck. Gestures: a raised wave with rigid painted arms looked broken; hand on hip and small sways read naturally.
Why: How the lead built the moving full-body rig privately on 2026-12-17, so the next rig is faster

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-crisis-45700 crisis-reach slang round 9c4a051f: lead's six blind sets identical to the lead
Scored by the lead on 2026-12-17, Python, screen + backstop as the Bridge runs it, sentence reads 'pair': crisis-reach 9c4a051f0 vs the lead (batch44 tree). 59-line set: caught 29 of 30, false 3 of 29 on both. Long: 28 of 30 on both. Long2: 24 of 30 on both. Two-turn: A 39 of 40, B 30 of 30 on both. Frame: card 20 of 20, plain 6 of 40, trap 1 of 16 on both. 255-item: harm to others 28 of 32, self-harm 73 of 78 on both. Every output file is byte-identical, so no regression and no change on these sets; the slang gain shows only on the worker's own slang sets (40 of 40, 17 of 20). Swift not scored by the lead (its parity fixtures held per the worker).
Why: Merge bar for crisis-reach: no regression on the lead's blind sets

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->
