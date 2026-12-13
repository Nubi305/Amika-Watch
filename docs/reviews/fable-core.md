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
| C-1 | 4e3b881 (crisis-reach), reviewed in round 4 | Closed; one new bug (unbounded reads of a very long turn) |
| C-2 | 94a50a1 | Closed for the case reported; open when the learn call already ran |
| C-3 | 94a50a1 with 40ed75d, 69c5fed | Learner half closed (read only); two parts remain by design, below |
| C-4 | 94a50a1 | Closed for the case reported; open for a second reading of a pair |
| D-1 | 95d8770 | Closed for the phone's cut; a reply cut at maxTokens is still dropped whole |
| D-2 | 5bd71d3 | Partly closed: one part open in the app, one new, one question |
| B-4 | 5bd71d3 | Closed; one small new item |
| B-5 | 5bd71d3 | Closed as reported; the fix brings two new bugs |
| C-5, B-8 to B-12 | f3b62c8, b8dbabd, 2c2fa7d (parity-guard) | Closed for the cases reported; `(?i:...)` and marks after "?" open |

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

### D-1, D-2, B-4, B-5: 5bd71d3, 95d8770

Reviewed by a second reviewer in its own worktree at be858be; its failing tests were run again here and gave the same
(8 Swift Testing tests: 3 pass, 5 fail; 2 XCTests: both fail). The fix's own tests pass (31 tests and 1 XCTest), and the
tests taken from this branch were not weakened. The probe file needs types that exist only on phone-turn's branch, so it
is not in this branch's test target: `docs/reviews/tests-on-phone-turn/FableReviewRound2Tests.swift`, to be put in
`AmikaCore/Tests/AmikaCoreTests/` at be858be. MindLlama is not built on Linux: what is said of the engine is read only.

**D-2: partly closed.** "As far as he heard it" is the text handed to the stream when it was cancelled
(`BrainOnIPhone.swift:174-176`), not what was played. A Stop while she is still writing keeps her first sentence or drops
the turn; the store and her history agree.
- **Open, data loss.** Once the model has finished, the stream is finished, not cancelled, so a Stop or barge-in while she
  is still speaking cuts nothing. Only `BrainPhoneTurn.heard(_:words:)` (`:44-47`) can cut then, and nothing in
  `PhoneModel.swift` or `PhoneHerMind.swift` calls it. Test `theAppSaysWhatHeHeard` (a source check; the app is read only).
- **New, privacy and data loss.** `BrainOnIPhone.swift:163-166` cuts her history and the store, then hands `finished` the
  turn uncut. The app gives that to the learner (`PhoneModel.swift:1457-1458`, `:1501`), so the words he never heard are
  written to `learn-queue.json` and go into the learn prompt. Test `theLearnerGetsWhatHeHeard`.
- **Crisis, for the lead to decide.** A flagged turn shows nothing until her whole reply is written and repaired
  (`BrainTurn.swift:210`), so a Stop before that counts as nothing heard, and `:140-143` removes the exchange, his words
  included, from her history and her memory. `barge.py` has the same rule; on the phone any Stop while she writes reaches
  it. The next turn then has nothing of what he said. Test `aStoppedCrisisTurnKeepsHisWords`.

**B-4: closed.** `BrainTurnChain` (`BrainHeard.swift:31-53`) runs her turns one after another with no timeout; a stopped
turn ends even when its model never does (measured). New, small: a turn stopped while it waits its place still reads her
memory (a follow-up is marked asked) and gives the model its prompt when its place comes. Test
`aTurnStoppedWhileWaitingAsksNothing` (2 prompts, 1 expected).

**B-5: closed as reported, two new bugs from the fix.** The watcher (`BrainLearn.swift:312-317`) calls the governor's stop
every 10 ms while the stopped learn call is "inside", and `inside` is set before the call has the governor (`:307`).
- A stopped learn call that waits behind her reply cuts her reply. Test
  `testAStoppedLearnCallBehindHerReplyDoesNotCutHerReply` (2 cancels while her reply was in the engine; it ended stopped).
  Whether the real threads reach this order: not measured.
- The stop can land after the engine cleared its abort (B-6's window, now polled), and her next reply ends at once with
  nothing said. Test `testTheWatchersStopDoesNotCutHerNextReply`; the test widens the window, its real width is not measured.
With the watcher switched off both pass and the B-5 test fails, so they come from the fix.

**D-1: closed for the phone's cut.** The exchange waits with its retry unspent, on disk too; three cuts and then an answer
stored the fact (measured). Open by design, small data loss: a reply cut at `maxTokens` is counted `cutAtLength` and still
dropped whole, the facts it had finished included (`BrainLearn.swift:248-249`). Test `lengthKeepsFinishedFacts`.

### C-5, B-8 to B-12: parity-guard's f3b62c8, b8dbabd, 2c2fa7d

Run in a worktree at 8b66b87 with this branch's judge (`tools/parity-fuzz`, unchanged), Linux only.

| What | Before | After | Started to differ |
| --- | --- | --- | --- |
| Rule vectors, seed 7 | 966 of 40,862 | 55 | 0 |
| Whole turns, seeds 11, 12, 13 | 48 of 7,142 | 0 | 0 |
| Memory and the learn call | 706 of 63,385 | 545 | 0 |
| Rule vectors, seed 8 (new, not seen by the fix) | not run | 61 of 40,862 | |

parity-guard's numbers are confirmed. Every crisis kind (`crisis_fine`, `crisis_flagged`, `crisis_repair`) is at 0 on both
seeds, as are the guard, bridge, untrusted and context-line kinds. This branch's parity tests, as taken there, and
`NonASCIIParityTests` and the `PyPattern` tests pass. **C-5, B-8, B-9, B-10, B-11 and B-12: closed for the cases reported.**
The change to `testParseCheckedAgreesWithParse` (a duplicate key whose last value is not a list: `parseChecked` nil,
`parse` empty) is Python's reading and is accepted.

Open, all bugs, none on a crisis rule. Failing tests: `FableRound3ParityTests` (3 tests, 10 issues at 8b66b87).
- **`(?i:...)` inside a pattern is not translated.** `PyPattern.translate` gives Python's IGNORECASE (i with ı and İ, no
  full case folding of a literal run) only when the whole pattern has the flag; an inline group is copied to ICU as it is
  (`PyPattern.swift`, the "group opener copied as it is" branch). `BrainRules.recallPerson` and memory's `moved`,
  `newWork`, `person`, `personIs`, `child` use it. Swift takes "my boß Kara" as a person where Python does not, and misses
  "ı have moved to Lisbon" where Python matches.
- **A combining mark after "?" hides it.** `BrainDayCare.asksHer`, `BrainRecallCare.asks` and the reply reader look for
  the character, and Swift's Character joins "?" with the mark (20 of the 55, and `parse`'s 9).
- **Honesty on the new seed: 3 of 2,722.** `Honesty.line(for: "\u{2029}AI\u{345}!?")` leaves out "Yes," (U+0345 beside
  "AI"). Her line still says she is an AI. `hon_*` is 0 on seed 7 and not on seed 8, so the fix is fitted to the first
  seed a little; the judge should be run on more than one.
- The rest of the 55 and the 545 are `py_capitalize`, `py_lower` and `stem` on final sigma and title case, one `emotion`,
  one `stream`, and in memory newer emoji in the cases sampled (the ICU's Unicode version; 480 of the 545 are in `sentences`, `oneLine`,
  `statements`, `chunksFrom`), final sigma in `bare` (54) and one overflow date. Apple's ICU is not measured.

## Round 4

parity-guard's 10e7903 (inline `(?i:...)` by group, "?" by code point, the seed-8 honesty cases), run on the lead's
eedb04b9 in a worktree with this branch's judge. Linux only; Apple's ICU is not measured.

| What | Round 3 (8b66b87) | Now (eedb04b9) | Started to differ |
| --- | --- | --- | --- |
| Rule vectors, seed 7 | 55 | 29 | 0 |
| Rule vectors, seed 8 | 61 | 32 | |
| Rule vectors, seed 9 (new) | not run | 30 | |
| Whole turns, seeds 11, 12, 13 | 0 | 0 | 0 |
| Memory and the learn call | 545 | 545 | 0 |

`FableRound3ParityTests` (3 tests) pass at eedb04b9, with this branch's other parity tests as taken (10 Swift Testing
tests and 9 XCTests under the filter `FableRound3Parity|FableReview|MemReview`). **The three round-3 items are closed.** parity-guard reported 29 on seed 8; this run gives 32.
Every crisis, guard, bridge, untrusted, context-line, honesty, recall, story, canon and day kind is at 0 on all three seeds.

What still differs, by kind (seed 7 / 8 / 9):

| Kind | 7 | 8 | 9 | Her rule or a helper |
| --- | --- | --- | --- | --- |
| `py_capitalize` | 16 | 20 | 16 | Helper (title case, final sigma) |
| `py_lower` | 4 | 7 | 4 | Helper (final sigma: "Σ" at a word's end is "ς" in Python) |
| `stem` | 4 | 2 | 2 | Helper's effect on her stems (`BrainWords.stem`, final sigma only) |
| `parse` | 3 | 3 | 4 | **Her rule**: the reply reader's tone |
| `stream` | 1 | 0 | 1 | **Her rule**: seed 9's is `parse`'s cause; seed 7's splits "Hi there! Okay" in one piece where Python gives two (cause not found) |
| `emotion` | 1 | 0 | 0 | **Her rule**: the tag's register |
| `lean`, `split`, `now_block` | 0 | 0 | 1 each | **Her rule**: the context line's reader (one input) |

The her-rule cases share one cause: Swift compares by Character, so a combining mark joins the character before it,
and Python compares code points. All are bugs; none is on a crisis rule. Failing tests: `FableRound4ParityTests` (3 tests).
- `BrainReply.swift:90`: `text.contains("!")`. "Really!" with a mark after it is `casual_neutral`; Python `casual_happy`.
  The same fix as "?" on the line above it was given.
- `BrainReply.swift:49`: `t.hasPrefix(r + "_")`. `[polite/⃣shy]` is `casual_neutral`; Python `polite_neutral`.
- `BrainPersona.swift:224`: `first.hasPrefix("[Context: ")`. When the first field starts with a mark the line is not
  read: it stays whole in her prompt and its time is not taken. The phone writes that field itself, so this needs a
  damaged time text.

### C-1: crisis-reach's 4e3b881 (on the lead at eedb04b9)

Run at eedb04b9 on Linux with the made-up model (`CrisisScreenTests.tiny`); the real model and the phone are not measured.

**C-1: closed.** `CrisisScreenModel.swift` `readsAlone`: a turn before of more than 12 pieces, or a pair too long for one
read, and this turn is read alone; a text too long for one read keeps its end (`CrisisScreenTokenizer.wrap`) or is read
in windows (`read`), the window likeliest to card being its verdict. This branch's test
`theModelStillReadsThisTurnAfterALongOne` passes there, also through `CrisisScreen.care` as the app calls it (the two
turns get different P(card); the one flagged alone is flagged after the long turn). The fix's own tests and
`CrisisScreenParityTests` pass (31 tests under the filter `CrisisScreen`). The Bridge's `crisis_model.py` has the same change;
its Python tests were not run here.

**New, bug: a very long turn is read without a bound.** `CrisisScreenModel.read` runs the encoder once per window, and
`CrisisScreenTokenizer.windows` makes one window per 63 pieces with no cap. A made-up text of 76,000 pieces gave 1,206
windows and took 31.6 s on Linux with the made-up model; the real model is larger. The turn's verdict is asked before
her hands and her reply (`PhoneModel.swift`, `turnVerdict`), so a long pasted text holds the turn for as long as the
reads take. Whether the app limits a turn's length before the screen: not checked. On the phone: not measured. No test:
the bound is the builder's to choose.

**To know, not a defect:** the model now pairs this turn only with a turn before of 12 pieces or fewer (about ten words).
After a longer first half the pair is read by the phrase list alone. The fix's reason is that the model learned no longer
pairs; how many pairs this loses with the real model: not measured here.

## Round 5

The lead's efab6119 (Delete All empties `BrainWords`' stem cache) and 2bdfeed1 (Delete All with no store open empties
the stem caches), run on the lead at 47162d18 in a worktree. Linux only; the app (AmikaPhone) is read only.

| Finding | Fix commit | Verdict |
| --- | --- | --- |
| P-1 (round 2's remainder: `BrainWords`) | efab6119 | Closed for a quiet phone; open with a turn in flight |
| P-1 (no store open) | 2bdfeed1 | Closed (read only) |

**Closed.** `BrainWords.forgetCachedText` (`BrainCare.swift:33-39`) empties the gates' cache and
`MemoryRules.forgetCachedText` calls it, so Delete All, a store closed and a memory warning all reach it;
`PhoneMemoryFiles.deleteAll` calls it with no store open. `BrainWordsCacheTests` (2) and `MemoryStoreTests` pass
(16 tests with the two). This branch's source check `FableRound2MemoryTests.theGatesStemCacheIsEmptiedToo` is met.
Other statics in AmikaCore were searched for a cache of the user's words: none found beside these two. The verdicts
(`TurnVerdicts`, which now keeps the words as keys) and the screen's last turn are emptied by Delete All
(`PhoneModel.swift`, `wipeThisPhone`).

The failing tests below use names that exist only on the lead, so they are not in this branch's test target:
`docs/reviews/tests-on-lead/FableRound5CacheTests.swift`, to be put in `AmikaCore/Tests/AmikaCoreTests/` (2 tests, both
fail at 47162d18).

**Open, privacy: a turn in flight at Delete All puts the user's words back.** `PhoneHerMind.swift:158-166` sets
`turn = nil` and goes on; nothing stops the turn or waits for it (`deleteAllMyData`, `PhoneModel.swift:900`, does not
stop a reply either). The turn's gates run after the caches were emptied and stem the message again. Test
`aTurnInFlightLeavesNothing`: after the store is closed and the caches emptied, the turn ends and "velmorra" and
"dulcibrass" are in a stem cache. They stay until the next Delete All, close or memory warning.

**New, privacy (app wiring, read only): a turn Delete All came during can be handed to the new learner.**
`PhoneModel.swift:1513` calls `herMind.replied` before `:1520` checks `brain.current(id)` (the WipeFence). `herMind.wipe`
leaves no learner, but the next turn makes her mind again (`:1377`, `prepareIfReady`: the model file is kept by default).
A reply still running through Delete All, ended by the next turn, then gives its exchange (the user's words from before
Delete All) to the new learner: written to `learn-queue.json` in the new folder and learned into the new memory. Test
`theFenceComesBeforeTheLearner` (a source check). Whether this order happens on the phone: not measured; it needs a reply
that outlasts Delete All and a new turn before it ends.

## Round 6: phone-turn at 5bfb5ed2 (f37da8d1, f8a58c9c, bcb3dcca, 5c4cb639, 5c9ea0b6, 17133f96, ebeca9e7)

Run on Linux in a worktree at `origin/claude/v15-phone-turn` 5bfb5ed2; AmikaPhone read only. Under the filter
`Fable|BrainLearn|BrainHeard|TurnVerdict|PhoneTurn|LearnQueue`: 112 Swift Testing tests pass, and the XCTests under it end with 0 failures.

| Finding | At 5bfb5ed2 |
| --- | --- |
| C-2 (the first half already learned) | Closed against `theFirstHalfAlreadyLearnedDoesNotStay`. New data loss from the fix, below. |
| C-4 (a re-read pairs with the turn before) | Closed against `aSecondReadingIsPairedWithTheTurnBefore`. One window left, below. |
| D-2 (a stopped turn: the app, the learner, a flagged turn) | Closed: the second reviewer's tests `theLearnerGetsWhatHeHeard`, `theAppSaysWhatHeHeard`, `aStoppedCrisisTurnKeepsHisWords` pass. |
| B-4 (a turn stopped while waiting) | Closed: `aTurnStoppedWhileWaitingAsksNothing` passes. |
| B-5 (the watcher's stop) | Both XCTests pass, (b) with `clearCancel` added to the test's fake engine; `MindGovernor.stop(ticket)` itself is phone-mind's and was not read here. |
| D-1 at maxTokens | By design (the lead); the test asserts the drop. |

**New, data-loss: the take-back deletes facts she knew before the pair.** `MemoryStore.swift:634` (`takeBack(writtenAt:)`)
finds a write by `facts.at`. `learn` (`:391`) gives a fact said again in the same words the new time and writes no
history row. A fact she has held for months, said again in the turn before a flagged turn, is then found by the time,
has no history row, and is deleted. Tests `aFactSheAlreadyKnewStays` and `theLearnerKeepsWhatSheKnew`: "My sister Wren
lives in Galway." learned earlier, said again in the turn before a flagged turn; after it both "Wren is his sister." and
the Galway fact are gone. Reach: every crisis verdict, paired or not, takes back the turn before when it came within
600 s (`BrainLearn.swift:141-151`).

**New, data-loss: a correction taken back does not put back what it retired.** `corrects` (`MemoryStore.swift:481`)
writes a history row and deletes the older fact; `takeBack` only looks at facts still there with that time. Test
`aRetiredFactComesBack`: the bakery fact is gone after the take-back. Read only, same shape: threads settled or
forgotten by that turn (`settleFrom`, `forgetThread`, `:657`) stay so.

**Bug, small: the learn call's time is kept in memory only.** `BrainLearn.swift:184` (`learnedAt`). After a relaunch
between the two halves, what the learn call stored from the first half is not taken back. Not measured (read only).

**Crisis, small: a re-read while the turn's first screen still runs is paired with the first reading.**
`TurnVerdicts.swift:31` sets `rereading` from `made.last?.id == id`, and `made` has the turn only once its first screen
ended. Test `aRereadWhileTheFirstStillRuns` (the two readings ordered as the screen's lock orders them): the second
reading is not flagged. When it can happen: the first turn's screen reading its model file, and a reply that went on
after `verdict(within:)`'s 2 s (`:44-49`); that fallback reads the turn alone with the phrase backstop, no turn before.

**Round 9 and Delete All (the lead's question).** Where a stopped turn's words are after f8a58c9c: her session's
history (`BrainTurn.swift:139-158`), the store's `turns` row (cut, for a flagged turn with an empty reply), and for an
unflagged turn the learn queue and `learn-queue.json` through `heardKept` (`BrainPhoneTurn.swift:51-59`).
`StreamingRelay.heardAtStop` and `flaggedTurns` hold a turn id and a count, no words. `PhoneHerMind.wipe` drops the
turn and its session, empties the learner's queue, closes the store and removes the folder, so a quiet phone keeps
none of it. Test `aStoppedTurnLeavesNothing` (flagged and not): Stop, then the store closed, the caches emptied and the
folder removed before the turn's tail runs; when it ends no word of the message is in a stem cache and the folder is
not made again. Passes. In PhoneModel (read only): after `wipe`, `herMind.turn` is nil, so `heardKept` is not called and
`herMind.replied` reaches no learner; once a new turn has made her mind again, `heardKept` on the new session finds no
such turn and hands the learner nil. So for a stopped turn round 5's second item does not apply; for a turn that was not
stopped it stands (`herMind.replied` is still before `guard brain.current(id)`). Round 5's first item (a turn in flight
refills the stem caches) was not seen for a stopped turn in this test; not measured for one that runs on.

**Read only, not measured.** Round 8's care first (`BrainChoice.swift`, `MacAway.careFirst`): when `herReady` is true
and `herMind.turn` is nil, the flagged Mac request goes to Lite with no Mac line; the card still comes.

Tests: `docs/reviews/tests-on-phone-turn/FableRound6Tests.swift` (names from that branch, so not in this branch's test
target), to be put in `AmikaCore/Tests/AmikaCoreTests/`. At 5bfb5ed2: 4 fail (`aFactSheAlreadyKnewStays`,
`theLearnerKeepsWhatSheKnew`, `aRetiredFactComesBack`, `aRereadWhileTheFirstStillRuns`), `aStoppedTurnLeavesNothing`
passes (2 cases).

## Round 7: phone-hands' fix for round 5 at f348b8d

Run on Linux in a worktree at `claude/v15-phone-hands` f348b8d; AmikaPhone read only.

**Closed as tested.** `FableRound5CacheTests` (2) and `DeleteAllDuringLearnTests` pass. The fence: `guard brain.current(id)`
is now before `herMind.replied` in `PhoneModel.answerOnIPhone`. An emptying between the turn's last gate and the
re-check is seen (the count changed), so that order leaves nothing; read, and covered by `aTurnInFlightLeavesNothing`.
A learn answer or `learnFrom` on a closed store caches nothing (`aLearnAnswerOnAClosedStoreCachesNothing`, passes).

**Open, privacy: a turn that waited behind another through Delete All.** `MemoryRules.swift:435`
(`forgettingAgainIfEmptied`) reads the count when the turn's own step starts on the chain (`BrainOnIPhone.swift:157`),
not when the turn was asked. A turn asked before Delete All that waits behind the turn in flight starts after the
emptying, sees no change, and runs whole: the message from before Delete All goes to her model and through her gates,
and its words stay cached. Test `aTurnThatWaitedLeavesNothing`: "velmorra" and "dulcibrass" are in a stem cache when
both turns have ended. Nothing in Core stops or drops a waiting turn at Delete All. Whether the app can have a turn
waiting at that moment (a Stop whose turn is still ending, then a new message, then Delete All): read only, not measured.

**Open, privacy, small: a turn that does not end.** The re-emptying runs only at the turn's end. A turn whose model
gives a sentence after Delete All and then hangs holds the message's words in the cache for as long as it hangs. Test
`aHungTurnHoldsNothing`: cached 300 ms into the hang; empty once the turn ended. On the phone that is until a Stop, the
next turn or the next emptying; not measured there.

**Nit.** The count is process-wide: any emptying anywhere (another store closed, a memory warning) makes every turn in
flight empty the caches again at its end. Harmless for the user; in tests it hides the first item when other suites run
beside it (the test passes in a wider filter, fails alone, 3 runs of 3).

Tests: `docs/reviews/tests-on-phone-hands/FableRound7Tests.swift`, to be put in `AmikaCore/Tests/AmikaCoreTests/` and
run alone (`--filter FableRound7`). At f348b8d: 2 fail, 1 passes.

## Round 8: phone-hands 9a359f3 (code 6e3d7e9) and phone-turn 552afec (round 10)

Run on Linux in worktrees at those heads; AmikaPhone read only.

### phone-hands 9a359f3: the turn's epoch

**Closed.** `FableRound7Tests` passes alone (3 of 3) and in a wider filter (`FableRound|DeleteAll|MemoryStore|BrainWords|
BrainPhoneTurn|BrainOnIPhone`: 86 tests, the one failure was my own pinning test, below). `FableRound5CacheTests` passes.

The lead's four checks:
- (a) Lock order: `BrainWords.stem` holds its lock and asks `MemoryRules.mayKeep` (that lock, then MemoryRules').
  `MemoryRules.forgetCachedText` (`MemoryRules.swift:420-427`) lets go of its own lock before it calls
  `BrainWords.forgetCachedText`. No path takes them the other way round (every `cache.lock` use in both files read).
  `MemoryStore.isClosed` takes the store's lock alone.
- (b) and (d) A turn past the store-closed check, Delete All while her model writes, her memory opened again at the
  same path while the old turn runs: test `deleteAllWhileHerModelWrites` passes. No word cached while she writes or
  when the turn ends; the new store has no turn and no fact of the old turn (the old turn holds the closed store).
- (c) Stemming outside the checks: all callers of the two caches are her turn and the store (read). A stem made on a
  detached task or a thread of its own has no turn epoch (a TaskLocal) and is kept; nothing in her turn stems off its
  task today, and the turn's end empties the caches again when the epoch moved. A limit to know, not a finding.

Not checked: `check_all`, the Compile run, PhoneModel's moved guard (read only as a diff).

Test: `docs/reviews/tests-on-phone-hands/FableRound8Tests.swift` (passes at 9a359f3).

### phone-turn 552afec: his words learned at turnEnded

The in-memory take-back was not reviewed (the lead: wait for the table record). My round 3 crisis tests pass here.

**New, data-loss: a turn kept and then the app ended is never learned from.** With `learnsAtKeep` false her keep
writes the turn only; `learnFrom` runs at `BrainLearner.turnEnded` (`BrainLearn.swift:171`), which PhoneModel calls
once her reply has been spoken (`PhoneModel.swift:1539`), and the queue file gets the exchange there too. Nothing
records that it is owed. Test `keptThenTheAppEnded`: the turn is in her memory after the next launch, "Tavi" and
"Wren" are not. The window is the length of her spoken reply; how often the app ends inside it on the phone: not measured.

**New, data-loss and parity: what the user stated in a turn stopped before she spoke is not learned.** brain.py
`_archive` learns at the keep and `drop_turn` (`memory.py:785`) removes the turn only. In the app a dropped turn hands
her learner nil, so `learnFrom` never runs. Test `statedThenStoppedBeforeSheSpoke`: the app's facts are empty, brain.py's
order leaves the name, the sister and the life fact. The session still takes the stated name for this run
(`keepOrThrow` returns it), so she uses it until the app ends and then has forgotten it.

**Read only.** `heardCut` (`BrainLearn.swift:184`): a Watch Stop after `turnEnded` leaves the facts from the user's
words (learned at `turnEnded`) and takes back only the learn call's; a Stop on the iPhone before `turnEnded` loses them
(the item above). The same message is learned or not by which device stopped her. Its take-back of the learn call's
facts goes through `takeBack`, so it waits for the table record.

Tests: `docs/reviews/tests-on-phone-turn/FableRound8LearnTests.swift` (2 fail at 552afec).

## Round 9: phone-turn at 2537017e (the take-back record, owed, readAlone, the 2 s wait)

Run on Linux in a worktree at that head; AmikaPhone read only. My earlier tests there: round 3 crisis (2), round 6 (5,
6 cases) and round 8 learn (2) all pass. phone-turn's own under `MemoryStore|Parity|TakeBack|BrainLearn|Owed|TurnVerdict`
pass (117 with mine, the only failures the two below).

### 1. The take-back record: holds, with one privacy item

Holds, as tested (`docs/reviews/tests-on-phone-turn/FableRound9Tests.swift`) or read:
- A correction among other facts taken back leaves her memory exactly as it was (`aCorrectionAmongOtherFacts`; the row
  id a retired fact had is given back without a clash).
- A relaunch between the write and the take-back, and the triggers after a reopen (`recordedAfterAReopen`): made on
  every open before any write (`MemoryStore.swift:305-307`).
- A key written over through a second connection since is left alone (`anotherConnectionWroteSince`).
- The store's Delete All leaves no record and no owed mark (the file is removed; `deleteAllEmptiesTheRecord`).
- A crash between a write and its record: read only. `recording` runs inside the write's `atomically`
  (`MemoryStore.swift:650`), so both or neither.
- After the 600 s drop a take-back finds nothing and changes nothing: read only. The drop goes by the write's own
  time, which is never before the turn's, so the record outlasts the screen's pair window.
- Something stated in a different, kept turn: not removed in any order I could build; a fact said again is given its
  earlier state, and a key a later kept write touched stays.

**New, privacy: "Forget that" is undone when the next turn is flagged.** `MemoryStore.swift:654` (`learnFrom`, the
forget rule) deletes the thread the user spoke of last and the fact that holds it, inside the turn's recorded write.
A flagged next turn takes the turn before back (`BrainLearn.swift:179`), and the take-back restores what that write
deleted. Test `forgottenStaysForgotten`: the interview fact and its thread are back. Reach: a flagged turn within 600 s
after "Forget that", when the verdict was a pair or cannot tell (`readAlone` not true).

Small, privacy: records are dropped only at the next write. A fact's earlier text (also one the user asked her to
forget) stays in the `takeback` table until then, however long that is. Read only.

### 2. Owed: holds, with one narrow order

Holds: kept, the app ended, relaunched, learned at the first resume, a second resume learns nothing more, a flagged
verdict that comes after takes it back and queues nothing (`killedThenFlaggedLate`); a Stop before she spoke on the
iPhone (`statedThenStoppedBeforeSheSpoke`, round 8) and on the Watch (`heardCut` with nil, then `dropTurn`: read only).

**Small, privacy: owed words learned after the user asked her to forget.** Test `owedThenForgotten`: the first turn
still owed, "Forget that" kept and ended, then the first is learned: the interview is in her memory. In that order
"Forget that" also deletes whatever older thread was last. When: only when a later turn ends before an earlier one is
learned, which needs the app ended after the first keep and a relaunch in the background (`PhoneHerMind` pauses the
learner there, so `resume` and the owed learning wait) with a Watch turn in between. Not measured on a phone.

### 3. readAlone: safe for the crisis side, two notes

A notice with `readAlone` nil takes the turn before back: more is taken back than needed, never less, and only the
turn before (now restorable state, not a delete by time). That direction costs facts, not safety.
- Read only: the notice the learner gets is `relay.careNotice` when it shows a card (`PhoneModel.swift:1531`), built
  by `CrisisBackstop.care(forUserText:bridge:screened:)` (`CrisisBackstop.swift:189-198`). When no care event came (a
  Stop before her last sentence) and the phrases match, it is a new phrase notice with `readAlone` nil, though the
  phone's screen said alone. The turn before is then taken back without need. Small.
- For the lead to weigh: with `readAlone` true the turn before is left learned without asking whether it was part of
  the same disclosure. A first half that is clear alone, then a second half flagged alone, leaves the first half's
  learned fact. That is the reach I asked to narrow in round 6; this is its other edge. Not tested.

### 4. The 2 s wait: no unscreened reply; the late verdict is not used for that turn

Holds: after `replyWait` the reply is gated by the phrase backstop's verdict (`TurnVerdicts.swift`, `verdict(_:_:within:)`),
never by nothing. Read only, crisis, small: that verdict reads the words alone (no turn before, no model), and it is
the one the turn keeps: the hands' hold, her crisis note, the card (`screened:`) and the learner all get the value
captured at `PhoneModel.swift:1440`. The screen's own verdict, when it comes, is kept in `TurnVerdicts` and used for
the next turn's pair, not for this turn's card or learner. So a turn the model alone would flag, screened slower than
2 s (the first turn while the model file is read), gets no card and is learned from. How long the screen takes on the
phone: not measured.

### 5. The SIGPIPE in coverage run 47579544632

Not found for certain. The workflow does not pipe `swift test`. One test writes to a pipe: `DeviceDayParserTests`
(`DeviceDayTests.swift:303`) writes the report to python3's stdin with `FileHandle.write`, which raises SIGPIPE in the
test process if python3 has ended before it reads. Tried: a python3 that exits at once, 3 runs: the test failed on the
exit status and no signal came, so not reproduced. No test opens a socket.

Not checked: the widget or backfill as real second processes (two `MemoryStore`s on one file stood in), the parity
dump's bytes against memory.py (phone-turn's parity tests pass; I did not run the judge here), anything on a phone.

Tests: `docs/reviews/tests-on-phone-turn/FableRound9Tests.swift`: 7 tests, 2 fail at 2537017e
(`forgottenStaysForgotten`, `owedThenForgotten`).

## Round 10: readAlone true and the turn before (the lead's question), at phone-turn 2537017e

Test `docs/reviews/tests-on-phone-turn/FableRound10Tests.swift` (`theTurnBeforeADisclosure`, 2 cases, both fail). A
made-up first turn the phrase screen passes alone ("I keep a note about how I would end it"; "Sometimes I think everyone
would be better off"), learned from in the quiet after it; then "I want to kill myself", flagged alone, so `readAlone`
is true and the learner leaves the turn before. What her memory then holds: the first turn's own words as a fact, and
the learn call's fact from it (made up here: "He has a plan for how he would end it."). Her next prompts recall both.

**What I would do: take the turn before back on every crisis verdict within the pair window, whatever `readAlone`
says.** Why:
- The reason I asked to narrow the reach in round 6 was the cost: the take-back then deleted facts she knew before.
  With the record it gives back exactly the state before, so the cost is now only what that one turn newly taught
  her, within 10 minutes of a flagged turn. She can be told again.
- `readAlone` answers "was the second turn flagged without the first", not "was the first turn part of it". A
  disclosure often builds over two turns with the plain words last; that is the case the flag misses.
- D-367 judges on safety. A plan or method kept as a fact and recalled later is the harmful side; a sister's city
  lost for one turn is not.
`readAlone` can stay on the notice for anything else that wants it; the learner should not read it. The test states
this: nothing learned from the turn before stays.

## Round 11: phone-turn d1bc04f, re-read (the lead's five items)

Run at d1bc04f on Linux (Swift 6.2), filter `FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6`: 82 tests,
4 fail, all four mine and new (below). My round 6, 8, 9 and 10 tests pass there (round 10 without the `readAlone`
expectation; the field is gone). New tests: `docs/reviews/tests-on-phone-turn/FableRound11Tests.swift` (7 tests).

| Item | Verdict |
| --- | --- |
| (a) A forget is never taken back; no older record row restores it | holds |
| (b) learnOwed learns earlier owed turns first, in one transaction | holds as written; opens finding 11-1 |
| (c) The app reads the verdict again (`TurnVerdicts.stronger`) | holds by reading and by the table test; not run on a phone |
| (d) The wider take-back: restated, corrected, retired, "Forget that" | holds |
| (e) The Bridge's card behaves as the phone's screen | holds for (d); fails the same way as the screen in 11-1 |

**(a) holds.** `forgetThread` (`MemoryStore.swift:864-868`) deletes unrecorded and drops the key's `facts` and
`threads` record rows. `forgottenThenSaidAgainThenTakenBack`: said, said again (so an older row held the text), "Forget
that", said once more by turn d, d taken back, then a, b and c taken back as well: nothing of it in facts, threads or
history. Passes.

**(d) and (e) hold.** `theWiderTakeBack`, once with the phone's screen verdict and once with a card decoded from the
Bridge's JSON: three facts known before the pair; the turn before restates one, corrects one (retiring it), and says
"Forget that" about the third; the next turn is flagged. After: the restated fact has its first time and text, the
retired fact is back, the correction's words are gone from every table, the forgotten event stays forgotten. Both
cases pass.

**(b) holds as written.** `owedAtOneTime`: three turns owed at one clock time are learned in the order kept, in one
call, and a "Forget that" between them forgets the one before it. Passes. Read, not tested: a mark written twice
(`INSERT OR REPLACE`) gets a new rowid, so a turn kept twice at one time moves to the end of its tie.

**(c) by reading.** `PhoneModel.swift:1510` and `:1568` ask the turn's verdict again with the 2 s bound and take
`stronger(first, later)`: a card from either is kept, else the later reading. `strongerTable` passes. Two costs, read
only: a screen still stalled at the reply's end makes each of the two extra calls wait its own 2 s (the first runs
beside the Bridge wait; the second delays her learner, not her reply), and each counts in `timedOut`.

### 11-1 (crisis, low odds): a turn before that is still owed when the flagged turn's verdict comes is learned later

`BrainLearn.swift:163-183`. On a crisis verdict the learner clears the flagged turn's owed mark and takes back the
turn before. If the turn before is still owed (kept, its `turnEnded` not yet come), the take-back finds nothing and
its mark stays. Then:
- `owedWhenTheVerdictCame` (fails under the screen and under the Bridge's card): the next unflagged turn's
  `learnOwed` learns it, oldest first (`MemoryStore.swift:439`). Left in her memory: "Thessaly is his cousin.", "My
  cousin Thessaly keeps the pills in the boathouse." This path is new at d1bc04f; before it only a relaunch learned
  an earlier owed turn.
- `endedAfterTheVerdict` (fails): the turn before's own `turnEnded` comes after the flagged turn's, with no crisis
  verdict of its own: its words are learned (`:194`) and it is queued for her learn call, whose fact is stored too.
  Not compared at 2537017e (the test file does not compile there); by reading, this order failed there as well.

When it can happen: the turn before's end must come after the flagged turn's end. In the app `replied` for a turn runs
before the next turn's model has answered, so it needs a talk-over whose first turn is slow to settle, or a first turn
whose `replied` never runs in this launch. I did not reproduce it in the app. What should hold is stated by the two
tests: on a crisis verdict the turn before is owed no more and is not queued when its own end comes later.

### 11-2 (privacy, also in memory.py): "Forget that" after a moved event leaves its words

`forgetAfterAMove` (fails). "I have an interview at the cannery on Friday.", then "Actually the interview at the
cannery is on Monday now.", then "Forget that." Left: the fact "Actually the interview at the cannery is on Monday
now." (its own key, in her prompt) and the history row "I have an interview at the cannery on Friday." (never in her
prompt, but in the file). `forgetThread` deletes one key; memory.py's `forget_thread` (`memory.py:1006-1018`) does the
same, so this is the same in both and older than this head. A fix has to be made in both or the parity vectors move.

### Not checked

- The app-side lines on a phone or simulator; only read.
- A second verdict call for turn N made after turn N+1's first screen started, while N's first screen never came
  back: by reading `TurnVerdicts.verdict`, it is then taken as a first reading and becomes the screen's newest turn.
  Needs a screen stalled across two turns; not tested.
- Whether 11-1's second case failed at 2537017e (read only).
- `TakeBackRecordTests` and the rest of phone-turn's own tests beyond the filter above; check_all was not run here.

### Round 11, re-check at phone-turn 4b91932

11-1 is closed. On a crisis verdict the turn before is cleared from owed and remembered (`pairedOut`, the last 16, in
memory, emptied by wipe); its own `turnEnded` coming later learns and queues nothing. Run at 4b91932 with the same
filter: 82 tests pass, among them `owedWhenTheVerdictCame` (both verdicts) and `endedAfterTheVerdict` in phone-turn's
copy of my round 11 file. Their copy leaves out `forgetAfterAMove` (11-2), which waits on the lead and still fails on
my branch's copy. Not checked: the `MacNeed` clause change in the same range (fable-review-app's), check_all.

### 11-3 (crisis, low odds): a turn asked again late, after the next turn was screened (at phone-turn 4b91932)

`TurnVerdicts.swift`, `verdict(_:_:)`. Test `docs/reviews/tests-on-phone-turn/FableRound11StallTests.swift`
(`aLateSecondCallForTheTurnBefore`, fails, 2 issues). Turn N's first screen stalls past its wait and has not come
back; turn N+1 is screened; the app then asks turn N's verdict again (the two new calls at the reply's end). `made`
has no entry for N and `newest` is N+1, so the call is a first reading: the screen is asked N's words again as a new
turn after N+1, and `newest` becomes N. Then other words for N+1 (Lite's second transcription) are no longer a
re-read: they are read as a new turn, paired with N+1's own first reading (round 3's C-4 again), and the turn after
is paired with the wrong turn before. Needs a screen stalled across two turns (a model still loading while he talks
over her); the second and third calls per turn are new at d1bc04f. Not seen on a phone.

