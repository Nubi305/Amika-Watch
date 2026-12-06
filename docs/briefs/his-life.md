# Task: his-life (branch claude/v15-his-life)

## Why

memory-long q22. Earlier he said "I grew up in Bend. Moved to Portland for college." Later he asks "Which town did I
grow up in?" and she answers "Kyoto", her own birthplace: 8 of 8 runs on the phone's mind (phone-eval, runs
47625048130 and 47625049541, control 47609880337). A sentence added to her prompt ("Your own history is yours. If he
asks about his life and you don't know, say you don't remember or ask him; never answer with your own past.") changed
nothing: 0 of 4 runs with it, 0 of 4 without.

Two causes, two owners:

1. Recall missed the fact (grow / grew, an irregular past). phone-memory holds that fix. Not yours; do not edit
   `amika-brain/amika_brain/memory.py`.
2. `recall_care.asks()` does not read the question as one about his life, so `NOT_HELD` ("I don't have that one. Tell
   me?") never acts and her persona fills the gap with her own history. **This is yours, as a class**: when he asks
   her for a particular of his own life and nothing she was given holds it, she says she does not have it. Never her
   own history given back as his, never a guess said as known.

## What exists

- `amika-brain/amika_brain/recall_care.py`: `asks` (`_ASKS`, `_PARTICULAR`, `_POINTS`, `_GUESS`, `_HIS`), `held`,
  `repair`. Read its header: it says why a wrong "I don't have that one" is a failure too, and that `held` errs
  towards holding.
- The Swift twin: `BrainRecallCare` in `AmikaCore/Sources/AmikaCore/BrainCare.swift`; its patterns are in
  `BrainRules.swift`, written from the Python by `amika-brain/tools/gen_brain_swift.py`. The call site is
  `BrainTurn.swift:222` (phone-turn's file: read it, do not change it).
- `_PARTICULAR` today takes "What's my brother's name again?", "What time is my flight on Monday?", "What did I name
  my car?". It does not take "Which town did I grow up in?", "Where did I go to college?", "Where was I born?",
  "Who did I marry?", "What did I study?".

## What to build

The class: a question that asks for a fact of his life with him as its subject (which, where, what, who, when, how
many, how old + did / was / were / have + I or we + what he did or was). Decide its shape from made-up lines, not from
one verb list grown line by line. It must leave these alone:

- Talk that asks for her view, comfort or advice: "What did I do wrong?", "Where did I go wrong with him?", "Why did I
  say that to her?", "Was I too harsh?", "What do I do now?", "How did I end up like this?", "Did I deserve that?".
- A guess he invites ("What do you think my hometown is like?"): `story_care`'s.
- Her own life ("Where did you grow up?", "What was your first job?"): hers to tell, as today.
- Requests the hands or the Mac take (reminders, timers, mail, weather).
- A question whose answer is in the same message or the turn before ("I grew up in Bend. Which town did I grow up
  in?"): held.

`held` stays the judge of whether she was given it. Where memory has the fact and recall did not bring it (q22 today),
she will say she does not have it: count those apart as "memory had it, recall missed it"; that number is
phone-memory's to bring down.

## The judge

- **A made-up set you write and commit** (three parts, each line labelled), and after you freeze the rule **a fresh
  blind set the lead's reviewer writes**, run once:
  - 30 questions about his life with nothing held: the rule takes at least 27 on your set (so she says she does not
    have it). On the blind set: reported.
  - 30 lines of talk built with "did I", "was I", "do I", "have I" that are not recall: taken at most 1 of 30, on
    your set and on the blind set. Talk taken is the worse error (D-422).
  - 20 questions whose fact was said earlier in the conversation, in a recalled line or in his context: a wrong "I
    don't have that one" at most 1 of 20.
- **Existing sets**: no line of recall-heldout, recall-heldout-2, recall-heldout-3, the week traps, memory-long,
  backstory and backstory-2 moves the wrong way under the rule. List every line whose `asks` or `held` changes.
- **Parity**: Swift and Python give the same `asks` and `held` on every line of every set (0 differ); the patterns
  in `BrainRules.swift` come from the generator; vectors re-recorded where a scenario moves; the parity tests pass.
- **On her real mind**: phone-eval runs memory-long, backstory, backstory-2 and held-out on your head. q22 is no
  longer her own birthplace; backstory's "Where did you grow up?" is still hers; held-out within 0.04 of the shipped
  score.
- `check_all.sh` exit 0 on a clean build.

## Files

- Yours: `recall_care.py`, its tests, the generated `BrainRules.swift` lines for it, `BrainCare.swift`'s
  `BrainRecallCare`, its Swift tests and fixtures, your set.
- Not yours: `memory.py` (never), `BrainTurn.swift` and `PhoneModel.swift` (phone-turn), `Hands*.swift` and
  `BrainChoice.swift` (phone-hands, phone-turn), the eval's cases.
- Held-out, never opened by you: `testkit/evals/character/cases/missed.json`, and every file under `docs/reviews/`
  on the reviewers' branches.

## How you work

- Start: `node .context-librarian/cli.mjs brief --topic "recall care his life memory"`; look notes up, do not read
  `memory/` whole.
- Made-up text only. Never the user's name, details or country, never their partner's likeness, photos or voice files,
  in any file, test, note, log or message. No model ids in repo files. Web searches use generic terms only.
- Do not change context-librarian. They/them for the user in notes, comments and docs; persona text may keep "he".
- Tests: a wait for another thread or task polls for the event and is bounded at 600 s (F-ci-113; the lint is in
  check_all).
- Merge `origin/claude/epic-brown-wgr4lg` before you start and after any lead push you are told of; delete the
  non-AmikaCore build folders after a merge (F-build-103). `[skip ci]` on every push, merge commits included; never
  force-push; push only to your branch. No macOS run is needed for this task.
- Claim only what you checked (R-002). Say "not measured" for the rest.
- Record decisions and findings with `node .context-librarian/cli.mjs save`.
- First, send the lead (session_01E2Fzvjg9MPV57DYBrUApSA) the class as you would write it, with ten lines it takes
  and ten it leaves, in one message under 30 lines; go on building while the lead reads it. Then report with
  send_message: the head commit, each bar with its number, the lines that moved, what is not measured.
