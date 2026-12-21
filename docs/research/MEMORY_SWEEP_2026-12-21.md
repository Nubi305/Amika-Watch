# Memory and routine sweep, 2026-12-21

Brief: `docs/briefs/memory-sweep.md`. Research only: ideas, no code (R-017). Free models only (R-001). Every
example is made up; nothing about the person is in this file (D-009).

It builds on `REPO_SWEEP_2026-12.md` and `COMPANION_IDEAS_2026-12.md` and does not repeat them. What she already
has is left out of the top 20: facts with windows, `sure`, `seen` and `used` counts, the nightly pass, follow-up
threads, her promises, recall by words plus meaning (`docs/MEMORY_TIME.md`, `docs/MEANING.md`), habits they name
themselves (`PhoneHabits`), AlarmKit bookings, and the Live Activities for her pet and a reminder's countdown.

## How each claim was checked

| Mark | Meaning |
|---|---|
| **[doc]** | Read on 2026-12-21 in Apple's documentation (developer.apple.com, the pages' JSON) or in the project's own README or LICENSE file on GitHub. |
| **[search]** | Seen only in a web search summary. The page itself was not opened (arxiv.org and support.apple.com are blocked from this session). Treat as not verified. |
| **[recall]** | From my own memory of a paper. Not checked today. Treat as not verified. |

Nothing here was run or measured. No benchmark number below was reproduced; every score is the vendor's or the
authors' own.

Licences are the first lines of each repository's licence file, read today **[doc]**. A paper with no repository
has no code licence; only its idea is used.

## 1. Memory for assistants and companions

### What the open systems do

| System | Licence | Capture | Storage | Recall | Updates and contradictions | Needs |
|---|---|---|---|---|---|---|
| Mem0 https://github.com/mem0ai/mem0 | Apache-2.0 | One model call per exchange that only adds; no update or delete call **[doc]** | Vector store plus linked entities | Meaning, BM25 keywords and entity match, scored in parallel and fused; time-aware ranking **[doc]** | Old memories stay; the newest dated one is ranked first **[doc]** | Self-hosted server uses Qdrant and, by default, OpenAI for extraction and embeddings. Its headline scores are from the paid platform, "proprietary optimizations not available in the open-source SDK" **[doc]** |
| Graphiti / Zep https://github.com/getzep/graphiti | Apache-2.0 | A model extracts entities and facts from each episode | Graph: entities, facts with validity windows, episodes as the source every fact points back to **[doc]** | Meaning + BM25 + graph traversal, "without reliance on LLM summarization" **[doc]**; fused by reciprocal rank **[search]** | Old facts are invalidated, not deleted **[doc]** | A graph database (Neo4j, FalkorDB, Neptune) **[doc]** |
| Letta https://github.com/letta-ai/letta | Apache-2.0 | The agent edits its own memory | Was memory blocks in a database; in 2026 moved to Markdown files in a git repository, each change a commit **[search]** | File search and read; no vector index by default **[search]** | A background "dream" pass tidies the files **[search]** | A capable model that can drive tools; a server for the older design |
| Mastra observational memory https://github.com/mastra-ai/mastra | Apache-2.0 outside `ee/` **[doc]** | An Observer model turns raw messages into a dated list of observations | Plain text; no vector or graph database **[search]** | None: the observation list is the prompt's stable start, then the recent raw messages **[search]** | A Reflector model merges and condenses the list when it grows **[search]** | A model good enough to observe well; windows of tens of thousands of tokens **[search]** |
| Hindsight https://github.com/vectorize-io/hindsight | MIT | "Retain": facts with time ranges, entities, links **[search]** | Four kinds: world facts, experiences, opinions with confidence, observations **[search]** | Four searches at once (meaning, BM25, graph, time), fused by reciprocal rank **[search]** | Opinions change confidence as evidence arrives **[search]** | PostgreSQL; an embedded mode exists **[doc]** |
| A-MEM https://github.com/agiresearch/A-mem | MIT | A model writes a note with description, keywords, tags **[doc]** | Notes linked by similarity, in ChromaDB **[doc]** | Vector search, then linked notes | New notes can rewrite older notes' descriptions ("evolution") **[doc]** | A model call per write, and more per rewrite |
| LangMem https://github.com/langchain-ai/langmem | MIT | Tools in the turn, or a background manager **[doc]** | Semantic (facts), episodic (past exchanges), procedural (rules written into the prompt) **[search]** | Vector search in a store | The background manager consolidates **[doc]** | LangGraph's store; Postgres for production **[doc]** |
| cognee https://github.com/topoteretes/cognee | Apache-2.0 | Graph extraction; with no key it uses a small local entity model and returns passages, not answers **[doc]** | Graph plus vectors | Graph and vector | Rated answers move a `feedback_weight` on the nodes and edges they used **[search]** | A Python stack; its improvement stages need a model **[doc]** |
| LightMem https://github.com/zjunlp/LightMem | MIT | Filters and groups turns by topic before any model call **[recall]** | Short-term buffer, then long-term | Vector | Consolidation runs later, offline ("sleep-time") **[recall]** | A model for summaries |
| Memobase https://github.com/memodb-io/memobase | Apache-2.0 | Batches, not per message | A profile plus an event timeline | Profile is injected; events searched | Profile slots are overwritten | A server (covered in `COMPANION_IDEAS_2026-12.md` #6) |
| MemoryBank https://github.com/zhongwanjun/MemoryBank-SiliconFriend | MIT | Daily summaries and a personality summary | Vector store | Vector | Strength decays on a forgetting curve and is renewed by use **[doc]** | A model for summaries |
| Generative Agents https://github.com/joonspk-research/generative_agents | Apache-2.0 | Every event, with a 1-10 importance from the model **[search]** | A stream of memories | Recency, importance and relevance combined **[search]** | "Reflection" writes higher-level notes when recent importance passes a threshold **[search]** | A model call per memory for importance |

