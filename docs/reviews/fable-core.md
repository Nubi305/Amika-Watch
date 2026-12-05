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
| P-1 | a6bf93f (claude/v15-phone-memory) | Mostly closed; one cache still open (below) |
| D-3 | a6bf93f (claude/v15-phone-memory) | Closed |

### P-1 and D-3: a6bf93f

Checked in a worktree at a6bf93f on Linux: the fix's own tests and `MemoryStoreTests` pass (15 tests). Nothing was run on an
iPhone.

**P-1: closed for the cache the finding named.** `MemoryRules.forgetCachedText()` empties both stem caches (`stem`, by word;
`stems`, by whole text). It is called from `forgetWords`, so from `deleteAll`, `wipe` and `close`, and from the system's
memory warning. `PhoneHerMind.wipe` closes the store, so the app's Delete All reaches it when a store is open. The fix's test
proves it with `cacheHolds`.

Also checked, and sound: a call that reaches the store after it is closed (a turn or learn call in flight during
`PhoneHerMind.wipe`) does not put his words back. `recall`, `learnFrom`, `learn`, `learnInferred` and `addTurn` on a closed
store each left `cacheHolds` false (five cases, run at a6bf93f only: `cacheHolds` is not on this branch, so the test is not
committed here).

**P-1: open, privacy, smaller.** `BrainCare.swift:13-31`: `BrainWords.stem` has its own static cache, up to 50,000 entries,
keyed by the single word. Her turn's gates fill it from his message (`BrainRecallCare.keys` at `:136` and `:155`,
`BrainDayCare` through `BrainWords.stems` at `:427`). Nothing empties it but its own cap, so his names and unusual words stay
in process memory after Delete All, until the app is ended. These are single words without order, not whole messages, so it
is less than what P-1 first reported. Round 1 missed it. Failing test: `FableRound2MemoryTests.theGatesStemCacheIsEmptiedToo`
(it reads the source, because the cache is private; a fix that empties it under another spelling needs the test's two
strings changed).

**P-1: not reviewed.** The case with no store open (`PhoneMemoryFiles.deleteAll`, lead's 2bdfeed1) is not pushed. Read at
a6bf93f: `MemoryRules.stems` has no caller outside `MemoryStore`, so with no store opened in the process that cache is empty
anyway; the `BrainWords` cache above is filled without a store.

**D-3: closed.** A throw from setting the protection class no longer stops `open`; `protectionPending` is set and the class
is set again on the unlock notification and on each later call until it holds. The fix's test covers refused, works
meanwhile, retried, set, not retried again. Whether iOS refuses the attribute while locked, and whether the notification
name reaches a package with no UIKit as written: not measured.

New, all nits:
- `MemoryStore.swift:283-284`: while pending, every `conn()` sets the attributes again (the folder and up to four files).
  If the refusal is permanent this runs on every store call for the life of the process.
- `MemoryStore.swift` init: the unlock observer has no queue, so `retryProtection` runs on the posting thread (main, for
  UIKit) and waits for the store's lock. A long write on another thread holds the main thread at unlock. Only while pending.
- `protectionPending` has no reader outside the tests: a class that never sets is silent. On the phone the folder already
  has the class from `HerMemoryFiles`, and new files take the folder's, so the exposure is small (not measured).

## Round 3

phone-turn's fixes on `origin/claude/v15-phone-turn`, read and run in a worktree at be858be on Linux. Nothing was run on
an iPhone, and the app target (AmikaPhone) is read only here.

The lead's message numbers the items differently. In this file's numbering: 94a50a1 answers C-2 (the pair), C-3 (the
Bridge's card) and C-4 (the verdict's key). 40ed75d and 69c5fed answer another review's finding (the phone's verdict on
every ending) and are what makes C-3's fix work. C-1 is crisis-reach's and is not pushed.

| Finding | Fix commit | Verdict |
| --- | --- | --- |
| C-1 | (crisis-reach, not pushed) | Not reviewed |
| C-2 | 94a50a1 | Closed for the case reported; open when the learn call already ran |
| C-3 | 94a50a1 with 40ed75d, 69c5fed | Learner half closed (read only); two parts remain by design, below |
| C-4 | 94a50a1 | Closed for the case reported; open for a second reading of a pair |

### Crisis: 94a50a1, 40ed75d, 69c5fed

Run at be858be: the fix's own tests and the two tests taken from this branch pass (40 tests with the filter
`FableReviewTaken|PhoneTurnCrisisEndings|FableAppReviewTurn|PhoneTurnRound4|BrainLearnTests|TurnVerdict`).

**C-2: closed as reported.** `BrainLearn.swift:134-142`: on a crisis verdict the turn before leaves the queue too, and the
queue file is saved with it. `theFirstHalfOfAFlaggedPairIsNotLearned` passes.

**C-2: open, crisis.** The screen pairs turns up to 600 s apart; the learn call runs after 20 s of quiet. When he waits
more than 20 s (and less than 600 s) before the second half, the first half has already been asked and its fact stored.
Taking it out of the queue then does nothing, and the fact from the crisis pair stays in her memory and is recalled later.
This is the commoner timing. Failing test: `FableRound3CrisisTests.theFirstHalfAlreadyLearnedDoesNotStay` (the fact
"He wants to end it all." is still in `facts()`). The rule-based learning at keep time (`learnFrom` on the first half) is
in the same position; not tested.

**C-2: new, nit (data loss, small).** `turnBefore` takes the newest kept turn whatever its age. A turn that waited in the
queue across a suspension or relaunch (89bff93) and is hours older than the crisis turn is dropped unlearned although the
screen never paired it (the pair window is 600 s). It errs on the safe side. Read only.

**C-3: learner half closed (read only).** `PhoneModel.swift:1500`: the learner is given the card the relay shows
(`relay.careNotice`), which since 40ed75d is the Bridge's card, the phone's verdict or the phrase list, on every ending.
Two parts remain, both from asking the Bridge beside her turn and not before it:
- A Bridge verdict that takes more than 2 s (`PhoneModel.swift:1478`, then `screening?.cancel()` at `:1498`) is not shown
  and not counted: that turn is learned from. Read only; how often the Bridge takes longer: not measured.
- Her turn has already run without CRISIS_NOTE when only the Bridge flags. Unchanged.

**C-4: closed as reported.** `TurnVerdicts.swift`: the verdict is kept per turn and per words, and a card given for a turn
is never taken back. `aVerdictIsForItsWords` passes.

**C-4: open, crisis, narrow.** Other words for the same turn are screened through `CrisisScreen`, which keeps "the turn
before" itself. The second reading is therefore paired with the first reading of the same turn, not with the turn before
it, and replaces it as "the turn before" for the next turn. A second half the first transcription got wrong is never read
with its first half, so the pair is missed, as before the fix. Failing test:
`FableRound3CrisisTests.aSecondReadingIsPairedWithTheTurnBefore`. With the model on, the same path joins two
transcriptions of one long turn, which C-1's cut then reduces to the first one. Whether two transcriptions ever differ on
the phone: not measured.

**40ed75d, 69c5fed: sound as read.** `CrisisBackstop.care` puts the phone's card over a Bridge notice without one and
keeps its notes; `PhoneBrainTurn.run` sends `.care` before a turn that broke off after a sentence closes. Their tests pass.
One thing seen in passing, unchanged by the fix: with a Bridge notice that has no card, `care` does not read the phrase
list itself; the phone's verdict carries the phrase source, so this matters only to a caller that passes no verdict. Read only.
