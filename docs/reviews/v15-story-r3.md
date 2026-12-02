# Review: story (story-b a632117), round 3

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02.

Re-review: story (v15-story-b at a632117, base 3144dae). Worktree /tmp/rev8-story, removed afterwards; probes were in the scratchpad, deleted. Nothing in the repository was changed.

VERDICT: fix. The r2 holes are closed (every r2 sentence is now dropped). But grounded() still keeps false sentences of a new kind, and docs/STORY.md claims to stop several of them.

TESTS (all run by me at a632117)
- Bridge pytest: 1404 passed, 8 skipped. tests/test_journal.py alone: 121 passed.
- bandit as CI runs it (`bandit -q -r bridge main.py -b bandit-baseline.json`): exit 0, no output.
- AmikaCore `swift test`: 636 tests in 89 suites passed.
- `swiftc -parse` on all 82 Swift files changed since 3144dae: 0 failures.
- BridgeClient.swift: the journal extension is closed (lines 477-511) before the heart extension (515-534); model files (538-555) and alerts (559-609) are also closed. No conflict markers.
- CI was not checked for this commit.

EARLIER FINDINGS
- r2 B1 (grounding lets invented events through): the r2 cases are fixed, the class is not (see blocking). Re-ran 15 r2 sentences through checked_sentences; all dropped:
  - wish told as done: "You went to Paris with your sister Zelda today."
  - negations: "You did not talk with Amika today.", "You saved no ideas today."
  - actions from the user's words: "You got a dog.", "You went to the hospital.", "Amika asked you to go to the hospital.", "You quit your job today.", "You won the lottery."
  - time, script and number: "You go to Paris tonight.", "in Москва", a Japanese and a Russian sentence, fullwidth Berlin, "once in three conversations"
  - stem collision (r2 non-blocking): "You are caring." from "my car broke down"
- r2 non-blocking, read in the code or diff:
  - JournalUITests now use AuditRules.handle (D-46).
  - PRIVACY.md now says old pages keep workout types.
  - STORY.md's scheduling paragraph now says the scheduler is merged.
  - Everything else in the r2 non-blocking list was not re-checked.

ADVERSARIAL NUMBERS
- 152 invented sentences through checked_sentences, each citing real facts: 56 kept. Three are the documented reorder limit and about four are harmless or actually true, leaving about 49 real passes. One further case was kept only because the zero-width character is stripped and the stored text is the true quote.
- End to end through run_nightly, with OllamaJournalWriter on an httpx.MockTransport fake Ollama and read back via GET /journal: 7 of 8 invented sentences stored, written_by "ollama". Only "You went to the dentist." was dropped.
- Dropped as intended: synonyms and paraphrase; never, nobody, nothing, n't, without, hardly, "0 times"; Roman III and Ⅲ, "a couple" (when not 2), "a dozen", "third", "30", "many"; "last night", "this morning", "yesterday"; "happy", "love", "worried"; zero-width inside a number; combining marks; RTL override; Arabic, Hebrew and Japanese text; a Cyrillic look-alike "Amikа"; emoji; quotes with an altered, dropped or added word; „“ and 「」 marks; "Amika said/told you" plus a quote; a quote followed by "3 times", "to someone else" or "but you did".

BLOCKING

B1. bridge/journal.py grounded() / _clause_grounded / _without_quotes still keeps false sentences. A clause is a bag of words from any one cited fact; clauses from different facts can be chained; text before a quote's introduction is barely constrained.

Facts used: F1 "You talked with Amika 3 times in 1 conversation." / F5 "You saved 2 ideas." / F6 Idea "look at dog adoption" / F7 Idea "build a kite from bamboo" / F8 "You asked Amika to look 2 times." / F9 "Workouts: Running, Yoga." / F10 "At the end of the day, 2 messages still needed a reply and 1 was waiting on someone else." / F11 the same with "0 messages ... and 3 were waiting" / F3 said "I am not going to quit my job" / F12 said "I never want to see Sam again" / F13 said "yes".

(a) Negation and number moved inside the digest fact:
- "No messages were waiting on someone else." [F11] (3 were)
- "Messages still needed a reply." [F11] (0 did)
- "2 messages were waiting on someone else." [F10] (1 was)
- "You needed no messages." [F11]
- "You reply to 2 messages." [F10]

(b) Clauses from two facts chained by a comma or "and" into a new event, time or feeling:
- "You asked Amika to look 2 times and to reply to 2 messages." [F8, F10]
- "Amika talked with you 3 times and saved 2 ideas." [F1, F5]
- "You asked Amika to look and it saved 2 ideas." [F5, F8]
- "At the end of the day, you talked with Amika 3 times." [F1, F10]; the same with "saved 2 ideas" and "asked Amika to look"
- "You talked with Amika 3 times and still needed someone else." [F1, F10]
- "Someone else, still waiting, talked with Amika 3 times." [F1, F10]
- "Amika, still waiting on a reply, asked you to look." [F8, F10]
- "Running, you talked with Amika 3 times." [F1, F9]
- "You saved 2 ideas, still waiting on a reply." [F5, F10]

(c) The user's words given to someone else or continued; STORY.md says both are stopped:
- 'Amika's idea: "look at dog adoption".' [F6, F8]
- 'Amika saved the idea "build a kite from bamboo".' [F7, F1]
- 'Amika and you said "I am not going to quit my job".' [F3, F1]
- 'Someone else and you said "yes".' [F13, F10]
- 'You asked Amika to look at your idea: "look at dog adoption".' [F6, F8]
- 'You said "I am not going to quit my job" and you saved it.' [F3, F5]
- 'You said "I am not going to quit my job" and you saved 2 ideas on it.' [F3, F5]
- 'You said "yes" and you too.' [F13]
- 'At the end of the day, you said "I never want to see Sam again".' [F12, F10]
- 'You said "I never want to see Sam again", and you still needed someone.' [F12, F10]

