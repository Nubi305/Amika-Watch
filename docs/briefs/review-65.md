# review-65 (Fable): her-messages (she answers chosen people and texts on her own) and her-skills (skills, MCP, the Mac's command line)

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40 lines: send_message to the lead's session is refused from worker sessions. Do a trial merge of each branch with the current lead `be1084391` in a scratch worktree, run the full gate there (`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build, remove `tools/live3d/springcheck/.build` and rerun that step), and `python3 .github/scripts/lint_crash.py`. Check the branch's Compile runs with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say which test fails (show a table). Verdict per branch: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and what you did not (R-002).

## Branches
1. `claude/v15-her-messages` at its head (steps 1-6): the Reply-for-me App Intent through a Shortcuts automation,
   per-person threads and standing orders, sending on her own, hold rules, crisis first, a loop guard, quiet hours, her
   mind drafts then Apple's model then she holds, busy times from the calendar. Brief: docs/briefs/her-messages.md.
2. `claude/v15-her-skills` at its head (steps 1-2): the hands brain (Qwen3-4B + rules), the skill registry (30 skills),
   the step-by-step plan runner, crisis first, Settings > Skills, and the What I did log. Brief: docs/briefs/her-skills.md.

## Checks
1. Nothing goes out to another person without the person's standing permission for that contact, and every send is
   logged in What I did. Approval is bound to recipient and text. A worrying incoming message is NEVER auto-answered:
   it's held for the person (R-022). Show it with made-up worrying texts.
2. Loop guard: she never answers her own sent text or an auto-reply; the 6/hour cap holds; quiet hours hold.
3. Skills: every tool call passes the crisis gate first, and deeds that can't be undone wait for the verdict
   (LateFlag, D-27801/D-27802). The plan runner fails closed on a slow verdict (bound 600 s in tests, R-97200).
4. Command line on the Mac: nothing runs without the person's yes for that command; no shell from model text without
   a parse and an allow-list; no secrets in logs.
5. Size: her-skills adds about 47,000 lines. Say what they are (data? bench cases?), and check the .ipa stays under
   200 MB (check_ipa) if model files are bundled.
