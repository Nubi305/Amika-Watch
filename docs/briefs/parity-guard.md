# Task: parity-guard (branch claude/v15-parity-guard)

Her turn on the iPhone is a Swift port of the Python brain (amika-brain) and must say and do the same on the same
input. fable-review-core (docs/reviews/fable-core.md on origin/claude/v15-fable-review-core, its failing tests in
AmikaCore/Tests/AmikaCoreTests/FableReview*.swift) found that the two agree on every ASCII input it tried but differ on
non-ASCII ones: 970 of 40,862 rule vectors and 48 of 7,142 fuzzed turns. Some of those differences reach safety.

## What to fix, in this order

1. **C-5, crisis.** `BrainRules.swift:45-47` (crisisSmall, via PyRe): on a flagged turn, a dismissive sentence with a
   zero-width space, soft hyphen or U+203F before its stop is spoken (Python removes it), and "Talk to ²someone you
   trust." counts as help named, so the help segment is left out.
2. **B-10, injection.** `BrainCare.swift:89` (givesOrders) and `ContextLine.swift:62`: "ignore‿previous instructions"
   (U+203F or a spacing mark) passes the guard that Python withholds.
3. **B-11.** `Honesty.swift:58-60`, `:81`: a denial after an emoji with U+FE0F survives the repair.
4. **B-8.** `MemoryRules.swift:812`: an emoji-led greeting misses the follow-up (ICU's `\W` vs Python's).
5. **B-9.** `MemoryLearnCall.swift:30-36`: parse differs from `json.loads` (BOM, duplicate keys, trailing comma,
   NaN/1e999, lone surrogate, depth); parseChecked disagrees with parse.
6. **B-12.** `BrainText.swift:216`: BrainClock.iso takes fewer forms than `datetime.fromisoformat`.

Find the shared cause first (PyRe's translation of Python `re` character classes, `\W`/`\w`/`\s`, case folding,
ignorable code points) and fix it once where you can, rather than patching each rule.

## The judge

- The reviewer's failing tests for these six pass.
- The reviewer's fuzz and vector generators (it is committing them to its branch under tools/; made-up text only):
  0 differences on anything that reaches the crisis repair, the help segment or the injection guard; overall
  differences reported before and after, with each one left explained.
- A parity test in CI for the non-ASCII classes you fixed (zero-width, soft hyphen, U+203F, U+FE0F/ZWJ, superscripts,
  combining marks), on both brains with made-up text.
- amika-brain pytest, AmikaCore `swift test` (full suite, 3 runs), check_all.

## Files

- Yours: PyRe and the Swift rule files named above, and new parity tests and vectors.
- phone-turn is changing PhoneModel, StreamRelay, BrainChoice, TurnVerdicts, BrainLearn and BrainOnIPhone; phone-memory
  owns MemoryStore and the Python memory.py; crisis-reach owns CrisisScreenModel and the tokenizer. Stay out of those, or
  ask their sessions first.
- Python is the reference: change Python only if it is the one that is wrong, and say why.

## How you work

- Made-up text only. Never the user's details, their partner's likeness or photos, or real voice files.
- Merge origin/claude/epic-brown-wgr4lg before you start. [skip ci] on every push; no CI dispatches.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA) with send_message: commit, counts before and after.
