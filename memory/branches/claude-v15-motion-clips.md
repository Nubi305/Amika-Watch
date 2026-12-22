---
title: Notes from branch claude/v15-motion-clips
type: branch-notes
branch: claude/v15-motion-clips
---
# Notes from branch `claude/v15-motion-clips`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-18200 Motion clips: retarget CC0 skeleton clips onto her rig; judge them against the formulas
Decision: retarget skeleton-only GLB clips (opensakura KayKit clips first) onto her rig with tools/live3d/motion_import.py, and judge each clip against the formula it would replace with tools/live3d/motion_judge.py on the script-made test humanoid only.
Why: the brief's ask is that she moves like a real person, not like formulas ("like a real person, not just there"). Formulas were the baseline to beat, so the judge measures clip vs formula side by side.
Rejected: waiting on the blocked hosts (quaternius.com, opengameart.org, kaylousberg.itch.io return 403), so GitHub copies are used instead.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L29 agent","27b22fcf:L58 agent","27b22fcf:L108 agent","27b22fcf:L152 agent"],"by":["claude-code"]} -->

## F-art-18200 Motion clip source: opensakura's web/assets/clips are KayKit animations (CC0)
zeekk0/opensakura web/assets/clips holds Idle, Talk, Wave, WaveSmall, Laugh, Think and other .glb clips made by Kay Lousberg (KayKit Character Animations), CC0 1.0 (LICENSE.txt in that folder). They use a 'Rig_Medium' skeleton (hips, spine, chest, neck_01, head, upperarm_l/r, lowerarm, hand, upperleg, lowerleg). Cloned read-only to /home/user/zeekk0/opensakura with GIT_LFS_SKIP_SMUDGE=1 and --depth 1.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L58 agent","27b22fcf:L98 tool","27b22fcf:L124 agent","27b22fcf:L125 tool"],"by":["claude-code"]} -->

## F-art-18201 Motion judge: frame arrays must be float
In tools/live3d/motion_judge.py, np.array(track["frames"]) on the dumped rest pose gave integer arrays, which truncated the reconstructed bone angles and showed a false spike (a 1.1 head jump). Fix: np.array(track["frames"], float). The spike disappeared after the fix.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L245 agent","27b22fcf:L246 agent","27b22fcf:L250 tool"],"by":["claude-code"]} -->

## F-tools-18200 Sandbox refuses quaternius.com, opengameart.org and kaylousberg.itch.io
curl to quaternius.com, opengameart.org and kaylousberg.itch.io returned `curl: (56) CONNECT tunnel failed, response 403`. Get third-party animation packs from GitHub instead: git clone with GIT_LFS_SKIP_SMUDGE=1 --depth 1 works (used for J-Ponzo/gltf-universal-animation-library, the Quaternius Universal Animation Library standard, CC0 1.0 per its LICENSE, and KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0, cloned to /home/user/thirdparty).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L99 tool","27b22fcf:L108 agent","27b22fcf:L110 tool","27b22fcf:L120 tool"],"by":["claude-code"]} -->

## F-art-18202 Leg-through-skirt patches came from the judge's renderer, not the clips
tools/live3d/motion_judge.py Mannequin drew faces far-first with no depth buffer, so thighs looked as if they passed through the skirt. Measured thigh-to-skirt distance was 0 cm out in every clip (leg out max 0.00), so the clips were fine. Fixed by drawing with a depth for every pixel; the strips were clean on re-render.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L397 agent","27b22fcf:L407 agent","27b22fcf:L433 agent"],"by":["claude-code"]} -->

## F-build-18200 springcheck test: MotionBone.allCases.map(\.rawValue) does not compile
In tools/live3d/springcheck/Tests/SpringCheckTests/MotionDumpTests.swift, #expect(MotionBone.allCases.map(\.rawValue) == ["hips", ...]) (unverified) failed with `error: type of expression is ambiguous without a type annotation`. MotionBone is `enum MotionBone: Int`, so its raw values are Int, not strings. Fix: compare case names with MotionBone.allCases.map { "\($0)" } == [...] (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L477 tool","27b22fcf:L486 agent","27b22fcf:L489 tool"],"by":["claude-code"]} -->
