# speed-root: report to the lead (2026-12-23)

Written here because a message from this session to the lead's is refused (F-tools-2701). Every number says where it
was measured. "Linux" is one cloud container: 4 x86 cores, llama.cpp b13004 on the CPU, Qwen2.5-0.5B q4_0, her real
persona prefix (2,468 tokens there), her sampling. Nothing here was measured on a Mac or a phone by this session.

## 1. The causes, ranked by whether they can cost time on the phone

| # | Cause | Proven where | Can it cost time on the phone? |
|---|---|---|---|
| 1 | A turn that finds no saved prefix reads her whole prefix inside the turn, and nothing timed it | Code, and the bar's own numbers add up (below) | Yes: first run, after an update or a SOUL.md edit, after Delete All, and whenever a build was cut by leaving the app before its save |
| 2 | Her model kept the first loader's thread count | Linux, fixed in e5a4ece | Yes: a Watch turn's 1 thread, or a hot load's 2, stuck for every later turn |
| 3 | The Mac "alone" number was taken at 4 threads with the app closed; the app asks for 2 of 3 cores | Read in `storm_machine.py`; Linux shows 2 against 3 threads is 17 against 26 tokens/s | No: a simulator Mac's core count |
| 4 | Other busy threads on the same few cores | Linux: 2 threads on 3 cores with 2 spinning threads, 17.0 falls to 9.6 tokens/s | Only if something of the app's spins beside her; not seen in the code |
| 5 | Per-token work in the turn or on the main thread | Not found: Linux whole turn is 97.5% of the engine alone (median of 6) | Would count on the phone; nothing found to fix |

**The 41 unnamed seconds (your 15:25 message).** On a `prefix=built` reply, `prefillMs` times only the tokens after
her prefix (`MindLlamaEngine.swift`, the decode of `plan.newTokens`). The read of the prefix's own tokens, its save
and its read-back were timed by nothing. The bar's cold turns: `firstTokenMs` 45,510 less `prefillMs` 3,733 is
41.8 s; 2,466 tokens in 41.8 s is 59 tokens/s, the bar's own cold read speed (57). So those two turns read her prefix
themselves: the prime (D-27836) did not cover them. Why it did not is the prime's owner's to say; the reading in
section 3 gives two ways (the turn went first; a prime cut by leaving saves nothing).

From bc74398 the prompt-read line ends `buildMs= saveMs= restoreMs=` on such a reply, so the next probe names it.

**Reading at 38 tokens/s warm against 207 to 232 alone** is not explained by this session. On Linux a warm turn
reads its 17 to 28 new tokens at 72 to 86 tokens/s where the whole prefix reads at 144: a short read is dominated by
its single batch and the first-token sample, so "tokens/s" over 20 tokens is not comparable with a 2,466-token read.
Part of the Mac gap may be that; the rest is threads and contention (rows 3 and 4) until a probe says otherwise.

## 2. What the next Mac probe must read

- `STAGE prompt-read … prefillMs= firstTokenMs= buildMs= saveMs= restoreMs=`: on a cold turn, `buildMs` near 41,000
  confirms row 1.
- `STAGE wrote n= tps= threads= cores= maxGapMs= onTokenMs= stop=`: `threads` against `cores`; a high `maxGapMs` with
  a low `onTokenMs` is the engine starved, a high `onTokenMs` is the app.
- `STAGE engine-threads threads=N was=M` and `STAGE engine-build threads= cores= …` (once).
- `STORM-MACHINE-APP … reply-tps=`: the same Mac alone at the app's thread count. Compare `wrote tps=` with this
  line, not with `STORM-MACHINE`.

## 3. Leaving the app for a few seconds and coming back (your 16:45 message)

Read in the code at 494e35a by a subagent, spot-checked by me in `MindGovernor.swift`; nothing measured.

1. **Leaving.** `appWillResignActive` cuts a GPU reply (waits at most 2 s) and frees her GPU model. The engine's
   held conversation goes with it.
2. **Returning.** `appDidBecomeActive` only sets a flag. The reload is `PhonePocket.readyAhead` from scenePhase
   active: `loadAhead`, then `prime`, on a detached thread. It is skipped in Low Power Mode.
3. **A message sent at once** waits for whoever holds the governor (`busy`): the load ahead, the prime, or a reply
   that leaving cut before its first word and that is being run again on the CPU (`cpu-retry`; returning does not
   cancel it, and the next reply then unloads the CPU model and loads the GPU one).
4. **How long it should take on a phone:** a load (1.2 s in their checkup) plus her prefix's restore plus the turn's
   own words. On Linux the same sequence is 0.54 s. The restore's time on a phone is not measured.
