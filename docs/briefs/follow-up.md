# Task: follow-up (branch claude/v15-follow-up)

She remembers what he tells her and never asks about it. amika-brain stores dated events (`memory.py` `event_date`,
`learn_from` sets `event_on`) and `MemoryStore.recall` puts "due" events (2 days before to 3 after, `when_label`) into
every turn's context, notes included (memory.py:800, brain.py:416; D-132). But nothing asks her to raise one:
`MORNING_NOTE`/`BRIEF_NOTE` (bridge/moments.py:59) ask for time, sleep, messages and calendar; the scheduler only runs
`prompt` injects (bridge/scheduler.py, 2 proactive a day, `claim_proactive`); there is no store for undated threads
("my mum's been ill"), no "asked" or "settled" state, and no eval of it (docs/briefs/memory-life.md:19 left it for this).

## What to build

1. Open threads: what he said that a friend would ask about later, dated ("interview Thursday") or not ("mum's ill",
   "the move"), with states: open, asked, settled (he answered, or it passed and he said how it went). Kept with his
   memory, cleared by Delete All and by "forget that".
2. She raises one at the right moment: in the morning or brief note after the day of a dated one, within two days for
   an undated one, or in a Talk when he opens with a greeting; once. After he answers it is settled and not raised
   again. Never on a crisis-flagged turn (D-31), never more than the proactive cap, never during quiet hours.
3. The note wording asks her to follow up in her own voice, one thread at a time, without reading his words back like
   a log.

## How it is checked (the judge)

- A follow-up case set in testkit/evals (made-up man, made-up threads, at least 8: 4 dated, 4 undated), run by
  character.yml on 2 seeds with her real brain (gemma3:4b): raised on the right day **at least 7 of 8** per seed (rule
  check on the reply); raised again after he answered **0**; raised before its time **0**; invented details about him
  **0** (rule plus the qwen2.5:7b judge; read every flag by hand, the judge flags right answers, F-character-16).
- Held-out within 0.04 of 0.722/0.714 (run 47180643780); memory-long recall not lower than 16/20 on either seed
  (run 47206718556).
- amika-brain and Bridge pytest for the states, Delete All, quiet hours, the cap and the crisis case; `check_all.sh`.

## Files you own

The open-thread part of `amika-brain/amika_brain/memory.py` and its tests, `amika-watch-bridge/bridge/moments.py` note
wording, the follow-up trigger in `bridge/scheduler.py`, your case set and its runner step in character.yml. Not the
week-long eval (week-eval's: it will measure you too), not `ollama.py` or the turn path (first-word's).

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