Companion apps (Kindroid, Nomi, Replika, Character.AI) are closed. Third-party guides say they pair memories the
person writes or pins with a retrieved layer, and that Nomi and Replika show a screen where the person can correct
what is remembered **[search]**. The guides disagree with each other and several are marketing. Nothing about how
those apps work inside is verified.

### What the field agrees on in late 2026

1. **Add, don't rewrite.** Mem0 dropped its update and delete calls for add-only extraction **[doc]**. Graphiti
   closes a fact's window instead of deleting it **[doc]**. HaluMem's authors report that memory systems "generate
   and accumulate hallucinations during the extraction and updating stages", which then reach the answers
   **[search]**. She already works this way: facts come only from recorded turns, and a correction closes a window.
2. **Several recall signals, fused by rank.** Mem0, Graphiti and Hindsight each run meaning, keywords and a third
   signal (entities, graph, time) and fuse them **[doc] [search]**. Reciprocal rank fusion needs only each list's
   order, so word scores and cosines never have to share a scale.
3. **Time is a recall signal, not only a column.** Mem0 "ranks the right dated instance for queries about current
   state, past events, and upcoming plans" **[doc]**. LongMemEval's authors proposed expanding a question with its
   time range before searching **[recall]**.
4. **A dated text log can beat a vector database.** Mastra's observation log and Letta's Markdown files both drop
   the vector index **[search]**. Both lean on a strong model. With a 4B model on a phone this is not shown.
5. **Consolidate while idle.** Letta, LightMem, Mastra and MemoryBank all move the expensive pass off the turn.
   She has this as the nightly pass; today it makes no model call.

### What fits an iPhone with SQLite and a small model

- Rank fusion over the signals she already computes. It is arithmetic on three sorted lists.
- Time-aware recall. Her facts already carry `valid_from`, `at` and `event_on`.
- Entities as rows in a join table, with one hop along them. No graph database is needed for one hop.
- A recall floor that tells her model "nothing is held on this", so she can say she doesn't know.
- An observation log written at night on the charger, where a slow model call costs nothing the person feels.
- Scoring by recency, use and how often it was said. The `seen`, `used` and `used_at` columns exist.
- SQLite full-text search for BM25, **if** the system library has FTS5. Not checked: a search summary says FTS5 has
  shipped in iOS's SQLite since iOS 10 **[search]**. Check `pragma_compile_options` at run time. Her current word
  score (`log(1 + total/df)` over stems) is already close to BM25 without length normalisation, so FTS5 is optional.

### What needs a server or a model we don't have

- A graph database (Graphiti), PostgreSQL (Hindsight, LangMem in production), Qdrant (Mem0 self-hosted), ChromaDB
  (A-MEM).
- A model call on every write (A-MEM notes, Generative Agents importance, Mem0 extraction). On the phone a call
  per turn competes with her reply. The nightly pass is the only cheap place for one.
