# review-64 (Fable): alive-phone (she lives on the iPhone screen) and watch-alive (she's alive on the Watch)

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40 lines: send_message to the lead's session is refused from worker sessions. Do a trial merge of each branch with the current lead `be1084391` in a scratch worktree, run the full gate there (`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build, remove `tools/live3d/springcheck/.build` and rerun that step), and `python3 .github/scripts/lint_crash.py`. Check the branch's Compile runs with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say which test fails (show a table). Verdict per branch: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and what you did not (R-002).

## Branches
1. `claude/v15-alive-phone` at its head: she wanders the app, greets them, calls for attention, answers touch, has a
   no-pack card, plus steal-sweep steps #4, #8-#10 and #17-#20. Brief: docs/briefs/alive-phone.md.
2. `claude/v15-watch-alive` at its head: a living face, wrist taps, her face and line on the Watch, one tap to talk.
   Brief: docs/briefs/watch-alive.md.

## Checks
1. Crisis and care (R-022): no wander, wave, nudge, opener or wrist tap during a care episode or the check-in window
   after a flagged turn; a late flag clears what's showing. No guilt lines and no pet that worsens when ignored.
2. The proactive budget (D-27809) and quiet hours hold for every attention call on both devices. Count them in a test
   over a made-up day.
3. Battery and crashes: animation stops when off screen or in the background; no main-thread busy loop; lint_crash 0.
   Watch: no WKExtendedRuntimeSession misuse.
4. Touch and accessibility: VoiceOver labels, Reduce Motion respected (she stays still), Dynamic Type at the largest
   sizes.
5. No real person's likeness or art in the repo (D-009): art comes only from the person's own imported pack.