5. **What could make it a minute:**
   - **A cold relaunch, not a return.** "Her mind is ready" is raised when `ready` goes false to true, and both
     `lastMindReady` and `mindReadyNotice` live in memory only (`PhoneSetup.swift:33,46,219-233`). A resign and
     return cannot raise it; a new process with the file present does. So iOS most likely ended the app while they
     were away. That is an inference from the code.
   - **Her whole prefix read again** on that launch (row 1): no state file, or a build cut before its save.
   - **Apple's model answered in her place.** If the plan refuses her (memory, heat, battery) or her engine is
     "stuck", the turn goes to `.lite`. Its first-token bound is 60 s (`MindBound.apple`; hers is 180 s). This fits
     "about a minute" and "a wrong little answer".
6. **Can another mind answer without the person being told? Yes.** `BrainChoice.label(iPhoneWasChosen: true)` is
   always `.phone` (`PhoneModel.swift:3031`), so the badge reads "on iPhone" for her mind and for Apple's alike. They
   are told only after a bound cut a model.
7. **Two defects to give their owners** (not mine to fix): the notice has no saved "already shown"; a turn answered
   by Apple's model carries her badge.

What would tell these apart on the phone: the answer's exact words, Settings > Crashes and Hangs, and the new
checkup rows below.

## 4. The checkup's whole-turn rows (built, bars provisional)

`AmikaCore/Checkup/CheckupHerTurn.swift`, run after the mind's ten turns. Her real prefix and sampling on a made-up
line, through her governor, with no memory, history, session or learner. Four stages:

| Stage | What it does first | Linux, Send to first word |
|---|---|---|
| cold | unloads her model | 17.3 s with no saved prefix (2,468 tokens read at 144 tokens/s); 0.54 s restoring it |
| primed | unloads, loads ahead, primes (as the app does on a return) | 0.24 to 0.25 s |
| warm | nothing: the turn after | 0.22 to 0.23 s |
| after 5 s away | resign-active, 5 s, active again, sent at once | 0.25 s (Linux has no GPU model to free) |

Each stage prints ten lines: Send to first word, model load, her prefix built or restored, prompt tokens read,
prompt read speed, write speed, longest wait between tokens, the app's own time in her tokens, threads, cores.

**Bars, provisional until an iPhone has run them:** first word at most 3,000 ms primed and warm (the checkup's
existing first-token bar), at most 5,000 ms after 5 s away, none cold (read, not judged: no phone has been timed
reading her prefix); write speed at least 8 tokens/s (the existing bar). The simulator job excuses the two barred
lines as it does the other mind lines (`CHECKUP_EXCUSED`).

**Not built:** Send to her first word *shown* (the rows stop at her engine's first word; on Linux the turn chain
added nothing measurable); write speed while her voice and her drawing run; the crisis screen and the learn call
beside the turn. `PhoneCheckup.swift` was parsed, not compiled: it needs your Compile run. The stage logic it calls
is in AmikaCore and runs on the real engine on Linux.

## 5. Keeping more than the prefix across turns

Not proposed with numbers: I did not measure the 12 turns that re-read 227 to 853 tokens. The engine already keeps
the longest common prefix with the turn before (`keep`); what changes between turns is the now-block ahead of the
history. Any proposal has to start from where that block sits in the prompt, which D-378 and D-518 decided.

## 6. A burst of messages: proposal (nothing built)

The file and line facts here come from a subagent's reading of the code at 494e35a; I did not re-read each one.

**Today.** `phoneTurns` takes one queued message per loop (`PhoneModel.swift:2489-2493`); `ChatQueue` has no "take
all". A queued message gets only the phrase backstop, alone, on arrival; its model screen and the pair read wait
for its own turn. A turn cut before a word leaves their words in Chat only.

**Rule.** When a typed message arrives while a turn is in hand and none of her words for it is on screen, that turn
is cut and one turn answers every unanswered message. When her reply is already on screen, the message queues as
today; and messages found waiting when a turn ends are answered together.

**"None of her words is on screen"** is `streaming.isWorking` (no stream yet) or `streaming.isBusy &&
streaming.draftIsEmpty`. Not the `shown` mark: a Stop before any word fires it too.

**What changes.**

- **AmikaCore, new, tested on Linux:** `BurstPlan.decide(turnInHand:)` giving cut or queue; `ChatQueue.takeAll()`;
  `BurstText.join` (their messages in order, one per line, as the one user message her prompt carries).
- **`sendTyped`:** enqueue exactly as today (phrase read alone, card at once, early tell), then ask `BurstPlan`; on
  cut, call a new `cutForBurst()`.
- **`cutForBurst()`**, not `stopAmika()`: it handles both of Stop's branches (`turnsAtWork.stop` before the stream,
  `streaming.markStopped` during it) without Stop's visible effects (`petCancelled`, presence) and without the
  "Stopped before I answered." line a flagged turn would otherwise show.
