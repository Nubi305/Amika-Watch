---
title: Notes from branch claude/v15-voice-wire
type: branch-notes
branch: claude/v15-voice-wire
---
# Notes from branch `claude/v15-voice-wire`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-42200 Head dips on a few stressed words, not on every stress (voice-motion)
Decision: her head dips on a few stressed words (24 a minute, 25% of stresses, 28% of phrases with no dip). The talking clips (shrug, chin, wave and chest, hair, hips, clasped) play only on cue or when she is quiet, and resting clips wait up to 12 s for her line to end.
Why: a dip on every stress gave 68 a minute, 69% of stresses and runs of 12, which read as a bobblehead (L1767); the earlier build gave 20 a minute with 1% of stresses.
Rejected: a dip on every stress (68 a minute, 3% of phrases with no dip).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1759 agent","1063e2fc:L1767 agent"],"by":["claude-code"]} -->

## D-42201 Voice-motion app wiring goes on its own branch, not compiled until the lead says so
Decision: the wiring is prepared on `claude/v15-voice-wire`, made from `origin/claude/v15-one-look` with `claude/v15-voice-motion` merged in (merge 38e4af22a; the memory file conflict was resolved by keeping both sides). No Compile is requested until the lead says one-look is on the lead.
Why: the lead's cross-session message asked for the app wiring on its own branch, with 'no Compile until I say one-look is on the lead'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1773 agent","1063e2fc:L1779 agent","1063e2fc:L1827 agent"],"by":["claude-code"]} -->

## F-voice-42200 Blink and dip rates need 40 seeds; 4 seeds misled
The 30.0 blinks a minute reported from four seeds became 25.2 to 25.9 a minute over 40 seeds on three lines. A real fault was also found: moving a blink to a pause made the next blink come sooner; fixed. Before the fix the 40-seed rate was about 27. These are Linux motion-model numbers, not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1767 agent"],"by":["claude-code"]} -->

## D-42202 The iPhone's voice players call AliveVoice.shared (Shared/AliveVoice.swift) at each point (waits,…
Decision: the iPhone's voice players call AliveVoice.shared (Shared/AliveVoice.swift) at each point (waits, starts, is over, Stop), and every face reads it once a frame through AliveDirectorBox; the rules are AmikaCore's VoiceLines and LineFollower. Not covered: the opening greeting, a line of the floating window's own voice, a finished job's line and the presence clip; she moves with their loudness as before.
Why: not stated (the worker's brief docs/briefs/voice-motion.md wiring; the exclusions are written in docs/ALIVE.md).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1986 agent","1063e2fc:L2048 agent","1063e2fc:L2062 agent"],"by":["claude-code"]} -->

## F-general-42200 Merging claude/v15-voice-wire with origin/claude/v15-crash-hunt in a scratch worktree
Tried: merging claude/v15-voice-wire with origin/claude/v15-crash-hunt in a scratch worktree. `AliveVoice.shared.stopped(owner: self)` in AmikaPhone/Services/StreamingRelay.swift stop() sat next to crash-hunt's `watch.ended()`, `_ = reads.begin()` and `numbers.reset()`, so the merge conflicted. Worked: the call was moved after `waiting.removeAll()`; the wiring tests then passed on both the crash-hunt and bar-fix trials (96 tests in 15 suites, then 114 tests in 15 suites). Side effect: VoiceBoundTests requires releaseWaiters() within 500 chars of `func stop() {`, which the new line did not break after the comment was removed.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2025 agent","1063e2fc:L2026 agent","1063e2fc:L2027 tool","1063e2fc:L2035 agent","1063e2fc:L2036 tool","1063e2fc:L2012 tool"],"by":["claude-code"]} -->

## D-42203 Clip seam check: the clip's first and last frames must match the living figure within 1% of figure height
Decision: before the voice-wire branch, check the seam between the living figure and each motion clip. Outline mismatch between the last living frame and the clip's first frame (and the clip's last frame against the next living one) must be within 1% of the figure's height at the shoulders, hips and feet. Switch between living and clip without a fade, or with one no longer than 2 frames, on the way in and out. Test it with the v8 clips' timings, since the person's own figure has the same seam today. Push with [skip ci]; re-render A to D only if motion-audit asks for it.
Why: the lead's cross-session message asked for this seam check before the wiring branch (the message is partly cut in the transcript).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2088 agent"],"by":["claude-code"]} -->
