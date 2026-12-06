# Task: intent-head (branch claude/v15-intent-head)

Plan first. Nothing is built before the lead says go.

## Why

Two word rules decide who takes a turn on the iPhone before her mind does: `Hands.intent` (timers, alarms,
reminders, calendar reads: the iPhone books them) and `MacNeed.of` (mail, weather, the web, calendar writes: "that
needs your Mac"). Everything else is talk and goes to her mind.

Four review rounds on fresh made-up sets (docs/reviews/fable-app.md, rounds 8 to 10; D-421, D-422) showed the same
thing each time: a rule of this shape trades one side for the other. Widen it and it takes talk ("Will it rain on my
whole life", "Can you remind me why I'm still here"); narrow it and it misses requests ("Mind telling me the
forecast"). Talk taken is the worse error: a hurt line answered with "That needs your Mac" or "When should I remind
you?". So the rules are precision-first now (D-422), and the requests they miss go to her mind.

The question for you: can a small learned classifier on the encoder the iPhone already loads for crisis screening
(bge-small, crisis-reach's `CrisisScreenModel`) do better than the rules on fresh sets, at a cost the phone can pay?

## What to report (the plan)

1. **What exists.** Read `AmikaCore/Sources/AmikaCore/Hands.swift`, `BrainChoice.swift` (`MacNeed`),
   `CrisisScreen*.swift`, `TurnVerdicts.swift`, and crisis-reach's training code and notes (search the notes:
   `node .context-librarian/cli.mjs search crisis screen LoRA`). Say what the phone already computes per turn, where
   a second head could read it, and what it would cost: one more encoder pass, or a head on the output the crisis
   screen already has (the LoRA changes the encoder, so say which is possible and why).
2. **The design you would build.** Classes (at least: talk, hands, mac; say whether the hands' kinds are classes or
   stay the rules' job once the head says "hands"). How it combines with the rules: the rules stay as they are; the
   head can only (a) veto a rule's take when it is confident the line is talk, or (b) flag a missed request so her
   mind is told "he is asking for X, which you cannot do here". It never books anything by itself. Thresholds and how
   they are chosen without the test sets.
3. **Data.** Made-up text only, written for this task: how many lines per class, how they are generated and checked,
   how you keep them apart from every test set. The test sets are never trained on, never read while writing
   training data, and never used to pick a threshold: the reviewer's round 8, 9 and 10 lines (on
   claude/v15-fable-review-app, docs/reviews/tests-on-lead/), `Fixtures/hands_talk_sets.json`,
   `MacNeedHeldOutTests`. A new blind set is written by the lead's reviewer after you freeze the model.
4. **Free models only (R-001).** The encoder and anything you train from must be free to use and to ship; name each
   licence. Training runs on CI runners or this container's CPU: say how long.
5. **Bars you propose** (the lead will set them): on each fresh set, talk taken ≤ 1 of 30 with the head's veto on;
   requests her mind is told about ≥ N of 20; added time per turn measured where the crisis screen's is measured
   (Linux release build and the simulator job), with a number you would call too slow; added size in the .ipa (the
   limit is 200 MB, the build is 169.4 MB); no change to a crisis verdict on the crisis sets (0 of N decisions
   differ); the Mac path (Bridge) unchanged.
6. **What only the real iPhone can show**, as "not measured".
7. **Risks**, and what would make you stop (for example: the head is no better than the rules' veto-free numbers on
   the round 10 lines).

## How you work

- Start: `node .context-librarian/cli.mjs brief --topic "crisis screen hands MacNeed"`; look notes up, do not read
  memory/ whole.
- Made-up text only. Never the user's name, details or country, never their partner's likeness, photos or voice
  files, in any file, test, note, log or message. No model ids in repo files. Web searches use generic terms only.
- Do not change context-librarian. Do not touch crisis-reach's model files or training runs: read them, and ask
  crisis-reach (session_01E2FzvkFbWcPMVeTej6HUA2) before you reuse its pipeline.
- Tests: a wait for another thread or task polls for the event and is bounded at 600 s (F-ci-113).
- Merge origin/claude/epic-brown-wgr4lg before you start; `[skip ci]` on every push; never force-push; push only to
  your branch.
- Claim only what you checked (R-002). Say "not measured" for the rest.
- Record decisions and findings with `node .context-librarian/cli.mjs save`.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA) with send_message: the plan as one message under 60 lines,
  with numbers where you have them. Then wait for go.