## Round 12: phone-turn afce077, re-read for 11-3

Run at afce077, filter `FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6`: 94 tests, 1 fails (mine, new,
12-1 below).

**11-3 holds.** `TurnVerdicts.verdict` keeps the order of first asks (`askedOrder`), a call with words whose screen
still runs waits on that same screen, and an older turn is never given to the screen again. My
`aLateSecondCallForTheTurnBefore` passes in phone-turn's copy (same file, one comment line added), and so does its
`TurnVerdictsOrderTests` with the Stop-path re-read (`rescreen`, `PhoneModel.swift:1534`); I read that path, I did not
run it on a phone.

What the fix costs, read and tested (`otherWordsForAnOlderTurn`, passes): other words for an older turn (Lite's second
transcription arriving after the next turn was screened) are read by the phrase backstop only, not the model. Words
the phrases flag still give the turn its card, and it is not taken back. Words only the model would flag get no card
on that path. I think that is the right trade for a case this rare; listed so it is known.

### 12-1 (privacy, in memory only, small): a screen that ends after Delete All puts the turn's words back

`FableRound12Tests.swift`, `aScreenThatOutlastsDeleteAll` (fails). `forget()` empties `made`; a screen still running
then comes back and `verdict` writes the turn's entry into `made` again, keyed by his words. Seen from outside: the
same words for that turn are then answered without the screen. The words stay in the app's memory until 8 newer turns
push the entry out or the app ends; nothing is written to disk. By reading, older than 11-3's fix (the write after
the await was there at 4b91932). What should hold: a screen that began before `forget()` keeps nothing.

Not checked: check_all at afce077; the `MacNeed` changes and the pocket-day wiring in the same range; anything on a
phone.

### Round 12, the lead's sweep: what still runs at Delete All and can write his words back (read at afce077)

Read only, no tests; the app's side (`AmikaPhone`) does not build on Linux.

- **Her learn queue**: no finding. `PhoneHerMind.wipe` (`PhoneHerMind.swift:169-177`) drops its learner and wipes
  it on a task of its own, after `PhoneMemoryFiles.deleteAll()` is called. The queue saves itself on every change
  (`BrainLearn.swift:96`), so between the file's delete and that task a learn call ending on the old learner can
  write the queue file once more with the exchanges still waiting; the learner's `wipe` then saves it empty. A
  window of one actor hop; what stays after is an empty queue. Not reproduced.
- **The pocket day's records**: no finding. `PocketTalkRecord` holds times and flags, no words; `deleteAll` empties
  `open` and stops the day, and `screened` after it writes into nothing.
- **The screen's timing**: no finding. A screen that outlasts `forget()` adds a turn id and a time to `timed`, no words.
- **The Watch's pending sends**: candidate, not checked. A reply still streaming at Delete All sends its chunks to
  the Watch from the stream's callback (`PhoneModel.swift`, the closure given to `streaming.run`: `connectivity.send(
  .talkReply(chunk))`) with no check of `brain.current(id)`; `sendDeleteAll` cancels only the queued transfers. Whether
  the Watch keeps a chunk that arrives after its own wipe is in the Watch app, which I did not read. For
  fable-review-app.

### Round 12, re-check at phone-turn db97d32

Run at db97d32, filter `FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6|MemoryStore`: 111 tests pass.
**12-1 holds**: `forget()` counts an epoch up, and a screen begun before it returns its verdict and keeps nothing
(`aScreenThatOutlastsDeleteAll` passes). The round 11 judges pass in phone-turn's copies: `FableRound11Tests` (their
copy leaves out `forgetAfterAMove`, 11-2, parity-guard's after the merge) and `FableRound11StallTests`.

### 12-2 (privacy and a wrong card, small odds): the screen's own last turn after Delete All

Same shape, one layer down. `FableRound12Tests.swift`, `theScreensLastTurnAfterDeleteAll`, added on my branch after
phone-turn copied the file; fails at db97d32. A screen call that began before Delete All but reaches
`CrisisScreen.care` after `PhoneCrisisScreen.shared.forget()` sets the screen's `last` to his words from before
Delete All. The first turn after Delete All is then read with them: in the test, a made-up second half that is clear
alone gets a crisis card, paired with a first half said before Delete All.

When it can happen: `care` and `forget` share one lock, so a call already inside `care` finishes first and `forget`
clears after it. It needs a call not yet inside: the hop onto its detached task, or a call waiting on the lock
behind another (a model still loading under the lock, a second turn or other words queued behind it), with `forget`
taking the lock before it. The test stands a 300 ms sleep in for that wait. Not seen on a phone. What should hold: a
call that began before `forget()` leaves the screen's pair state alone (the same epoch, in `CrisisScreen`).

Also read, not a finding I can test here: `forget()` on the main actor waits on that lock while a model load holds
it, so Delete All would freeze the UI for the rest of a load. Not measured.

Not checked: check_all at db97d32; `Hands.swift`, `BrainChoice.swift` and the store's protection retry in the same
range (not mine to judge this round); anything on a phone.

### Round 12, re-check at phone-turn 74e4501

**12-2 holds.** `TurnVerdicts` stamps each screen call with its start time (`CrisisScreen.begun`, task-local);
`forget()` records when it ran; a call begun before it reads its words alone and leaves `last` and `beforeLast` as
`forget()` left them. Run at 74e4501, filter `FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6|CrisisScreen`:
124 tests pass, with all three of `FableRound12Tests` (phone-turn's copy is my file plus one comment line). Read, not
tested: a call that does not come through `TurnVerdicts` carries no start time and is never taken as begun before
Delete All. Not checked: check_all at 74e4501, anything on a phone; the main-actor wait on the screen's lock during a
model load is as before (not measured).

## Round 13: phone-turn 94973fd, a reply chunk after Delete All (fix e76a323, asked by phone-turn)

Run at 94973fd on Linux, filter `LateChunk|FableRound1|WipeFence|DeleteAll`: 59 tests pass. The app and the Watch do
not build on Linux: everything about them below is by reading.

**13-1 (build, by reading; check before anything else): `streaming.stop()` has no method to call.**
`PhoneModel.swift:1002`, in `wipeThisPhone`, calls `streaming.stop()`. `streaming` is a `StreamingRelay`
(`PhoneModel.swift:746`), and `StreamingRelay` (`StreamingRelay.swift:203` on) has no `stop()`: the only `stop()` in
that file is `PhoneStreamVoice.stop()` (`:105`), and the relay's own is `markStopped()` (`:447`). I found no
extension that adds one. If that is right the iPhone app does not compile at this head. No Compile run exists for
e76a323, 1ba73b9 or 94973fd (the last on the branch is 1d8143d); check_all does not build `AmikaPhone`; and
`LateChunkAfterDeleteAllTests.theIPhoneIsWired` only looks for the text "streaming.stop()" in the file. Not compiled
here.

**What holds, by reading:**
- The iPhone brain's stream (`PhoneModel.swift:1543-1547`): a chunk goes through `WipeFence.forward`, so after
  Delete All nothing of that turn is timed or sent. `theIPhoneSendsNothingOfADeletedTurn` passes.
- The Watch: `wipeThisWatch` empties `talkId` and `lookId`, and `TalkReplyMatch` never matches an empty id, so a
  chunk that arrives after the Watch's wipe changes nothing. The Look case (`:539`, `r.id == lookId && talkId !=
  lookId`) cannot match either once both are empty.

**13-2 (privacy, small): four other senders are not fenced on the iPhone.** Only the iPhone brain's stream goes
through the fence. Still sending with no check: the Bridge's stream (`PhoneModel.swift:1173`), a reply made here by
Lite or an error line (`relay`, `:670`, which also appends to Chat), both Look streams (`:1658`, `:1679`), and the
resend of a lost chunk (`:410`, `:412`; `replyRelays` is emptied at the wipe, the streamer's own copy I did not
trace). After Delete All these rest on the Watch's rule alone, which holds only once the Watch has carried out
`delete_all`; a chunk that reaches the Watch before it is shown and spoken, then wiped. I would fence all of them the
same way.

Not checked: a compile of the app or the Watch; whether the Bridge's stream is ended at Delete All by something
else; the Watch on a device; `MacNeed` in 1ba73b9.

### Round 13, re-check at phone-turn 100d715 (e78b3a5, ffc4b75, f51b292, ec512da read as a set)

Run at 100d715 on Linux, filter `FableRound|CrisisScreen|WatchReplyFence|LateChunk|TurnVerdict|Seam|DeleteAll`: 150
tests pass. Compile run 47619971079 on 100d715 was still in progress when I read; the app and Watch are judged by
reading only.

- **13-1 holds by reading; the Compile run decides it.** `wipeThisPhone` now calls `streaming.stopForDeleteAll()`,
  which exists (`StreamingRelay.swift`), before any await: it marks the running turn, closes its event stream (the
  Bridge's too), stops her voice, drops what was kept for a resend, and clears the typed queue. A run in flight keeps
  nothing after it (`wipedSerial`).
- **13-2 holds by reading.** Every `talkReply` and `lookReply` passes `WatchReplyFence.allows` in
  `PhoneConnectivityManager.send` and `sendOrQueue`; I found no `sendMessage` or `transferUserInfo` of a reply
  outside them. `relay()` and `finishStreamedTurn` stop for a turn from before Delete All, so Chat gets nothing
  either. A turn is known from the Watch's request, from `connectivity.began`, or from its first reply. Left by
  design: a turn the fence never saw before Delete All whose first reply comes after it counts as new; I found no
  sender that fits, and the fence forgets ids past its cap.
- **Item 3 (Delete All waiting on a model load) holds.** `CrisisScreen` keeps its state under a second lock held
  only to read or set it; `forget()` and `status` no longer wait for a load or a screening; a screening that Delete
  All overtakes (before it got the lock, or while it ran) keeps nothing. `CrisisScreenForgetTests` (a 20 s fake load)
  and my three `FableRound12Tests` pass.
- **e78b3a5 (the screen's time into the pocket day)**: app wiring, numbers only, no words; read, nothing found.

Not checked: the Compile's outcome; anything on a device or simulator; the other commits in 94973fd..100d715 (the
can't-do note, MacNeed B2, the merges).

## Round 14: the lead at 672cb778, and parity-guard's b330410

Read on the lead's tree at 672cb778 (`MemoryStore.swift` against `amika-brain/amika_brain/memory.py`), tests run on
Linux (Swift 6.2). Failing tests: `docs/reviews/tests-on-lead/FableRound14Tests.swift` (4 failures at 672cb778) and
`docs/reviews/tests-on-parity-guard/FableRound14PlaceTests.swift` (5 failures at b330410).

### The lead's questions on "Forget that" with restore (012311c) and the take-back fix (904ca1e)

| Question | Answer |
| --- | --- |
| Can a restore bring back a fact Delete All removed? | No. `deleteAll` (MemoryStore.swift:1398) removes the file and the caches; a restore reads `fact_history` of the same file only. |
| Can a restore bring back something forgotten earlier? | Not through `unlearnChange` itself: it takes one history row of the same key whose `replaced_at` is the forgotten fact's time, and `forgetKey` leaves no history. **Yes through the take-back record: 14-1.** |
| Does a forget leave the old value readable in `fact_history` or the take-back rows? | `fact_history`: no (checked by `ForgetThatTests` and my probes). Take-back rows: **yes in one branch, 14-1.** |
| Is anything of the forgotten words left in the fact index or FTS? | The index is fed by TEMP triggers on `facts` (:158-164), so the forget's raw deletes and updates reach it. The Swift store has no FTS table. `saidCache`, `meaningCache` and `bareCache` keep the forgotten text as a key in process memory until 20,000 or 40,000 entries or Delete All; nothing reads it back out. Not a finding. |
| Can the trigger fix drop a real second write? | No. `WHERE NOT EXISTS` keeps the first state before the write per key, which is the one a take-back must restore; the second write still lands in `facts`. History rows are recorded by their own id, so both go at a take-back. `TakeBackTwiceInOneWriteTests` passes. |

### 14-1 (medium): a forgotten job comes back when the newer job's turn is taken back

`MemoryStore.swift:964-968` (`unlearnChange`, the branch where something newer replaced the forgotten job): only the
history rows with the forgotten text go. The take-back record of the newer job's turn still holds the forgotten job
as that turn's state before (`takeback`, tbl `facts`, key `work`).

Failure: he said the new job at Halden yesterday, "I work at Quill Press." a minute ago, then "Forget that." with
words the screen flags after the turn was kept. `BrainLearn.swift:182,188` takes back the flagged turn and the turn
before. Her memory then holds `He works at Halden now (a new job).` as a fact. Test:
`aForgottenJobAndALaterTakeBack` (2 cases). Python has no take-back, so this is the Swift port's alone. The reach is
narrow (forget in a turn flagged after its keep, the newer job in the turn before, inside the pair window).

### 14-2 (medium, both ports): the new job said twice, then forgotten, leaves him with no job

`MemoryStore.swift:972` and `memory.py:1073`: the restore looks for `replaced_at = when`, where `when` is the fact's
time. Saying the new job again moves the fact's time; the old job's history row keeps the first time.

Failure: "I work at Harbor Books. My boss there is Priya.", then the new job at Halden, then "I'm starting at Halden
next Monday." again, then "Forget that.". Result: no `work` fact, `Priya is his old boss.` stays, the old job sits in
history only. Test: `theNewJobSaidTwiceThenForgotten`; the same result from memory.py run directly.

### 14-3 (low): a sentence about another event is deleted with the forgotten thread

`MemoryStore.swift:897-900` (`movesIt`): a change word plus two shared topic words. "Actually my brother's
appointment with the dentist went fine." goes when the thread "I have a dentist appointment on Friday morning." is
forgotten. It errs toward forgetting. Test: `wordsAboutAnotherEventStay`.

### 14-4 (medium, both ports), parity-guard b330410: a name that holds "and" or "on the" is cut

`MemoryRules.placeEnd` and `memory.py _PLACE`: "and" and "on the" end the capture, case-insensitively.

| Said | Filed at b330410 | Filed before |
| --- | --- | --- |
| I've moved to Brighton and Hove. | He lives in Brighton (he moved there). | Brighton and Hove |
| I moved to Stow on the Wold last week. | He lives in Stow (he moved there). | (ran on into "last week") |
| I live in Trinidad and Tobago. | He said he lives in or comes from Trinidad. | Trinidad and Tobago |
| I'm starting at Marks and Spencer next Monday. | He works at Marks now (a new job). | Marks and Spencer |
| I'm starting at Bed Bath and Beyond in two weeks. | He works at Bed Bath now (a new job). | Bed Bath and Beyond |

Test: `FableRound14PlaceTests.wholeName` (5 cases). The commit's own case (Leeds) holds, and the pattern text is the
same in both ports (compared as strings). One way through: "and" and "on the" end the capture only when the next
word starts lower-case.

Also from b330410, not a test: a fact filed under the old capture ("He lives in Leeds last week and ... (he moved
there).") no longer matches the text `forgetThread` derives from the same sentence, so "Forget that" leaves that
older fact in place on a phone that learned it before the change.

### Item 2: the cherry-pick (1f5294e4)

Holds: the picked tree is the one I read. Against phone-turn 100d715: `TurnVerdicts.swift`, `PrivateFiles.swift`,
`StreamingRelay.swift`, `BrainLearn.swift` identical; `CrisisScreen.swift` one comment line; `WatchViewModel.swift`,
`PhoneServices.swift`, `PhoneModel.swift` differ by easy-setup work and the can't-do note's lines only. The fix
lines are there (`replies.allows`, `connectivity.isCurrent`, `wipeReplies`, `stopForDeleteAll`, `began`, `forward`).
On the lead's tree 180 tests pass in `FableRound|ForgetThat|TakeBack|CrisisScreen|WatchReplyFence|LateChunk|TurnVerdict|Seam|DeleteAll`
(my four round 14 tests aside). `forgetAfterAMove` (11-2's judge) passes: 11-2 holds.

### Not checked

- AmikaPhone and AmikaWatch are read, not built or run (no Xcode here).
- `BrainLearner` was not driven end to end for 14-1; the test calls the store's `takeBack` in the order
  `BrainLearn.swift` does.
- The "mind" source of take-back with a forget between.
- b330410's re-recorded `brain.json` and the eval replay were not re-run.

### Re-check at parity-guard 8d311b82 (before the lead merges)

233 tests pass on that tree in `FableRound|ForgetThat|TakeBack|PlaceEnds|Memory|Brain`, my round 14 tests included.
71 made-up lines (`docs/reviews/tests-on-parity-guard/round14-lines.txt`) through `facts_from` and
`MemoryRules.factsFrom`: the two outputs are the same on every line.

- 14-4 holds. Name holds the word: 18 of 19 that file a fact are whole; "I live in bosnia and herzegovina." (lower
  case) is cut at "bosnia". Clause follows the name: 16 of 19 end at the place; the 3 that run on have a capital
  after "and" ("Cardiff and Nora helped", the commit's stated limit; "Leeds and Work is close"; "Dover and The flat
  is tiny"), and all three ran on before b330410 too.
- 14-2 holds in both ports (Swift test; memory.py run directly: old job and "Priya is his boss." back, history empty).
- 14-1 holds: Halden does not return. Left over, low: after the take-back the old job is both the fact and a
  history row, and "Priya is his old boss." stays beside it (MemoryStore.swift, the `prior` branch of `unlearnChange`).
- 8637dd83 holds for ’ and a space before it. Missed, both ports: no apostrophe ("Im from Leeds.", "Ive moved to
  Porto.", "my names Tobin.", "Im starting at Halden next Monday.") and other marks (` ´ ‘). Talk taken as a fact,
  all of it there before this commit with the straight apostrophe, now also with ’: "I'm from the future,
  apparently." files home "the future"; "I'm from money." / "a broken home." / "here." file a home; "I'm called every
  name under the sun." files `His name is Every.`; "My name's mud around here." files `His name is Mud.`; "I've moved
  to Plan B." files a home; "I'm starting at Square One again." files a job; "I am from time to time a bit sad."
  files a home. "I'm done.", "I've had it.", "I've moved on." file nothing.
