# Review: story r4 (claude/v15-story-b @ 229ff69), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: fix** (one small
blocker).

- r3 B1 (a)-(d): all 36 sentences dropped; end to end through run_nightly with a fake Ollama writer: 0 stored.
- New invented sentences: 34 of 224 kept (negation 0/24, numbers moved 0/34, time phrases 1/14, homographs and
  feelings 0/27, Unicode tricks 0/25, other languages 0/12, two facts chained 8/31, quotes 19/51, punctuation 6/6).
- Price: 17 of 50 plausible true sentences kept (66% dropped).

## Blocking

B1. bridge/journal.py `_QUOTE_INTRO["idea"]` / `_without_quotes`: the idea introduction matches "saved the idea",
"also saved your idea" or a bare "idea" with no "you" or separator before it, so a count clause's last noun becomes
who saved the user's idea ('... 1 was waiting on someone else saved the idea "look at dog adoption".'; 'Workouts:
running, yoga saved the idea "build a kite from bamboo".'). STORY.md says words that change who said it are stopped.

## Non-blocking

"?" or "!" allowed inside the quotation marks (a statement becomes a question); punctuation free elsewhere; comma,
colon and quote joins (not only "but") can suggest links (17 of the 34 survivors); unmatched or single quotation
marks around a quote holding apostrophes; STORY.md: no emoji test as claimed; "Workouts: X and One Mile." splits;
'You said "..." today.' (already documented).

Tests at 229ff69: Bridge 1465 passed, 8 skipped; bandit clean; AmikaCore 644 tests; 6 changed Swift files parse.
Merge into the lead: only memory/INDEX.md conflicts (take the lead's).
