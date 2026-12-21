---
title: Notes from branch claude/v15-float
type: branch-notes
branch: claude/v15-float
---
# Notes from branch `claude/v15-float`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-92700 Float: her PiP window renders the rig/drawn body at 15/5 fps; a switch, a one-time offer, come with me
Her window over the iPhone's screen is AVPictureInPictureController with an AVSampleBufferDisplayLayer (AmikaPhone/Float). Frames: FloatRenderer draws AliveDirectorBox + BodySprites (pack rig body and clips) or BodyCanvas (drawn body), framing .full, 300x400 px, via ImageRenderer into CVPixelBuffers. Logic in AmikaCore FloatLife.swift (tested on Linux): 15 fps lively, 5 calm (care, asleep 23-6, Low Power, serious heat), paused on critical heat or memory low (60 s); FloatStroll walks within +-0.18 of the window width and back, stops in care. Switch FloatSwitch.key amika.float.enabled (off by default), Home's offer once (amika.float.offered; hidden in UI tests unless -AmikaUITestFloatOffer), 'come with me' is a closed set of whole sayings after the crisis backstop. Closing the window turns the switch off; the return button and the app coming back do not. Not done: the pack's painted full-body sprite player in the window, a walk clip (none exists), spoken 'come with me', steps 3-4 (bubble/wave/voice/Live Activity).
Why: docs/briefs/float.md steps 1-2; PiP is the only way iOS lets an app draw over other apps

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