- **`phoneTurns`:** after a cut turn, or at a turn's end with several waiting, take all. Then, for each message in
  order and under its own turn id: their Chat line, `screenFirst`, hands. Then one mind turn over the joined text of
  every message hands did not answer, and `reports.end` and the card for each id.
- **`BrainSession.turn`:** the cut turn runs `provisional` so it marks no follow-up as asked; nothing else changes.
- **`MindGovernor`, `PhonePocket`, `PocketTurn`:** no change. `stop(ticket)` already cuts a reply that is reading,
  loading or waiting, and the engine keeps what it had read, so the merged turn reads only the new words.

**What stays true.**

- **Crisis.** Every message is still read by the phrases on arrival, alone. Each is still read by the model alone
  and with the one before, in order, under its own id, so `CrisisScreen`'s pairing is unchanged. No card is later:
  today the second message's model read waits for the whole first turn; here it waits only for the cut. A screen
  already running for the cut turn runs on and its card lands, as with Stop today.
- **Each ask is done.** Hands read one text and return one line, so they run per message, each with its own id and
  its own verdict clearing its deed; a message whose hands acted is not run again by the merged turn.
- **Stop** stops the merged turn as it stops any turn. **her-messages** drafts and the learn call are untouched: a
  cut turn keeps nothing, so there is nothing to learn from it.

**Tests that would pin it:** `BurstPlan` and `ChatQueue.takeAll` cases; a source pin that `phoneTurns` screens and
runs hands per message before the one mind turn; a crisis test that message 2 of a burst is paired with message 1
and its card is not after today's; a test that a hands deed is done once. `StopWhileHandsWorkTests` pins exact
counts of `turnsAtWork.run(` and `turnsAtWork.stop(`: those change on purpose and must be re-pinned, not loosened.

**Yours to decide before I build:**

1. Scope of the first version: typed messages only (my proposal), leaving Watch turns and intents as today.
2. Whether messages waiting when a turn ends with her words shown are answered together (my proposal: yes) or one
   by one as today.
3. What Chat shows for a cut turn: nothing (my proposal), or a small "answered below" mark.

## 7. `diagnosticd` at 141% beside her (crash-storm's observation, your 17:50 message)

Read in the code at 7a90089 by a subagent; nothing run on a Mac, every rate computed from the code.

- **The app's own log volume is too small to explain it.** In a typed turn on her own mind it writes about 1.5 to 2
  lines a second, and only with the Release probe on: one token mark per 10 tokens (`BrainMindModel.swift:72`), one
  `main-gap` line per 5 s, a `main-beat` line now and then (`ReleaseProbe.swift`). The bar's stage marks are 20 to
  30 lines a turn, not per second. On a device build it is about 0: the sink is never set.
- **Nothing logs per token, per chunk or per frame:** not the relay loop, not `PhoneBrainTurn.run`, not her drawing
  or her voice. llama.cpp's log goes to memory only (`MindLlamaLog`). No `print` or `NSLog` in the app or the core.
- **`stability.yml` runs no `log stream` during the tests.** `compile.yml`'s release probe does, narrowed to
  `amika.phone` / `stage` (lines 331-332).
- **The likelier source (inference, not measured):** the test tooling's own live log capture, with the storm test
  taking a whole snapshot of the app every 0.3 s (`StormRealPathUITests.swift:52-56`). The release probe's test was
  already moved to one look every 3 s because looks every 0.5 s held the app's main thread
  (`ReleaseProbeUITests.swift:36-38`).
- **So this cannot cost time on a phone,** and it is a second thing on her cores on a 3-core Mac (row 4 of
  section 1: Linux halves her speed when two busy threads share 3 cores with her 2).
- **To settle it on a Mac:** `diagnosticd`'s CPU with the poll at 0.3 s against 3 s, and with the app writing while
  no test runner is attached; and which of `log`, `xcodebuild`, `testmanagerd` is running at the peak.
- **Not read:** FluidAudio's own logging while her voice plays (its source is not in the repository); it would ship.

## 8. The two lock files

`AmikaCore/MindLlama/Package.resolved` and `AmikaCore/PhoneEval/Package.resolved` pin swift-asn1 1.8.1 where the
core's pins 1.7.6. Each is its own package and resolves alone; the gate passed with them as they are. They do not
have to agree for the gate. For a Mac build: not checked on a Mac. MindLlama is one of the app's packages (`project.yml:28,97`); as I
understand Xcode, it resolves a project's packages into the project's own resolved file and does not read a local
package's lock file, so these two should not matter there. If Compile disagrees, delete the two files rather than
move the core's pin.