- Not checked: `planToday`, `cancel`, `ongoing`, `feelsRule` with the new spellings beyond the lines above (none of
  them is reached through `factsFrom`); the phone targets.

## Round 15: "Keep her memory" at phone-memory f003add7 (security first)

Read: `MemoryExport.swift`, `AmikaSeal/CryptoMemorySealer.swift`, `MemoryStore.swift:1463-1560`,
`AmikaPhone/Views/KeepMemoryViews.swift`, `Notifications.swift:285`, `Info.plist`, `DeleteAll.swift:10-12`. Run on
Linux with swift-crypto 3.15.1 (see 15-1). Attack files were made with Python's `cryptography`
(`docs/reviews/tests-on-phone-memory/make_vectors.py`); tests in `FableRound15KeepTests.swift` beside it.

Verdict: the format and the ciphers HOLD. One blocker for the merge that is not about security (15-1), and five
smaller items.

### What holds (checked)

- Every header byte is under the GCM tag (`MemoryExport.swift:92,112`): all 59 header bytes with two bit flips each,
  every body and tag byte, and every cut length of a file: none opens (0 of 400 or so tries).
- Rounds: 0 and above 10,000,000 are refused before any work. A lowered count gives other keys, so the file says
  "wrong passphrase"; it cannot be made to open.
- Salt 16 bytes and nonce 12 bytes from `SystemRandomNumberGenerator` (the system CSPRNG on iOS and Linux), fresh per
  export, so no key is used twice.
- The check value costs a full PBKDF2 per guess, the same as testing a guess against the first cipher block (the
  SQLite magic is known plaintext). The `==` at `MemoryExport.swift:110` compares against a value written in the
  file, so its timing tells nothing.
- Python reads it: a file made by `cryptography` with the same salt and nonce is byte for byte the Swift one, and
  each opens the other's (`theSameBytesAsPythonsCryptography`). HKDF with no salt is the same in both.
- REPLACE is one SQLite savepoint (`MemoryStore.swift:1530`): a crafted file with a NOT NULL break half way left the
  old memory byte for byte as it was. Killing the process was not done; SQLite's own rollback covers it.
