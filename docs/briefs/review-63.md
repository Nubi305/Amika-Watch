# review-63 (Fable): checkup (she tests herself) and mind-up (the smarter mind, opt-in)

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40 lines: send_message to the lead's session is refused from worker sessions. Do a trial merge of each branch with the current lead `be1084391` in a scratch worktree, run the full gate there (`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build, remove `tools/live3d/springcheck/.build` and rerun that step), and `python3 .github/scripts/lint_crash.py`. Check the branch's Compile runs with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say which test fails (show a table). Verdict per branch: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and what you did not (R-002).

## Branches
1. `claude/v15-checkup` at its head: "Run her checkup", a one-tap report with nothing personal, a speed line, and the
   floating-window check. Brief: docs/briefs/checkup.md.
2. `claude/v15-mind-up` at `a7e598c73`: a "current/new mind" setting (Gemma 4 12B opt-in, current mind stays the
   default), a per-mind memory bar, a memory guard (os_proc_available_memory) that keeps the current mind if the
   12B's peak isn't free, the increased-memory-limit entitlement, and bound advice. Read docs/MIND_UP.md.

## Checks
1. Checkup's report holds nothing personal: no chat text, names, contacts, device name, serial, Apple IDs or exact
   times. Plant made-up personal data and show none of it reaches the report or its share sheet.
2. Checkup never changes her state (read-only), and a checkup step that hangs is cut by a bound.
3. mind-up: the default stays the current mind; the 12B loads only when chosen and only if the memory guard says
   there's room; failing the guard says why and changes nothing else.
4. Crisis (R-022): the 12B path runs the same crisis screen first. The crisis numbers in docs/MIND_UP.md: are they
   what the eval runs say (check one run id)?
5. The entitlement doesn't break signing (build 45 upload 50809848222 was signed with it).
