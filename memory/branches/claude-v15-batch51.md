---
title: Notes from branch claude/v15-batch51
type: branch-notes
branch: claude/v15-batch51
---
# Notes from branch `claude/v15-batch51`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-65700 D-3703 ruled: 'did you get it?' follow-up is on by default with its own Settings switch
Item 4 of remind-me (one fixed ask a day about an errand that rang and was never closed) is on by default with its own switch, 'She asks how your errands went', not the follow-up switch that waits on a blind review: it is a fixed line with no model call, inside the daily limit, never in a care episode or after they asked for space, and the reminding the person asked for (R-019).
Why: Lead's ruling, 2026-12-19, on remind-me item 4

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-65700 live-3d round 3 clip: body nearly static over 8 s (A-pose arms, no visible breath or weight shift); open mouth a flat re
On the pixiv placeholder, rendering, gaze and mouth opening work, but across 8 s the arms stay near the bind pose, no breathing or weight shift shows at full-body scale, and at 7.97 s the open mouth is a flat red shape. Round 4 asks for measured motion (upper-arm angle off bind >= 15 deg, chest pitch range >= 1.5 deg, hip travel >= 1 cm, a wrist moving >= 5 cm while talking), a viseme weight cap of 0.8, and a fix for the recorder blanking Home's 3D stage.
Why: Lead's look at 8 of 240 frames from Compile 50460761050

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-65701 Import Her Art refuses a whole pack that carries layers/phone-full/body.json (bodyrig's intermediate file)
The importer accepts only manifest.json, .png and .mov under layers/<target>/ (ArtPackIndex.isSafeName), so the private pack v5, which still carried art/bodyrig.py's body.json in phone-full, was refused whole as unsafeEntry. The app never reads body.json (its data is the manifest's body section). Without it (v6, 223 entries) the real importer keeps all 9 targets: phone 19, phone-full 61, each watch 19. The repo's pack exporter should leave body.json out, or the importer could skip it by name; asked of alive-body.
Why: Lead's private import check with the real ArtPackImport on the lead 709ea8a43, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