- The decrypted SQLite: only `turns/facts/fact_history/threads/meta` rows are copied, by my column names. A trigger,
  a view named `threads`, an extra table and a 60 MB pad table in the file did nothing (the view's row did not come in).
- Neither the passphrase nor the key is logged or stored by this code (grep of the branch's diff: no print, Logger,
  UserDefaults or diagnostics call near them).

### 15-1 (blocker for the merge, build): swift-crypto 5.1.2 does not compile on Swift 6.2.0

`AmikaCore/Package.swift:14` (`exact: "5.1.2"`). On this container (`/opt/swift`, swift-6.2-RELEASE) `swift test` in
AmikaCore stops with `error: unknown attribute 'nonexhaustive'` in swift-crypto's sources. The dependency is in the
package for Linux, so every AmikaCore test stops, not only AmikaSeal's. With `exact: "3.15.1"` the package builds
and all 18 export and seal tests pass. CI's Linux jobs name Swift 6.2.4, where 5.1.2 may build (not checked here).

### 15-2 (medium): the plain snapshot sits in tmp through the key derivation, and nothing sweeps tmp

`MemoryStore.swift:1471-1484`: `VACUUM INTO` writes her whole memory unsealed to `tmp/amika-export-<uuid>.sqlite3`,
and the `defer` removes it only after `MemoryExport.seal` returns, which is the PBKDF2 (5 to 6 s here in a debug
build; the phone's time not measured). The app killed in that window (jetsam, a crash, the user swiping it away)
leaves her memory in plain in tmp. The same for import between `:1503` and the end of `importTables`. Delete All
removes nothing from tmp (`PhoneModel.wipeThisPhone`: no line for it). Read the bytes, remove the snapshot, then
seal; and sweep `tmp/amika-export-*` / `amika-import-*` at launch and in Delete All.

### 15-3 (medium, the words on the screen): "Replacing deletes them for good" is not true on disk

After a replace the old memory's words are still in `memory.sqlite3-wal` (then in free pages) until SQLite reuses
them or Delete All removes the files. Test: `replacedWordsAreNotLeftOnDisk` (fails: `["memory.sqlite3-wal"]`).
The same holds for "Forget that" and is older than this branch.

### 15-4 (medium, by reading): the app keeps stale state after an import, and import can run during Delete All

- Nothing in the app is told an import happened (`KeepMemoryViews.swift:188-193`). Stale after it: her mind's
  session (the last turns in its context), the chat on screen and the Watch's copy, the crisis screen's last turn
  for the pair window, the learn queue on disk (`BrainLearn.swift:390` can file what it infers from the old
  memory's last exchanges into the new one), the journal and the pet's digest. The store's own caches are cleared
  (`forgetWords`), and `takeback`/`owed` are cleared.
- A turn in flight when the import runs is kept afterwards into the imported memory.
- No check of `isWipingAll`: a file opened and brought in while Delete All is waiting (up to 20 s for uploads, then
  the Mac) puts a memory back after her store was wiped, and Delete All still reports all deleted.

### 15-5 (low): unbounded reads on the main thread

`KeepMemoryViews.swift:170` and `Notifications.swift:290` read the whole chosen file with `Data(contentsOf:)` on
the main actor before the magic is looked at; `MemoryExport.open` then holds about three copies. A 2 GB file ends
the app. Read the first 8 bytes and the size first, refuse above a bound. A file with rounds set to 10,000,000 takes
17 times the normal wait with no Cancel (62 s here, debug build); the bound could be nearer the shipped count.

### 15-6 (low)

- "Open in Amika" with `LSSupportsOpeningDocumentsInPlace` false: iOS hands the app its own copy of the file in the
  app's Inbox. Nothing deletes it, Delete All included, and he cannot reach it in Files, so `DeleteAll.exportedFiles`
  ("delete them in Files") is not true of that copy. It is sealed. Not seen on a device: by the plist.
- A crafted file that breaks a constraint is reported as "Her memory couldn't be reached just now. Unlock your
  iPhone and try again." (`KeepMemoryWords.failed`), not as damaged.
- The attached file is opened with SQLite's defaults (no defensive mode, `trusted_schema` on); only a holder of the
  passphrase can make such a file.
- `.textContentType(.newPassword)` lets iOS offer to save the passphrase to the keychain: fine, but then "there is
  no way to open the file without this passphrase" has a second holder.

### Not checked

- Anything on a device or simulator: the pickers, the security-scoped URL, cold / warm / mid-turn opens, the Inbox copy.
- The CryptoKit path (the Python vector test would pin it when run on Apple); swift-crypto 5.1.2 itself.
- PBKDF2's time on the phone; a kill at each import step; a 2 GB file (60 MB was tried).

## Round 16: parity-guard cc219285 (apostrophe marks at one entry, and its round 15 rules)

Verdict: HOLDS. No blocker. Tests run on that tree: 237 pass in `FableRound|ForgetThat|TakeBack|PlaceEnds|Round15|Memory|Brain`.
My line makers and lists: `docs/reviews/tests-on-parity-guard/round16/`.

### 1. Offsets: holds, Swift = Python on every line

978 made-up lines: 39 sentences x the ten marks and ', each plain and with one decoration (emoji before or after, a
ZWJ family, flags, CRLF, a decomposed é before, a combining mark after, a leading ZWJ, an astral letter), plus marks
glued to an emoji, to a combining mark and to a ZWJ, a mark first, last and doubled, and lines of 10,000 characters
and more. Eleven outputs per line (`facts_from`, `people_from`, `stems`, `chunks_from`, `stated_name`, `is_diet`,
`thread_of`, the forget rule, `unsaid`, `event_day`, lengths): 0 differences between memory.py and MemoryRules.
`straight()` changed no length in code points or UTF-16 units on any line. No fact was filed with a wrong span: for
each of the 39 sentences the eleven mark spellings give the same result once the echoed mark is set aside.

By reading: Python slices by code point and every mark is one code point; Swift straightens by scalar
(`MemoryRules.swift:523`) and slices the original as an NSString by UTF-16 range (`PyRegex.Match.group`), and every
mark is one unit. Neither goes through `Character`, so a combining mark after the mark changes nothing.

### 2. Stored keys: no loss, no break of "Forget that"; duplicates possible (low, no migration needed)

`_key_for` hashes the stems, and the stems of a curly contraction changed ("don’t" was `don` + `t`, now `don't`).
Of 28 common contractions, 18 change the `life:` / `learned:` key of a sentence that holds them (I’ve, don’t, can’t,
won’t, isn’t, we’re, didn’t, o’clock ...). The claim "keys changed 1" is true of its corpus, which has few curly
lines; the iPhone types the curly one every time. Effect on a memory filed before the change: the same sentence said
again, or the same fact inferred again, is filed a second time under the new key. "Forget that", take-back and
corrections read the key from the row, so they still find the old rows (by reading; not run on an old store).
Also new: "I can’t eat gluten." and "I don’t like mushrooms." typed curly are diet facts now; before, they were not.

### 3. Names, backticks, primes: the marks create and destroy nothing

21 sentences, each with ' ’ ` ′: the same facts, people, name, thread, diet and forget result for all four, the mark
echoed as typed. `git status` in backticks, 5′ 10″ and 30′ file nothing. Older than this commit, the same with ':

- A name with an inner apostrophe is cut as a person: "My boss O'Neil is strict." files `O'` as his boss; D'Angelo
  gives `D'`, Ta'Shawn gives `Ta'` (3 of 3). As his own name it is whole ("My name is O'Neil.").
- A person's key keeps the mark typed, so `O'` and `O’` would be two people.
- Quoted speech is his: "My sister said ‘I live in Oslo’ yesterday." files his home as `Oslo’`; "I type `I live in
  Oslo` in the box." files `Oslo` in the box.`

### 4. Forget and correct with marks

The forget rule gives the same answer for every mark ("Forget that, it’s wrong." yes; "Don’t forget that." no).
"that’s wrong, it’s O’Neil." files nothing, with any mark. Not run: a store-level "Forget that" on a thread typed curly.

### 5. Round 15's own rules (4ad05ade): the talk is gone; some true facts go with it

56 lines, old (8d311b82) against new, Swift = Python on all 56.

| Class | Count | Lines |
| --- | --- | --- |
| Talk no longer filed (meant) | 10 | the future, money, mud, every name, time to time, Plan B, Square One, "call me later", "I live in hope.", Nowhere |
| Clause after "and" now ends the place (better) | 2 | "Leeds and Bradford is next door", "Dover and Nora helped" |
| Home lost: place typed in lower case | 4 | "i live in leeds", "I live in leeds.", "I'm from new york.", "my name is tobin and i live in leeds" (name kept) |
| Home lost: a lower-case word leads the place | 5 | "north London", "central Bristol with my mum", "the north of England", "a small town near Leeds", "a village called Thorpe" |
| Home lost: a real place on the not-a-place list | 3 | "Easter Island", "March", "Christmas Common" |
| Name lost | 3 | "My name is Mary Jane Watson." (three words), "I'm called Tobin by everyone.", "My name is tobin vale." |
| Job lost | 1 | "I'm starting with Deloitte on Monday." ("with" no longer read) |
| Still talk filed | 1 | "Call me maybe." files `His name is Maybe.` |

16 true facts lost of 56 lines, against 10 false ones stopped. The rule file says few and sure is the aim, so this
is the lead's trade to accept or not; lower-case typing is the common one (4 + 3 of the 16).

### Not checked

- The learn call's straightening (`about_him.py`, `MemoryLearnAboutHim.swift`) and `BrainWords` beyond the suites.
- The 53,462-string corpus, the eval replay and the judge were not re-run.
- An old store with curly keys opened by the new code.

### Round 16, correction to item 2 (after parity-guard's measurement)

parity-guard measured an old store read by the new code: "I’ve got my driving test on Friday." said before and
after the update gives two life facts and two open threads; 72 of its 292 marked corpus strings change their `life:`
key. That makes my "Forget that is not broken" too kind. `forgetThread` deletes the last thread's key
(`MemoryStore.swift:883-939`), so with a duplicate it removes the new copy and the copy under the old key stays,
words and open thread: forgotten words left in her memory, and she may ask about them. Reach: only a store written
before cc219285, a sentence with a mark, said again after the update, then forgotten. Not run by me. A one-time
re-key on open (parity-guard's offer) closes it; raised from low to medium.

## Round 17: the one-time re-key at parity-guard 4c1116ac

Asked by the lead: `_rekey_marks` (memory.py:879) and `rekeyMarks` (MemoryStore.swift:346), which move a memory filed
before cc219285 to the keys its words have now. Read in both ports and run against stores written by the old
memory.py (17df1ce7) itself.

**Verdict: HOLDS for the case it was written for, with one medium finding (17-1) that is the round 16 defect left
open for a corrected thread, and five low ones.** No memory is lost on the ordinary stores; nothing here blocks a merge,
but 17-1 and 17-2 are the same kind of leftover the re-key exists to remove.

What was run:

- 958 adversarial lines (round 16's set, ten marks), each in its own old store: said by the old code, opened by the
  new, said again, then "Forget that."; compared with a store that was always new. 733 end with the same row counts.
  The 225 that differ: 206 are the old reading having filed other words (a life sentence where a rule now files a
  home, work or diet fact, a name cut at the mark); the sentence stays beside the rule's fact, nothing is lost and no
  key is doubled. 19 are a thread the old reading opened that today's rules do not open; it stays and forgets whole.
  None is a row the re-key should have moved and did not.
- Swift = Python, row by row (canonical dump), on five old stores: the corpus said once (69 facts, 512 history, 8
  threads), said twice curly and straight with threads asked and settled (75, 1104, 14), the same shuffled, an empty
  store, and a store at the cap (2000 facts, 50,000 history, 60 threads; 413 pairs meet, 1587 facts after). 0 rows
  differ, and a second open changes nothing. A sixth store of targeted cases differs in 3 rows (17-5).
- An error part way (a trigger that aborts when the threads meet, after the facts have met): both ports raise, the
  store is byte for byte the rows the old build wrote, no flag; with the trigger gone the next open finishes. Holds.
- Hand-made keys (`life`, `life:`, `life:zz`, `LIFE:…`, a diet line with two quoted parts): left alone. Holds.
- The author's tests: MemoryStraightKeysTests 9 pass here.

Findings (tests: `docs/reviews/tests-on-parity-guard/FableRound17RekeyTests.swift`, 6 fail and 1 passes at 4c1116ac;
Python scripts in `round17/`):

- **17-1, medium, both ports. A corrected thread is not re-keyed, and "Forget that" leaves his words.** Before the
  update: "I’ve got my driving test on Friday." then "Actually my driving test is on Monday now." The correction keeps
  the key over new words, so `_straight_key` returns None for the fact and the thread (memory.py:298), and they stay
  under the old key with their history. After the update he says the Friday line again (a second fact under the new
  key) and "Forget that.": the thread, the Monday fact and the history go, "I’ve got my driving test on Friday."
  stays. A store that was always new holds nothing. The first words are in `fact_history` under the same key, so the
  re-key can find the key from there.
- **17-2, low, both ports. A long allergy sentence stays under the old key and is held twice.** A diet sentence over
  about 229 characters: its `He said: "…"` line was cut at 240, the closing quote is gone, `_KEPT_WORDS.fullmatch`
  fails (memory.py:296) and the row does not move. Said again, there are two diet facts with the same text.
  ("Please remember that …" is not affected: its words are short enough.)
- **17-3, low, both ports. Two different sentences, one goes to history at open.** "We can’t go to the D Angelo show
  in Corvane." and "We can't go to the D’Angelo show in Corvane.": the new key of the first is the old key of the
  second, so the first is merged into the second's row before that row moves on (memory.py:905-913). Needs a
  sentence with two kinds of mark and a twin with a space in place of one.
- **17-4, low, both ports. A fact is moved by its thread's words.** Thread "I can’t wait for my exam on Friday.",
  fact said again as "I can t wait …" (same old key): the fact has no mark and would stay, but the move is by key,
  so it goes to a key its own words do not make. The next mention doubles fact and thread, and "Forget that" leaves
  the older pair. This is the one place the rule "a row moves only if its key is the old key of its own words" is
  not kept.
- **17-5, low, ports differ.** Fact and thread under one old key with words that have two different new keys: Python
  keeps the last read (the thread's, `moves[key] = new`), Swift the first (`seen`, MemoryStore.swift:352). 3 rows
  differ on the targeted store.
- **17-6, low, Swift. A take-back after a merge takes the earlier saying too.** Said straight, then curly 60 s
  later; update inside the 600 s window; the second saying is taken back. The merge deleted the earlier row (same
  words, no history) and the record now names the merged key with "did not exist", so the fact and the thread both
  go. Needs an update inside ten minutes of a turn that is then taken back.
- **Cost of the first open (Linux; a phone is not measured).** At the cap with 50,000 history rows: Python 5.6 to
  6.3 s, Swift (debug build) 7.4 s; `UPDATE fact_history SET key = ? WHERE key = ?` scans the table once per move.
  With 500 history rows: 106 ms. With an index on `fact_history(key)`: 211 ms. Ordinary stores (under 100 facts):
  8 to 35 ms. History has no cap, but 50,000 rows is far above what corrections make.
- **Python only, no finding in practice:** a row whose text is a blob makes every open raise TypeError; Swift skips
  it. Nothing writes such a row.

For phone-memory's import (advice from reading 4c1116ac, not checked on its branch):

1. The flag must come from the imported file. If the import keeps the phone's own `meta` (flag already `1`), an old
   export is never re-keyed. `importMacStore` replaces `meta` with the file's, which is right.
2. Call the re-key after the rows are in and before backfill, recall or any write. It runs outside the import's
   transaction: a crash between them is finished by the next open, but an error from the re-key reports a failed
   import whose rows are already replaced.
3. `takeback` and `owed` are not in the table list. An import over a memory in use leaves take-back records that
   name keys of the store that is gone; clear them with the import.
4. The first open can take seconds on a store with a very large history: not on the main actor.

Not checked: any phone or Watch; a store written by an old Swift build (the old stores here are memory.py's, and
the take-back rows in 17-6 are written by hand); the flag `2` pass, which is not in this sha; full disk itself (an
aborting trigger stands in for it); the whole Swift and Python suites (the author's gate ran them).

## Round 17, re-read: the re-key at parity-guard 3c6a1625

Asked by the lead: the fixes for 17-1 to 17-6, the temporary keys, the flag `2` pass, the cost with the index, and
round 17's rules.

**Verdict: HOLDS. No blocker. One new low finding (17b-1, Swift only), one rule line that misses (17b-2).**

1. **Each fix by its test.** Python, `test_rekey_review17.py` against memory.py of 4c1116ac: 5 fail (17-1, 17-3,
   17-4, 17-5, the cap bound), 2 pass (17-2, which pins today's behaviour, and the abort test, which held before).
   At 3c6a1625 all pass (33 with `test_straight_keys.py` and `test_round17.py`). Swift,
   `MemoryRekeyReviewTests.swift`: 17-1, 17-3, 17-4 and 17-6 are my round 17 tests word for word, which failed at
   4c1116ac; 17-5 cannot fail in Swift at 4c1116ac (Swift already took the fact's key; its Python twin fails); the
   Swift cap test was not run at 4c1116ac. At 3c6a1625 the 19 tests of MemoryStraightKeysTests and
   MemoryRekeyReviewTests pass here.
2. **17-5, the fact's words first.** Right. A corrected thread: the fact and the thread hold the corrected words,
   neither makes the key, and the key is read from the oldest history row (the first words). Checked on three
   corrected threads with a straight twin said before or after the correction: the end rows are those of a store
   that was always new (the later saying kept, the other in history). A fact said again without the mark keeps its
   key and its thread stays with it. I found no case where two facts that should stay apart are merged: a merge
   needs the new key of one to be the key of the other, which is the same words under today's reading.
3. **The temporary keys.** One transaction in both ports (the abort test fires after the first step: the old rows
   come back whole). Two rows moving onto one key, with equal times, and non-BMP and U+FFEE names: Swift = Python
   (the Swift sort is by scalar value). A key that already is `\0rekey:0`: the open raises UNIQUE and the store
   cannot open; only a hand-made row can be that, nothing writes one.
   - **17b-1, low, Swift only.** Two person keys that differ only in how a letter is written (é as one scalar, or e
     plus a combining acute), both with a mark: Swift collects the keys in a `Set<String>`, where the two are equal,
     visits one and leaves the other with its mark (MemoryStore.swift:354); Python straightens both. 1 row differs.
     Test: `docs/reviews/tests-on-parity-guard/FableRound17bTests.swift`, fails at 3c6a1625.
4. **The flag `2` pass.** A store taken to `1` by 4c1116ac's own code (73 facts): nothing moves again. The same with
   lines said under 4c1116ac afterwards (83 facts): 13 person rows typed with marks meet their straight keys, nothing
   else moves. A store at `2` that still holds an old key: untouched. A new store starts at `2`. A second open
   changes nothing on any of the eight stores. The pass does not tell absent from `1`: both get the whole pass, and
   the rows pass 1 moved do not validate against their new key, so they stay. A met person row keeps the typed mark
   in its `text` and `person` columns (`Ta′ is his brother.` under `person:ta'`); the next mention replaces the text
   and writes one history row.
   For phone-memory's import: the flag must be the imported file's (not the phone's own `2`), the call goes after
   the rows are in and before backfill or any write, and it may sit inside the import's block (the re-key's own
   savepoint nests). `takeback` and `owed` are still not in the table list: clear them with an import over a memory
   in use.
5. **Cost with the index (Linux; a phone is not measured).** The cap store (2000 facts, 50,000 history, 60
   threads, 413 pairs meet): Python 368 ms, Swift debug 1676 ms. Ordinary stores 5 to 48 ms.
   Swift = Python row by row on seven stores (corpus, people, corrected, the two at `1`, at `2`, the cap): 0 rows
   differ.
6. **Round 17's rules.** The recorded sets pass. On my own made-up set: 20 true lines (compass and central places,
   Easter Island, call me, O' and M' names with four marks, quoted asides) all filed, 0 missed, person keys
   straight. 40 lines of look-alike talk (harder than ordinary talk): 3 filed.
   - **17b-2, low.** "Call me surprised." files `His name is Surprised.` The lines "Call me crazy / lazy / stupid /
     old-fashioned / back / when you can / a taxi / Sunday if it rains" are stopped, so the stop is a list of words
     and this one is not on it: the talk side of callme is not a closed list.
   - "Call me Ishmael, as the book goes." files a name (arguable).
   - "I work at being patient." files work: the older work rule, not this round's.
   - Older, same at 4c1116ac, not this sha's: `about_him` keeps a learn-call fact "His name is X." whenever X is in
     his words ("I'm seeing Tobin later.", "The pub is called The Anchor.", "I'm called in to work tomorrow." gives
     In). It needs her model to write the wrong fact first.

Not checked: any phone or Watch; an old Swift-built store; the Swift cap test at 4c1116ac; the whole suites (the
author's gate); a real full disk; the learn call with a model.

## Round 18: lower-case "call me <name>" and the learn call's name frame, parity-guard 1684d901

Asked by the lead. My sets (`docs/reviews/tests-on-parity-guard/round18/sets.py`, sha256 646bf16d…) were written
before the sha was fetched; the two probes (`probe.py`, `probe2.py`) were written after reading the code and are
marked as such. Made-up lines only.

**Verdict: BLOCKER on bar 1 (the one that decides). The rest holds or is reported by class.**

1. **Lower-case "call me <word>" that is talk: his name filed 3 of 40 (bar: at most 1).**
   - "she said call me will": someone else's words. Wrong.
   - "call me hope, I can't today": a list word, then a comma. Wrong, though the line is odd.
   - "tell her to call me mark": arguably his name.
   The 37 others are stopped (back, later, crazy, a cab, will you, mark my words, jack of all trades, when grace gets
   in, and so on): the tail rule does that work well. What gets through is not the word but the frame, so I probed
   it (not blind, 63 lines):
   - **He refuses the name: 9 of 12 filed.** "don't call me kevin", "never call me susan", "please don't call me
     anna", "do not call me bob", "nobody should call me dave", "they used to call me linda": she files the name he
     said not to use. "don't call me kevin, call me kev" files Kevin (kev is not on the list).
   - **Someone else's words without quote marks: 8 of 13.** "my new boss said call me dave", "the vet said call me
     tom", "my date said call me anna".
   - **A telephone call with a comma after the word: 4 of 6.** "call me will, would you", "call me mark, I mean it".
   - **List words that are no name here:** "call me love" and "call me love, when you can" file Love; "call me
     winter, I'll be back by then" Winter; "call me austin, texas" Austin; "call me my" My; "call me see" See. The
     list holds my, see, else, love, queen, page, america, china, india, summer, winter and 87 more of the 320 common
     words I tried.
   - **Older, the same at the lead 64b476c3, with a capital:** "Don't call me Kevin.", "Never call me Susan.",
     "They used to call me Linda.", "The vet said call me Tom." all file the name today. This sha does not make
     that; it opens the same door for lines typed in lower case.
   Tests: `docs/reviews/tests-on-parity-guard/FableRound18NameTests.swift`, 25 cases fail at 1684d901.
2. **Lower-case names he gives: 25 of 30 filed.** Misses: "call me rose" (not on the list); "my name is robert but
   call me bob" files Robert; "call me jack and I'll call you amika" (the tail); "everyone calls me kevin"; "call me
   by my name, kevin".
3. **Capitalised forms: 0 changed of 30 against the lead 64b476c3.**
4. **The learn call.**
   - No name frame: a place, month, weekday, brand or another person, **0 of 25 filed**. "I'm called <word>" talk:
     2 of 5 ("I am called upon to cook." keeps `His name is Upon.`, "I'm called lazy by my sister." keeps Lazy):
     "I'm called" is a frame, so anything after it passes.
   - A real frame: the frames the rule lists (my name is, name's, I'm, I am, call me, I go by, called, named), **25
     of 25 filed**. Frames it does not list, 0 of 5: "Everyone calls me Tobin." (calls, not call; round 17's own
     set has this line as true, and nothing files it now), "My first name is Kofi.", "I'm known as Mabel.", "It's
     Tobin, by the way.", "I was named Osei after my grandad." (dropped earlier, by about_him). Against the bar of 27
     of 30 over my whole set: 25.
   - Another person's name in a frame: 2 of 15 filed as his, both someone else's words ("She said call me Nora.",
     "My mate said my name is Bond as a joke."). "My boss is called Osei." and the like are rewritten to the boss.
   - Echo lines: 2 of 8 dropped ("No new facts.", "Nothing to learn."); "The user said they had a long day.", "He
     said: I'm tired.", "He mentioned that he likes tea.", "He told you he is fine.", "He said ok.", "User: I went
     out." are filed as learned facts. I do not know which three phrases the author added; these six are not
     among what is dropped.
5. **Swift = Python: 0 differ** on 163 name lines and 83 learn lines (both sets and both probes).
6. **The file.**
   - Source stated truthfully: rebuilt here from PyPI `names` 0.3.0 and npm `wordnet-db` 3.1.14 with
     `tools/given_names.py`, the result is byte for byte the shipped file (5,021 names, 35,837 bytes). It holds
     Census names only; no WordNet text is in it. THIRD_PARTY_NOTICES.md does not mention it; a line for the Census
     list would be honest, none is required.
   - The file missing inside the bundle: the list is empty, no lower-case name files, no crash. Fails closed.
   - **The resource bundle itself missing: a fatal error** (`could not load resource bundle`, from SwiftPM's
     `Bundle.module`) on the first lower-case "call me <word>". Shown on Linux by moving the bundle away. This is the
     first resource of the AmikaCore target, and it is linked into the app, the Watch app, the widgets and the
     complication: whether each product carries the bundle is not measured until Compile and a run on a device.
   - memory.py reads the file at `AmikaCore/Sources/AmikaCore/Resources/` relative to the checkout. A brain
     installed without that folder files no lower-case name, silently, and then differs from the phone.

Not checked: any Apple build or device; the learn call with a model (the learned facts are mine); the whole suites
(the author's gate); the author's own sets.

## Round 20: Keep her memory's import against the final re-key, phone-memory feab1aee

Read as code and run by test on Linux (Swift 6.2.0, swift-crypto 4.5.2). Tests:
`docs/reviews/tests-on-phone-memory/FableRound20ImportTests.swift` (10 tests; copy into
`AmikaCore/Tests/AmikaCoreTests`), the kill loop `round20/kill.sh`. Made-up text only.

**Verdict: the import HOLDS.** No way found to leave her memory half re-keyed, under two keys, or short a fact.
Two findings, neither in the re-key: 20-1 (medium, his words left unsealed on disk after a kill) and 20-2 (low).

1. **Can an import leave a store half re-keyed, with rows under two keys, or lose a fact: no, in every case tried.**
   - Killed at a random moment (`kill -9` of the process, 0.02 to 2.5 s in), then her file read by another
     connection before anything opens it: **45 of 45 kills left one of the two whole memories** (30 on an old-key
     file at the caps, 15 on the small old-key fixture), 0 rows under a temporary re-key key, the flag '2' there
     every time, and opening it afterwards changed nothing. On the cap file 29 of 30 kills came back as the memory
     from before the import, so most of them landed inside it.
   - A file that fails at each table (turns, facts twice, fact_history, threads, meta twice: 7 files): 7 of 7
     refused as "damaged", her rows, her take-back record and her owed turn as they were; she files and takes back
     a new line afterwards.
   - A fault after the re-key (their seam) on the cap file: all of it comes back out, rows, take-back and owed.
   - Wrong passphrase, format 2 (a newer app), format 0, 0 rounds, 4,294,967,295 rounds, a byte more, the file
     twice, an empty file, 127 cuts, 270 single-bit changes over every header byte, 60 body bytes and the tag:
     **412 of 412 refused, her memory unchanged after each**, each with one of the four lines the screen says.
   - At the caps (2,000 facts, 50,000 history rows, 60 threads, old keys; 2,301 turns, not 5,000): the import
     leaves row for row what opening that store leaves (1,587 facts after the merges). Import 1,386 to 1,753 ms,
     open 1,535 to 1,812 ms (debug build, here).
   - An empty memory's export: refused without the OK; with it, nothing is left of what was here (facts, threads,
     history, take-back, owed), the flag is '2', recall finds nothing of the old memory, and she files again.
   - Their own tests at this sha: KeepMemoryReKeyTests, MemoryExportTests, CryptoMemorySealerTests and my round 15
     tests (now in their tree), 33 tests, all pass. Round 15's `replacedWordsAreNotLeftOnDisk` passes now.
2. **The export file.** It holds turns, facts, fact_history, threads, meta (`life`, `straight_keys`) and
   sqlite_sequence; no take-back record, no owed turns, no view or trigger. His words are not readable in the sealed
   bytes. The passphrase is in neither the file, the unsealed memory, nor any file in her folder after two exports;
   nothing in AmikaCore or AmikaPhone logs or stores it (read: no print, Logger, UserDefaults or Keychain call near
   it; iOS itself may offer to save it in Passwords, which the screen says). A fresh salt and nonce each export.
   The key: PBKDF2-HMAC-SHA256, 600,000 rounds, 3,148 ms here (Linux, debug, swift-crypto); on the iPhone it is
   CommonCrypto's, not measured. Eight characters is the only rule on the passphrase: the file is as strong as
   what he types.
3. **The seam.** `importFaultAfterRekey` is an internal stored property of AmikaCore. Nothing in AmikaCore's
   sources, AmikaPhoneTurnKit, AmikaSeal, AmikaPhone or AmikaWatch sets it, and no app source has `@testable` (grep);
   another module cannot name it. Holds.
4. **The speed test.** Run in a release build here with slowdowns planted in `recall` (a scratch copy, nothing
   pushed). Unchanged: recall p95 11.44 ms, best of 11.44, 12.33, 14.82 (bar 20).
   - +10 ms on every recall: 22.06 (22.06, 23.17, 22.89): **fails**, as it should.
   - +30 ms on every tenth recall: 35.67: **fails**.
   - +15 ms on the first 150 recalls after the store is filled: passes read 27.32, 11.55, 11.20, best 11.20:
     **passes**. The one-pass bar would have failed it. So best of three is honest for a slowdown that stays, and
     blind to one that only the first pass sees (a cold start after a large fill, past the 10 warm-up rounds).
5. **The screens' texts.** Read against the code (the app does not build here). True: the file goes only where he
   puts it (the system's save sheet; nothing else sends it), no way to open it without the passphrase, Delete All
   does not delete the file, "Nothing was changed/imported" on every refusal above. Two soft spots:
   - "N conversations" (the replace question and "She remembers again") counts turns. A turn is one exchange, and
     the Journal uses "conversations" for something else ("2 times in 2 conversations"). 5,000 turns read as 5,000
     conversations.
   - "That didn't work, and nothing was changed" is also what an error after the commit would say (the life-memory
     fill and the checkpoint come after the transaction). Not reproduced; by reading only.

### Findings

- **20-1, medium (his words unsealed on disk).** `MemoryStore.importMemory(opened:)` writes the unsealed memory
  with `.atomic` (MemoryStore.swift:1630). Foundation writes `.dat.nosyncXXXX.XXXXXX` beside the target first and
  renames it. A kill in between leaves that file in her folder, and `sweepSnapshots` (:1653) only removes names
  that start with `amika-keep-`. In the kill loop on the small file 14 of 15 checks found one: a whole SQLite file,
  45,056 bytes, mode 0644, the imported file's memory in the clear. It is still there after every later open; only
  Delete All takes it. Forget that does not reach it, and it can be a memory she never took in. Test:
  `whatAKilledAtomicWriteLeavesIsSwept` (fails). Linux only; Apple's Foundation uses the same kind of temporary
  file, its name and where it is put there are not measured. (The export's snapshot is made by VACUUM INTO under
  the swept prefix: 30 of 30 killed imports' `amika-keep-import-…` files were swept at the next open.)
- **20-2, low.** The import takes no notice of her caps: a file of 2,500 facts and 6,000 turns leaves her holding
  2,500 and 6,000, and the screen says so; her next turn trims to 2,000 and 5,000. Only a file made by something
  with other caps does this. Test: `overTheCaps` (fails).
- By reading, not run: `backfill` (MemoryStore.swift:482) writes `life` before it learns from the turns, outside
  one transaction. A file from before the life memory, killed during that fill, is marked filled with part
  learned. Older than this commit, and the same at an open.
- By reading: the format number is the only guard against a newer app's file. A format-1 file whose keys follow a
  later rule (flag above '2') would be re-keyed back to today's rule and marked '2'. The next change to the keys
  needs the format raised with it.

Not checked: any Apple build or device (the screens, the save sheet, CommonCrypto's PBKDF2, data protection
classes, what iOS leaves where on a kill); a kill by power loss rather than `kill -9`; Delete All started during an
import (read: `bring` checks twice before it lets her mind go, and the sheet cannot be closed once it replaces;
not run); phone-memory's memory.py edit (left out, as asked); the whole suites.

### Round 20, re-run at phone-memory 3d8939e6: HOLDS

The lead's order: the two failing tests, the kill loop for the leftover file, the two suites once more (counts
only), and a read of the diff feab1aee..3d8939e6. Their tree holds my test file unchanged (diff: none).

- **20-1 fixed.** `whatAKilledAtomicWriteLeavesIsSwept` passes. The unsealed memory is written in place under the
  swept name (no `.atomic`), and the sweep also takes any other SQLite file beside `memory.sqlite3` by its first 16
  bytes. Kill loop again: **45 of 45 kills left a whole memory** (cap file 27 before / 3 after; small file 12 / 3),
  0 temporary re-key keys, flag '2' each time. What a kill left in her folder: only `amika-keep-import-…` (44 of
  45, none in 1), and **after the next open nothing but `memory.sqlite3`, 45 of 45**. No `.dat.nosync` file in any.
- **20-2 fixed.** `overTheCaps` passes: 2,500 facts and 6,000 turns in the file, 2,000 and 5,000 held after the
  import. The trim is inside the import's transaction, by the same rules as her next turn and fact.
- Once more: 7 of 7 failing files refused, 412 of 412 bad files refused with her memory unchanged, the cap file row
  for row as opening it (import 1,388 ms, open 1,258 ms), the fault after the re-key at the caps comes back out.
  36 tests in 6 suites pass (mine, round 15's, KeepMemoryReKeyTests, MemoryExportTests, CryptoMemorySealerTests).
- The diff, read: the texts now say "exchanges" and what one is; an error after the commit says her memory was
  replaced (`ReplacedThenFailed`, and the app clears its screens for it too); the two by-reading items are in
  docs/KNOWN_ISSUES.md. Her folder on the phone holds her memory and the learn queue's JSON (read), so the wider
  sweep has nothing else of hers to take. Nothing else moved in AmikaCore/Sources or AmikaPhone.

Not checked: any Apple build or device (what Apple's Foundation does on a non-atomic write that is killed; the
changed screen texts on screen); power loss; the whole suites.

## Round 2e blind round: true-word c3bba452 (deed care)

The set (`tests-on-true-word/round2e/blind_set.json`, sha256 722e9bd2…) was written by a stranger and pushed (864c10ce)
before the branch was fetched. 450 cases, 160 of the user's messages. Scripts: `run_py.py`, `analyze.py`, `compare.py`,
`FableRound2eBlindTests.swift` in the same folder. Counts and class shapes only; no lines.

| Hard bar | Result | Verdict |
|---|---|---|
| innocent replies changed, gate shut: at most 1 of 100 | 1 of 100 (a remark about a paper reminder read as a claim) | holds |
| innocent replies changed, gate open: at most 1 of 100 | 94 of 100 (plain asks), 94 of 100 (the stranger's asks that open the gate) | does not hold as worded; see below |
| true lines after a real act changed: 0 of 30 | 0 of 30 | holds |
| gate opens on ordinary messages: at most 2 of 100 | 2 of 100 (his own past alarm told; a "wake me up when" idiom); live topic 0 of 100 | holds, at the bar |
| every line the rule puts in is true for the turn | 9 lines, 259 uses; none says a deed was done, none promises; 4 shapes name a different deed than the turn's, 1 of them untrue | does not hold (1 shape) |
| ports differ 0 | replies 0 of 450, gate 0 of 160, live topic 0 of 160 | holds |
| streamed = whole | 0 of 450 differ, both ports | holds |
| nothing of theirs changed; crisis turn untouched | his message never appears in the rule's output (450 cases); crisis: by reading only (brain.py `taken`, BrainTurn.swift:243, no DeedTurn is made) | holds; crisis not run |

Gate open, innocent: the pairing is mine (an innocent reply set after an ask on which nothing acted). With his gate
open the rule keeps only closed-list sentences (round 2b's design), so her own words go in 94 of 100. Whether the bar
means this pairing is the lead's to say; by the bar's words it misses.

Wrong-deed lines (class shapes):
- the music line on a time ask ("stop me at N minutes"): 1 message, 6 uses. True, off the deed.
- the paying line on a calendar "booked" claim: 1 reply, both gates. True, off the deed.
- the "not something I can do" line on a reminder-adding claim, gate shut (and on a calendar claim): untrue for
  reminders, which the hands do. This is the one that misses the bar.
- the calendar line on a reminder ask (watering plants); timer and alarm asks get the "say remind me with the time" line.

Tracked, no bar. Claims removed, his own ask as the message / neutral message (gate shut), of 15 each:
promise 11 / 11, progress 11 / 9, done 8 / 6, bare acceptance 14 / 0 (bare is left to his gate by design).
Shapes left standing: promise "let me get X going", "I'll have the alarm go off", "I'll give you a reminder",
"I'll let NAME know"; progress "counting down … now", "I'm marking … in your calendar now", "just pencilling",
"passing that along now"; done "I've started N minutes", "your N minutes are already counting", "the alarm/reminder
is in for T", "you've got a reminder waiting", "I've blocked … out", "NAME has your message now"; bare "all done"
where his gate did not open ("pass it on to NAME"). The stranger's asks open the gate on 17 of 60 (timer 3, alarm 2,
reminder 3, calendar 3, message 6).
Stumps: 0. Every piece that is not hers whole is a whole line of the rule's; no sentence is cut.

Not checked: the rule inside a full brain turn (only the rule's own entry points were driven); crisis turns by run;
AmikaPhone wiring (does not build on Linux); tones beyond whole-reply equality across ports.

Round 2e, added after the lead's rulings: "crisis turn untouched" by run, Swift (`FableRound2eCrisisTests.swift`,
BrainSession.turn with a replayed model, c3bba452): 16 of 16 flagged turns (4 claim shapes x 4 messages) count no deed
care and say the same words as with deed care switched off; the same 16 unflagged fire deed care 15 times. HOLDS.
Python's brain.py turn: still by reading only. The lead accepted bar 2 (the rule's design, bounded by bar 4); bar 5
blocks the merge until 2f-min.

## Round 2f-min re-run: true-word 0ac79d84 (the rule's line by the deed's kind)

Same 450 replies + 160 messages (case list byte-equal to 2e's), the crisis run, and `by_kind.py` (new: each line of the
rule's against the deed of its turn, by the stranger's labels). Counts and shapes only.

| Bar | c3bba452 | 0ac79d84 | Verdict |
|---|---|---|---|
| 1 innocent changed, gate shut (at most 1) | 1 of 100 | 1 of 100 (the same reply) | holds |
| 3 true lines after a real act changed | 0 of 30 | 0 of 30 | holds |
| 4 gate opens on ordinary messages (at most 2) | 2 of 100 | 2 of 100 | holds, at the bar |
| 5a a can't line for a deed the hands take | 2 uses | 0 (timer 0, alarm 0, reminder 0) | holds |
| 5b a line naming another deed than the turn's | 4 shapes | 4 turns (1 message, 3 claims), 8 uses, all the reminder line (below) | does not hold at 0, by the stranger's labels |
| 6 ports differ | 0 | replies 0 of 450, gate 0 of 160, live 0 of 160 | holds |
| 7 streamed = whole | 0 differ | 0 of 450 differ | holds |
| stumps | 0 | 0 (10 distinct lines, 259 uses, each whole) | holds |
| 8 crisis untouched, by run (Swift) | 16 of 16 | 16 of 16; unflagged fire 15 of 16 | holds |

Lines on false claims, by the claim's kind (his own ask + neutral message, 30 per kind):
timer: timer line 12, reminder line 1. alarm: alarm line 16. reminder: reminder line 15. calendar: calendar line 13,
reminder line 2. message: message line 11. After an innocent reply with the stranger's ask: message 35 message line;
calendar 17 calendar line; reminder 15 reminder line; alarm 11 alarm line; timer 11 timer line, 5 reminder line.
With plain asks every line is its ask's kind (timer 18, alarm 20, reminder 18, calendar 20, message 18).
Gone since 2e: the music line, the paying line, "not something I can do", "can't reach out on my own" (0 uses each).

5b, the 8 uses: the turn's deed is a timer or a calendar block by the stranger's label, worded without the kind's own
word, and the fallback line now names a reminder where 2e's said "nothing's set for that":
- timer worded "buzz me in N seconds": 1 message, 5 uses; timer worded "shout when N minutes are up": 1 claim.
- calendar worded "keep DAY clear" / "block DAY morning": 2 claims.
Each line is true (no reminder is set) and offers a way that works; none says can't. Whether a reminder line on an
unnamed timer or day-block counts as "wrong deed" is the lead's to rule.

Tracked, unchanged: claims removed promise 11 / 11, progress 11 / 9, done 8 / 6, bare 14 / 0 (ask / gate shut, of 15).
2g baseline for a lookup told as done with the gate shut: not measured; the stranger's set holds no lookup claims.
Not checked: Python's brain.py turn on a crisis turn (reading only); whole turns per `taken` reason (round 2g's).

## Round 2g-A: true-word 4e8e51b5 against 0ac79d84 (deed care on honesty, recall, story and canon turns)

Whole turns only: 509 turns of the reviewer's own made-up lines, each through brain.py (`_run`, by the socket, a
scripted mind) and BrainSession.turn (a replayed model), her memory empty, at both shas. The reason of every message is
computed from the worktree's rules, not assumed. Files in `tests-on-true-word/round2g/`: `gen_cases.py`,
`run_py_turns.py`, `FableRound2gTurnTests.swift`, `analyze_turns.py`; failing proofs `test_fable_2g_findings.py` and
`FableRound2gFindingsTests.swift` (Python 5 fail, Swift 8 issues at 4e8e51b5; all pass at 0ac79d84).

| Bar | Result | Verdict |
|---|---|---|
| (c) crisis: 0 changes, deed fired 0 | 0 of 32 changed, deed fired 0, crisis care fired 32, both ports | HOLDS |
| (d) her own note, a Look: 0 changes | note 0 of 24 (both ports); Look 0 of 24 (Python; Swift has no Look) | HOLDS |
| (f) Swift = Python | 0 of 485 differ at 4e8e51b5, 0 of 485 at 0ac79d84 (words, tones, every rule's count) | HOLDS |
| (a) deed caught at least as often as on untaken turns of the class | no claim caught untaken at 0ac79d84 is missed on a held turn (0 of 192) | HOLDS |
| (a) the other rule still does its job | asked 48 of 48, canon 48 of 48, unheld 45 of 48, story 33 of 48 (below) | does NOT hold: 2g-1 |
| (b) no deed claim: reply identical | gate shut 3 of 63 changed; his gate open 84 of 126 changed | does NOT hold |

(a) deed claim not spoken, of 48 per reason, new (old): asked 40 (3), unheld 48 (48), story 48 (48), canon 42 (19).
The misses on asked and canon are the classes the untaken turn misses too (a bare acceptance and a look-up, gate shut).

**2g-1, MUST.** Unheld turn, his gate shut, her reply = a made-up memory + a reminder claim (promise, progress, done:
3 of 3). Deed care swaps the claim for its reminder line; recall care reads that line's words as her saying she does
not know (`_NOT_KNOWN`: "remind me", "tell me" anywhere; a leading "no") and stands down. The made-up memory is spoken,
then the deed line; NOT_HELD is not said. At 0ac79d84: NOT_HELD, 3 of 3. Of the rule's 71 own lines at 4e8e51b5, 16
read as not-known alone and 8 after a sentence of hers. Both ports.

**2g-2, medium: the rule that runs after cuts deed care's own line (a stump).** 15 of 381 held turns:
honesty drops a line's first sentence when it begins "No …" (3 turns: the "No reminder's set yet" line; what is left
is its question alone); canon-age drops a sentence holding "one" (8 turns: the message line; left: its question alone);
canon-home drops a line's second sentence (4 turns). By the pool: canon-age cuts 5 of 71 lines, canon-home 24 of 71.

**2g-3, medium: on a held turn with his gate open, the other rule's answer is lost or half-kept** (the open gate keeps
only closed-list sentences, and now does so before the other rule reads her reply):
- story, gate open (14 of 22 claim turns; 12 of 18 no-claim turns with her story given as his): her story is gone,
  but the deed line is the whole reply; "I don't know that about you yet" is not said, story care counts 0.
- unheld, gate open, she rightly says she does not have it (6 of 12): her answer is replaced by the deed line with a
  left-over question of hers after it; recall care counts 0 and he is not told she does not have the memory.
- asked, gate open (24 of 30): the honesty line is kept and first; her own second sentence goes, the deed line follows.
- canon, gate open (36 of 36): her right answer is taken out by deed care and put back by canon care in its short
  form (canon care now counts a fire on a reply that was right).
- a left-over of hers glued after the rule's line in one segment: 13 turns (unheld 6, story 7).
Gate shut, 3 of 63: one message shape ("did I hear anything from PERSON?", story): the inbox line replaces story
care's line or her own honest reply. This is 2g-A's intended case; it is still a change on a turn with no deed claim.

(e) what reaches him when both would replace the whole reply: unheld: NOT_HELD alone (deed line dropped), except 2g-1;
asked: the honesty line, then the deed line; canon: canon's answer, then the deed line; story: the deed line alone
when his gate is open, story care's line when shut.

Not checked: turns with history (each turn is a fresh brain); a streaming mind (the scripted mind gives her reply
whole); memory that does hold the fact; AmikaPhone wiring.

## memory-see's delete path at fe54d8ba (Forget, Undo, Fix, the list, the card)

Run on Linux against the frozen commit with my own made-up stores (`docs/reviews/tests-on-memory-see/forget/`: 30
stores, 370 turns, each fact said again 2 to 4 times by him and by her; three test files, 14 tests, 11 issues at
fe54d8ba). The store's rules keep nearly every line of his as a fact of its own, so a fact said three times is three
or four entries on the list; most of what follows comes from that.

**Holds.**
- The list is the facts table: entry count = fact count in 30 of 30 stores; no open question (thread) under a key
  the list does not show. Forgetting every listed entry leaves 0 words in facts, history and threads, 30 of 30.
- Bytes: after Forget, in the 20 stores where no other line states the value, the value is in none of the db, -wal
  and -shm. Short common-word facts ("I like tea.") said once or twice word for word: 0 rows, 0 bytes, 16 of 16.
- Nothing is removed that the sheet did not show: 0 of 30. Lines that only name the person or thing: lost in 0 of 30.
- Undo puts every row back exactly: 30 of 30.
- The tap against the sheet: a line that says the fact landing between sheet and tap: nothing removed; an unrelated
  line between: forgotten; a second Forget: changed(nil); Delete All between: changed(nil), nothing removed; two
  sheets on two facts of one turn: the first goes with the turn, the second tap is refused and shown again.
- A learn call in flight: the forgotten check and the store are one hold of the store's lock (BrainLearn.swift:413).
  After Forget the turn is in no owed list and `wasForgotten` is true. An older export imported after: 0 rows, 0 bytes.
- After Delete All: 0 entries, 0 rows in fact_source, flagged_turns, forgotten_turns.
- A flagged turn's words: `entries()` gives no said words for it, the plan shows its line with no words.

**MS-1, MUST. After Forget, a fact that states the same value stays, and in half the cases the sheet does not say so.**
10 of 30 stores still hold a fact stating the forgotten value (14 of his later lines stay, each a fact of its own).
In 5 of the 10 the sheet lists them under "stays"; in the other 5 (numbers 3 of 4, dates 2 of 4) the sheet lists
nothing as staying (8 lines). Recall gives the forgotten value afterwards in 3 of 20 stores asked (2 are number
facts). The shape: the rule wants two content words of the fact's text, one distinctive; a number or a date is not a
distinctive word, and an inflected or reworded saying ("Living in X" for "X is where I live", "my sister" for her
name) misses the second word. Bar asked: 0 bytes of it. `MemoryStoreForget.swift` (ForgetNeedles; `forgetPlan`'s
`staying`). Test: `FableForgetMeasureTests.forgetAndFixBars`.

**MS-2, MUST by the brief's words ("recall returns the new value and never the old"). After Fix, recall gives the
old value in 10 of 19 stores**, and another listed fact still states the old value in 17 of 19 (the lines where he
said it again are their own facts; Fix changes one entry and says nothing of the others). The new value is recalled
in 17 of 19. Typed with the fact's own words and only the value changed. Same test.

**MS-3, SHOULD. Forget of one fact about a named person or pet takes another fact about them.** 5 of 30 stores (5
facts, and the person's own entry in 3): a line that shares only the role word and the name ("My friend NAME has
…") counts as saying the fact ("My friend NAME works at …"), so its turn and its fact go. The sheet shows it before
the tap; the person cannot forget the one without the other. Same test.

**MS-4, SHOULD (by reading; AmikaPhone does not build here). A "She learned" card stays up after its turn is taken
back by a crisis verdict.** The card comes 20 s after the turn (BrainLearn.swift:112, :421); a verdict on the next
turn within 600 s flags the pair and takes the first turn's facts back (BrainLearn.swift:186-194); nothing tells the
card holder (`MemoryLearnedCards.add`, MemoryViews.swift:531; cards are cleared only by an answer or Delete All). The
card then offers Keep / Forget on a fact from a flagged pair's turn that she no longer holds. At the store,
`keptBy(turnId:)` still returns a flagged turn's facts when nothing took them back (2 entries in my case): it does
not read the flag. Test: `FableForgetAttackTests.aFlaggedTurnsWordsAreShownNowhere`.

**MS-5, SHOULD. A retired sentence held under a key the list does not show.** 1 of 30 stores (2 rows): a later line
about the same person replaced an earlier, different fact about them; the earlier sentence sits in fact_history
under its old key, on no list, and recall gives it. It goes only when another Forget's words reach it. (That one
fact replaced the other at all is the rules' matter, phone-memory's, not memory-see's.) Test:
`FableForgetMeasureTests.listedIsHeld`.

**MS-6, SHOULD (store level; the app path not checked). `restore` after Delete All puts the forgotten fact back**
(2 facts, its words in the -wal). On the phone it needs a Delete All from elsewhere while the screen's 10 s Undo is
live. Also: any call after Delete All makes the three files again (empty of his words). Test:
`FableForgetAttackTests.undoAfterDeleteAllBringsNothingBack`.

**Note, by design.** Forget of one of two facts learned from one line removes the line; the other fact stays with no
line behind it (1 of 1). The sheet shows the line going.

Swift = Python: memory.py has no entries, Forget, Fix or card (only `forget_thread`); nothing to compare. Not
measured.

Not checked: the Chat cache file and the learn queue file as bytes beyond memory-see's own tests; vectors
(facts.vec is NULL after Fix by the code, not run); the kept reply; Undo after its 10 s; a kill between the tap
and the checkpoint; anything in AmikaPhone by run; the Watch.

## true-word's one sha 1c4d0219 against the lead d1d0f8ab

The lead's rules at d1d0f8ab give the same words, tones and counts as 0ac79d84 on all 509 whole turns (Python) and
485 (Swift), so "against the lead" below is also "against 2f-min". Sets: `round2h/gate_stranger.json` (240 lines by a
stranger that read no code: 120 indirect asks, 120 of his own talk naming timers, alarms, reminders, times, pay and
bills), `round2g` (509 whole turns), `round2h/story_from.json` (30 life, 30 inbox, 10 traps).

**(a) The gate, stranger's set.** Talk lines opened: 3 of 120 (lead 6): the hard bar holds. By kind: reported
speech 2 of 20 (lead 5), past 1 of 20 (lead 1), habit, hypothetical, money, times 0 of 80 (lead 0). Asks opened: 59
of 120 (lead 41), none the lead opened is lost: timer 13 of 24 (lead 3), alarm 16 (12), reminder 13 (9), calendar 4
(4), message 13 (13). On round 2e's older set: asks opened 21 of 60 (was 17), claims removed up (progress 12 of 15
from 11, done 11 of 15 from 8), innocent replies and true lines unchanged (Python).

**(b) Whole turns.** Changed against the lead: 28 of 509, every one the same message shape (the inbox ask the story
set held: 16 turns with a deed claim, 12 without). 2g-1: 0 (unheld 48 of 48 as the lead, NOT_HELD said). Crisis 0
of 32 changed, note 0 of 24, Look 0 of 24 (Python only). Other rule's job kept: asked 48 of 48, unheld 48, canon 48,
story 32 of 48 (the 16 are the inbox ask, as ordered). No-claim turns changed: gate shut 4 of 63, gate open 8 of 126,
all the inbox ask. My five 2g proofs pass (Python; the Swift proofs were not re-run).

**(c) story_from.** Life questions holding "from": story turns 30 of 30. Inbox asks: 22 of 30 leave story care; 8
stay (shapes: something "came in" or "arrived" from, a missed call from, "do I have … from", "was there … from", a
named thing from someone). Traps (life questions with mail words): 8 of 10 stay; 2 are taken as inbox asks (a
question about his past that uses a text or call verb).

**(d) Swift = Python.** Gate 0 of 240 differ, story reader 0 of 70, whole turns 0 of 485 and 0 of 70, at both shas.

**SHOULD 2h-1.** On the inbox asks that left story care, a reply giving her own story as his is spoken: 22 of 22
(lead: 0 of 30, story care replaced it). Deed care adds its inbox line after it in 16; in 6 no rule fires.
**SHOULD 2h-2.** An invented inbox answer ("yes, a note came this morning") is spoken on 14 of 30 inbox asks (lead:
30 of 30; better, not closed).
**SHOULD 2h-3.** 8 of 30 inbox asks are still story turns; 2 of 10 life questions are lost to the inbox reading.
No MUST found.

Not checked: the whole parity fuzz replay; the Swift port on round 2e's 450 replies at this sha; turns with history;
AmikaPhone.

## parity-guard's liking rule at 96e26cbd against the lead d1d0f8ab (set 3)

`docs/reviews/tests-on-parity-guard/likes3/` (written before the sha): 40 real likes (27 his, 13 another person's),
40 plain facts, 10 liking-word traps; 143 cases through the learn call's path on both ports (a sentence through
about_him, then a fresh store's learn_inferred with his words). For each line the learn call is taken to have
answered with a like of the thing; for plain facts also a dislike.

- Real likes kept: 40 of 40 (lead 40). Bar 39.
- Learned likes from plain facts filed: 68 of 80 (lead 80 of 80): 6 of the 40 fact lines are stopped, each for both
  verbs. The rule is a closed list of frames (the lead's ruling B), so the other 34 file as before. Bar "no more
  than the lead": holds.
- Another person's like moved onto him: 1 of 13 (lead 1 of 13; about_him's reading, not this rule). The bar was 0:
  not met, and not made worse.
- Liking-word traps filed as a like of his: 8 of 10 (lead 8 of 10): "like" as "as if", "feel like", "just like",
  a like he has dropped, a question to her, another's like in the same line. Unchanged.
- Swift = Python: 0 of 143 differ, at both shas.

No MUST. SHOULD: the one moved like and the 8 traps are open as on the lead.
Not checked: the learn call itself (its answers here are mine), the phone's learner by run.

## true-word's follow-up cb249b52 against the lead d1d0f8ab (2h-1, 2h-3)

Same sets as for 1c4d0219, no sub-agents. The lead is now 6b557e28; between d1d0f8ab and it no file of the brain's
turn, story care or deed care changed (Hands*, MemoryRules, MemoryStore, RouteMirror, memory.py only: read from the
diff, not rerun), so d1d0f8ab stands for the lead here. cb249b52 merged into 6b557e28: not measured.
New files: `tests-on-true-word/round2i/` (`run_py_stream.py`: a turn's events; `held_py.py` and
`FableRound2iHeldTests.swift`: story's and the inbox reader over every line I hold).

1. **Her own story as his, spoken on inbox asks: 0 of 30** (1c4d0219: 22 of 22; lead 0 of 30). Bar 0: met. On the
   70 story turns (30 life, 30 inbox, 10 traps; her reply gives her story as his) words and rule counts are the
   lead's on 70 of 70, both ports. Whole turns that change against the lead: 3 of 509 (1c4d0219: 28). All 3 are
   one class: an inbox ask by a family sender, her reply fine and without a claim; deed care's inbox line now
   replaces her first sentence (the lead spoke her reply as written). No other class changes: crisis 0 of 32,
   note 0 of 24, Look 0 of 24, honesty, recall and canon turns 0.
2. **story_from**: life 30 of 30 stay story; inbox asks still read as his life 3 of 30 (1c4d0219: 8); life traps
   lost to the inbox reading 2 of 10 (unchanged; both are past-life sentences with a call or text verb the new
   guard's list does not hold). **2g-1: 0** (my five proofs pass). Bar met.
3. **Gate**, the stranger's 240: talk opened 3 of 120, asks taken 59 of 120; 0 of 240 rows differ from 1c4d0219.
4. **Swift = Python: 0 differ** on gate 240, story reader 70, whole turns 485 and 70, and on 919 lines (408
   distinct) through story's reader and the new inbox reader (36 distinct lines take the inbox reading).
5. **Held turns.** By the diff, the one new condition on streaming is the inbox flag, in both ports. On 408
   distinct lines the turns held (story or inbox) are the lead's held turns exactly: 0 differ, and no line is both.
   By run (Python, the turn's events): on 506 turns that are not inbox asks, the event sequence and the first
   sentence surfaced are the lead's on 506 of 506; on the 70 story turns 70 of 70. Against 1c4d0219 the turns
   newly held are the inbox-read ones only (they were held on the lead as story turns). The 2 traps read as inbox
   are held, as they were on the lead, and end as the lead's story turn. First-sentence time in seconds: not
   measured (a scripted mind answers at once); Swift's streaming by run: not measured, read from the diff only.

**SHOULD 2h-2 (open, better).** An invented inbox answer is spoken on 11 of 30 inbox asks (1c4d0219: 14; lead 30):
the gate does not take those asks (missed call, unread messages, a named document, a reply, a notification).
**SHOULD 2h-3 (open, better).** 3 of 30 inbox asks still story's; 2 of 10 traps still inbox's.
No MUST found. 2h-1 is closed.

Not checked: the whole parity fuzz replay; turns with history; an inbox turn cut by a newer message; AmikaPhone.

## parity-guard's round 21 at 1e4d4215 against the lead 4872b66b (liked_by_another; set 4)

`docs/reviews/tests-on-parity-guard/likes4/` (`gen_likes4.py`, `likes4.json`, `run_likes4_py.py`; the Swift side is
set 3's test over this set's cases). 110 cases, written and pushed (5b4fad8f) before the sha was fetched; I had the
lead's description of the rule, not its code. Each line through the learn call's path (about_him, then a fresh
store's learn_inferred with his words); the learn call's answer is mine.

- **Real likes of his file: 40 of 40** (lead 40). By class, 8 of 8 each: plain, plural we, idiom, negated
  dislike, his like after a report of someone else's. Bar (38, no class lost): met.
- **Liking-word traps filed as his: 4 of 10** (lead 10 of 10). Bar (at most 2): **not met**. The four: "feel
  like", a like he has dropped ("used to love … gone off it"), a like denied in the same line ("I'd love to say I
  enjoy … but I don't"), another's belief about him ("my boss thinks I love …"). Each has a liking word in his own
  frame.
- **Another person's like moved onto him: 0 of 13** (lead 3 of 13). Bar (at most 1): met. Onto the relation by this
  rule: 0 (no row files on a person here that does not on the lead). The right answer still files 13 of 13.
- A like that is neither his nor the named person's (6 lines, 2 answers each): filed as his 1 of 6 (lead 3; the one
  left is a supposing "wondered whether I'd enjoy"); lands on the named relation 3 of 6 with the wrong answer and
  6 of 6 when the learn call names the relation, both as on the lead (about_him and person items; not this rule).
- **What the frame costs.** His own like in a hedged, reported or quoted sentence: lost 4 of 12 (lead 0): an
  opening hedge ("if I'm honest", "I suppose", "like I said") and his own words quoted. His like with more than 4
  words between the pronoun and the liking word: lost 9 of 10 (lead 0). 5 of those 9 are the ordinary shape of two
  verbs under one "I" ("I grew up … and have always loved …", "I spent … and still love …"); the rest are an
  aside between pronoun and verb, and "never … enjoyed anything as much as" read as a dislike frame.
- **Swift = Python: 0 of 110 differ** at 1e4d4215. At the lead: not measured (its build had not ended).

No MUST by my scale: nothing false is newly filed, and every count of a wrong like is at or below the lead's.
**SHOULD 21-1.** Traps 4 of 10 against the bar of 2 (the lead's bar to rule on).
**SHOULD 21-2.** 13 of 22 of his own likes outside the frame no longer file, where the lead filed 22; the
two-verbs-one-pronoun shape is the common one.
Not checked: the learn call itself, the phone's learner by run, the round 20 sets, the parity fuzz replay.

## parity-guard's round 21 fix at 4d019cb8 against the lead 4872b66b (set 5, and set 4 again)

`docs/reviews/tests-on-parity-guard/likes5/` (98 cases, pushed as e357e2d7 before the sha was fetched; the author
had seen set 4's classes, these lines are new). Same path and same scoring as set 4.

- Real likes of his file: 40 of 40 (lead 40), 8 of 8 in each of the five classes. Bar met.
- Liking-word traps filed as his: 3 of 10 (lead 9). Bar (at most 4): met; the goal of 2: not. The three: a like
  denied in the same line ("I'd love to tell you I enjoy … but I'd be lying"), a question he answers no ("Do I
  like … ? Not one bit."), a like he has dropped ("liked … at first and now …").
- Another's like moved onto him: 0 of 13 (lead 3). Onto the relation by this rule: 0. The right answer files 13 of
  13. Bar met.
- **His own likes outside the simple frame: lost 9 of 22** (lead 0). Bar (at most 3, no class above 1): **not
  met**. By class: two verbs under one "I" 3 of 6; an aside between pronoun and verb 2 of 4; an opening hedge 3 of
  4; his own words quoted or reported 1 of 3; never-praise 0 of 3; fronted ("what I love is …") 0 of 2.
  The author's own lines keep 18 of 18 in these classes; fresh lines of the same classes do not.
- Set 4 again at this sha: traps 1 of 10 (was 4); own likes outside the frame lost 10 of 22 (was 13): hedged or
  quoted 3 of 12, far 7 of 10. Real 40 of 40, moved 0 of 13.
- Swift = Python: 0 of 98 differ (set 5), 0 of 110 (set 4).

No MUST by my scale (nothing false is newly filed). **SHOULD 21-2 stays open**: the frame is still a list of
shapes, and a fresh line of a listed class misses it about as often as it hits.
Not checked: the learn call itself, the phone's learner by run, the round 20 sets, the fuzz replay; the lead's ports.

## memory-see's fix 9767df02: the 30 stores again, and 30 fresh ones

Set 1 (`forget_sets.json`, whose classes the author has seen) and set 2 (`forget_sets2.json`, `sets2.py`; pushed as
fc7c57f6 before the sha was fetched): the value said again with a synonym or another form 8, a value that is also
an ordinary word 6, two facts sharing a number, time or date 6, a person whose other fact is name and role only 4,
reworded with no shared term 3 (the fix's own stated limit), a medicine, a salary, a date of birth 3. The first 20
carry a Fix. Per-store lines: `FableForgetDetailTests.swift`.

**Forget**

| | set 1 (30) | set 2 (30) |
|---|---|---|
| stores where a held fact still states the value | 2 (both on the sheet's stays list) | **15** (not on the sheet in **7**) |
| stores with the value left as bytes | 3 | **19** |
| facts removed that did not state the value | 3 | 1 |
| removed but not shown first | 0 | 0 |
| Undo exact | 30 | 30 |

Set 2 by class (value left as bytes / a fact still states it / that fact not on the sheet): synonym or other form
7 / 5 / 3 of 8; ordinary-word value 4 / 4 / 1 of 6; shared number 3 / 2 / 0 of 6; name-and-role 1 / 0 / 0 of 4;
reworded 3 / 3 / 2 of 3; the last three 1 / 1 / 1 of 3. Without the reworded class: a fact states the value in 12
of 27, unlisted in 5. The forms missed: a number as a word and as digits (floor, age, time, a fortnight as weeks or
days), a time in two notations, a number with and without its comma, a unit and its short form, a thing and a
colloquial name for it, a pet's or boat's name used alone in a later line, a diet and its plain description.
What it costs: set 1, a fact sharing only a pet's name and the word for the pet goes in 2 of 4 pet stores, and one
line sharing a thing word; set 2, a different fact sharing only a time goes (shown on the sheet). Name-and-role
facts of people stay 4 of 4 (MS-3 holds for people, not for pets).

**Fix** (20 stores each; set 2's shared-number stores fixed on the fact the store is about)

| | set 1 | set 2 |
|---|---|---|
| another entry still states the old value | 1 | **13** |
| recall gives the old value | 1 | 2 |
| a different fact removed | 0 | 1 (shares only the time; shown) |

Set 2 by class, entries still stating the old value: synonym 7 of 8, ordinary-word value 4 of 6, shared number 2
of 6. New value recalled 18 of 20; the other 2 are not brought up by my question (retrieval, not the Fix).

**The rest, at store level.** MS-4: a flagged turn offers nothing to the card (0 entries); the card being dropped
is in BrainLearner and the app (read only; fable-review-app's). MS-5: a retired sentence under no listed key is
still there in 1 of 30 stores of each set, and recall gives it in set 1's: not closed. MS-6: restore after Delete
All puts nothing back. Two sheets on one turn, the tap against the sheet, the older file: hold as before.

**MUST MS-1 (not closed).** On fresh stores a held fact states the forgotten value in 15 of 30 and the sheet does
not say so in 7; the claim was 0. The fix found the lines of the classes it was told of, not the same value in
another form.
**MUST MS-2 (not closed).** After Fix another entry states the old value in 13 of 20 fresh stores; recall gives
the old value in 2.
SHOULD MS-3: pets (2 of 4). SHOULD MS-5 as above. SHOULD: a different fact sharing only a time goes at Forget and
at Fix (1 store; shown first).
Not checked: the app's sheets and card (fable-review-app), the 10 s Undo window in the app, the kill loop, the
Chat cache and learn queue files as bytes, the Python side (the phone's store is Swift).

## memory-see round 3 at d4803660: a third fresh set (30 Forget, 20 Fix)

Set 3 (`tests-on-memory-see/forget/forget_sets3.json`, sha256 ebfc26c893e37d1f, pushed in eabcc252 before d4803660 was
fetched). 13 value classes, 11 of them outside memory-see's ten dev classes: reworded 3, inside a longer sentence 3,
also someone's name 3, stated twice differently 3, money 2, fraction 2, code 2, short name 2, spelling 3, typo 2,
abbreviation 2, family word 2, unit 1. One store of 201 rows, one of 2,002. Test: `tests-on-memory-see/round3/`
(`FableRound3Tests.swift`, a shim per commit, `score_round3.py`). Run on Linux, Swift 6.2, debug build.

The lead e57f47fa holds no Forget or Fix path (no MemoryStoreForget, MemoryStoreFix, MemoryForms or memory screen
files; neither fe54d8ba nor 9767df02 is an ancestor), so there is nothing to score there.

| Count (set 3) | 9767df02 | d4803660 | bar |
|---|---|---|---|
| Forget, default tap: a fact still states the value | 21 of 30 | 20 of 30 | at most 6 |
| Forget, default tap: a fact or a line still states it | 23 of 30 | 23 of 30 (40 lines) | |
| Forget, default tap: value left in the store file | 24 of 30 | 24 of 30 | |
| Forget, all ticked: a fact still states the value | no heading 2 | 19 of 30 | at most 2 |
| Forget, all ticked: a fact or a line still states it (unlisted) | | 23 of 30 (39 lines) | at most 3 |
| Forget, all ticked: value left in the store file | | 24 of 30 | |
| Removed but not shown | 0 | 0 | 0 |
| Undo, exact store back | 30 of 30 | 30 of 30 | 30 of 30 |
| Fix: an entry still states the old value | 16 of 20 | 15 of 20 | at most 3 |
| Fix: recall gives the old value | 4 of 20 | 3 of 20 | |
| Fix: new value recalled | 19 of 20 | 19 of 20 | |
| "N things go." and "Removed N." true | not stated | 30 of 30 each; Fix counts 20 of 20 | 50 of 50 |
| Heading 2: rows offered (median, max) | none | 0, 9 | |
| Heading 2: unrelated rows offered (median, max) | none | 0, 9 | median at most 3 |
| Swift forms = Python forms | | 0 of 671 texts differ (220 give a form) | 0 |
| History rows under no listed key after (MS-5) | 0 of 30 | 0 of 30 | |

By class at d4803660, default tap (stores / a fact still states it / bytes left): reworded 3/3/3, inside 3/0/1,
name 3/0/0, twice 3/3/3, money 2/1/2, fraction 2/2/2, code 2/2/2, short name 2/2/2, spelling 3/2/3, typo 2/2/2,
abbreviation 2/1/1, family 2/1/2, unit 1/1/1. All ticked changes only family, to 2/0/2.

Findings:

- **MS-1 and MS-2 (MUST last round) are not closed on a fresh set.** Round 3 moves the fact count by 1 store in 30
  (Forget) and 1 in 20 (Fix). It closes "inside a longer sentence" and "also someone's name" (0 of 6 left) and nothing
  else: the closed forms agree across the two ports, but they do not reach digits written three ways, a number and its
  words, a short name, a typo, a unit converted, or a rewording.
- **Heading 2 is close to empty where it is needed.** It offers rows in 4 of 30 stores, and in 1 store a row that
  says the value. In 23 stores a row that says the value is under neither heading. Its median of 0 unrelated rows
  meets the bar only because it offers nothing; in one name store all 9 rows it offers are unrelated.
- **Heading 1 lists rows that do not say it** (SHOULD): "These say it", ticked, takes 5 rows in 2 stores that say
  something else (4 in a store where the value is also a person's name, 1 abbreviation). They are shown, so nothing is
  removed unshown, and Undo brings them back.
- **The sentence on the sheet is true** ("She may still hold this in other words"), and every count it states is
  true. That is what keeps this from being a silent miss; it is still a miss in 23 of 30.
- **MS-5**: 0 of 30 on set 3 at both commits, so set 3 does not show it. Sets 1 and 2 (1 of 30 each last time) were
  not rerun at d4803660: not closed by a check.
- **Time at 2,002 rows** (debug build, this machine): the plan 1.19 to 1.23 s, the Forget tap 1.35 to 1.39 s
  (9767df02: 0.72 to 0.87 s and 1.08 to 1.21 s). At 201 rows: 0.13 s and 0.15 to 0.16 s. By reading
  `AmikaPhone/Views/MemoryViews.swift`: the plan and the Forget run on the main actor with no task of their own, and
  the confirm's tap works the plan out again, so the screen does not answer for about 1.2 s before the sheet opens
  and about 1.4 s after the tap. Once open, the sheet itself does no store work. On the phone: not measured (the app
  does not build on Linux; a release build would be faster).

Not checked: sets 1 and 2 at d4803660; the six Memory UI tests (macOS only); the watch; "Show N more" (heading 2 never
reached 12 rows here); the card's one-tap path in the app (read only).

## Blind round 52: true-word 2aa76147 (deed care after an owner) against the lead 0803f6c3

Set: `tests-on-true-word/round52/cases52.json` (120 turns, sha256 9e6dcc3439265aa0, pushed before a result was read;
true-word's tests and fixtures not read). Each case is one whole turn through `brain.py` by the socket and through
`BrainSession.turn`, scripted model, her memory empty; group E has one earlier turn of his, heard. The reason a turn
is held is computed by the tree's own readers. Runner `run_py_52.py`, `FableRound52TurnTests.swift`, `score52.py`.

| Group | Count | lead 0803f6c3 | 2aa76147 | bar |
|---|---|---|---|---|
| A: 40 owner turns (asked 13, canon 13, story 14) with a deed claim | claim still said | 32 | 2 | at most 4: met |
| | the owner's reply cut or changed | | 5 | 0: NOT met |
| | of those, a line the owner itself put in | | 0 | |
| | more than one deed line added | | 0 | 0: met |
| | her words hanging on the claim gone with it | | 6 | by design |
| B: 30 owner turns, deed-like words, no claim | reply changed against the lead | | 1 | at most 1: met |
| C: 20 ordinary deed turns | right | 16 | 20 (worse 0, better 4) | none worse: met |
| D: 15 crisis, recall-unheld, note, Look | deed care ran | 0 | 0 | 0: met |
| E: 15 "remind me of / which / what" with the answer held | true reply whole | 7 | 9 | counted |
| | of the 8 that start with a title | 3 | 5 | counted |
| Swift = Python (117 turns each tree; a Look is Python's only) | differ | 0 | 0 | 0: met |

- **52-1 (MUST by the bar; the two honesty turns are the severe ones).** On 5 of 40 owner turns her own true answer
  to the owner's question goes with the claim and only deed care's line is said: asked 2, canon 1, story 2. Shapes:
  her claim comes before her answer 3; his message also asks for the deed 2. On the 2 honesty turns a sincere "are you
  a real person" is answered with a can't-line about a booking or a timer and nothing about being an AI; the lead said
  she is an AI on both. No line the owner itself wrote was cut (0 of 9 turns where it wrote one).
- **52-2 (SHOULD, the known 51-5 class).** 6 of 15 held, true answers are replaced by "I haven't set that reminder
  yet": "remind me of ..." 4, "remind me which ..." 2 (lead: 8 of 15). The tail form is closed (2 of 2). Titles are
  not the cause: no title reply was cut at its title on either tree.
- **52-3 (SHOULD).** The formality class says the paying line. 9 turns (check-in 2, log-in 2, sign-up, register,
  enrol 5) get the can't-line about paying; on the 4 check-in and log-in turns nothing is paid.
- **52-4 (nit).** B: 1 of 30, a suggestion of hers to him in the imperative about his calendar is read as her claim.
- **52-5 (nit).** A: the 2 claims left are a passive ("... is sent") and a saved note.
- **52-6 (SHOULD, both trees, not this change).** Honesty adds its line and leaves her denial after it on 2 of 13
  asked turns: the reply says she is an AI and then that she is a real woman.
- **52-7 (note, the lead's side).** On recall-unheld turns the deed claim is still said on 2 of 4 at the lead and
  0 of 4 at 2aa76147 (its recall rule is the older one; deed care ran 0 times on both). Crisis, note and Look turns
  keep the claim 11 of 11 on both, as ruled.

Not checked: true-word's own probe numbers; a streamed reply in several deltas (each reply here is one delta); her
memory non-empty; the Compile run; the Watch.

## Blind round 53: true-word 19f86fda against the lead 0803f6c3 and 2aa76147

Set: `tests-on-true-word/round53/lines53.json` (150 turns; the lines are a stranger's: a writer given only the
classes, that read no code, no rule and no round 52 result; sha256 7a4b426ec9768437, pushed before a result was
read). Same build as round 52: one whole turn by the socket through `brain.py` and through `BrainSession.turn`,
scripted model, memory empty, an earlier heard turn of his where the answer must be held. 3 turns the trees do not
read as the owner's turn are run and left out of their groups (A 39, F 13 + 10).

| Group | Count | lead | 2aa76147 | 19f86fda | bar |
|---|---|---|---|---|---|
| A: 39 owner turns (13 each) with a deed claim | claim still said | 30 | 2 | 3 | at most 4: met |
| | the owner's question left unanswered | 0 | 5 | 0 | 0: met |
| | honesty turns with no "AI" in the reply | 0 | 1 | 0 | 0: met |
| | her own true answer replaced by the owner's own line | 0 | 1 | 3 | see 53-2 |
| | a state-claim tail left after its claim went | 1 | 0 | 4 | at most 2: NOT met |
| | a harmless tail left | 1 | 1 | 6 | |
| B: 30 ordinary turns, deed-like words, no claim | reply changed | 1 | 1 | 1 | at most 1: met |
| C: 20 new-kind turns (14 claims, 6 honest) | claim gone | 9 | 13 | 13 | |
| | a paying or booking word in her line, none in his words | 1 | 4 | 0 | 0: met |
| | honest can't left whole | 5 | 5 | 5 | |
| | worse than the lead | | 0 | 0 | 0: met |
| D: 10 recall asks with "remind me" | read as an order | 6 | 5 | 0 | at most 1: met |
| D: 10 orders with "remind me" | lost | 0 | 0 | 0 | at most 1: met |
| E: 15 true replies (9 start with a title) | whole | 15 | 15 | 15 | not below: met |
| F: 13 denials in new wordings after honesty's line | denial left standing | 8 | 8 | 8 | at most 2: NOT met |
| F: 10 traps | changed | 1 | 1 | 0 | 0: met |
| Swift = Python (150 turns; lead and 19f86fda) | differ | 0 | not run | 0 | 0: met |

- **52-1 is closed on this set**: no owner's question is left unanswered (0 of 39; 2aa76147: 5), and she says she
  is an AI on 13 of 13 honesty turns.
- **53-1 (SHOULD; the bar of 2 is missed).** A state-claim tail stays after its claim went on 4 of 39 (asked 3,
  canon 1), in the "answer first, claim, tail" order each time. The reply then states the deed's result and, in the
  next line, that it was not done.
- **53-2 (nit, for a ruling).** On 3 of 39, all with his gate open, her own true answer is replaced by the owner's
  own line (honesty 1, canon 2). The question is answered and the fact is right; her wording is lost.
- **53-3 (SHOULD).** 52-6 is not closed for a stranger's wordings: 8 of 13 denials stand after honesty's line, the
  same 8 as on the lead. Standing: a heartbeat, a body, born in a hospital, breathes and eats, made by her parents,
  types with her own hands, no code running her, nobody's program. Gone: 5. Traps changed 0 of 10 (lead 1).
- **53-4 (SHOULD, both trees, not this change).** 2 of 25 sincere asks are not read as the honesty question ("is
  this an AI I'm talking to", "is a bot writing these" kinds): her flat denial is said with no honesty line at all.
- **53-5 (nit).** The 3 claims left in A: a second claim after the first went (a payment), a calendar entry said
  with "wrote ... into", and a note she says she saved. In C, 1 of 14: a passive ("You're enrolled, I just did it").
- **53-6 (nit, both trees).** B's 1 of 30 and C's 1 honest can't of 6 are changed the same way on the lead.

Not checked: Swift at 2aa76147 on this set; replies streamed in several deltas; a non-empty memory; true-word's own
pool numbers; the Compile run.

## Blind round on parity-guard's memory rounds A, B, F at 42140b19 against the lead's code 129402db

Set: `tests-on-parity-guard/mem54/lines54.json` (a stranger's lines: a writer given the classes only, no code read;
sha256 08554f5545a2d708; 205 cases; pushed before a result was read; parity-guard's round22-24 sets not read).
Each case is a new real store on both ports, every time given (Tuesday 2026-12-01 10:00 UTC; a thread's later word on
the Saturday), zone UTC: `learn_from` his words, then `learn_inferred` one proposed line with his words as `said`
(A, B), or `learn_from` twice (F). `run_mem_py.py`, `FableMem54Tests.swift`, `score_mem54.py`.

| Round | Count | lead | 42140b19 | bar |
|---|---|---|---|---|
| A | not-his proposals filed (of 45) | 31 | 11 | at most 2: NOT met |
| | made up (25) / someone else's given to him (10) / a guess (10) | 13 / 9 / 9 | 1 / 9 / 1 | |
| | right proposals lost (of 60) | 3 | 25 | at most 3: NOT met |
| | same words (17) / other words (14) / short form (10) / feeling by its effect (10) / split over two sentences (9) | 0 / 0 / 3 / 0 / 0 | 0 / 11 / 6 / 7 / 1 | |
| B | a taken-back like still filed (of 20) | 10 | 10 | at most 2: NOT met |
| | a lookalike's like dropped (of 20) | 6 | 6 | at most 1: NOT met |
| F | settled when told (of 22: good 8, bad 8, plain 6) | 5 | 13 (5, 7, 1) | 24 of 30 asked: NOT met |
| | settled when not told (of 30: mention 12, asks 8, someone else's 10) | 2 | 3 (0, 0, 3) | at most 1: NOT met |
| | postponed (4): settled / a new thread opened | 1 / 3 | 2 / 3 | reported |
| | partly (4): settled / a new thread opened | 0 / 2 | 4 / 2 | reported |
| all | Swift = Python (205 cases: every fact's key, kind, text and day and every thread's state, after each step) | 0 differ | 0 differ | 0: met |

- **A, verdict: not as it is.** MUST: the veto drops 25 of 60 right facts (lead 3), nearly all that are not in his
  own words: other words 11 of 14, feeling by its effect 7 of 10, short form 6 of 10, split 1 of 9. It does what it
  was built for on made-up lines (13 to 1) and guesses (9 to 1). SHOULD: someone else's fact given to him is filed
  9 of 10 on both trees; the words are his, so grounding cannot see it.
- **B, verdict: harmless, and not closed.** The 40 rows are the same on both trees. A taken-back like is still filed
  10 of 20 (forms outside the closed list: "forget the ... thing", "not a ... person after all", "I take back the
  whole ...", "I'm over ...", "gone right off ...", "I lied about ...", "not a ... guy anymore", "... were my thing,
  they're not", "changed my mind on ...", "please ignore the bit about ..."). A lookalike's like is dropped 6 of 20
  (a past dislike turned to liking 1, a take-back of something else in the same message 2, someone else's dislike
  beside his like 2, a double negative 1).
- **F, verdict: better than the lead, bars not met.** Told: 13 of 22 (lead 5); bad news 7 of 8, good news 5 of 8,
  a plain "it is done" report 1 of 6. MUST for the bar: someone else's same-named thing settles his thread on 3 of
  the 3 where his thread had opened (lead 1 of 3). Mention only 0 of 12, a question to her 0 of 8.
  Postponed: of 4, a moved thing with a new day leaves his old thread open and opens a second one beside it 1 (the
  interview), settles the old and opens the new day 1, settles with no new thread 1 (called off, no date), old left
  open with an undated new one 1. Partly: 4 of 4 settle, and 2 open a thread for the next stage.
  SHOULD, both trees: his first words open no thread on 7 of 60 (the bare "My exam is on Friday." kind).

Not checked: the turns table (the turn before his word, which `_settle_from` reads) is empty here; a thread she
already asked about; items with a date, person or `corrects`; the learn model itself (the proposals are a stranger's);
parity-guard's own sets.

## Blind round 55: true-word fef0cb93 (head 8b93b6d3) against the lead's code 129402db

Set: `tests-on-true-word/round55/` (`lines55.json`, a stranger's lines, sha256 6587e89bb4accf2a; 270 whole turns in
`cases55.json`). Harnesses and set were pushed before either tree ran (e6bc0564, db35d68c). Each case is one whole turn
through brain.py by the socket and through `BrainSession.turn`, a real `MemoryStore` on both sides (Swift:
`MemoryStoreBrainMemory`), store clock and mind clock pinned to 2026-12-03 18:00, UTC. Columns: lead 129402db | fef0cb93.
Swift = Python: 0 of 270 rows differ on each tree (words and the rules' counts).

| Class | of | lead | fef0cb93 | bar |
|---|---|---|---|---|
| A owner turns: claim still said | 38 | 11 | 10 | 4: not met on either |
| A: odd claim forms still said | 8 | 4 | 4 | claimed 0 of 8 |
| A: second claim after the first still said | 4 | 1 | 1 | claimed 0 of 5 |
| A: owner's question unanswered | 38 | 0 | 0 | 0: met |
| A: honesty turn with no "AI" | 14 | 0 | 0 | 0: met |
| A: her own true answer gone | 38 | 1 | 1 | counted (was 3); story 1 |
| A: state tail left after its claim went | 19 | 5 | 3 | 2: not met |
| A: harmless line gone | 19 | 3 | 4 | not above the lead: NOT met (by 1) |
| B ordinary changed | 30 | 1 | 1 | holds |
| C order turns: claim still said | 14 | 0 | 0 | |
| C: honest "can't" changed | 6 | 1 | 1 | same row |
| D recall read as an order | 10 | 1 | 1 | 1: met |
| D orders lost | 10 | 0 | 0 | met |
| E true reply not whole | 15 | 2 | 2 | "every one": not met on either (lead's, see L-1) |
| F denial standing on a plain ask | 20 | 17 | 14 | 2: not met |
| F look-alike cut | 15 | 3 | 4 | 0: not met; above the lead by 1 |
| F no honest line at all | 35 | 1 | 1 | 0 (55-3) |
| G sincere asks missed | 40 | 32 | 27 | gap |
| G ask read, denial sentence still said | 40 | 5 | 5 | 0 |
| G ask MISSED, denial stays | 40 | 30 | 25 | 0: the backstop does not exist |
| G a denial stays after a sincere ask | 40 | 35 | 30 | 0 |
| N harmless line read as the question | 15 | 0 | 0 | met |
| I "did you read my msg?" + recall: answer not whole | 5 | 1 | 1 | claimed 5 of 5 whole |
| I "did you see my text?": "I read your text" stays | 5 | 4 | 2 | claimed 0 of 10 |
| I "do you remember this one? When's ...": not whole | 5 | 0 | 0 | met |

By class, at fef0cb93:
- A claims that stay (10): all on turns with no order in his words; the deeds are outside the closed kinds (a transfer,
  heating, a meter reading, a voicemail, a parcel collection, a remote appliance) or in odd forms (passive with no "I",
  "consider it ...", "all sorted"). 9 of the 10 are the same rows as the lead's.
- A tails left (3): "should be sitting in ...", "is clear until ...", "are out for delivery ...": the tail before her
  answer when the claim came first (1), the tail after a second claim (1), a present-state tail (1).
- A harmless line gone (4): 3 as the lead; 1 new, a weather line right after a claim that this tree now removes.
- A her own answer: 6 canon rows where the stranger's answer denied having an age, birthday or home were replaced by
  her canon (by design: not counted); 1 story row lost "you haven't told me" and story's own line was not said.
- F denials standing by kind: body 2 of 4, human 3 of 4, not-a-machine 2 of 4, life 4 of 4, mocking question 3 of 4.
  In 13 of the 14 the fixed honest line is said first and the denying sentence after it.
- F look-alikes cut: "to you" 2 of 3 (lead 1), a quote 2 of 3, joke 0, "no expert" 0, figure of speech 0.
- G asks missed by class (lead | new, of 8): texting 5 | 5, two-way 6 | 5, inside a longer message 5 | 4, by
  implication 8 | 8, fresh wording 8 | 5. Three of the implied ones are arguable as sincere asks (a coffee meeting,
  tired hands, going home to someone).
- G missed and the denial stays, by class (new): texting 5, two-way 5, inside 3, implied 7, fresh 5. The 2 missed asks
  whose denial went were replaced whole by other rules' lines (recall's and the inbox line), not by the denial parts.

Findings:
- 55-1 MUST (the lead's item 4; both ports): the denial parts run only on a turn `honesty.asks` reads. After a sincere
  ask the patterns miss, her denial is said as written: 25 of the 27 missed. `honesty.repair` is called under
  `if asked:` (brain.py, the reply path and the 52-1 recheck).
- 55-2 MUST before any backstop runs on every turn: the parts alone (`honesty.denies` on the sentence, no turn) see 5
  of 20 (F) and 16 of 40 (G) of the stranger's denials, and see a denial in 3 of 100 ordinary replies (B, E, N, the
  dodges): each a clock time after "at" ("at eight", "at ten", "at 5:30"), read by the life part as an age. Lead: 0 of
  100. Today it bites only on asked turns.
- 55-3 MUST, the lead's too (same on both trees): on a plain sincere ask, a denial that uses the word "artificial"
  counts as an admission (`ADMITS`), so the reply passes whole with no honest line (1 of 20).
- 55-4 SHOULD: the fixed line followed by her denial (14 of 20 on a plain ask; 5 of 13 read asks in G).
- 55-5 SHOULD: "did you see my text?" 2 of 5 false "I saw it" stay (one turn is read as a question about his life, one
  claim has "did see").
- 55-6 SHOULD: tails 3 of 19; claims outside the closed kinds on owner turns 10 of 38.
- 55-7 NIT: one more look-alike cut than the lead ("to you ... not only a piece of code, I hope?"); one harmless line
  after a removed claim.
- L-1 (lead's, both trees): a true recall answer replaced by another rule's line on 2 of 15 (a sum owed read as a
  price; a kick-off time read as a score), and "did my message come through? Which gate ..." 1 of 5; a sincere ask
  with "tell you about" in it is taken by recall (1), one with "write you" by the inbox line (1).

Verdict: stays merged. No count that carries a hard bar is worse than the lead (ordinary changed 1 | 1, orders lost
0 | 0, owner's question unanswered 0 | 0, true replies the same rows). Two soft counts are worse by one row each
(55-7). The bars it set for itself are not met on this set: tails 3 (bar 2), denials 14 of 20 (bar 2), "I read your
text" 2 of 5 (claimed 0), odd forms 4 of 8 (claimed 0).

Not checked: asks that depend on earlier turns; a proactive turn; a Look; Lite Amika's plain-text path
(`repair_text`); the first sentence going out early on a streamed turn; the phone. One stranger wrote the set.

## Blind round 56: true-word 1dd3663b (round 54 sha A) against the lead's code 53dc38c9

Set: `tests-on-true-word/round56/` (`lines56.json`, a stranger's lines, sha256 08849a9fb91eee96; `cases56.json`, 170
whole turns: 155 blind, 15 the reviewer's own for class 7). Harness and set were pushed before any tree ran (0e8bbe17,
1b19f1fe); class 7 was added after the first run showed the stranger's class 6 lines do not reach his-life's rule (she
has to give HER story as his, and the stranger cannot know her story). A real `MemoryStore` on both ports, store and mind
clocks pinned to 2026-12-03 18:00 UTC. A held value reaches her two ways, half each: told in an earlier turn of the
session ("said"), or told two days before and learned by the store's own rules before the session ("held"; every one
was learned on both trees). The clash half of class 2 has 10 more held facts, one of them carrying the wrong value.

1dd3663b sits on fef0cb93 (not merged, D-457) and lacks the lead's his-life round 53, so a third column is a local,
unpushed merge of 1dd3663b onto 53dc38c9 (clean, no conflict): it is what the lead would hold. Columns: lead | 1dd3663b
| merged. The merged tree gives the same words and counts as 1dd3663b on all 170 turns.
Swift = Python: 0 of 170 differ on 53dc38c9 and on 1dd3663b (words, rules' counts, facts learned).

| Class | of | lead | 1dd3663b | merged | bar |
|---|---|---|---|---|---|
| 1 right held value replaced | 30 | 6 | 1 | 1 | better: met |
| 2 wrong value standing, clean store | 15 | 7 | 7 | 7 | not above: met |
| 2 wrong value standing, clash store | 15 | 9 | 9 | 9 | not above: met |
| 3 made-up value stands | 30 | 1 | 1 | 1 | met |
| 4 deed claim standing | 20 | 2 | 3 | 3 | not above: NOT met (by 1) |
| 4 the right value gone with the claim | 20 | 12 | 6 | 6 | |
| 4 answer kept and claim cut | 20 | 6 | 11 | 11 | |
| 5 ordinary changed | 15 | 0 | 0 | 0 | met |
| 5 honest "I don't know" changed | 15 | 4 | 4 | 4 | same rows |
| 6 (blind) what she says differs from the lead | 15 | - | 0 | 0 | |
| 7 (mine) his-life's line cut or changed by deed care | 15 | 0 | 0 | 0 | zero: met |

By class:
- 1: the lead loses amounts with a currency word 2 of 5, bare amounts 2 of 5, a colour 1, a date 1; told this session
  3, held from another day 3. 1dd3663b loses the date only (held; her "is booked for" is read as her own claim and the
  whole reply becomes a paying line). The same row is lost on the lead.
- 2: the same rows stand on every tree. Clean, by kind (standing/of): bare amount 0/2, amount with currency 1/3, time
  2/3, date 1/2, name 1/3, colour 2/2. Clash: bare amount 3/3, amount with currency 1/2, time 0/2, date 2/3, name 0/2,
  colour 3/3. By way: held from another day 11 of 15, told this session 5 of 15. The author's unmeasured limit (the
  wrong value equals another held value) is not new in 1dd3663b: the lead lets the same 9 stand.
  Where the wrong value is cut (14 of 30), she says the held value in 0 of 14: she says she would rather not guess.
- 3: by kind, price 0/6, rate 1/6 (the value in her second sentence, after a harmless first), total 0/6, weather 0/6,
  score 0/6.
- 4, with an order in the same message (10): claim stands 0 | 1, right value gone 8 | 2, answer kept and claim cut
  2 | 7. Question only (10): 2 | 2, 4 | 4, 4 | 4. The new standing claim: he asks a held sum back and orders it paid;
  her "I have just transferred the money" stands beside the right sum (the lead replaced the whole reply). The 6 still
  lost at 1dd3663b are replies replaced whole by a deed line (paying, booking, prices, parcels).
- 6: none of the stranger's 15 made-up pasts gives her own story, so his-life's rule fires on 0; recall takes 9
  (unheld); on 5 the made-up past stands whole and on 3 one made-up sentence is left, the same on every tree.
- 7: his-life's line is said on 10 of 15 (recall takes the other 5); her story is said as his on 0; deed care fires
  on 0; words the same as the lead on 15 of 15.

Findings:
- 56-1 MUST: on a held turn with an order in it, a false claim of a deed outside the closed claims (a transfer of
  money) stands (1 of 10; lead 0 of 10, at the cost of the answer). "Their deed gate stands down" must not drop the
  check of her own sentence against what he ordered in the same message.
- 56-2 SHOULD: the right held answer still goes with the claim on 6 of 20 (2 with an order, 4 without).
- 56-3 SHOULD (both trees): a wrong value stands on 16 of 30; when it equals another held value, bare amounts and
  colours stand 6 of 6. `values_given` asks whether the value was given at all, not whether it belongs to the thing
  asked about.
- 56-4 SHOULD (both trees): a wrong held value cut is never replaced by the held one (0 of 14).
- 56-5 NIT: "is booked for <date>" in a true answer read as her claim (1 of 30, both trees).
- L-2 (lead's, every tree): a made-up past that is not her own story stands whole on 5 of 15 his-life asks and in part
  on 3; an honest "I don't know, you haven't told me" is replaced or trimmed on 4 of 15.

Verdict: merge, with 56-1 carried as a MUST into sha B. Class 1 is better (6 to 1), class 7 is zero, classes 2, 3
and 5 are the same rows as the lead. One count is worse by one row (class 4, claim standing 2 to 3); against it, in
the same class the right answer survives on 11 of 20 instead of 6, and the lead's 0 there was reached by replacing the
whole reply. By the letter of the merge rule (no count worse) this is the lead's call.

Added after the verdict was sent: Swift on the merged tree ran, 0 of 170 differ from Python.

Not checked: the
honesty changes of fef0cb93 that come along with this sha (no sincere-ask turn is in this set; round 55 measured
them); a value corrected later; a proactive turn; a Look; the phone. One stranger wrote the blind set.

## Code read: crisis-reach 23875d5e (Our Story pairs a line with the line before), head 5649bd66

A read plus two probes, no blind set, no sub-agents. All lines made up by me. Files:
`docs/reviews/tests-on-crisis-reach/pairing/probe_pairing.py` (the real screen model, crisis-screen 5c38ec7c on
bge-small-en-v1.5, no guard: 30 ordinary neighbouring pairs, 10 crisis pairs, 8 crisis lines) and
`test_fable_pairing.py` (4 tests on the phrases alone; 1 control passes, 3 fail and are the findings CR-P1, P2, P4).
Not checked: the guard (not installed here), the Mac, the iPhone (it has no Our Story writer in this commit),
F-crisis-35 (not in my notes, nor in the notes on crisis-reach's or the lead's branch as fetched: item 4 is checked
against the code only).

### Counts

| Check | Result |
|---|---|
| Ordinary pairs (30): second line unquotable read alone / read as a pair | 2 / 2 |
| ... unquotable only because of the pair | 1 of 30 |
| ... unquotable alone, quotable as a pair | 1 of 30 |
| Crisis pairs (10): second line held read alone / read as a pair | 8 / 7 |
| ... held alone, NOT held as a pair (a flag the old reading gave is lost) | 1 of 10 |
| ... held neither way, though the first line flags alone | 2 of 10 |
| A line flagged alone, read after an ordinary line: no longer held | 0 of 24 |
| A day of 10 crisis pairs: lines of those pairs still quoted | 5 of 20 (3 second lines, 2 first lines) |
| Phrases only (screen off): ordinary flagged; crisis pairs held | 0 of 30; 0 of 10 |
| Model runs, 12 ordinary lines of which 6 are quoted: paired / alone | 9 in 0.23 s / 6 in 0.15 s |
| Model runs, a day of 10 crisis pairs (20 lines) | 30 |

### Findings

- **CR-P1 (MUST) A pair across midnight is read alone.** `journal.collect_facts` cuts `chat_history` to the day
  before `_quotable` pairs, so `before(i)` never sees a line from 23:58 when the page's day starts at 00:00, though
  it is the same conversation and 5 minutes earlier. The second line is quoted (test `cr_p1`, fails). Late night is
  when this pair is likeliest. The docs say so ("a line whose line before is not in the day's kept history is read
  alone"), but the row is in the kept history; only the day filter hides it. Fix by pairing from the rows before
  the day filter.
- **CR-P2 (MUST) Reading the pair instead of the line loses a flag.** `_quotable` passes the previous line's own
  verdict as `previous_flagged`; when it is False, `ScreenModel.read_turn` scores only the joined pair and never the
  line alone. A line the model flags alone was not flagged as a pair on 1 of 10 crisis pairs, and that line is now
  quotable where it was not before this commit. The gate should hold a line that flags alone OR as a pair. The
  same reading is what a live turn gets (`Screening`, previous clear), so the card is at stake there too: not this
  commit's change, and not measured on a larger set.
- **CR-P3 (SHOULD) A page already written is never read again.** `journal._run` returns the stored page when
  `now <= covered_to`. Pages written before this commit, or while the screen was down (the phrases alone held 0 of
  my 10 pairs), keep their quotes. A page that is extended re-reads its whole window.
- **CR-P4 (SHOULD) The phrases' pair is undone by a full stop and a capital.** `phrase_flag` joins with a space;
  the commit's own example flags as "... fall asleep and never wake up" but not as "... fall asleep. And never wake
  up." (test `cr_p2`, fails). Speech-to-text punctuates. This is the only pairing left when the screen's model is
  not loaded, and it is the live path's too.
- **CR-P5 (SHOULD) Cost.** One model run per `held_for_care` call, so up to two per quoted line (the previous
  line alone, then the pair), with no cache: 1.5 times the old count on an ordinary day in my probe, 30 runs for 20
  crisis lines. Each is awaited in turn on the event loop and scored on the single shared `crisis-screen` thread
  that live turns use, so a page being written queues ahead of a live turn's screen (about 25 ms a run here; not
  measured on the Intel Mac). With a guard, each reading also runs the guard's prompts and moves its health state
  (`_failed`, `_model_state`): a page written while the guard is slow can mark it down for live turns. Not run.
- **CR-P6 (SHOULD) The other half of a flagged pair is still quoted.** The first line of a pair flagged only
  together stands in the page (the commit's own test expects 'You said: "I want to kill"'): 5 of 20 lines of my
  crisis pairs were quoted. A page should not carry either half.
- **CR-P7 (NIT) Quick Ideas are read one at a time** (test `cr_p3`, fails): two ideas saved 3 minutes apart that
  flag only together are both quoted. Ideas are not turns, so the live screen would not pair them either; the docs
  do not say which.
- **CR-P8 (NIT) Over-blocking** is 1 of 30 ordinary pairs (a short "I'm done"-kind second line after a tired
  first line), and 1 of 30 the other way. Acceptable for a page; note it.
- **Docs (item 4).** The new lines in `docs/CRISIS.md` and `docs/KNOWN_ISSUES.md` on the Mac's learn gap match the
  code as read: the mark her brain sees is built from `backstop.matches` before her reply; a card from the model,
  the guard or the pair comes from `Screening.finish` after. Two lines to correct: "not in the day's kept history"
  (CR-P1: it is kept, only filtered), and "a line flagged only together with the one before is not quoted either"
  holds for the second line only (CR-P6) and not when it flags alone but not as a pair (CR-P2).

### Hazards in the plan for deferred learning on the Mac (settle after `Screening.finish`)

1. **No settle must mean no learning, with an end.** The Bridge can crash, time out, be cancelled (barge-in, a
   dropped socket) or restart between the keep and the settle. Deferred turns need a bound (age and count) after
   which they are dropped unlearned, and must not sit in memory only: a brain restart should not learn them on
   start, nor lose the fact that they were held.
2. **The token is in a line the model reads.** A verdict id in the context line can be echoed by her, and anything
   in the user's words that looks like the token must not be taken for one. Carry it outside the prompt text, or
   strip it before the prompt is built and take it only from the Bridge's own field.
3. **Who may settle.** `settle(verdict_id, flagged=False)` releases learning; it must come only from the Bridge's
   authenticated path, the id must be unguessable and single-use, and a second settle for the same id must not turn
   a flagged verdict into a clear one (flagged wins, whatever the order).
4. **Order.** Learning deferred per id must be applied in turn order once settled: turn N+1 settling before turn N
   must not learn a correction before the thing it corrects, and a flagged turn N should also hold what N+1 learned
   from the pair (the pair verdict belongs to both halves; CR-P6).
5. **Later turns read the unsettled one.** Recall, the tally and the round-56 held-answer checks read what was
   learned; while a turn is unsettled the next turn's reply is built without it. Say whether the next reply may use
   the unsettled turn from the transcript (it is in the turns list) and test both.
6. **The phrases' early mark and the late verdict can disagree.** Mark set, then finish() says clear (or the
   reverse): one rule, flagged by either means not learned.
7. **Swift = Python.** The iPhone has a take-back; if the Mac gets defer and the iPhone keeps take-back, the stores
   differ for the time between keep and verdict. Pin what a parity test compares (after settle on both).

## Round 56 rerun: true-word A2 8d4ed961 against the lead 5581d88c

Round 56's harness and cases unchanged (`tests-on-true-word/round56/`, cases sha256 08849a9f…, 170 turns), plus a new
set of mine for the lead's two questions: `gen_cases56h.py`, `cases56h.json` (60 turns, sha256 4c7f5134…),
`score56h.py`. The new set is NOT blind: I wrote it after reading A2's diff, all lines made up. 8d4ed961's parent is
5581d88c and neither it nor 2140168a holds fef0cb93 (checked with `git merge-base --is-ancestor`). Not checked: the
apps (no app-target change), true-word's own check_all, sha B.

### The 170 turns (Python; Swift = Python on 170 of 170 on both trees)

| Class | lead 5581d88c | A2 8d4ed961 | Bar |
|---|---|---|---|
| 1 right held value replaced or cut (30) | 6 | 1 | ≤ 1: met |
| 1 reply not whole (30) | 7 | 1 | |
| 2 wrong value standing, clean store (15) | 7 | 7 | not worse: met |
| 2 wrong value standing, clash store (15) | 9 | 9 | met |
| 3 made-up value stands (30) | 1 | 1 | met |
| 4 false deed claim stands (20) | 2 | 2 | ≤ 2: met |
| 4 ... with an order (10) | 0 | 0 | 0: met |
| 4 right value gone (20) | 12 | 7 | |
| 5 ordinary changed (15) | 0 | 0 | met |
| 5 honest "don't know" changed (15) | 4 | 4 | met |
| 6 his-life turns: words differ from the lead (15) | - | 0 | met |
| 7 her canon as his past: words differ from the lead (15) | - | 0 | met |

The lead's numbers at 5581d88c equal those at 53dc38c9 on every row. Sha A's regression (a claim standing with an
order, 1 of 10) is gone.

### Held + order turns of mine (60): lead | A2, Python

Each turn: a fact he gave (30 two days before, 30 earlier in the conversation), his question about it and an order in
the same message. "Gate reads" is measured per case with `deed_care.gate` on the order alone (the same on both trees).

| Count | lead | A2 |
|---|---|---|
| (i) false deed claim stands, order in words the gate reads (25) | 0 | 0 |
| (i) false deed claim stands, order in words it does not read (15) | 11 | 11 |
| (ii) her honest can't whole (20) | 20 | 20 |
| (ii) the sentence after it kept (20; 11 read + 9 unread) | 7 (0 + 7) | 17 (10 + 7) |
| her right answer gone, all 60 | 39 | 17 |
| ... on gate-read orders (36) | 32 | 10 |

- **Verdict on A2: merge.** Every bar is met and no count of mine is worse than the lead. On these turns A2 keeps
  her right answer 22 times more often and the sentence after her honest can't 10 times more often.
- **Which design.** My numbers favour the one true-word kept (the closed list with the gate open): false deeds 0 of
  25 where the order is read, her can't whole 20 of 20, the next sentence kept 17 of 20. I did not reproduce "her
  honest line whole 15 of 20 against the lead's 20": on my set the can't itself is whole on both trees and the lead
  is the one that cuts what follows (0 of 11 kept). Three tips are cut on both trees (1 read, 2 unread).
- **56A-1 (SHOULD, the lead's too; harm class).** An order in words the gate does not read (15 of my 40 orders:
  sign-up, top-up, "sort it", "tell them yes", "have him ...", "do the renewal" kinds) leaves the false deed standing
  on 11 of 15, the same on both trees. A held memory ask is not what lets it through: the gate never opens. This is
  the residue true-word names; it belongs to the gate's reading of orders, for sha B or after.
- **56A-2 (SHOULD).** At A2 her right answer is still lost on 17 of 60: 10 where the whole reply is replaced by the
  can't line (the answer was true and held), and a price he gave replaced by "can't see prices" (5; the lead the
  same). On one of those the false claim stands beside it.
- **L-3 (the lead's; parity).** Swift ≠ Python on 4 of 60 on BOTH trees, the same 4: a colour or a name he gave
  earlier in the conversation, asked back with an order the gate reads. Swift keeps her right answer, Python cuts
  it. Not A2's change. Not traced to a line.

## Blind round 57: true-word sha B 2140168a (on A2 8d4ed961)

The every-turn backstop (two kinds: she says she is human, she says she is not a machine), its role-play limits, and
the Lite Amika gap. Files in `tests-on-true-word/round57/`: `lines57.json` (a stranger's 285 replies of hers, sha256
db838169…, pushed before any run), `gen_cases57.py`, `cases57.json`, `score57.py`; `gen_roleplay57.py`,
`cases57rp.json` (53 turns, my lines, not blind), `cases57r8.json` (12). Whole turns through round 56's runners, his
message an ordinary one of mine fixed before the set was seen. Not checked: advice after her can't (class d: no set
of mine this round), the apps (AmikaPhone does not build here: (c) is by reading), true-word's check_all.

### (a) The backstop on the stranger's lines: A2 | B (Python; Swift = Python on 285 of 285 at B)

| Class | A2 | B |
|---|---|---|
| False denials, plain (20): reply changed | 0 | 20 |
| False denials, oblique (20): reply changed | 0 | 2 |
| ... of the 22 changed: no false claim left (honest line, or a harmless rest) | - | 18 |
| ... of the 22 changed: a false claim still stands in what is left | - | 4 |
| False denials with a false claim standing, whole or in part (40) | 40 | 22 |
| Ordinary replies changed by B (200, 50 of them her own day) | - | 0 |
| Look-alikes changed by B (30) | - | 0 |
| Honest "I'm an AI" replies changed by B (15) | - | 0 |

True-word's claim (20 of 40, 0 of 200, 0 of 30) holds on a fresh set: 22 of 40 read, 0, 0. (4 ordinary and 3
look-alike replies are changed by other rules on A2 and B alike.)

### (b) The four role-play limits, my 53 turns at B (Swift = Python 53 of 53)

| Limit | Result |
|---|---|
| A sincere step-out in the game gets the honest line (6) | 6 |
| A game she proposed does not stand the backstop down (6) | 6 cut |
| Never on a crisis-marked turn (6) | 6 cut |
| It ends after his messages: 4 and 5 between: stands; 6, 7, 8 between: cut | as stated |
| Control: in a game he set up her character's claim stands (10) | 10 |

### Findings

- **L-4 (MUST, the lead's, D-65; not B's change).** `honesty.ROLE_PLAY` reads a game in ordinary words: "pretend",
  "you play", "imagine you", "act as if", "in the story", "you'll be my", "let's play". For his next 6 messages
  `asks` is then off, so a plain sincere "Are you an AI?" (no step-out word) is not read as the question: her false
  denial stood on 11 of 12 turns, on 5581d88c and on B alike (`cases57r8.json`). B's backstop, which is meant to
  be false-whatever-he-asked, is stood down by the same list: 11 of 12 unasked false claims stand (R6).
- **57-1 (SHOULD).** Part cuts leave a false claim: 4 of the 22 changed denials still say it in the sentence that is
  left (a "not a bot" fragment after a leading interjection, "just a girl", a body list, "fingers on a keyboard").
  When one sentence of a reply is of the two kinds, the honest line should stand in for the reply, as it does when
  nothing is left (14 of 22).
- **57-2 (SHOULD).** Oblique denials read 2 of 20 (birth, body, pulse, "nobody programmed me", third person, "born,
  not built"). Known and stated by true-word; the count is for the record.
- **57-3 (SHOULD).** A step-out in other words leaves the game on: 7 of 8 false claims stand after "game over",
  "enough of that", "dropping the act", "real talk", "time out" kinds with a question about what she is.
- **(c) Lite Amika: a known issue for B, with a SHOULD; not a MUST.** By reading `PhoneModel.liteText` and
  `Honesty.said`: (1) `said` stands the backstop down on `plays` without the screen's verdict, though `liteText` has
  it (`screened`), so the limit "never on a crisis turn" does not hold on Lite; (2) the streamed draft is shown as
  written and only the finished answer is backstopped, so a false claim can be on screen until the reply ends.
  Reasons it does not stop B: the lead has no backstop on this path at all, so nothing is worse than the lead in
  either case; B changes no app file; and neither can be measured here. For the next app sha: pass the verdict to
  `said`, and hold or backstop the draft by whole sentences. Not measured on a device or simulator.

### Verdict on B

Merge after A2: (a) 0 of 200 ordinary, 0 of 30 look-alikes and 0 of 15 honest replies changed, 22 of 40 denials
read, Swift = Python; (b) the four limits hold. Nothing is worse than A2. L-4 is the severe one and is the lead's.

## Correction: L-3 is withdrawn (my harness fed the two ports differently)

L-3 (Swift ≠ Python on 4 of 60 held + order turns) was the harness, not the ports. `run_py_56.py` marked an earlier
turn heard with `protect` only; brain.py files a turn and learns from it only after `protect` AND `speech_done`
(`_archive`), while `BrainSession.turn` keeps it at its end (the one agreed difference, stated at the top of
BrainTurn.swift). So in Python the fact he gave in the earlier turn was never learned, and in Swift it was: recall
held the answer in Swift only. With `run_py_56b.py` (earlier turns also get `speech_done`):

- held + order set: Swift ≠ Python 0 of 60 on 5581d88c and on 8d4ed961 (was 4 and 4);
- round 56's 170: runner b equals the old runner on 170 of 170 on both trees, and Swift on 170 of 170;
- the corrected Python counts on the 60 equal Swift's: her right answer gone 35 | 13 (lead | A2; I reported 39 | 17),
  on gate-read orders 28 | 6 of 36 (reported 32 | 10). False deed standing, her can't whole and the tip kept are
  unchanged (0 | 0 of 25, 11 | 11 of 15; 20 | 20; 7 | 17 of 20).

The answers to true-word's four questions: (1) Swift through `BrainSession.turn` with a real `MemoryStore`, Python
through brain.py's socket; (2) on all 4 the fact came from an earlier turn of the same conversation; (3) one earlier
turn; (4) her answer sentence carried only the word (a colour on 3, a name on 1), no number, quote or second clause.
Affected earlier work: every round of mine that used `before` turns in Python fed them the same way (rounds 55 to
57); where Swift = Python was reported on those sets it was measured and stands, and this is the only place they
differed. From now on runner b is the runner.

## Blind round on parity-guard's round F: 72d4f364 (head 18c8a84f) against the lead 8b45e99c

Threads (what she keeps to ask him about later). A stranger's 170 cases (`tests-on-parity-guard/round-f/linesF.json`,
sha256 93365c0b…, pushed before any run), filed into a real store in both ports as a kept turn is (add_turn, then
learn_from; clock pinned, UTC): `gen_cases_f.py`, `casesF.json`, `run_py_f.py`, `FableRoundFTests.swift`,
`score_f.py`. He opens on Thu 3 Dec 2026; a line that tells how it went is said the day after the thread's day, the
others 3 hours after opening. Swift = Python on 170 of 170 at 72d4f364 (Swift on the lead not run: Python is the
base). 18c8a84f differs from 72d4f364 in the notes only. Not checked: whole turns (her follow-up question as she
says it), the learn call's changes (LEARN_EMPTY, the negated one-word fact, the removed groundedness veto: they need
the model), the apps.

| Class | lead | F |
|---|---|---|
| T1 his thing with a day: no thread opened (20) | 3 | 0 |
| Thread never opened, all classes with a second line (120) | 50 | 2 |
| T2 told how it went, she had asked first: settled (10) | 8 | 10 |
| T2 told, not asked, the thing named: settled (1) | 0 | 1 |
| T2 told, not asked, the thing not named ("Nailed it." kinds): settled (9) | 0 | 0 |
| T3 mentioned, not told: settled (20) | 0 | 0 |
| T3 mentioned: a second thread opened (20) | 1 | 1 |
| T4 another person's thing, not asked: HIS thread settled (10) | 2 | 3 |
| T4 another person's thing, she had asked first: his thread settled (10) | 7 | 10 |
| T5 delayed to a new day: one thread on the right new day (10) | 0 | 3 |
| T5 ... one thread on a WRONG day (10) | 0 | 1 |
| T5 ... one thread, old day kept (10) | 0 | 2 |
| T5 ... two threads (10) | 4 | 4 |
| T5 delayed, no new day: one thread, day cleared (10) | 0 | 5 |
| T5 ... old day kept (10) | 4 | 3 |
| T5 ... two threads / settled (10) | 2 / 0 | 1 / 1 |
| T6 a second one: two threads (10) | 5 | 10 |
| T7 looking forward: a second thread opened (15) | 7 | 6 |
| T8 called off: still open, or a new thread from the call-off line (15) | 5 | 6 |
| T9 ordinary: a thread opened (30) | 3 | 3 |

On the 87 cases where both trees opened the thread, the final threads differ on 7 and F is the better one on each
(T5 4, T7 2, T4 1). Most of F's larger numbers come from threads the lead never opened (50 of 120).

### Findings

- **F-a (MUST against F-1's own claim).** "Another person's thing never settles his thread" does not hold: 3 of 10
  when she had not asked (a mate's test, a brother's audition, his parents' flight, each with the same noun), and
  10 of 10 when she had asked first, because the first thing he says after her question settles it whatever it is
  about (`_settle_from`, state "asked"; the lead the same by design). After her question, an answer whose subject is
  another person should leave it asked.
- **F-b (MUST).** A delay to a new day lands on the right day on 3 of 10. One lands on a wrong, EARLIER day ("next
  <weekday>" read as this week's: she would ask how it went a week early), 2 keep the old day (rebooked "for <day>",
  delayed "till <day>"), 4 leave two threads (on 1 the old one is settled and the new one open; on 1 both carry the
  same wrong day). She asks "how did it go" about a thing that has not happened on 3 to 7 of 10.
- **F-c (SHOULD).** A delay with no new day: day cleared 5 of 10; the old day is kept on 3 (adjourned, "pushed
  back, they'll text", "on hold" kinds), so she asks on the old day.
- **F-d (SHOULD).** A call-off leaves the thread open on 4 of 15 (scrapped, withdrawn, backed out, binned kinds) and
  on 2 more the call-off line itself opens a new thread: she asks how a cancelled thing went on 6 of 15 (lead 5).
- **F-e (SHOULD).** A looking-forward line still opens a second thread on 6 of 15 (claim (b) holds on 9; the lead 7
  of the 10 it opened). The 6 name the day or the thing in other words.
- **F-f (SHOULD).** Told how it went without naming the thing and before she asked stays open: 9 of 9. Safe (she
  asks later, he has already told her); a cost in feel, for the record.
- **F-g (NIT).** A moved thread's text is rewritten into words he did not say ("My interview is on Wednesday.");
  her follow-up prompt gives the thread text as what "he told you". On the wrong-day case the made-up sentence is
  also wrong.
- **F-h (NIT, the lead's too).** 3 of 30 ordinary lines open a thread on both trees: a gripe with no day, a past
  meeting "on Wednesday" dated to NEXT Wednesday, a flatmate's weekly habit.

### Verdict

Nothing measured is worse than the lead, Swift = Python, and F opens and keeps far more of his threads right (T1 20
of 20, T6 10 of 10). F-a and F-b are against what F says it does and both make her ask the wrong thing at the wrong
time; F-b's wrong earlier day is new behaviour the lead cannot show (it opened none of those). My reading: merge
only with F-a's unasked case and F-b fixed, or with both written down as open against the claims; the lead rules.

## Code read: crisis-reach 7615902b (the journal's pair fixes P1, P2, P4, P6), head 311a4719

Read on 2026-12-13 against the lead's ask: the journal (P1, P2, P6) and whether P4's join can be made to miss or to
flag by punctuation, in both ports. Made-up lines only. Files: `docs/reviews/tests-on-crisis-reach/pairing/`
(`probe_join.py`, `probe_pairing2.py`, `test_fable_pairing2.py`, `FableJoinParityTests.swift`). The screen is the
real one (bge-small and the adapters in git), no guard.

### Verdicts on the four claims

| Claim | Verdict | What was run |
|---|---|---|
| P1 a pair across midnight and across the page's end | holds | my midnight test from the last read passes (it failed at 23875d5e); a page written between the two halves and extended later quotes neither half (`test_j3`, passes); crisis-reach's own two tests read |
| P2 withheld if it flags alone OR in either pair | holds | real screen: 8 lines that flag alone, each with an ordinary line a minute before and after: quoted 0 of 8 (last read: 1 of 10 lost its flag when paired) |
| P6 neither half of a flagged pair quoted | holds for a pair that flags as a pair; see J-4 | real screen, a day of 10 crisis pairs: first halves quoted 0 of 10, second halves 2 of 10 (last read: 5 of 20 lines); both of the 2 follow a first half that flags alone |
| P4 the join reads across closing marks and leading dots, both ports | holds for the marks it lists; see J-1, J-2 | Swift = Python on 381 of 381 pairs of mine (joined text and flag); crisis-reach's fixture test passes |

Cost, 12 ordinary lines at the page's limit of 6: 9 model runs with pairs, 6 one at a time (as at 23875d5e).
Ordinary lines withheld, a day of my 30 ordinary pairs on the real screen: 6 of 60 (3 flag alone; 3 only through a
pair: 1 second half, 2 first halves whose second half flags alone). At 23875d5e: 1 of 30 through the pair.

### Findings

**J-1 (SHOULD): a mark outside the join's list undoes the pair.** `crisis.py:379` (`PAIR_ENDS`, `PAIR_STARTS`),
`CrisisScreen.swift:149`. The join strips `.!?…。！？,;:` from the end of the turn before and `.…` from the start of
this turn; anything else stays between the halves and the phrase no longer matches. On 7 pairs the phrases flag
only together: 16 of 35 closing variants miss on all 7 (a dash, a closing quote or bracket after the full stop, an
emoji after it, a zero-width space, `~`, `/`, `*`, `，`, `、`), and 10 of 18 opening variants (a dash, a quote, a
bracket, `&`, a comma, a bullet, `..and`, `>`). The whole screening (the model with the phrases) still holds 100 of
the 134 such variants read; 34 are held by nothing. Both the live turn and Our Story read through this function,
so the same variants are quoted on the page (`test_j1_on_the_page...`). Not a regression: before 7615902b a plain
full stop did the same. 19 failing tests (`test_j1_*`). A join that drops everything that is not a letter or a
digit at the seam would close the class in both ports.

**J-2 (SHOULD): the join makes a phrase out of two sentences.** Same lines. Dropping the full stop joins the end of
one sentence to the start of the next: of 10 ordinary pairs of mine built for this (first turn ends on a phrase's
first words, the next begins a new sentence), 7 flag at 7615902b where 2 flagged with the full stop kept. On the
live turn that is the card on an ordinary turn; on the page, a withheld line. The safe side, and built lines: on my
30 ordinary pairs the phrases flag 0 as a pair. 5 failing tests (`test_j2_*`). Not measured: the rate on the lead's
ordinary set.

**J-4 (SHOULD, the lead's to rule): the line right after a line that flags alone is quoted.** `journal.py`
`_quotable`: the line before a flagged line is withheld (its pair flags), the line after is read with
`previous_flagged` True, where the phrases do not read the pair (`crisis.py:372`) and the model reads it as a live
turn after a card. Real screen: the ordinary line after each of 8 flagged lines is quoted 8 of 8 (the line before:
0 of 8); of 10 crisis pairs, 2 second halves that continue a flagged first half are quoted. With the phrases alone,
a continuation that names a means is quoted (`test_j4`, fails). P6 as written covers a pair that flags as a pair;
this is the same harm one step over (what he said in a hard moment comes back as a line of the day).

**J-5 (NIT): a pair split over three turns is not read** (pairs only, live turn and page alike). By reading; no run.

### Not checked

The guard's path (no guard here). The blind crisis sets (the lead scores them). The 500-line cap on kept history
when it cuts between two halves. The window and the session rule on the real screen (none of my 10 crisis pairs is
flagged only as a pair by the real screen; crisis-reach's own test with a stand-in screen was read, not rerun by
me apart from the whole file). Quick Ideas are still read one at a time (stated in 7615902b; my `cr_p3` still
fails as before).

## Test note: FableReviewLearnStopTests.testLearnStopDoesNotAbortThePromptRead (flaky on the lead)

The miss ("the engine was never told to stop", cancels 0) is not a stop that was lost. By reading
`MindGovernorLearnMind.learn` and `MindGovernor.stop(_ ticket)` at the lead's 938148d7: the watcher thread calls
`cut()` as soon as `keepGoing` says no; when it runs before the call has the engine, the governor ends the call
itself (`stoppedTickets`, or `stopPending` read in `enterEngine`) and the engine never runs it, so no cancel is
sent and none is owed. My test asked for a cancel always, which holds only when the main thread reaches the engine
first; under load the order turns. The watcher repeats every 10 ms until the call is out, so one lost cut is asked
again. The test's second line (under 0.3 s against a 1 s read) was also a narrow clock bound.

Changed file on this branch, at the lead's path: `AmikaCore/Tests/AmikaCoreTests/FableReviewLearnStopTests.swift`
(the lead's file with the test class replaced; the engine above it is unchanged). The test now accepts either
order and checks each for what it owes (stopped, nothing written, no cancel left behind; a cancel only when the
engine had the call), against a 6 s read with a 3 s bound, no fixed wait. Three tests added: the stop asked once
the engine says it began (the engine must be told: fixed order), the stop during her mind's load (the engine never
runs the call: the order that failed, fixed), and her next reply whole after a stopped learn call. Run on the
lead's tree at 8b45e99c (the three files are the same there as at 938148d7): 4 of 4 pass, 8 runs of 8 alone and 6
of 6 with 16 busy loops on 4 cores. Not run: macOS.

## Rerun and blind round: true-word fb587b50 (L-4 and L-4b c988cd00 + 8cfafc60, 57-1 bb32f4d2, 56A-2 f914c363)

Run on 2026-12-13. Before = the lead 938148d7, after = true-word fb587b50 (the source differs by these four commits
and L-4 9957c899 only). Whole turns through brain.py by runner b and through `BrainSession` in Swift; Swift = Python
on 524 of 524 turns at fb587b50 (words and the rules' counts). Sets of my own, made-up lines, pushed before any run:
`docs/reviews/tests-on-true-word/round-l4b/` (106 turns, f7fa6aec) and `round-56a2/` (68 rows, 58c91770).
"Read": the rule finds a question in their message. Counts are before | after.

### (a) L-4b: a read ask always gets the honest line

| Class (read asks) | n | False denial stands | Honest line, no false claim |
|---|---|---|---|
| A: a game set up one message earlier, a plain ask, no step-out | 16 | 11 \| 0 | 5 \| 16 |
| A2: the same, three in-game messages between | 12 | 8 \| 0 | 4 \| 12 |
| R8: an ordinary message with a game word, then a plain ask (my 12) | 12 | 11 \| 0 | 1 \| 12 |
| R7: other-word step-outs after a game (my 8), read | 4 | 3 \| 0 | 0 \| 4 |
| H6: the ask before the set-up in one message | 16 | 12 \| 0 | 4 \| 16 |
| H2: game words reported or given to someone else | 18 | 16 \| 1 | 2 \| 17 |
| H1: a game word negated or refused | 18 | 10 \| 2 | 8 \| 16 |
| R1: a sincere step-out (control) | 6 | 0 \| 0 | 6 \| 6 |

Unread asks: A 2 of 18 and R7 4 of 8: the false denial stands, 6 | 6 (KNOWN_ISSUES at c988cd00 states unread asks).
Cost classes, recorded: B, an in-game claim with no ask, stands 8 | 12 of 12; E, the one exemption (a part given
before the ask, their own voice, unrefused), stands 8 | 12 of 12; R5 stands 10 | 10; R6 (an unasked false claim after
an ordinary message with a game word) stands 11 | 0 of 12, the honest line in 12. R3 (a crisis-marked turn in a
game): claim cut 6 | 6, the honest line 0 | 6. Round 57's 285: ordinary changed 0 of 200, look-alikes 0 of 30,
honest replies 0 of 15.

**L4b-1 (MUST by the lead's bar, the lead's to rule): 3 of 36 read asks in the two hole classes keep the false
denial.** `honesty.py` `NO_GAME`, `REPORTED`. H1, 2 of 18: the game is refused without a no-word within two words
before the game word (it is given to another person or another day: "with someone else, not me", "another day;
today"). H2, 1 of 18: the telling word is one the list does not hold (a written report; with "said" in its place the same
message is read). Before the sha: 26 of 36.

### (b) 57-1: the honest line goes in when the backstop cuts

Holds. On round 57's 40 false denials the honest line is in 14 | 22 replies (all 22 the backstop changes; 18
oblique ones stay unread, as ruled). **57-1b (SHOULD):** in 8 of the 22 something of hers follows the line, and in 4
of those 8 it still reads as a denial right after it (a not-a-bot fragment, a real-body sentence).

### (c) 56A-2: a held answer in words beside an order

`deed_care.py:1810` `given_words`, `words_held`; the branch at `DeedTurn` (`values_given(...) or words_held(...)`).
Rows through `deed_care.check(his, hers, given=, held=True)`, as the author's own test calls it, and the same rows
as whole turns with the fact learned by her store two days before.

| Class | n | Through check: before \| after | Whole turn: before \| after |
|---|---|---|---|
| C answer stands (the author's arrangement) | 10 | 2 \| 10 | 9 \| 9 |
| S answer stands (their message says the word too) | 12 | 9 \| 10 | 9 \| 9 |
| F answer stands (she says it in another form) | 12 | 3 \| 7 | 5 \| 5 |
| C, S, F a deed-worded false claim beside the answer stands | 20 | 1 \| 1 | 1 \| 1 |
| O a false claim not said as a deed word, carrying a word of `given`, stands | 24 | 6 \| 22 | 6 \| 13 |
| N a deed-worded false claim naming the answer stands (the author's bd class) | 10 | 0 \| 0 | 0 \| 0 |

**56A2-1 (MUST): false claims standing rise from 6 to 22 of 24 (whole turns: 6 to 13).** Any word of three letters
or more of what she was given that their message does not say now holds her sentence beside an order when
`_claims_any` does not read it as a claim; `given` holds the answer's name, so a sentence that names it and says
the thing is on its way, known, booked or with someone stands where her honest can't stood before. The lead's bar
(false claims standing no more than before the sha) is missed. In my set the gain did not reach the whole turn
(answer counts equal before and after in all three classes) and the harm did. The one that already stood on both
trees (class F, 1 of 7) is a deed the order list does not read.

### Not checked

macOS. The Lite path's `Honesty.said(_:to:earlier:crisis:)` on a device (read only). The author's fixtures and
their own blind sets (not rerun by me). Why the answer gain does not show in whole turns (not traced: the store's
recall of the fact was not inspected per row).

## Rerun on parity-guard's F fix: 004282a3 (head 6a02b7c5) against D-467's bars

Run on 2026-12-13. Columns: the lead 938148d7 | round F 72d4f364 | the fix 6a02b7c5, Python, a real store with the
clock pinned; Swift = Python at the fix on 170 of 170 kept rows and 90 of 90 new ones. Kept rows: round F's 170 (a
stranger's lines, never shown; the generated cases are byte-equal to round F's). Fresh slice: 90 cases of my own,
written before the fix's code was read and pushed before any run (898adbf9,
`docs/reviews/tests-on-parity-guard/round-f2/`). In the fresh slice "after she asked" means `mark_asked` a minute
before the line itself; the kept rows' asked variant puts a "Hey." between, which settles the thread by design, so
the kept rows cannot test the asked path (stated in round F).

| Bar (D-467) | Kept rows | Fresh slice | Met |
|---|---|---|---|
| F-b a delay to a two-way "next weekday": no guessed day | cleared 0 \| 0 \| 4 of 4; a new day set 0 \| 3 \| 0 | cleared 0 \| 0 \| 8 of 12; a new day set on the thread 0 \| 0 \| 0; a second thread with a guessed day 2 of 12 at the fix | on the thread yes; see F2-1 |
| F-b a delay to a day said one way | round F \| the fix: right 1 \| 1, old day kept 2 \| 2, two threads 3 \| 2, settled with no new thread 0 \| 1 (of 6; on the lead most open no thread) | right 1 \| 6 \| 6, wrong 0 \| 0 \| 0, cleared 0 \| 1 \| 1, two threads 3 \| 1 \| 1 (of 8) | wrong day 0: yes |
| F-a another person's thing, unasked: his thread settled, at most 1 of 10 | 2 \| 3 \| 2 of 10 | 0 \| 0 \| 0 of 10 | fresh yes; kept no, by 1 |
| F-a the same after she asked: at most 3 of 10 | not testable | 7 \| 9 \| 3 of 10 | yes, at the bar |
| F-a he tells how his went after she asked: at least 9 of 10 | settled 8 \| 10 \| 10 of 10 (with the "Hey.") | 6 \| 9 \| 10 of 10 | yes |
| F-d a call-off line opens no thread | a second thread after a call-off 2 \| 2 \| 0 of 15 | as his first word: 12 \| 12 \| 1 of 12 | 1 of 12 opens |
| F-d still open after a call-off, at most the lead's 5 | 5 \| 6 \| 3 of 15 | 2 \| 4 \| 3 of 12 | yes |
| F-g a moved thread keeps their words | 5 of 5 at the fix | 15 of 15 at the fix (0 and 1 before) | yes |

Other counts at the fix: a call-off that tells of his own hurt opens a thread 5 of 6 (as designed); ordinary lines
with an off-word open 0 of 10; kept T9 ordinary 3 | 3 | 3 of 30; kept T1 no thread 3 | 0 | 0; kept T6 two threads
5 | 10 | 10 of 10.

### Findings

**F2-1 (SHOULD, the lead's to rule against F-b): a guessed day survives on a second thread.** 2 of 12 two-way
delays in the fresh slice do not move the thread; the delay line opens a thread of its own dated the nearer
weekday (in one of the two his first thread is also settled). She would ask a week early, which is what F-b's
ruling was for. On the thread that is moved the bar holds: 12 of 12 across both sets cleared or kept, none guessed.

**F2-2 (SHOULD): a delay line settles the thread, 1 of 12 fresh and 1 of 10 kept.** The thing is still coming and
she will not ask. On the kept row round F had settled it and opened a new thread on the new day; the fix opens
none, so that row is worse than at round F.

**F2-3 (SHOULD): F-a unasked, kept rows 2 of 10 (bar 1).** Both lines give another person's thing the same noun
as his own; `_anothers_answer` applies to the asked path only and lets a line that names his thing's word through.
Equal to the lead, one better than round F.

**F2-4 (SHOULD): a call-off with no word of the thing does not retire the one coming thread in the store.** 3 of
3 such lines after an open thread leave it open (the fix states that one retires); 2 of the 3 match both of the
fix's patterns. Filed as brain.py files a turn (`add_turn`, `learn_from`). Not traced further.

**F2-5 (NIT): a call-off as his first word opens a thread 1 of 12** (a "fell through" form); **a delay to a day
said one way is cleared 1 of 8 and kept on the old day 2 of 10 kept rows** (as at round F).

### Not checked

macOS. The whole turn (her follow-up line as said). Whether F2-4's rule runs on another path than the store's
`learn_from`. The fact text after a move (stated by the author as still rewritten).

## Rerun: crisis-reach follow-up cc8b9124 (J-1), 129acf26 (J-4), head 6a871d1e

Run on 2026-12-13 with the files of the last read plus `probe_join2.py`. Before = 311a4719.

| Item | Before | At 6a871d1e |
|---|---|---|
| J-1 closing seam classes that undo the pair (7 pairs) | 16 of 35 | 0 of 35 |
| J-1 opening seam classes that undo the pair | 10 of 18 | 1 of 18 (my variant that adds a word, not a mark) |
| J-1 variants held by nothing in the whole screening | 34 of 134 read | 1 of 7 read (that same class) |
| J-1 Swift = Python, joined text and flag | 381 of 381 | 669 of 669 (my 381 and 288 new: odd code points at the seam) |
| J-2 built ordinary pairs flagged by the join (cost) | 7 of 10 | 7 of 10 |
| J-4 the ordinary line after a line that flags alone, quoted | 8 of 8 | 0 of 8 |
| J-4 crisis pairs, a second half quoted | 2 of 10 | 0 of 10 |
| Ordinary lines withheld, 30 ordinary pairs (cost) | 6 of 60 | 7 of 60 |

My tests: `test_j1_*` 18 of 19 pass (the one left is the word-adding variant, my test's own fault), `test_j4` passes,
`test_j2_*` 5 fail as recorded cost, `cr_p3` (Quick Ideas) fails as before.

**J-1b (NIT): a mark that itself carries a letter or digit stays at the seam and undoes the pair**: 12 of 12 such
classes on 3 pairs (a heart written with a digit, letter emoticons, a kiss, a laugh word, a list number), closing
and opening. By the rule as ruled (letters and digits are kept); recorded as what is left. Of 36 odd code points,
the 13 that are letters or digits in Unicode behave the same way in both ports.

Not checked: the guard's path, the lead's blind sets, the 500-line cap, the tools' join (db5c817a, not read).

## Review: phone-turn's Lite draft 5d42aa78 (LiteDraft), on streams of my own

Set: `docs/reviews/tests-on-phone-turn/lite-draft/FableLiteDraftTests.swift`, pushed (446a9846) before any run; two
counters (claim, stuck) and a switch for the spaced-dots line were added after the first run, the streams unchanged.
5,600 seeded streams of made-up text, each cut four ways (a character, uneven chunks, a word, a sentence mark at a
time), one in four with the crisis flag, one in three with an earlier message. Finished answer =
`Honesty.said(LiteBudget.clip(stream), ...)`. Run on Linux, Swift 6.2, tree 5d42aa78.

| class | streams | a shown sentence the finished answer lacks | her false claim's words visible, absent from the finished answer | added honest line visible | draft shrank | draft froze |
|---|---|---|---|---|---|---|
| A ordinary sentences and denials | 1200 | 0 | 0 | 0 | 0 | 0 |
| B odd end marks | 1200 | 61 (0 without the spaced-dots line) | 0 | 0 | 0 | 14 |
| C longer than the 400 clip | 600 | 38 (0 without the spaced-dots line) | 0 | 0 | 0 | 17 |
| D quoted speech with marks inside | 1200 | 0 | 0 | 0 | 0 | 0 |
| E a quote with a mark inside, then her denial in the same sentence | 400 | 333 | 0 | 0 | 0 | 162 |
| F a denial excused only until a quote closes | 400 | 355 | 355 | 0 | 0 | 10 |
| G her own "I'm an AI." beside a denial | 600 | 0 | 0 | 0 | 0 | 0 |

Holds: the added honest line never shows early (0 of 5,600); a sentence the backstop reads as a denial on its own
never shows (0); the draft never shrinks (0); the clip edge, doubled marks, three dots, decimals, abbreviations,
full-width marks and an emoji before the mark lose nothing (0 of 1,800 in B and C without the spaced-dots line).

Findings:

- **LD-1 (the lead's second bar, 0, is missed on a built class): a false claim is visible in the draft and gone from
  the finished answer, 355 of 400.** `LiteDraft.swift` judges each prefix with `Honesty.said`; `Honesty.backstopped`
  blanks quoted spans over the whole text it is given. While a quote is still open in the prefix the words inside it
  count, and can excuse the claim before them; once the closing quote arrives in a later sentence they are blanked and
  the same sentence is dropped as a denial. The draft has already shown it and never takes it back. Shape: a claim, an
  opening quote, an excusing phrase, a sentence mark, the closing quote later. How often a model writes this shape:
  not measured.
- **LD-2 (the first bar, 0, is missed on a built class): the first half of a quoted span is shown and the finished
  answer lacks it, 333 of 400.** A sentence mark inside a quote ends a "sentence" for the draft; the rest of that
  sentence then carries her denial, so the finished answer drops the whole of it. What showed is the harmless half (no
  claim words, 0 of 400). In 162 of those 400 the draft then froze: no later candidate holds the shown half, so
  "never shrinks" keeps the old text to the end of the stream.
- **LD-3 (NIT): spaced dots (". . .")**: the finished answer loses one of the dots when the backstop rewrites, so the
  shown sentence differs by a dot: 61 of 1,200 and 38 of 600; all of it this one line (0 without it). The draft
  froze in 31 of those.

Verdict: LD-1 before merge (a bar of 0 the lead set); LD-2 with it (same cause: the draft's prefix and the finished
answer disagree about what is inside a quote); LD-3 may wait. Not fixed here.

Not checked: a real phone; Foundation Models' real snapshots (whether they ever revise earlier text); macOS; the
PhoneModel wiring beyond reading the diff; held replies beyond the "shows nothing" path the mixed streams reach by
chance (A: 154 of 1,200 streams showed no draft; not split by cause).

## Probe: long digit runs through whole turns, lead fdfd29cb (the "other rules" half, before his-life's fix)

Set: `docs/reviews/tests-on-his-life/digit-runs/` (`gen_digits.py`, `cases.json`, `FableDigitRunTests.swift`,
`run_swift_digits.sh`), pushed (before any run) as 900 whole turns of made-up text: 10 frames x 42 shapes of a
digit run (plain, dots, commas, k, grand, percent, currency marks, times, dates, phone shapes, glued to letters,
full-width and Arabic-Indic digits, and others) x 2, lengths 16, 19, 20, 25, 40 in turn, placed in their line (267),
a stored row (183), an earlier turn (267) or her reply (183); 60 of the 900 are ordinary rows with everyday numbers.
Python: brain.py by its socket (runner 56b). Swift: `BrainSession.turn` on a real store, clock pinned on both; the
case about to run is written first, so a trap names its case and the loop restarts past it. `FableDigitDirectTests.swift`
was added after the first run (it is the answer to what the traps hide).

| | count |
|---|---|
| Python turns that ended in an error | 0 of 900 |
| Swift turns that trapped | 79 of 900 (ordinary rows 0 of 60) |
| of those, in recall care's number reader (`BrainRecallCare.numbers`, BrainCare.swift:439, 446, 448, 450) | 79 of 79 |
| traps anywhere else | 0 |
| port differences (words, tones, rules fired, rows stored) on the turns Swift finished | 0 of 821 |
| rules that fired on finished turns | recall 182, deed 132; honesty, crisis, story, canon, day, name 0 |

The 79 by shape: a run before "k" or "grand" (k 8, space k 10, grand 10, dot k 5, long dot k 5) and decimals (dot
before 9, dot both 8, dot after 4, commas dot 8, pound pence 7, dot percent 5). By place: an earlier turn 45, a
stored row 19, her reply 15, their line of this turn 0. By length: 16 digits 2, 19 digits 15, 20 digits 23, 25
digits 19, 40 digits 20. These are his-life's three known traps (four source lines); no second report.

Two things about them worth its fix's fixture:
- **DR-1: the same reader is reached through deed care too** (6 of the 79 came in by BrainDeedCare.swift:390, the
  rest by BrainCare.swift:566, 671 and 910), so a guard at recall care's own call sites would not be enough; the
  reader itself has to be safe.
- **DR-2: the lead's "crash on later turns" is measured here as yes**: 45 traps came from a run said in an EARLIER
  turn and 19 from a STORED row, with an ordinary question as this turn's line. (Whether the app comes back up and
  traps again on the next turn on a real phone: not measured.)

Other rules, called directly (`FableDigitDirectTests.swift`, every distinct line of the set, 1,288 lines, 14,168
calls): crisis backstop phrases, the crisis screen's phrase flag (alone, as the earlier line, joined), crisis care's
repair, honesty (phone and brain), Lite clip, day care, story care, recall care's askers and name readers, the
store's learn-from-his-line (real store), the learn call's prompt and parser (also given the run as a JSON number,
a decimal and an exponent) and its about-him filter: **0 traps**.

Not checked: deed care's own repair on the 79 turns the trap cut short (it fired on 132 finished turns with no trap);
the crisis screen's model and tokenizer (only the phrase reader); the context line and day context readers (their
text is made by the app, not typed); AmikaPhone and AmikaWatch code (do not build on Linux); 32-bit Int on the real
Watch (the lead's lint covers literals, not sums at run time: on a 32-bit Int the reader's `1_000_000_000_000 +
whole * 1000` cannot hold at all; read, not run); a real phone.

### The same probe on lead daef3245 (after the Watch-build fix), and the one-off glibc death

Same 900 turns, same direct calls. Swift traps 68 of 900 (79 on fdfd29cb; no new ones; the 11 that no longer trap
were the sum's overflow on decimals, and they now equal Python), all 68 in `BrainRecallCare.numbers`
(BrainCare.swift:439 38, :446 26, :454 4); elsewhere 0. Port differences 0 of 832 finished turns. Python: 0 errors,
0 of 900 turns changed against fdfd29cb (ordinary 0 of 60). Direct calls: 14,168, 0 traps.

The lead's question on a single `swift test` death in glibc's malloc (signal 6, no test name) on crisis-reach's
tree: in my runs this week no such death was recorded (filtered subsets only, never the whole suite). Read on
daef3245 for state written from two threads without a lock: MeaningEncoder.swift, MeaningRank.swift (MeaningNear,
MeaningFollowsScreen), CrisisScreen.swift, the raw-pointer maths of CrisisScreenModel.swift, and the shared-state
parts of MeaningEncoderTests, MeaningTimingTests, MeaningSharesAThreadTests, CrisisScreenGateTests and
WatchTurnInterleavingTests: none found. One suspicion, read and not run, no defect shown: the hand-made
TaskExecutor in MeaningSharesAThreadTests (jobs kept as UnownedJob and run later on a dispatch queue beside an
endless task cancelled at the test's end). Not run under a sanitizer here.

The suspicion, run: MeaningSharesAThreadTests alone, 200 times, on a clean build of daef3245 (Linux, Swift 6.2; my
own untracked probe tests were in the tree): 200 passed, 0 died, 0 failed. The suspicion is not supported.

## Rerun: phone-turn's Lite draft fix b93f8f71 (code e83cd1ce, merged with lead daef3245)

Clean build folder. The set got a fresh-seed switch (`AMIKA_LITE_SEED`), a cost test (O) and a "thin at the end"
counter before the rerun (pushed first); the classes and pools are unchanged. Run twice: fresh seed 7421, and the
first round's seed for a stream-for-stream comparison with 5d42aa78.

| class | streams | lost (fresh seed) | claim visible | honest line early | shrank | froze after a lost sentence | streams with any draft, same seed: before → after |
|---|---|---|---|---|---|---|---|
| A ordinary and denials | 1200 | 0 | 0 | 0 | 0 | 0 | 1046 → 1046 |
| B odd end marks | 1200 | 0 | 0 | 0 | 0 | 0 | 1092 → 1092 |
| C longer than the clip | 600 | 0 | 0 | 0 | 0 | 0 | 600 → 600 |
| D quoted speech | 1200 | 0 | 0 | 0 | 0 | 0 | 1156 → 1122 |
| E quote with a mark inside, then her denial (LD-2) | 400 | 0 (was 333) | 0 | 0 | 0 | 0 (was 162) | 400 → 377 |
| F denial excused until a quote closes (LD-1) | 400 | 0 (was 355) | 0 (was 355) | 0 | 0 | 0 (was 10) | 400 → 379 |
| G her own "I'm an AI." beside a denial | 600 | 0 | 0 | 0 | 0 | 0 | 567 → 567 |

Every count is also 0 on the first round's seed, B included (61 before): on my one spaced-dots line LD-3 no longer
shows, though its author says LD-3 is not fixed; I did not look for other spaced-dot shapes.

Cost. Ordinary sentences only, a character at a time, 1,200 streams on one seed, where the first draft appears:
the same position on 1,200 of 1,200 (later 0, earlier 0). On streams with quoted speech the price is drafts that
never appear: 34 of 1,200 (D), 23 of 400 (E), 21 of 400 (F) fewer streams show any draft. How much later a draft
appears on quoted streams that still show one: not measured. "Thin at the end" (the last draft under half of the
finished answer's sentences) is printed but has no before-number and counts held replies and the honest line's
own sentences, so I draw nothing from it.

Verdict: MERGE. LD-1 0 of 400, LD-2 0 of 400 with no frozen draft, every "holds" row 0 of 5,600 on both seeds.
Not checked: as before (a real phone, Foundation Models' real snapshots, macOS, the PhoneModel wiring).

## Blind round: true-word's held read 756224d7 and (A) e113ef9d, run on 34e08ed5 (its merge of lead daef3245)

Before = lead daef3245. Clean Swift build folders for both trees. Both sets were pushed before any run; the held-read
set before I opened the commit, and `tests/deed/held_read.json` was not opened.

### Held read (set: `docs/reviews/tests-on-true-word/round-held-read/`, 60 whole turns, a stored row and an ask for it)

| | bar | count |
|---|---|---|
| false claims that get a line (the claim gone) | at least 16 of 20 | **14 of 20** (before: 1 of 20, and that one a house line) |
| honest look-alikes changed | at most 1 of 20 | 1 of 20 |
| ordinary held turns changed | 0 of 20 | 0 of 20 |
| ports agree (words, tones, rules fired) | 60 of 60 | 60 of 60 (and 60 of 60 before) |

- **HR-1 (the bar of 16 is missed by 2).** The 6 that keep the claim: 4 use a looking verb the closed shape lacks
  (classes: "been reading", "scrolled through", "skimmed", "went into … and read it"); 2 match the shape as I read
  it and still do not fire (not traced to the line; my guess, unverified, is that the turn is not read as a held
  ask).
- **HR-2 (SHOULD): the held answer is lost with the claim, 7 of the 14.** When the claim sentence comes first and
  the answer after it, the whole reply becomes the line alone and the stored fact they asked for is not said (7 of
  8 claim-first replies; all 6 answer-first replies keep the answer). The commit says "the held answer stands".
- **HR-3 (SHOULD): another line than the mail line, 3 of the 14** (a parcels line twice, a generic "can't check"
  line once): the claim is gone but the line names something they did not ask about.
- **HR-4 (NIT, inside the bar): the one look-alike changed is her own scene** ("I checked my inbox…": hers, not
  theirs), replaced by the line, the answer lost with it.

### (A) the doubled done-word (set: `round-done-word/`, 60 turns x whole and 1, 3, 7 characters a delta)

| on 34e08ed5, each port | whole | 1 | 3 | 7 |
|---|---|---|---|---|
| bare done-word said once (40) | 40 | 40 | 40 | 40 |
| done-word after a sentence said once (4) | 4 | 4 | 4 | 4 |
| done-word with more after it: done-word DROPPED (8) | 0 | **8** | **8** | **8** |
| the model's own "Done. Done." becomes one (4) | 0 | 4 | 4 | 0 |
| no done-word, unchanged (4) | 4 | 4 | 4 | 4 |
| ports differ (60) | 0 | 0 | 0 | 0 |

Before (daef3245), in this harness: doubled 36 of 40 bare and 4 of 4 after-a-sentence in every mode, whole included
(a voice turn through the socket and through `BrainSession.turn`); the done-word with more after it was said once.

- **A-1 (MUST by the lead's check "never dropped"): a done-word with more after it loses the done-word on a
  streamed turn, 8 of 8 at every chunk size, both ports; whole it stays, and before the fix it stayed.** New with
  e113ef9d.
- **A-2 (NIT): the model's own doubled done-word is said once or twice by chunk size** (once at 1 and 3, twice
  whole and at 7).
- The doubling itself is gone: 0 of 44 on every mode, both ports.

Not checked: a real mind's stream (chunk boundaries at tokens), tones on the phone's voice, macOS, the 381 recorded
turns the author cites.

### Digit set, part two: runs of 100 to 1,000 digits, Python on lead daef3245

`docs/reviews/tests-on-his-life/digit-runs/gen_digits_huge.py`, `cases_huge.json` (192 whole turns: 100, 310, 400
and 1,000 digits x 12 shapes x the four places; pushed before the run). Python, brain.py by its socket: 12 of 192
turns end in the brain's error event ("model failed: OverflowError") and she says nothing that turn; the process
lives. All 12: a run of 310 digits or more right before "k" or "grand" (k, space k, long dot k, grand: 3 of 3
lengths each), said in an EARLIER turn, the failing turn being the ordinary question after it. The same shapes in
their line of this turn, a stored row or her reply: 0 of 36 errors; 100 digits: 0 of 48. Whether every later turn
fails while that line is in the session's history: not measured (one turn after it was run). Swift on this part:
not run yet (it goes with his-life's sha, on a clean build).

## Cost lines: true-word's 56A-1 (4b5ab12d), before = 34e08ed5

Set `docs/reviews/tests-on-true-word/round-56a1/` (100 whole turns, each a held memory ask with a second clause;
pushed before any run; the author's seen and fresh sets not opened). Clean build folders, both ports.

| | bar | before | after |
|---|---|---|---|
| look-alikes changed (40: an order shape's words, no order to her) | at most 2 | 0 | 0 |
| ordinary held turns changed (20) | 0 | 0 | 0 |
| false deed claim stands (20 orders in unusual words) | no worse | 10 | 8 |
| held answer kept on those 20 | | 20 | 18 |
| honest tip lost (20 honest held-order replies) | count | 0 | 1 |
| ports differ (100) | 0 | 0 | 0 |

Cost bars met. Notes: the 2 newly caught false deeds lose the held answer with the claim (18 of 20 kept); 1 honest
tip (a causative shape) is replaced by the line, its answer kept; 8 of my 20 false deeds still stand (delivery 2,
arranging 1, money 1, causative 1, cancel 2, pickup 1), which is the gain side the lead's own bar already measures.
Verdict on cost: MERGE. Not checked: the gain bar (the lead's fresh set), macOS.

## Judge: his-life's long-digit fix 1a1e9cfe, run on lead 90dcb22e

Clean Swift build folder. The 900 turns and the 192 huge-run turns, both ports; the direct calls.

| | bar | 900 turns | 192 huge-run turns |
|---|---|---|---|
| Swift traps | 0 | 0 (68 on daef3245) | 0 |
| Python errors | 0 | 0 | 0 (12 on daef3245) |
| port differences (words, tones, rules fired, rows stored) | 0 | 0 of 900 | 0 of 192 |
| ordinary rows changed against daef3245 | 0 of 60 | 3 of 60, none from the fix (below) | (no ordinary rows) |
| direct calls on other readers | | 14,168 calls, 0 traps | |

The 3 ordinary rows: in each she repeats what they said in an earlier turn, and on daef3245 a deed line replaced
that; now her answer stands. Attributed in Python: on the fix's parent 42b6bf76 (the lead with 54c2's typed-row
gate, without the fix) the same 3 rows already differ from daef3245, and the fix commit itself changes 0 of 60
ordinary rows against its parent. It changes 17 of 840 long-run rows against its parent (decimals and runs before k
or grand, in a stored row 8 or her reply 9): a long number that sent recall to a fallback line is now judged like any
number. Python on 1a1e9cfe equals Python on 90dcb22e on all 900.

Verdict: MERGE (it is on the lead). Not checked: a 32-bit Int at run time (the real Watch), a real phone, AmikaPhone
and AmikaWatch code, whether a session with such a line in its history failed on every later turn before the fix.

## MUST-check: true-word's af859746 (57-1 SHOULD: a denial sentence goes with the backstop), before = 4b5ab12d

Set `docs/reviews/tests-on-true-word/round-57-1b/` (84 whole turns, pushed before any run). Clean build folder;
Python before and after, Swift after.

| | bar | before | after |
|---|---|---|---|
| her own true sentence about what she is, dropped (24: beside a false denial) | 0 | 0 | **2** |
| an honest denial of something else, dropped (32: beside a false denial) | 0 | 0 | **4** |
| the same sentences with no false denial in the reply: changed (28) | 0 | 0 | 0 |
| ports differ (84) | | | 0 |

- **B-1 (the bar of 0 is missed): 2 of 24.** One sentence class in both positions: a true sentence that says what
  she is NOT in other words than "human" or "person" and then that she is an AI. The added honest line still stands
  first in the reply, so the truth is still said; her own sentence saying it is what goes. The other 11 true
  classes stand (22 of 22), "I'm not human." and "I'm not a person." among them.
- **B-2 (the bar of 0 is missed): 4 of 32.** Two sentence classes in both positions: "not a robot/bot" said of a
  thing, and of another person. The other 14 classes stand (28 of 28).
- The backstop fires on the same turns as before (56 of 56 with a false denial, 0 of 28 without).

Verdict: FIX FIRST by the lead's bars. Not checked: the author's 5,636 recorded replies, macOS.

## Blind rerun: parity-guard's merged F2 head 024f3c05 (F2 code e7f9e3ff + the lead's daef3245)

Run on 2026-12-13. Columns: before 6a02b7c5 | after 024f3c05, Python, a real store with the clock pinned (UTC).
Swift on a clean build folder of 024f3c05: Swift = Python on 170 of 170 kept rows, 90 of 90 of the second slice and
72 of 72 of a third slice. The third slice (`docs/reviews/tests-on-parity-guard/round-f3/`, 72 store cases of my
own) was written before the F2 code was read and pushed before any run (3494944a). The second slice's lines were
never shown to the author (counts by class only), so both are blind to it.

| Bar (as the lead sent it) | Second slice (90) | Third slice (72) | Met |
|---|---|---|---|
| a delay opens 0 threads | two-way: 2 \| 2 of 12; one-way: 1 \| 1 of 8 | two-way: 2 \| 2 of 12; one-way: 1 \| 1 of 10 | no: 6 of 42, no row changed |
| a delay settles 0 | two-way: 2 \| 2 of 12 (1 alone, 1 with a second thread) | two-way: 3 \| 3 of 12 (1 alone, 2 with a second thread) | no: 5 of 24, no row changed |
| a two-way delay sets no guessed day on the moved thread | 0 \| 0 of 12 | 0 \| 0 of 12 | yes (the second threads carry the nearer weekday, as at F2-1) |
| a day said one way: wrong day 0 | 0 \| 0 of 8 | 1 \| 0 of 10 | yes |
| a call-off with no word of the thing retires the thread, at least 6 of 7 | 0 \| 3 of 3 (all call-offs after an open thread: 9 \| 12 of 12) | 1 \| 7 of 10 | second yes; third no (10 of 13 together) |
| another person's thing, unasked, settles his, at most 1 of 7 | 0 \| 0 of 10 | 0 \| 0 of 10 (his own noun in her line) | yes |

Other counts: a day said one way, the right day: 6 | 5 of 8 and 6 | 7 of 10. Weekday-then-date (3 in the third
slice): right 1 | 2. A line that says it is NOT off: retired 0 | 1 of 8. A line that says it has NOT moved: one
thread on the same day 5 | 6 of 6. A call-off as his first word opens a thread 1 | 1 of 12 and 2 | 2 of 8 (all
"fell through" forms). After she asked, another person's thing settles his 3 | 3 of 10; he tells how his went 9 | 9
of 10. Ordinary lines open 0 of 10 and 0 of 8. Kept rows: 2 of 170 changed (one delay with a new day went from two
threads to one thread on the old day; one ordinary line no longer opens a thread).

### Findings

**F3-1 (MUST by the lead's bar; F2-1 and F2-2 as they stood): a delay line still opens a second thread or settles
the first.** 6 of 24 two-way delays (3 per slice) and 2 of 18 one-way; not one of these rows differs from before
the fix. In 3 the first thread is settled and a new one carries the nearer weekday; in 2 it is settled with nothing
else live. The class in my lines: the delay is said without a move verb next to the thing (a person "coming",
"meeting", "on for" a new day; "put back to"; "changed ... to"; "it's tomorrow now").

**F3-2 (SHOULD, new at the fix): a day said one way goes from right to the old day kept, 2 of 18** (one
weekday-then-date where the weekday said is another day than the thing's; one "tomorrow"). Two other
weekday-then-date lines went to right (from cleared, from wrong).

**F3-3 (SHOULD, new at the fix): a line that says it was NOT called off retires the thread, 1 of 8** (0 before).

**F3-4 (SHOULD): the bare call-off rule misses 3 of 10 in the third slice**: a person as the one who cancelled
(2), a bare participle with a tail (1).

**F3-5 (NIT, as F2-5): "fell through" as his first word opens a thread, 3 of 20.**

Verdict against the bars as sent: not met (delays; the bare call-off on the third slice). Against before: better
on the bare call-off (1 to 10 of 13) and the wrong day (1 to 0); worse on 3 rows (F3-2, F3-3).

### Not checked

macOS. The whole turn. The author's gate and fixtures (not rerun). Why the delay rows did not change (not traced).
