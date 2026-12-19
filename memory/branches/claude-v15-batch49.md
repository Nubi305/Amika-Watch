---
title: Notes from branch claude/v15-batch49
type: branch-notes
branch: claude/v15-batch49
---
# Notes from branch `claude/v15-batch49`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-soul-36600 Soul fix 11 (c5a421a0c) re-review: NOT YET; held-out 40/41 but fresh adds 4/20; reported speech cut; iPhone drops soul f
Held-out adds 40 of 41, ordinary 0 refused, 0 port disagreements over 5,400+ strings, gate ALL PASSED on the tip. A fresh 20-add set written for the review: 4 of 20 refused (surface templates overfit). Trial merge into the lead conflicts in brain.py (_learn_turn drops learn_text; stated_name files 'Babe' from 'call me Babe! ...'), openamika_live.py, streaming.py. Reported speech after a colon or comma ('he texted me: call me babe') is refused and cut from her mind. PhoneModel ignores SoulTurnOrder flagged/care, so a soul-only flag gets no crisis care on the iPhone. Ruling fix 12 (last pattern round): merge the lead and carry learn_text; never cut on a guess; crisis care on a soul flag; structural add detector; bars fresh >= 16/20, ordinary 0/20, reported speech 0 cut.
Why: Lead's reviewer abdc8e6, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-36600 VRM spring tuner prototype: per-spring stiffness x drag search moves VRoid-style hair into the 100-250 ms lag bar
On VRM1_Constraint_Twist_Sample (public, pixiv), simulating the VRMC_springBone algorithm at a fixed 60 Hz step (VRMKit 0.12 steps at 1/60 s, SpringBoneRig.swift): long hair (>= 12 cm) passes the motion-spec bars in 1 of 24 checks as authored (lag median 367 ms, no overshoot), 20 of 24 after a per-spring grid search over a stiffness scale and dragForce (median 183 ms). Hips-driven cloth 0/6 -> 6/6, sleeves 0/6 -> 6/6. Bounded over 10 simulated minutes of random drive. Settle must be measured against the final rest (gravity shifts it after a turn). The VRM model cannot reach both 100-250 ms lag and a 1.1-1.3 s pendulum period; lag is chosen. Per-frame drag makes results frame-rate dependent: 120 Hz scored 13/24. Asked live-3d (round 3) to build the tuner in tools/live3d and run it on import.
Why: Lead's private prototype on the public pixiv sample, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