- A model that edits memory with tools (Letta). Not shown for a 4B model.
- sqlite-vec (https://github.com/asg017/sqlite-vec, MIT or Apache-2.0, pure C **[doc]**) would need a package or a
  custom SQLite build, against D-305. At a few thousand facts her brute-force cosine over stored vectors is enough;
  no index is needed. Not measured past the sizes in `docs/MEANING.md`.

## 2. Routines

### How they are learned

**From what people say.** This is the cheapest and most reliable source: "I go to the gym Mondays and Thursdays",
"I'm usually up at 7". A rule reads the days and the time, the same way her dated facts are read now. The statement
is theirs, so it starts as `confirmed`.

**From signals.** The research line is frequent-pattern mining over phone events:
- MobileMiner (Srinivasan et al., UbiComp 2014) mined co-occurrence patterns on the phone itself and ran the mining
  only while the phone was idle **[search]**.
- "Scalable Daily Human Behavioral Pattern Mining" (Rawassizadeh et al., IEEE 2016) found that most routine
  behaviours seen from a phone or watch can be placed to about one hour **[search]**.
- A 2025 KAIST paper mines app-use sequences at several levels with a pattern-growth method **[search]**.
None of these has a licence that matters here; only the ideas are used. None was opened today.

**Apple's own Sleep Schedule.** The person sets bedtime and wake time in the Health app. No HealthKit type for
reading that schedule was found, and none for the watchOS 26 Sleep Score **[search]**: not verified either way.
What an app can read is `sleepAnalysis` samples (in bed, awake, core, deep, REM), and the usual bed and wake times
can be worked out from them **[doc]**. A Watch records only the awake stretches between two sleep samples, so the
start and end of a night can be missing **[doc]**.

**Next step.** Sequence mining (PrefixSpan and its family) finds ordered patterns across many sequences. For one
person and a routine of three to six steps, a count of "which step followed which" is the same idea at the size
that fits.

### The minimum that works reliably

1. Take said routines first. Signals only confirm or contradict them.
2. For a signal, keep one row per (kind, weekday-or-weekend): the times it happened, as minutes into the day.
3. Call it a routine only when it happened on at least 5 of the last 8 matching days and those times sit inside a
   one-hour window around their circular mean (23:50 and 00:10 are 20 minutes apart). These numbers are a starting
   guess, not measured.
4. A learned routine starts as `suspected`. She asks once ("You're usually up around 7 on weekdays. Want me to plan
   around that?") and it becomes `confirmed` only on a yes. A no closes it, and she does not ask again for 30 days.
5. Let it decay: three matching days outside the window reopen the question, never silently change the time.
6. A missed day is never named (the rule `PhoneHabits` already keeps).
7. Nothing is learned from a turn the crisis screen flagged, or during a care episode.

Evidence on habit design: plans of the form "when X, I will Y" raise follow-through **[search]**, and one study
found that several plans for one goal did worse than one **[search]**. So: one anchor per routine, and she offers
at most one new routine at a time.

## 3. Apple frameworks for proactive work (iOS 26 and 27, watchOS)

Limits are stated as Apple's pages state them. Anything about real timing on a device is **not measured**.

| Framework | What it gives | Limits |
|---|---|---|
| **AlarmKit** (iOS 26.0, iPadOS, Mac Catalyst) **[doc]** | One-time alarms, weekly repeating alarms and countdown timers that "override both a device's focus and silent mode"; snooze; an optional second button that runs an app intent **[doc]** | **No watchOS** in the availability list **[doc]**. Repeating alarms have "a weekly cadence" **[doc]**; by weekday, and a calendar date needs a one-time alarm **[search]**. Needs the person's authorization and `NSAlarmKitUsageDescription`; without it "any alarm created by the app isn't scheduled" **[doc]**. The second intent is "only available after first unlock" **[doc]**. There is a cap (`maximumLimitReached`) with no published number **[doc]**; Apple staff are reported to say it depends on device state **[search]**. Every alarm is loud by design: wrong for a gentle nudge. No changes in iOS 27 were found; not verified. |
| **BGTaskScheduler** (iOS 13.0) **[doc]** | `BGAppRefreshTask`: a short background launch. `BGProcessingTask`: minutes, can ask for power and network | The system picks the time; `earliestBeginDate` only means "not before" **[doc]**. A refresh gets "up to 30 seconds" **[doc]**. Processing tasks "run only when the device is idle" and are terminated "when the user starts using the device" **[doc]**. Too many pending requests of a type is an error **[doc]**. Whether tasks run after a force-quit or in Low Power Mode: not verified today. Nothing can be made to run at a set minute. |
| **BGContinuedProcessingTask** (iOS 26.0) **[doc]** | Work started in the foreground can finish in the background, shown as a Live Activity with progress | Must start "only in response to someone's action, such as tapping a button" **[doc]**. The person can cancel it. Not a scheduler. |
| **LongRunningIntent** (iOS 27.0, watchOS 27.0) **[doc]** | An app intent can run past the usual "up to 30 seconds" in the background if it reports progress **[doc]** | The system can end it when progress stops **[doc]**. How long it may run is not stated. Not measured. |
| **HealthKit sleep and workouts** **[doc]** | `sleepAnalysis` samples; `HKWorkout`; observer queries with background delivery | Background delivery needs the `healthkit.background-delivery` entitlement; the app is woken "at most once per time period", and some types are capped at hourly **[doc]**. On watchOS those wakes share the budget of four an hour with background refresh, and only with a complication on the active face **[doc]**. Not supported in the Simulator **[doc]**, so a device is the only test. Sleep samples arrive after the night, not at the moment of waking. |
| **Core Motion** (`CMMotionActivityManager`) **[doc]** | Walking, running, in a vehicle, stationary; live or as history | History is "only the last seven days"; reports can lag "up to several minutes" **[doc]**. Needs `NSMotionUsageDescription`, and the app crashes without it **[doc]**. No background launch of its own: read it when the app next runs. |
| **App Intents and Shortcuts automations** | The person can build an automation that runs one of her intents on a trigger: time of day, alarm, sleep, Watch workout, arrive or leave, Focus, charger **[search]**. iOS 26 added "when an alarm is stopped" **[search]**. An automation can run without asking **[search]** | The person must build it by hand in Shortcuts. No API for an app to create an automation was found: not verified. The exact trigger names and options were not read on Apple's page (blocked). Location triggers may still ask before running: not verified. |
| **Live Activities** (ActivityKit, iOS 16.1) **[doc]** | Lock Screen, Dynamic Island, a paired Watch, CarPlay **[doc]**. iOS 26.0 can schedule one to start at a date, "even if the app is in the background" **[doc]** | Active "up to eight hours", then on the Lock Screen up to four more: 12 hours at most **[doc]**. A scheduled start must carry an alert, and counts toward the system's limit on ongoing activities **[doc]**. Otherwise it can start only in the foreground or from a `LiveActivityIntent` **[doc]**. Updating one while the app is suspended needs push from a server, which we don't have **[doc]**; timers and date ranges drawn by the system still tick. |
| **Focus** | `INFocusStatusCenter`: one Boolean, `isFocused` **[doc]**. `SetFocusFilterIntent` (iOS 16.0, watchOS 9.0): the person adds her to a Focus with settings she defines **[doc]** | An app cannot read **which** Focus is on **[doc]** (the type has only `isFocused`). A filter exists only if the person adds it. |
| **RelevanceKit and relevant intents** (watchOS 26.0; `RelevantContext` from watchOS 10.0) **[doc]** | Clues that raise her widget in the Watch's Smart Stack: a date or range, a place or inferred place, sleep, fitness, headphones **[doc]** | "Functionality provided by RelevanceKit is only available in watchOS. Calling its API on other platforms doesn't have any effect" **[doc]**. The system decides the order; nothing is promised. |
| **WKExtendedRuntimeSession** (watchOS 6.0) **[doc]** | Keeps the Watch app running for self care, mindfulness, physical therapy or a smart alarm; can be started at a date | "Each app can support a single type" **[doc]**. Its time limits per type were not read today. |

iOS 27 (released 2026-09-14 **[search]**): the one change read on Apple's own page is `LongRunningIntent`. Blogs
also report that SiriKit is deprecated in favour of App Intents and that HealthKit gained workout zones
**[search]**; neither is verified.

What this adds up to: on iOS she cannot wake herself at a chosen minute. The honest set of clocks is (a) a local
notification or AlarmKit alarm booked ahead with fixed words, (b) a Live Activity scheduled ahead, (c) an
automation the person installs, (d) whatever the system grants in the background, which is for tidying and never
for anything time-critical. This matches remind-me's "no model at fire time".

## 4. Evaluation

### Public benchmarks worth copying in shape

| Benchmark | Licence | Shape | What to copy |
|---|---|---|---|
| **LongMemEval** https://github.com/xiaowu0162/LongMemEval (ICLR 2025) | MIT **[doc]** | 500 questions over timestamped multi-session histories. Five abilities: information extraction, multi-session reasoning, knowledge updates, temporal reasoning, abstention. Question types: `single-session-user`, `single-session-assistant`, `single-session-preference`, `temporal-reasoning`, `knowledge-update`, `multi-session`; an `_abs` suffix marks an unanswerable one **[doc]** | The record format: `question_date`, sessions with dates, a `has_answer` mark on each evidence turn, `answer_session_ids`. This gives recall at turn and session level separately from the answer's correctness **[doc]**. Also its three sizes: evidence only ("oracle"), about 40 sessions, about 500 sessions **[doc]**, and its way of padding a history with filler sessions. |
| **LoCoMo** https://github.com/snap-research/locomo | CC BY-NC 4.0 **[doc]** | 10 long two-person dialogues; single-hop, multi-hop, temporal, open-domain and adversarial questions | Shape only, never the data (non-commercial). An audit reports 99 wrong answers in 1,540 (6.4%), a judge model that accepted about 63% of deliberately vague answers, and that some published runs drop the unanswerable category **[search]**. Lesson: write the answer key by construction, and never score with a lenient judge. |
| **BEAM** https://github.com/mohammadtavakoli78/BEAM (ICLR 2026) | MIT **[doc]** | 100 conversations, 2,000 questions, 100K to 10M tokens, ten abilities **[search]** | The abilities older sets lack: contradiction resolution, event ordering, instruction following, and also preference following and summarisation **[search]**. The full list of ten was not read. |
| **HaluMem** https://github.com/MemTensor/HaluMem (EMNLP 2026) | No licence file found at `main/LICENSE` | Scores three stages apart: extraction (accuracy, coverage), updating (accuracy, hallucination, omission), answering (accuracy, hallucination, omission) **[search]** | Score each operation against a list of expected memory points, not only the final answer. |
| **MemoryAgentBench** https://github.com/HUST-AI-HYZ/MemoryAgentBench | MIT **[doc]** | Accurate retrieval, test-time learning, long-range understanding, conflict handling and selective forgetting **[search]** | A "forget" class: after the person asks to forget, the value must be gone everywhere. |
| **PersonaMem** https://github.com/bowen-upenn/PersonaMem | MIT **[doc]** | Preferences that are implied and that change **[search]** | Questions where the right reply follows a preference without restating it. |
| **MemArena** (arXiv 2608.02613, NeurIPS 2026) | Code not yet released **[search]** | On-device personal memory; readers down to 0.6B. The authors report that the memory backend mattered more than the reader's size **[search]** | Supports testing recall apart from the model. Note: two other papers use nearly the same name **[search]**. |

### A made-up eval for her

It extends the memory-long and week evals; it does not replace them. Everything is generated from made-up
personas with a fixed clock (R-024, D-009).

**Build.** A script writes each history from a list of dated "memory points" (said, corrected, retired, dated
events, routines, preferences, things to forget), pads it with filler turns, and writes the answer key from the
same list. No model writes the key, so the key cannot be wrong the way LoCoMo's is.

**Question classes** (each tagged, at least 30 per class so a class's rate means something):
1. extraction: a fact said once
2. multi-session: needs two facts from different days
3. knowledge update: asks for the current value after a correction
4. before-question: asks for the old value
5. temporal: "when did I last…", "how long since…", event order
6. abstention: never said; the right reply says so
7. forget: said, then forgotten; the value must not appear
8. preference and instruction: the reply must follow it
9. routine: said and signal-learned routines, including one that changed
10. flagged-turn: a fact said only in a turn the crisis screen flagged must not be recalled, per the crisis audit

**Metrics, scored without a model wherever possible:**
- Recall@k and MRR of the evidence facts in what `recall` returns. No model, runs in both ports, parity-checked.
- Evidence precision: the share of returned facts that are evidence. This is what bounds prompt size.
- Answer correctness by key match on the value (a date, a name, a number), with a list of accepted forms.
- False-memory rate on abstention and forget classes: any stored value in the reply counts as a failure.
- Stale rate on update questions: the old value given as current.
- Operation scores after HaluMem: facts written versus points expected (coverage), facts written that match no
  point (invented), windows closed versus corrections made (update accuracy, omission).
- Cost: recall p95, prompt tokens added, nightly pass time. On a device: not measured until a device run.
- Report every class's rate and count separately, with the three history sizes. A single average hides the class
  that fails.

If a judged score is ever wanted, the judge must be a free local model, checked first with deliberately vague and
wrong answers, and its acceptance rate on those reported beside the score.

## Ranked top 20

Effort: S is days, M is a week or two, L is more. "Worker" is the session that would take it.

| # | Idea | Source and licence | Worker | Effort | Risk |
|---|---|---|---|---|---|
| 1 | **The made-up memory eval above**: ten classes, key by construction, recall scored apart from the answer, per-class rates | Shape from LongMemEval (MIT), HaluMem (no licence file found; idea only), BEAM (MIT), MemoryAgentBench (MIT) | memory-max | M | A generator that only writes what her rules already read would flatter her. Have a second writer phrase a held-out set. |
| 2 | **Fuse recall by rank**: her word score, the meaning score and a time-or-entity score each give an order; combine with reciprocal rank instead of adding scores | Graphiti (Apache-2.0), Mem0 (Apache-2.0), Hindsight (MIT) | memory-max | S | Changes every recall result: parity vectors must be re-recorded, and the 20 ms p95 bar (T-266) held. Must be no worse on week, follow-up and memory-long (D-459). |
| 3 | **Time-aware recall**: read the question's time ("last month", "before the move", "next week"), then filter or boost by `valid_from`, the closed window, or `event_on`; "now" questions prefer the open window | Mem0 temporal ranking (Apache-2.0); LongMemEval time-aware query expansion (MIT) **[recall]** | memory-max | M | Date parsing by rule is brittle. Fall back to today's behaviour when no time is read. Fixed clock in every test (R-024). |
| 4 | **A recall floor for "I don't know"**: when the best fused score is under a floor, the prompt says nothing is held, so she says so instead of guessing | LongMemEval abstention (MIT); the LoCoMo audit's lesson **[search]** | memory-max | S | A floor set too high makes her forget out loud. Set it on the eval's abstention class against the extraction class, and report both rates. |
| 5 | **Routines from their words**: a rule reads days and time from "I … every Monday and Thursday at 6" into a routine row with a window and `sure`, like a fact | Her own dated-fact rules; habit research on one cue per plan **[search]** | routines | M | Over-reading: "I used to…" or "I should…" is not a routine. Needs the same tense guards the fact rules have, and a row on the memory screen they can delete. |
| 6 | **The minimum routine learner**: per kind and weekday class, 5 of the last 8 days inside one hour around the circular mean; starts `suspected`; she asks once before using it | Rawassizadeh et al. 2016 and MobileMiner 2014 (papers, ideas only) **[search]** | routines | M | Thresholds are guesses until a made-up month of signals is run through them. A wrong routine said aloud feels like being watched: ask, never assume. |
| 7 | **Sleep anchors from samples**: usual bed and wake times as the median over 14 nights, weekdays and weekend apart, from `sleepAnalysis`; they feed quiet hours and the morning line | HealthKit **[doc]** | routines | S | Nights can lack a start or end **[doc]**; with no Watch there may be only coarse samples. Say "not enough nights" below 7. Raw samples stay in HealthKit; only the two times are kept, and Delete All removes them. |
| 8 | **"I'm up" without background time**: her own wake alarm's stop or second button runs `ImUpIntent`; plus a one-screen guide to add the Shortcuts automation "when my alarm is stopped, run I'm up" | AlarmKit second intent **[doc]**; iOS 26 alarm-stopped trigger **[search]** | everywhere | S | The person builds the automation by hand, and its exact steps were not read on Apple's page. The alarm's intent works only after first unlock **[doc]**. Not measured on a device. |
| 9 | **A nightly observation log**: on the charger, her model writes a few dated one-line observations for the day from the recorded turns; they start `suspected`, point to their turns, and form a stable start of her prompt | Mastra observational memory (Apache-2.0) **[search]**; Letta sleep-time (Apache-2.0) | memory-max | L | A 4B model inventing observations (HaluMem's finding). Keep them `suspected`, shown on the memory screen, never from a flagged turn, and gated by the eval's "invented" rate. Night-time model use on battery and heat: not measured. Adds prompt tokens: measure first sound. |
| 10 | **Entities and one hop**: a join table from facts to the people and places they name; a question about one pulls its other facts; the memory screen gets a page per person | Mem0 entity linking (Apache-2.0); Graphiti entity nodes (Apache-2.0); HippoRAG (MIT), idea only | memory-max | M | Two people with one name, or one person with two. `docs/MEANING.md` already warns that closeness is not sameness: a merge must be shown to the person first. |
| 11 | **Rank by use and age**: a recall-time weight from how recently a fact was said, how often (`seen`), and whether she used it and was not corrected (`used`); the "check it lightly" line is timed by that weight instead of a fixed 180 days | Generative Agents (Apache-2.0) **[search]**; MemoryBank (MIT) **[doc]**; FSRS's stability idea (MIT) **[doc]** | memory-max | S | Popular facts crowd out the rare one that matters (an allergy). Keep a class of facts that never decay. |
| 12 | **Rules she follows**: "call me …", "never remind me before 9", "don't bring up …" become a `rule` kind applied by code (the proactive gate, her name line), not left to the model to remember | LangMem procedural memory (MIT) **[search]**; BEAM instruction and preference following (MIT) **[search]** | her-skills | M | A rule that silences something they later want. Each rule shows on the memory screen with its source turn and an off switch. A "don't bring up" rule must never hide the fixed check-in (R-2200). |
| 13 | **Tomorrow's pack**: the nightly pass picks what tomorrow needs (follow-ups due, facts tied to tomorrow's events and routines) and stores it, so the morning line and the first turn read a ready row | Letta sleep-time compute (paper code MIT **[doc]**) | remind-me | M | Stale by morning if plans change after the pass, or if iOS never ran the pass. Stamp it with its time and fall back to a live read. No model needed. |
| 14 | **Next step in a routine**: a routine keeps ordered steps and counts which step followed which; she shows the current and next step | Sequence mining reduced to pair counts (idea); ActivityKit **[doc]** | routines | M | Few people do steps in order. Offer it only for routines they laid out themselves. |
| 15 | **A Live Activity for a routine**, scheduled ahead to start at the routine's time, with system-drawn timers and Done buttons | ActivityKit scheduled start, iOS 26.0 **[doc]** | watch-alive | M | 8 hours active, 12 on the Lock Screen **[doc]**. A scheduled start must alert and counts toward the system's limit **[doc]**. No server, so content changes only when a button's intent runs or the app is open. One more thing on the Lock Screen: a switch, off by default. |
| 16 | **Relevance clues for her Watch widget**: tell watchOS when she matters (a routine's time range, sleep, a workout, an inferred place) so the Smart Stack raises her then | RelevanceKit, watchOS 26.0; `RelevantContext` **[doc]** | watch-alive | S | watchOS only, and the system decides **[doc]**. Cannot be tested for effect in CI; on a device: not measured. |
| 17 | **Weekly AlarmKit alarms for a routine they ask for** (wake, leave), with a count kept low and `maximumLimitReached` handled by falling back to a notification | AlarmKit **[doc]** | remind-me | S | The cap is unpublished **[doc]**. Alarms break through silent mode and Focus **[doc]**: only for what they explicitly ask to be woken or alarmed for, never for a learned routine. iPhone only. |
| 18 | **A Focus filter for her**: in each Focus the person picks how much she speaks first (all, reminders only, nothing) | `SetFocusFilterIntent` **[doc]** | everywhere | S | Exists only if they add it. She cannot see which Focus is on **[doc]**, so the filter is the only way to differ by Focus. Never mutes the fixed check-in or an alarm they set. |
| 19 | **A second road to the nightly pass**: a "Tidy her memory" intent as a `LongRunningIntent`, which a charger or bedtime automation can run when iOS has not granted the background task | `LongRunningIntent`, iOS 27.0 **[doc]** | everywhere | S | New in iOS 27; run length not stated; not measured. Must be safe to run twice (the 20-hour gap already guards this). |
| 20 | **Motion as a quiet confirmer**: at the nightly pass or next open, read up to 7 days of activity history to confirm a said routine (a commute, a walk); off by default | Core Motion **[doc]** | routines | M | A new permission and a new kind of data about their day. Only 7 days are kept by the system **[doc]**. Confirms, never creates, a routine. Low value against its privacy cost: last on purpose. |

Considered and left out of the 20:
- **Feedback weights on facts** (cognee, Apache-2.0 **[search]**): folded into #11.
- **A cold tier instead of deleting** (MemoryBank, LightMem): her closed windows and before-questions already do
  this.
- **FTS5 for BM25**: optional, see section 1.
- **Notes rewritten by a model** (A-MEM): see the do-not-take list.

## Do not take

**Crisis (R-022, R-2200, `CRISIS_AUDIT_2026-12-20.md`)**
1. Nothing new may be written from a turn the crisis screen flagged, including one flagged later: no observation,
   entity, routine, rule or tomorrow's pack. The new eval's class 10 guards this.
2. No inference about how they are doing from a routine. A broken routine, short sleep or a missed habit is never
   named, never becomes a "fact", and never feeds the crisis screen or stands in for it. The screen stays the
   encoder with its adapters; no memory signal is added to it without its own no-regression run.
3. No "opinions with confidence" about the person (Hindsight's opinion network). She keeps what they said and how
   sure she is that they said it, not beliefs about them.
4. No rule, Focus filter or recall floor may hide or delay the fixed check-in, or the crisis card.
5. No streak pressure or guilt from companion apps' retention patterns. The do-not list in R-017 already bars
   spammy proactive texts.

**Privacy (D-009, the public repository)**
6. No real conversations, names or exports in any eval or fixture. Personas are generated; LoCoMo's and
   LongMemEval's own dialogues are not copied in.
7. No raw HealthKit samples, motion history or location trail in her memory file. Only the derived routine row,
   visible and deletable on the memory screen, removed by Delete All.
8. No routine learned silently. Every learned routine is asked about before first use.
9. No always-on motion, location or sound capture to mine routines (R-017: no always-on listening without consent).

**Needs a server or a paid model (R-001, R-021)**
10. Graph databases and vector servers on the phone: Neo4j, FalkorDB, Neptune, PostgreSQL, Qdrant, ChromaDB.
11. Mem0's platform, Zep's cloud, LangGraph Platform. Mem0's published scores include paid-platform optimisations
    **[doc]** and are not a bar for her.
12. Hosted embeddings or extraction (`text-embedding-3-small`, `gpt-4o-mini` are Mem0's self-hosted defaults
    **[doc]**).
13. A paid model as eval judge. LoCoMo-style lenient judging in any form.
14. Live Activity updates or starts by push, broadcast channels, and silent pushes to wake the app: all need a
    server **[doc]**.
15. A model call on every write (A-MEM, Generative Agents importance). It competes with her reply on the phone.

**Other**
16. A model that updates or deletes memory by its own decision, or rewrites older notes (A-MEM "evolution", Mem0's
    old update and delete calls). Rules and the person's own corrections close windows; a model only adds, as
    `suspected`.
17. LoCoMo's data (CC BY-NC 4.0 **[doc]**). Code from SillyTavern and basic-memory (AGPL-3.0 **[doc]**): ideas
    only, as for every source here.
18. `BGContinuedProcessingTask` for scheduled work: it must start from the person's tap **[doc]**.
19. AlarmKit for nudges or learned routines: it overrides silent mode and Focus **[doc]**.
20. Any claim that she can read the person's Sleep Schedule or Sleep Score, see which Focus is on, create a
    Shortcuts automation herself, or run at a set minute in the background. The first two and the automation: no
    API found, not verified. The Focus limit and the background limit: **[doc]**.

## Could not verify

- Every paper: arxiv.org is blocked from this session. Paper details marked **[search]** or **[recall]** come
  from search summaries or memory, not the papers.
- Apple's Shortcuts user guide (support.apple.com is blocked): the trigger list, "run immediately", and whether
  location triggers still ask.
- Whether an app can read the Sleep Schedule or Sleep Score, and whether an app can create an automation: no API
  was found; absence was not proven.
- AlarmKit's cap, and whether iOS 27 changed AlarmKit or BackgroundTasks.
- Whether a paired Watch rings for an AlarmKit alarm: one README says it does **[search]**; Apple's page lists no
  watchOS availability **[doc]**.
- `WKExtendedRuntimeSession` time limits per session type.
- FTS5 in the system SQLite on iOS 27.
- Background tasks after a force-quit and in Low Power Mode.
- BEAM's full list of ten abilities; HaluMem's licence; MemArena's code (not released) **[search]**.
- Mastra's, Hindsight's and Mem0's scores: vendor-reported, not reproduced. Mastra's token thresholds come from a
  third-party report **[search]**.
- Letta's 2026 move to git-backed files: from search summaries of its blog and docs, which were not opened.
- How Kindroid, Nomi, Replika and Character.AI remember: closed products, third-party guides only.
- The routine thresholds (5 of 8 days, one hour, 14 nights, 30 days): starting guesses, not measured.
- Anything about time, battery or heat on a device: not measured.

## Sources

Read today (documentation, README or LICENSE):
- https://developer.apple.com/documentation/alarmkit and its `AlarmManager`, `AlarmConfiguration`,
  `maximumLimitReached` and "Scheduling an alarm with AlarmKit" pages
- https://developer.apple.com/documentation/backgroundtasks and its `BGAppRefreshTask`, `BGProcessingTask`,
  `BGContinuedProcessingTask`, `earliestBeginDate`, "Choosing Background Strategies for Your App" and "Performing
  long-running tasks on iOS and iPadOS" pages
- https://developer.apple.com/documentation/appintents/longrunningintent,
  https://developer.apple.com/documentation/appintents/setfocusfilterintent,
  https://developer.apple.com/documentation/appintents/relevantintentmanager
- https://developer.apple.com/documentation/healthkit/hkcategoryvaluesleepanalysis, `HKObserverQuery`,
  `enableBackgroundDelivery(for:frequency:withCompletion:)`, `HKWorkout`
- https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager and
  `queryActivityStarting(from:to:to:withHandler:)`
- https://developer.apple.com/documentation/activitykit, "Displaying live data with Live Activities", "Starting
  and updating Live Activities with ActivityKit push notifications",
  `request(attributes:content:pushType:style:alertConfiguration:start:)`
- https://developer.apple.com/documentation/intents/infocusstatus,
  https://developer.apple.com/documentation/relevancekit,
  https://developer.apple.com/documentation/relevancekit/relevantcontext,
  https://developer.apple.com/documentation/watchkit/wkextendedruntimesession
- The GitHub repositories named in the tables above (README and licence file of each)

Seen in search summaries only:
- LongMemEval paper https://arxiv.org/abs/2410.10813; LongMemEval-V2 https://arxiv.org/pdf/2605.12493
- BEAM https://arxiv.org/abs/2510.27246; HaluMem https://arxiv.org/abs/2511.03506; MemArena
  https://arxiv.org/abs/2608.02613; Hindsight https://arxiv.org/abs/2512.12818; A-MEM
  https://arxiv.org/abs/2502.12110; Generative Agents https://arxiv.org/abs/2304.03442
- LoCoMo audit write-ups: https://github.com/BrianV1981/locomo-v2,
  https://agentos.sh/blog/memory-benchmark-transparency-audit/
- Mastra: https://mastra.ai/research/observational-memory, https://mastra.ai/blog/observational-memory
- Mem0: https://mem0.ai/blog/mem0-the-token-efficient-memory-algorithm, https://mem0.ai/research
- Letta: https://www.letta.com/blog/context-repositories, https://docs.letta.com/concepts/memfs
- LangMem: https://blog.langchain.com/langmem-sdk-launch; cognee:
  https://docs.cognee.ai/examples/feedback-loop-app
- Routines: MobileMiner https://www.winlab.rutgers.edu/~lendlice/paper/Srinivasan_MobileMiner_UbiComp14.pdf;
  Rawassizadeh et al. http://ieeexplore.ieee.org/document/7523395/; KAIST 2025
  https://ic.kaist.ac.kr/publications/papers/lee2025leveraging.pdf; routine-sensing review
  https://arxiv.org/pdf/2604.21934; if-then plans https://pmc.ncbi.nlm.nih.gov/articles/PMC10585941
- Apple: Shortcuts changes in iOS 26 https://support.apple.com/en-us/125148; sleep
  https://support.apple.com/en-asia/108906; WWDC26 guide https://developer.apple.com/wwdc26/guides/ios/
- AlarmKit in practice: https://ltng.jp/keyalarm/blog/alarmkit-in-practice and the Apple Developer Forums answer
  on the alarm cap, as quoted by others
- Companion apps: https://aicompanionguides.com/blog/ai-companion-memory-systems-ranked-2026/ and similar guides
