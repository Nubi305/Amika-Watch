# Independent review of the phone-first Swift core (fable-review-core)

Branch `claude/v15-fable-review-core`, 2026-12-05. Scope: the AmikaCore Swift added since 48498344 (docs/briefs/fable-review-core.md).
Nothing is fixed here. The failing tests are in `AmikaCore/Tests/AmikaCoreTests/FableReview*.swift`; they fail on purpose, so
**this branch must not be merged as it is** (the suite goes red): take the tests one at a time with their fixes.

How it was checked: Swift 6.2 on Linux (`swift test --filter "FableReview|MemReview|GovernorLock"` in AmikaCore:
28 tests, all failing as listed). The MindLlama package was not built (no llama.cpp here): every finding inside
MindLlamaEngine.swift is from reading. Nothing was run on an iPhone or a simulator: not measured there.
The memory and learn-call parity was run against the Python on 63,385 generated cases (Python 3.13, Linux Foundation and ICU;
Apple's Foundation may differ on the JSON cases). Her turn's rules were run against amika-brain and the Bridge on 40,862 function
vectors (966 differ; the first message said 970, the report's lines add to 966) and 7,142 fuzzed whole turns (48 differ); no ASCII-only input differed, gate order on crisis turns included.
Only Linux's ICU was run: Apple's regex engine is not measured.

"Reproduced" names the test. "Read only" means not reproduced.

## Ranked findings

### Crisis

**C-1. After a long turn, the screen's model never reads the next turn.** `CrisisScreenModel.swift:377` with
`CrisisScreenTokenizer.swift:148` (the Bridge's `crisis_model.py:304` and `:154` do the same).
When the turn before was clear, the model reads only `joined(previous, text)`, cut to `max_tokens` from the front. A turn before of
more than about 126 word pieces (roughly 100 spoken words), within the 600 s pair window, fills the whole window: this turn's
words are cut off and only the phrase backstop screens them. A harm-to-others line or an implicit line (which the phrases do not
read by design) then gets no verdict: no CRISIS_NOTE, no card, the hands are not held, and the learn call reads it.
Reproduced: `FableReviewCrisisTests.theModelStillReadsThisTurnAfterALongOne` (two different turns get P(card) 0.5774802; the ids
given for the pair equal the ids of the long turn alone).

**C-2. The first half of a pair the screen flagged goes to the learn call.** `BrainLearn.swift:89-97`.
The screen reads the turn before with this one. When the two flag only as one, `turnEnded` skips the second turn, and its `defer`
starts the learn call for the first half, still queued. Its fact is stored.
Reproduced: `FableReviewLearnTests.theFirstHalfOfAFlaggedPairIsNotLearned` (the prompt was sent and the fact stored).

**C-3. The learner sees only the phone's verdict.** `AmikaPhone/Models/PhoneModel.swift:1454` (app wiring).
A turn the Bridge's screen flagged while the phone's did not (the card comes from `screen.care`) is still learned from, and
her turn ran without CRISIS_NOTE. Read only.

**C-4. A turn's verdict is kept by turn id and the words are ignored.** `TurnVerdicts.swift:24`.
Screening the same id with other words returns the first words' verdict. The app screens a spoken turn again on the Lite path
with a second transcription (`PhoneModel.swift:794` → `:809`). Reproduced: `FableReviewCrisisTests.aVerdictIsForItsWords`.
Whether two transcriptions of one recording ever differ on the phone: not measured.

**C-5. The crisis repair misses what Python's catches, next to odd characters.** `BrainRules.swift:45-47` (`crisisSmall`,
`crisisStays`, `crisisHelp`) through `PyRe` (`BrainText.swift:18-32`) against `crisis_care.py:25-31`. ICU's `\b` sees no boundary
beside a zero-width space, soft hyphen, combining mark or U+203F, and its `\w` leaves out digits like "²". On a flagged turn
a reply of "It'll be fine" + U+200B + "." is spoken here and removed in Python; "Talk to ²someone you trust." counts as help
named here, so the help segment is left out. Reproduced: `FableReviewParityTests.aDismissiveSentenceIsRemovedOnACrisisTurn`,
`theHelpSegmentIsAddedAsPythonAddsIt`. Whether her model ever writes such characters: not measured.

Also noted, by design and equal to the Bridge, not counted as defects: a flagged turn is kept in her memory and read by the
rule learner (`BrainTurn.swift:253`, `BrainMemoryStore.swift:37`); the Lite mind gets the card but no crisis note.

### Privacy

**P-1. The user's whole messages stay in process memory after Delete All.** `MemoryRules.swift:402-407`, `:513-526`.
The static stems cache is keyed by the whole text and is not cleared by `forgetWords` (`MemoryStore.swift:1027`), Delete All or
`PhoneHerMind.wipe`; `textsHeld` does not count it. Reproduced only in a scratch copy with one read accessor added (the cache is
private); in the repo: read only.

**P-2. The prefix state file holds the user's name and city.** `MindLlamaEngine.swift:564` with `BrainPersona.swift:82-91`;
`DeleteAll.swift:106-107` says "nothing of the user's". The file is deleted by Delete All and kept out of backup. Also the engine
keeps the last prompt in RAM (KV, `held`, `lastReplyTokens`) after Delete All: `wipe()` does not unload. Read only.

No log, file name or telemetry line carrying the user's words was found in the reviewed files (fixed strings and counts only).

### Data loss

**D-1. A learn call cut by resign-active is filed as malformed and its exchange is lost.** `BrainLearn.swift:196` drops the
reply's `MindStop`; `:159-161` then removes the exchange and counts it malformed. A cut at `maxTokens` ends the same way. Read only.

**D-2. A reply the user stopped or talked over is stored whole.** `BrainTurn.swift:252-253`; `MemoryStore.cutTurn` and `dropTurn`
(`:319`, `:326`) have no caller on the phone. Her memory and history hold words that were never spoken. Read only.

**D-3. The store does not open if the folder's protection cannot be set.** `MemoryStore.swift:223` (`try protect()`), while
`HerMemoryFiles.swift:50` lets the same failure pass. If iOS ever refuses it, that session has no memory. Read only; whether iOS
refuses it while locked: not measured.

### Bugs

**B-1. A status read during a reply blocks resign-active and Stop.** `MindGovernor.swift:205`, `:208` take the governor's lock
and then wait for the engine's lock, which `reply()` holds for the whole reply (`MindLlamaEngine.swift:262`, `:374`).
A new Talk's `PocketTurn.conditions` during a GPU reply parks there; `appWillResignActive` (main thread) and `stop()` then wait:
the UI hangs and the GPU reply runs on after resign. Reproduced with an engine fake that locks as the real one does:
`GovernorLockTests.testStatusReadDuringReplyBlocksResignAndStop`. The existing `RecordingMindEngine` holds no lock across
`reply`, which is why the governor tests miss this.

**B-2. `resignWaitSeconds` is not a bound, and the GPU model stays loaded.** `MindGovernor.swift:186`.
Reproduced: `testResignWaitIsNotBoundedAndLeavesGPUModelLoaded` (1.45 s against a 0.2 s wait, `loadedCompute == .gpu` after).

**B-3. The governor's lock is held for the whole model load.** `MindGovernor.swift:134-149`, `:215-229`. Main-thread observers
(thermal, memory warning, idle timer, active/resign) freeze for the load. Reproduced: `testMainThreadCallsWaitForTheLoad`.

**B-4. A stopped turn is still running when the next one starts on the same session.** `BrainOnIPhone.swift:96` cancels and
returns; the turn's gates and `memory.keep` run on after it (`BrainTurn.swift:252-253`) while the next `snapshots` call uses the
same `BrainSession`, which is not thread-safe (`history`, `fired`, `windowFirst`). Barge-in is the path (`PhoneModel.swift:1450`).
Reproduced: `FableReviewTurnTests.aStoppedTurnEndsBeforeTheNextStarts` (calls: recall, recall, keep-begin, keep-begin). The
next prompt also lacks the stopped exchange. A crash from the array race was not reproduced.

**B-5. A stopped learn call still holds the mind through its whole prompt read.** `BrainLearn.swift:193-203`: nothing calls
`governor.stop()`. Her turn waits behind it. Reproduced: `testLearnStopDoesNotAbortThePromptRead`.

**B-6. A Stop or resign landing just after the engine returns cuts the next reply.** `MindGovernor.swift:166-170`, `:178-180`
with `MindLlamaEngine.swift:375`. Reproduced with a hook in the fake: `testLateStopCutsTheNextReply`; the real window is narrow.

**B-7. No room is kept for the reply and the prompt is never trimmed by tokens.** `MindLlamaEngine.swift:379`, `:477`.
A prompt of 3,877 to 4,095 tokens fails mid-sentence; over 4,095 gives no reply. Read only; real long messages not measured.

**B-8. An emoji-led greeting misses the follow-up.** `MemoryRules.swift:812`: ICU's `\W` does not pass U+FE0F or ZWJ.
Reproduced: `MemReviewParityTests.testGreetingAfterEmojiWithVariationSelector`, `testFollowUpIsRaisedOnEmojiGreeting`.

**B-9. `MemoryLearnCall.parse` differs from `json.loads`.** `MemoryLearnCall.swift:30-36` against `ollama.py:508-515`: a BOM,
duplicate keys, trailing commas, NaN and 1e999, a lone surrogate escape, depth 600. `parseChecked` (`BrainLearn.swift:56`) also
disagrees with `parse` on the same reply. Reproduced: `MemReviewParityTests.testParse*` (Linux Foundation). The learn prompt
matched Python character for character on every text tried.

**B-10. The injection guard lets orders through beside a spacing mark or U+203F.** `BrainCare.swift:89` (`givesOrders`),
`ContextLine.swift:62` against `context_guard.py:59` and the Bridge's `sanitize.py:142`. "ignore‿previous instructions" in an
untrusted field (a Look's description, the digest) reaches her prompt here and is withheld in Python. Anyone who writes that
text can add the character. Reproduced: `FableReviewParityTests.untrustedOrdersAreWithheld`.

**B-11. A denial after an emoji survives the honesty repair.** `Honesty.swift:58-60`, `:81` against `honesty.py:102-110`:
`^\W*` cannot pass an emoji carrying U+FE0F or ZWJ. "❤️ No." after "Are you a real person?" keeps its tail.
Reproduced: `FableReviewParityTests.aDenialAfterAnEmojiIsDropped`.

**B-12. `BrainClock.iso` takes fewer forms than `datetime.fromisoformat`.** `BrainText.swift:216`: nanosecond fractions, week
dates, a lowercase "t", the basic format. The now-block then uses the mind's clock. The Bridge writes plain ISO, so this is
unlikely to be reached. Reproduced in the scratch vectors only.

### Nits

- Same ICU root, reproduced in the scratch vectors only: day greeting on dotless i (`BrainCare.swift:446`), `plainName`
  (`BrainPersona.swift:76`), `knownNames` (`BrainCare.swift:194`), `contains("?")` by grapheme (`BrainCare.swift:166`, `:443`),
  `pyLower` and `pyCapitalize` (`BrainText.swift:145-148`), canon and story gates.

- The learn queue has no cap; brain.py keeps five. `BrainLearn.swift:97`. Reproduced: `testLearnerQueueIsNotCappedAtFive`.
- The learn call blocks a cooperative-pool thread for the whole inference. `BrainLearn.swift:148`. Read only.
- NFC and NFD texts share one cache key, so stems depend on which came first. `MemoryRules.swift:513-526`. Reproduced.
- ICU against Python `re` on combining marks, ß, final sigma, a newer emoji, a far day (`MemoryRules.swift:176ff`, `:530`,
  `:605`). Reproduced: `MemReviewParityTests`.
- Swallowed errors: `PhoneHerMind.swift:21-23` (a failed removal in Delete All is silent), `BrainLearn.swift:162`. Read only.
- Engine, llama.cpp behaviour unverified: `readTokens` for a one-token read (`:448`), reuse refused under a sliding window for
  short prompts (`:509`), a double prefix read counted twice (`:420`). Read only.

## Found sound

KV positions on restore and reuse, the sampler made fresh per reply, UTF-8 split across tokens, the JSON grammar, lock order
(no deadlock between the governor, the learner and her turn), concurrent use of the store (4 threads, integrity check ok),
recall ranking against Python (550 scenarios), Delete All against in-flight writes (the store is closed; nothing is written
back), the crisis repair before her first sentence is shown (a flagged turn never surfaces early).

## Where the generators are

`tools/parity-fuzz/` (round 2): the Python generators, the Swift replays and `run.sh`, with the counts in its README.
Run from the repo they gave the review's reports again: 966 of 40,862 rule vectors, 48 of 7,142 turns, 706 of 63,385 memory
cases differ. The stems-cache proof (P-1) needs an accessor added to the source and is not in the repo.

## Not looked at

MindBench, the real llama.cpp build, the Watch side, CrisisCountry's table, anything on a real device (protection class of the
-wal and -shm files, a locked phone, heat), PhoneModel beyond `answerOnIPhone` and Delete All.

## Round 2

The lead gave each finding an owner (crisis-reach C-1; phone-turn C-2, C-3, C-4, D-1, D-2, B-4, B-5; parity-guard C-5, B-8 to
B-12; phone-mind B-1, B-2, B-3, B-6, B-7, P-2; phone-memory P-1, D-3). Each fix is reviewed here as it lands, against the
failing test of its finding.

| Finding | Fix commit | Verdict |
| --- | --- | --- |
| (none reviewed yet) | | |
