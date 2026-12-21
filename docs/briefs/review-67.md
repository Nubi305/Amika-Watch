# review-67 (Fable): memory-max steps 1-4: she notes what they tell her and finds it again

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40
lines: send_message to the lead's session is refused from worker sessions. Trial-merge with the current lead
`claude/epic-brown-wgr4lg` in a scratch worktree and run the full gate there
(`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build,
remove `tools/live3d/springcheck/.build` and rerun that step), plus `python3 .github/scripts/lint_crash.py`. Check the
Compile run for `ba9ed0061` with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say
which test fails (show a table). Verdict: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and
what you did not (R-002).

## Branch
`claude/v15-memory-max` at `3fc36a3dd` (code at `ba9ed0061`), steps 1-4 over the lead. Brief: docs/briefs/memory-max.md;
report: docs/MEMORY_MAX.md. The user's rule: R-27804 (`node .context-librarian/cli.mjs show R-27804`).

Claimed on held-out, scored once: correct 0.898, false 0.033, don't-know 0.909, crisis notes 0. The bars are ≥0.85 /
≤0.05 / ≥0.9 / 0.

## Checks
1. **The eval.** Is the held-out set truly held out (written before tuning, never tuned on)? Does it cover the sweep's
   ten classes (docs/research/MEMORY_SWEEP_2026-12-21.md on claude/v15-memory-sweep): updates, temporal, abstention,
   multi-session, a forget class, and so on? Are questions scored against keys built by construction, not by her own
   rules? Write 15 fresh made-up hard questions on the same conversations, score them, and report.
2. **No-worse (D-459).** The lead's own score on the same eval: is every class at least as good? Name any class that
   got worse.
3. **Crisis (R-022).** Nothing is captured from a flagged turn; a late flag drops what that turn kept; no inference about
   how they're doing; no "opinion" facts about the person. Show a test for each.
4. **Updates.** A newer fact closes the older one and keeps history; a correction applies to the right fact; "forget X"
   removes it everywhere (memory screen, recall, export).
5. **Parity.** The Swift and Python ports agree on the re-recorded vectors. Check that re-recording didn't hide a
   change (diff the vectors: is every change explained by steps 2-4?).
6. **Speed.** Does recall on the phone stay within the 60 ms meaning budget, or is a change to it justified with
   numbers? The crisis screen's read must not be slowed.
