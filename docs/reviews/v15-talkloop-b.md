# Review: talkloop-b (v15-talkloop-b)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-talkloop-b

**Verdict: merge**

Tests: Bridge at 093749d: 1248 passed, 9 skipped (live talk-loop tests skip without TALK_LOOP; the new stand-in unit tests ran and pass). AmikaCore: swift test 598 tests in 83 suites passed. .github/scripts/test_talkloop_workflow.py: 4 passed (workflow file unchanged in this diff). CI on branch: run 46946847189 (CI) success at e03952a; Talk loop run 46945303913 at e03952a: talk-loop job success, 8/8 checks, b_memory_5_turns pass, b_memory_any_punctuation pass (6 shapes, 0 wrong); talk-evals job still in progress when read. Models cannot run here, so the live tests and the before/after name behaviour were not reproduced locally. No app code in the diff.

## Blocking

None.

## Non-blocking

- Answer to the lead's question: the fix is in the stand-in ONLY. The new sentence ('Amika is your name, not the user's: the user's name is the one they told you.') is added to PERSONA in testkit/openamika_standin/models.py (used only at models.py:164 as the stand-in's system prompt). Nothing under amika-watch-bridge/bridge/ changed; build_context_line (bridge/openamika.py:42) still sends only time, timezone, device (plus city/quiet hours/health/untrusted items). The real OpenAmika path gets no 'whose name is whose' line; its persona is OpenAmika's own. So a green CI (b) says the Bridge loop keeps the conversation (history reaches the brain, 'Sam' comes back) with a stand-in coached on exactly this question; it says nothing about whether the real OpenAmika brain confuses the names. docs/TALK_LOOP.md 'Her name and yours' states 'it was the stand-in, not the Bridge' but does not say in so many words that the real brain's behaviour on this is not measured; add that sentence (and to 'Limits of the stand-in').
- Check (b) is not weaker. Before: 'sam' in words(reply). Now: that same assert is kept AND talkloop.name_problems(reply) must be empty (test_talk_loop_live.py:138-143). Every answer rejected before is still rejected; 'Your name is Amika, Sam.' is newly rejected. Verified by reading the diff and probing name_problems. It applies in TALK_LOOP=openamika mode too.
- name_problems misses some wrong forms (probed): 'Sam is my friend. Your name, I believe, is Amika.' -> [], 'Your name is Sam Amika.' -> []; and 'Your name's Amika' / 'You're called Amika' are caught only by the missing 'Sam'. It also has one false positive shape: 'You asked me, Sam, what your name is. Amika!' -> flagged. None of these loosen the old check; only the pattern list (your name is / you are / youre) is narrow.
- The robustness claim rests on one green Talk loop run (46945303913, talk-loop job at e03952a: 8/8, six shapes all 'Your name is Sam.'). The doc's own numbers show the margin is still small (17.91 vs 16.72 logits). The three failures were on a slower runner kind; whether this passing run was on that kind is not known. Expect the six-shape test to be the place a flake shows if one remains.
- test_z_the_stand_in_remembers_the_name... talks straight to the brain (BrainChat), not through the Bridge, and builds its own context with build_context_line(TalkContext(**CONTEXT), include_health=False). If another branch adds context in app.py /talk rather than inside build_context_line, this test will no longer send 'the context line the Bridge sends' as its docstring and docs claim.
- PERSONA is shared with the talk-evals job (stand-in brain); the persona change shifts what those evals measure. The talk-evals job of run 46945303913 was still in progress when I looked: its result at this commit is not known.
- Scorecard now stores 'heard' and 'said' text per turn (uploaded as a CI artifact in stand-in mode). Only the fixed made-up test lines and the model's replies; in TALK_LOOP=openamika mode the file stays local. No personal data, no photos, no keys, no paid service added.
- Brief asked to report the finding before pushing a fix; the fix is already pushed (e03952a). Process only; the finding itself is written in docs/TALK_LOOP.md.

## Claims not checked

- docs/TALK_LOOP.md: '(b) failed in 3 of 8 runs of the same code' on the lead and 'the three failing runs were the three on a slower kind of runner (stt 690-785 ms vs 350-550 ms)': not checked by me (I did not read those eight runs).
- docs/TALK_LOOP.md: 'every prompt of a whole loop was dumped on both [branches] and they are identical' and 'Without the context line the stand-in confused the names more often': no dump or test in the branch; I only confirmed by reading that bridge/ is untouched in this diff and what build_context_line produces.
- docs/TALK_LOOP.md and models.py comment: logit scores 17.33/16.93 before and 17.91/16.72 after, and 'one full stop was enough to get Your name is Amika': models cannot run here; no test in the branch reproduces the old failure (the shape comment 'one full stop more: she said Amika' in testkit/talkloop.py is unproven here).
- The doc itself marks as inferred/not measured: the failing runners' CPU and what they transcribed.
- 'a coin-flip brain fails everywhere instead of on some runners': supported by one CI run on one runner only.
- Lead note figures (0.5B lost the name 12/24 vs 1/24 for Qwen2.5-1.5B): not in this diff, not checked.

## Merge notes

- Files changed (outside memory/): amika-watch-bridge/tests/test_talk_loop_live.py, amika-watch-bridge/tests/test_talk_loop_standin.py, docs/TALK_LOOP.md, testkit/openamika_standin/models.py, testkit/talkloop.py. No Bridge runtime code, no Swift, no workflow, no dependency, no entitlement/Info.plist, no migration. No wiring needed at merge.
- crisis-b (the /talk context line): no textual conflict expected in bridge/, but if it adds its line outside build_context_line, update test_z (test_talk_loop_live.py, context = build_context_line(...)) so it sends the same context as /talk; and re-run Talk loop after that merge, since any new context text can move the 0.5B stand-in's name answer (margin is small).
- mac-brain / story-b: likely conflict only if they also edit PERSONA in testkit/openamika_standin/models.py, testkit/talkloop.py (Scorecard.markdown), or docs/TALK_LOOP.md; keep the new PERSONA sentence, test_the_stand_in_persona_says_whose_name_is_whose asserts it.
- testkit/openamika_standin/models.py changed, so the HF model cache key (hashFiles of that file) changes: first run after merge restores from the fallback key and re-saves; no download of new models (pins unchanged).
- The live test now needs testkit/evals on sys.path (amika_evals.adapter.BrainChat, python-socketio from the Bridge venv); it passed in CI with the existing venvs, no new requirement.
- Talk loop workflow does not run on 093749d (notes-only commit); the passing run is on e03952a, same code.
