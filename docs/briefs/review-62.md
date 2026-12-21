# review-62 (Fable): crash-hunt's stall work: her reply never hangs, the app never freezes

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40 lines: send_message to the lead's session is refused from worker sessions. Do a trial merge of each branch with the current lead `be1084391` in a scratch worktree, run the full gate there (`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build, remove `tools/live3d/springcheck/.build` and rerun that step), and `python3 .github/scripts/lint_crash.py`. Check the branch's Compile runs with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say which test fails (show a table). Verdict per branch: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and what you did not (R-002).

## Branch
`claude/v15-crash-hunt` at `3519da08d`. Since the lead: stall steps 1-3 and the lead's (a)+(b): the stage log,
MindBound (180 s to the first token, 30 s quiet) with MindCut (honest line, then the Mac or Lite), her threads capped
at cores-1, "still thinking" after 12 s, the main thread's longest gap logged in the probe, and Chat following each
new line. Read F-crash-27803 (`node .context-librarian/cli.mjs show F-crash-27803`).

## Checks
1. A slow-but-moving reply is never cut; a hang or a stall is cut once, cleanly, and the model is stopped (no leak, no
   second reply arriving later). The fake engines' tests prove all three cases on a fake clock.
2. MindCut's lines go through onPhone, so crisis care is unchanged (R-022): a flagged turn that's cut still gets the
   card, and a cut never replaces a care reply.
3. The thread cap holds on every path that builds her engine (chat, learn call, and the smarter-mind option if it's
   present), and the cap can't be 0.
4. "Still thinking" clears on the first token, on a cut, on Stop and on a new message. It never stays up.
5. The probe's main-thread gap log. Does it measure what it says? Is the 1 s bar printed?
