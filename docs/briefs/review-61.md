# review-61 (Fable): float, she floats over the iPhone's screen through Picture in Picture

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report:
send_message to the lead's session is refused from worker sessions.

## What to review

Branch `claude/v15-float` at `813a3015f`, steps 1-5 over the lead `26b92e056`
(`git diff 26b92e056...813a3015f`, about 1,500 lines in 15 files). Brief: `docs/briefs/float.md`.

1. her window's frames for Picture in Picture (life layer, walk, sleep, calm, cadence)
2. letting her out: a Settings switch, Home's one-time offer, "come with me", auto start, closing turns it off
3-4. she waves and says a due line in a bubble (voice and mouth), calm in care, crisis screen first; a frame budget,
   redraw only on change
5. KNOWN_ISSUES: App Review and Picture in Picture, battery not measured, what the window doesn't draw yet

## Checks

1. Crisis first (R-022). Nothing she says or shows in the floating window bypasses the crisis screen. During a care
   episode, and in the check-in window after a flagged turn, she's calm: no wave, no nudge, no due line. A late flag
   (LateFlag, D-27801/D-27802) also clears a line already shown in the window.
2. The person's control (R-016 style): it's off until they turn it on, closing the window turns it off, and nothing
   starts Picture in Picture without their tap or switch. "Auto start" means exactly what the Settings switch says.
3. Crashes and battery. No force unwrap, try!, fatalError or a sleeping main task (`lint_crash` exits 0). The frame
   loop stops when the window is hidden or the app goes to the background without PiP. Redraw only on change, as
   claimed: show it. AVSampleBufferDisplayLayer use is on the right thread, and buffer timestamps are monotonic.
4. App Review. Is anything here likely to be rejected under Apple's PiP rules for non-video content? Say what the
   docs say and what's guesswork. KNOWN_ISSUES must say it honestly.
5. Tests bite. Turn off the care-calm rule, the crisis-first check and the redraw-on-change check in turn: does a
   test fail for each? Show the table.
6. Run the Swift tests that touch these files (AmikaCore, PATH=/opt/swift/usr/bin:$PATH) and `lint_crash.py`.
   Check the Compile runs on this branch with `gh api` (workflow "Compile"): the steps 1-2 probe FloatUITests, and
   steps 3-4 if one ran.

## Verdict

MERGE or NOT YET. List MUSTs and SHOULDs with file:line. Say what you ran and what you did not (R-002).