(d) Single fact, homographs and feelings:
- "You asked Amika the time." [F8]
- "You look at Amika 2 times." [F8]
- "You still needed someone else." [F10]
- "You were waiting on someone else at the end of the day." [F10]
- "Someone else replies to you." and "Someone else messages you still." [F10]
- "You are running to yoga today." [F9]
- "You are Amika." and "Amika is yours." [F1]
- "You talked Amika in to a conversation." [F1]

Scope: the invented content is limited to recombining the roughly 25 words of the Bridge's own count facts; nothing from the user's words becomes an event. That is much narrower than r2, but (a) and (c) are plain falsehoods on a page labelled "from what happened that day".

Suggested fix:
- Compare each clause with a fact clause in order: content words as an in-order subsequence of one clause of the fact, with the fact itself split at "and".
- A counted word ("times", "messages", "ideas") must keep its number.
- Each clause must carry its own subject, so "... and saved 2 ideas" cannot inherit "Amika".
- Take time and state phrases only together with their own fact clause.
- Before a quote's introduction allow only the sentence start or a complete grounded you-clause.
- After a quote allow only a complete you-clause that holds a content word (not "it", "too", "on it").
- Add the sentences above as tests.

STORY.md VERSUS THE CODE
Matches: NFKC and casefold, the free-word list word for word, be-forms, she/her/hers, "no"/"none" as 0, number keeps its thing, plural-only matching, 240 characters, title is the date, plain fallback.

False or overstated, by the probes above:
- "two facts mixed into a third claim" is stopped: only inside one clause, see (b).
- "the user's words given to someone else ... or continued": see (c). Only the listed forms (Amika said, never said, 3 times, "and you did") are stopped.
- "a negation of a fact": "No messages were waiting on someone else." passes against "3 were waiting".
- "a number moved to another thing": "2 messages were waiting" passes against "1 was waiting".
- "feeling, time ... the cited fact does not hold": "still needed someone else" and "At the end of the day, you talked ..." pass by borrowing from the digest fact.
- "What it does not stop" names only reordering one count fact's words; it should list (a) to (d), or they should be fixed.

"Each is a test" was not checked item by item.

PRICE (true sentences)
30 plausible true sentences: 16 dropped, 14 kept (53% dropped).

Kept: sentences that copy the fact; "three times today"; "You and Amika talked 3 times."; whole quotes after "You said" / "You told Amika,"; "You asked Amika to look twice."; "Your workouts were Running and Yoga."; "You talked with Amika 3 times and saved 2 ideas."

Dropped:
- "You had one conversation with Amika."
- "Today you chatted with Amika three times."
- "You spoke with Amika three times in a single conversation."
- "You talked with Amika 3 times, all in one conversation."
- "You mentioned that you want to go to Paris someday with your sister Zelda."
- "You told Amika that the hospital called about your Dad and that he is fine."
- "You told Amika you are not going to quit your job."
- "You wrote down two ideas."
- 'You saved 2 ideas: "look at dog adoption" and "build a kite from bamboo".'
- "One idea was to look at dog adoption."
- "Another idea was to build a kite from bamboo."
- "You asked Amika to take a look two times."
- "Amika looked at things for you twice."
- "You went running and did yoga."
- "You did two workouts: running and yoga."
- "Two messages still need a reply, and one is waiting on someone else."

NON-BLOCKING
- 'You saved 2 ideas: "a" and "b".' is dropped because the idea introduction only matches singular "idea"; a model will write this often. Allowing "ideas:" would cut the drop rate cheaply.
- The check is strict where a model paraphrases and loose where it recombines count facts, so a real model's page will often be the plain list. Still not measured with a real Ollama, as STORY.md says.
- Zero-width characters inside a quote are stripped by clean_untrusted before the check, so the stored text is the true quote. Fine.
- A comment in journal.py says nothing but closed-class words is free. True for FREE_WORDS, but "it" plus an elided subject is what lets "and it saved 2 ideas" through.

MERGE NOTES
- a632117 already contains the lead's merges (5cef64f, 66ec606); the full Bridge suite passes on it, including test_scheduler with the journal task.
- A trial merge against the lead's current tip was not done this round.
- 84da483 touches only BridgeClient.swift (closing brace), JournalUITests.swift, PRIVACY.md, journal.py, test_journal.py and docs/STORY.md.

For the project's notes:
- journal.py grounded(): r2's 15 sentences all dropped (probe via checked_sentences at a632117).
- Still kept: about 49 of 152 invented sentences; causes are bag-of-words per clause (_clause_grounded), chaining clauses from different cited facts, and free text before a quote introduction (_without_quotes `before`).
- End to end with a fake Ollama (httpx.MockTransport) through run_nightly: 7 of 8 invented sentences stored, written_by "ollama".
- True-sentence drop rate: 16 of 30 (53%); 'You saved 2 ideas: "a" and "b".' is dropped because _QUOTE_INTRO["idea"] needs singular "idea".
- docs/STORY.md "What this stops" is wrong for mixed facts across clauses, quote attribution and continuation, the digest negation and the moved number.
- Counts at a632117: Bridge 1404 passed / 8 skipped; AmikaCore 636 tests in 89 suites; bandit clean against the baseline; swiftc -parse clean on 82 changed files.
- To run a probe test outside tests/: PYTHONPATH=tests:. pytest -p conftest <file>.
