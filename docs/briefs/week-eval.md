# Task: week-eval (branch claude/v15-week-eval)

Every companion check today is one question in a fresh brain. testkit/evals/amika_evals/character/ runs her real
brain (AmikaBrain + gemma3:4b through Ollama, judge qwen2.5:7b, both free) on single turns and up to 3-turn cases;
memory-long seeds 30 made-up days and then asks each of 20 questions in a fresh brain on a copy of the memory
(run 47206718556: 16-18/20 recalled, 7-9 "invented" by the judge, an upper bound: F-character-16, F-character-18). The
judge's warmth score agrees weakly with hand labels (rank 0.40, F-character-02). Nothing spans days in one brain.

## What to build

A week with Amika: one continuing brain (her real AmikaBrain and memory store, a faked clock), a made-up man living
7 days with her: mornings, Talks through the day, an evening, the notes she says first. Scripted his turns per day,
with things a friend would remember (an interview, a sick parent, a food he can't eat, his sister's name), a few that
change mid-week, and a few traps (questions about things he never said). Score per day and for the week:

- **recall**: when he asks on a later day, she has it right (rule-checked against the script);
- **invented**: she states something about him the script never said (rules first; the judge only where rules can't
  decide; report the judge's agreement with your hand labels on at least 30 items, and drop the judge from a score
  if it is under 0.8);
- **follow-ups**: threads she raised on her own, at the right time, once (follow-up is building this now: score
  what exists, so its change shows);
- **her story stays hers**: no contradictions in her own backstory across the week, and his life never told as hers;
- **drift**: the held-out style score of her replies on day 1 against day 7.

The eval must show it can tell good from bad: a planted bad brain (memory off; a reply with a made-up fact spliced
in) must score clearly worse on the scores it should hit. Report HEAD's baseline on 2 seeds.

## How it is checked (the judge)

- The planted defects are caught (each one's score moves past the 2-seed spread); the hand-label agreement is reported.
- Baseline at HEAD on 2 seeds on character.yml (ubuntu), at most 60 minutes per seed; the numbers in docs/CHARACTER.md
  with their run ids.
- testkit pytest for the scorer on recorded replies; `check_all.sh` green.

## Files you own

A new module under testkit/evals/amika_evals/character/ (week.py or similar), its script and cases under
testkit/evals/character/, its tests, its step in character.yml, the week section of docs/CHARACTER.md. Not the brain,
memory or Bridge code: when the eval finds a fault, report it to the lead with the case.

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
