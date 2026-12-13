# Review of the app code since 48498344 (brief: docs/briefs/fable-review-app.md)

Scope: `git diff 48498344..HEAD -- AmikaPhone AmikaWatch Shared` at 928c686, and the AmikaCore logic those files call.
Nothing was fixed. Nothing here was run on an iPhone or a Watch: every device effect below is **not measured**.

"Reproduced" means a test in `AmikaCore/Tests/AmikaCoreTests/FableAppReviewTests.swift` fails on Linux (Swift 6.2,
`swift test --filter FableAppReviewTests`: 4 tests, 12 issues). Those tests fail on purpose, so `swift test` is red on
this branch until the fixes land. "Read only" means found by reading the code; the app does not build on Linux.
All example words are made up.

## Ranked findings

### 1. Ordinary talk is sent to a Mac that is not there (bug; reproduced)
`AmikaCore/Sources/AmikaCore/BrainOnIPhone.swift:44`, `BrainChoice.swift:195` (MacNeed.of), `AmikaPhone/Models/PhoneModel.swift:1366,1389`.
With her mind ready, any turn that holds a word of MacNeed's lists goes to the Mac, whatever the setting.
- State: her mind downloaded, no Mac (the goal's setup), app just launched (LiteSwitch starts `.full`, so `macAway` is false).
- He says "My sister sent me a message and I cried" (`.mail`), "I had a long meeting today and I feel drained",
  "The news about my uncle made me sad" or "I could not turn off my thoughts last night" (`.tools`).
- Result: `answerOnIPhone` returns false at :1389; the turn waits out the Bridge's timeouts against
  `http://192.168.1.10:8000` (longer than a background Watch turn has), then Lite answers or the Watch shows
  "Bridge offline". Once the switch is in lite mode she says the fixed line "I can't reach your Mac right now, so I
  can't check your messages. Ask me again when it's back." to all of the above.
Test: `ordinaryTalkStaysWithHerMind`.

### 2. The ML screen's verdict does not reach the card on several routes (crisis; part reproduced)
a. Reproduced. `PhoneModel.swift:1432-1435` → `BrainChoice.swift:877` (PhoneBrainTurn.run) → `StreamRelay.swift:73`.
   On the iPhone's own turn the verdict rides only on `done`. A turn that breaks after her first sentence
   (`.failed(sentAnything: true)`), or that he stops or barges into, closes through `StreamRelay.careNotice`: the
   phrase backstop alone. Words only the ML screen flags get no card. Test: `aBrokenTurnKeepsTheScreensVerdict`.
b. Read only. `PhoneModel.swift:608` (`onPhone` → `CrisisBackstop.screened`, `CrisisBackstop.swift:188`) takes phrases
   and the Bridge's `care` only. It is the one screen for every Lite reply (`relayLite` :615), the refused and
   did-not-hear replies (:800, :830) and the error reply (`liteUnavailable` :841, called at :1458 with the verdict in
   scope). `turnVerdict` is already computed on these routes (:809, :1383) and used only for her hands.
   State: her mind not downloaded yet, Lite answers, he says something only the ML screen flags → no card.
c. Read only. The Apple-model branch of `answerOnIPhone` passes no verdict to its prompt (her own mind gets the
   crisis note); the card still comes with `done`.

### 3. PocketPolicy's plan is never obeyed (bug; read only)
`AmikaPhone/Services/PhonePocket.swift:254` (plan stored in `lastPlan`), `PhoneModel.swift:1359-1400`, `MindGovernor.swift:133`.
The plan (low free memory, critical heat, low battery → Lite or no load) is recorded for the Lab and nothing else
reads it; `MindGovernor.enterEngine` loads the GGUF regardless.
State: free-account signature (see 10), little memory free, Watch Talk with the phone locked → the 2.5–2.9 GB load
starts anyway → iOS ends the app, the Watch hears nothing until its 40 s timeout.

### 4. First turn after a background relaunch misses her mind (bug; read only)
`AmikaPhone/Services/PhoneHerMind.swift:90`, `ModelDownloads.swift:312-329`, `AmikaPhoneApp.swift` init.
`prepareIfReady` reads `MindDownload.shared.file`, whose `ready` is set by an async Task started in MindDownload's
init; nothing touches MindDownload or `prepareIfReady` at launch.
State: iOS relaunches the app in the background for a Watch Talk → first `prepareIfReady` sees no file → that turn
goes to Lite or the Bridge path. `PhonePocket.mind` is nil until then, so PocketReload's pre-load at `talk_start`
cannot run on the turn it exists for. Not checked: whether a view touches MindDownload in a background launch.

### 5. Main-thread calls wait behind a model load (bug; reproduced)
`AmikaCore/Sources/AmikaCore/MindGovernor.swift:133-149` (the lock is held through `engine.load`), callers
`AmikaPhone/Services/PhoneMind.swift:75-87`.
`stop()`, `appWillResignActive`, `setThermal`, `memoryWarning`, `unloadIfIdle` wait for the whole load.
State: a cold load is running and he locks the phone or taps Stop → the main thread is held for the rest of the
load; `resignWaitSeconds` (2 s) does not bound it. Test: `mainThreadCallsDoNotWaitForALoad` (1.5 s load → 1.5 s wait).
Also read only: `prepareIfReady` opens the SQLite store and reads the persona on the main actor before every turn's
first use.

### 6. A turn that arrives while the last one is still stopping is swallowed (bug; read only)
`PhoneModel.swift:1392-1396`. After a 1 s wait, `streaming.isBusy` → `return true`: the turn counts as answered,
nothing is sent, the Watch gets no error, and her hands may already have been booked at :1386. StreamingRelay's
`stopGrace` is 2 s and a phone-mind reply is cancelled only after the relay ends (`producer.cancel()` :1447).
State: he taps Stop on the Watch and asks again within a second or two, or a Watch Talk arrives while the iPhone
answers a typed turn → silence for 40 s. The Mac path (`streamToWatch`) returns false here and falls back.

### 7. The background task is given back while she is still answering (bug; reproduced)
`AmikaCore/Sources/AmikaCore/PocketWake.swift:35,72`. `idleLimit` (25 s) counts only chunks in and out.
State: his question's last chunk at 0 s, cold load (PocketReload.loadBudget 20 s) + prompt + first sentence + Kokoro
(6 s) → `.end(.idle)` at 25 s, the app is suspended mid-reply, nobody tells the Watch. On `.outOfTime` and
`.expired` no error reply goes to the Watch either. Test: `aTurnStillBeingAnsweredKeepsItsBackgroundTask`.

### 8. His words go to the default LAN address when no Mac was ever paired (privacy; read only)
`PhoneModel.swift:26,114-124,1398-1399`. `client()` has no "paired" guard (empty key accepted) and the default URL is
`http://192.168.1.10:8000`. On every phone-mind turn while the switch is `.full` (each launch starts there),
`brainScreen(heard)` POSTs his words in plain HTTP to whatever answers at that address on the current network
(`blocksPlainHTTP` only stops known public Wi-Fi).

### 9. A finished model download can be lost (data loss; read only)
`AmikaPhone/Services/ModelDownloads.swift:114,247-254`. A background download that ends with nobody waiting is moved
to `tmp/ModelTransfers/<UUID>` and remembered only in memory (`landed`).
State: the 2.5 GB download ends while the app is suspended, the app is ended before `MindDownload.start()` runs
again → the file is orphaned in tmp (iOS may purge it) and the download starts over. The relaunch for URLSession
events does not touch MindDownload.

### 10. Free-account install: the App Group name in Info.plist is not the one signed (bug; read only, not measured)
`Shared/PetStore.swift:17`, Info.plist key `AmikaAppGroup` in the app, Watch app, widgets and complication;
`Config/Entitlements/AmikaPhone.entitlements:13`.
WatchBridge renames the group to `group.<bundle id>.<TEAM ID>`; the code reads `group.<prefix>.amikawatch` from
Info.plist. `UserDefaults(suiteName:)` then returns a store the extensions cannot see and `containerURL` returns nil:
the complication and widgets show no pet or mood, the art pack falls back to the app's own folder. No crash found
(all optional). phone-ship's fix had not landed on `claude/epic-brown-wgr4lg` when this was written (last commit seen
73a7e5b). `com.apple.developer.kernel.increased-memory-limit` is probably dropped by a free profile: see 3.

### 11. The pocket day counts replies that were never delivered (measurement, R-002; read only)
`AmikaPhone/Services/PhoneServices.swift:40`. `PhonePocket.shared.sent(message)` runs before the reachability check
that drops the message, so B8's "answered" and first-voice times include replies the Watch never got.

### 12. Delete All and what is left (privacy/data loss; read only)
- `AmikaPhone/Services/PhoneBrain.swift` `file` has no wipe guard: a turn in flight during Delete All files his
  words into the outbox (UserDefaults) and Chat after the wipe (`PhoneModel.swift:1465`).
- The outbox (up to 50 turns of his words) and the chat cache are in UserDefaults, which is backed up; her memory
  store is excluded from backup. With her own mind and no Mac the outbox never drains.
- `MindDownload.wipe` (:374) keeps the model when "keep" is set: by design, noted only.

### 13. Smaller (nit; read only)
- `MindLlamaEngine.swift:380` throws `MindError.tooLong`; nothing handles it (4096 context, 12-turn window): the turn
  fails with no words and goes to the Mac/Lite path.
- `PhoneModel.swift:1373`: a failed transcription returns false after the turn was marked started.
- `PhoneServices.swift:200-225`: the background task begins after a hop to the main actor (a race with suspension;
  unproven).
- `PhoneHands.swift:90`: an alarm's or timer's notification body is the booking's text, on the lock screen.
- Resign-active cuts a foreground GPU reply mid-sentence when he locks the phone (by design; the Watch gets the
  broken-stream ending, see 2a for its card).

## Checked and found in order
- Log lines in scope carry ids, sizes and states, not his words; no path or text in `PhoneHerMind`'s errors.
- The Watch ignores replies of an older turn (`r.id == talkId`).
- `MemoryStore` refuses writes after `close()`; her memory and prefix state are `completeUntilFirstUserAuthentication`
  and excluded from backup; before first unlock the store's open fails and Lite answers.
- Settings changes are pushed (`onChange(of: model.settings)`).
- Model resume: the record is dropped when the pinned SHA-256 changes; a file counts as ready only when verified.

## Round 2 (a): what round 1 left out

All read only; nothing measured on a device.

### 14. Delete All with no Mac waits on the network before it wipes the iPhone (data loss/privacy; read only)
`AmikaPhone/Models/PhoneModel.swift:905-912`, `AmikaCore/Sources/AmikaCore/BridgeClient.swift:274` (`deleteTimeout` 130 s).
`deleteAllMyData` asks the Bridge first and calls `wipeThisPhone()` only after that call returns or fails. `client()`
has no paired guard (finding 8), so with no Mac the request goes to the default address and the local wipe waits for
it to fail, up to 130 s (how long an unanswered LAN address takes is not measured).
State: no Mac, he confirms Delete All and leaves the app or locks the phone while the spinner turns → the app is
suspended with her memory, chat and outbox still on the phone. When it does finish, the line reads "… the Bridge
could not be reached - delete again when the Mac is on", to someone who has no Mac.

### 15. She does not learn from Watch Talks while the phone is in a pocket (bug; read only)
`AmikaCore/Sources/AmikaCore/BrainLearn.swift:72,129-141`, `AmikaPhone/Models/PhoneModel.swift:1450`.
The learn call runs 20 s after a reply, in a plain Task; its queue is in memory only. After a Watch turn PocketWake
gives the background task back and iOS suspends the app before the 20 s pass. On the next wake a new turn is
starting, and `turnStarted()` stops the call.
State: a day of Watch-only talk → `counts.asked` stays near 0, the queue grows, and it is lost when iOS ends the
app. Her memory then holds only what the rules found. (Learning runs when the app stays in front for 20 s plus the
call after a turn.)

### 16. Diagnostics come back after Delete All (nit; read only)
`AmikaPhone/Services/DeviceDiagnostics.swift:33`. At the next launch the folder is empty, so `start()` saves
MetricKit's `pastDiagnosticPayloads` again: crash and hang reports from before the wipe reappear. They hold call
stacks and device data, none of his words.

### Read and found in order
- LiteVoice's diff: bundled voice files are used without a download; a download checks each SHA-256 before writing
  and refuses a redirect off the allowed hosts; Delete All keeps or removes the files by the "keep" setting.
- ModelDownloadViews: nothing starts before he taps Download; cellular is off unless he switches it on; a checksum
  failure offers "Try again".
- Helpline country rows and the crisis rows: the choice writes `settings.crisisCountry`, which the card resolves.
- Delete All's Settings rows: the typed word is checked before anything is deleted.
- `resideload.sh`: unchanged since 48498344 and it is the Xcode route, not WatchBridge's: not reviewed.

## Round 2 (b): fixes

### phone-ship e061ad8 (findings 9 and 10), reviewed at 17:40 UTC
Read on `origin/claude/v15-phone-ship`; its `AppGroupResolverTests` and `LandedTransferTests` were run here on Linux:
12 tests pass. Nothing measured on a device.

**Finding 10 (App Group): closed in the code, with one assumption that only a device can check.**
`Shared/PetStore.swift` `groupID` now goes through `AppGroupResolver.group(built:bundleURL:)`, which reads the
bundle's own `embedded.mobileprovision`; no other Swift file reads `AmikaAppGroup` (their test scans for it), and
every target that compiles PetStore links AmikaCore (`project.yml`). An Xcode or simulator build keeps the built name.
- Open: the resolver gives one shared group only if WatchBridge grants the **same** group to the app and to each
  extension. If it registered one per bundle (`group.<that bundle's id>.<TEAM ID>`), each bundle would pick its own
  (every one starts with the built name plus a dot), and the widgets and complication would again see nothing, with
  no error. The resolver's comment says WatchBridge registers one group for the main bundle id; that source was not
  read here. Worth one line in the Lab or a log at launch: the resolved group and whether its container exists.
- Nit: someone moving from an Xcode-signed install to a WatchBridge one starts with an empty group (pet snapshot,
  quiet hours); nothing migrates.
- The other half of 10 (no increased-memory-limit on a free profile) is finding 3's: INSTALL.md now says Lite answers
  when her mind can't load, but nothing in the turn path checks memory before the load yet.

**Finding 9 (finished download lost): closed.**
The delegate callback moves the file into `PhoneModels/landed` and writes a record before it returns; the next
`transfer` takes it, and ModelFetcher still checks offset, redirect host and SHA-256, and removes the file after use.
A kept file from another offset or pin is dropped and fetched again, not used.
- Nit: `take()` removes the record before the file is used. If the app ends between that and `assemble`, the file
  stays in `landed` with no record; `discard()` only removes a file a record names, so up to 2.5 GB stays until the
  model files are deleted. Sweeping `landed` of unrecorded files in `keep` or at start would close it.

### phone-hands b62acd8 (finding 13, MindError.tooLong), reviewed at 17:55 UTC
Read on `origin/claude/v15-phone-hands`; its `BrainFittingModelTests` were run here on Linux: 6 tests pass. Nothing
measured on a device.

**Closed: a prompt over the context is asked again with less history.** `BrainFittingModel` wraps her model in
`PhoneHerMind.prepareIfReady`; on `tooLong` before her first word it drops the oldest half of the history pairs
(12 → 6 → 3 → 1 → 0) and asks again. The cut keeps user/assistant pairs whole (`BrainTurn.messages` builds the
history as pairs), her prefix and his message stay, the error passes MindGovernor unchanged, a reply that has begun
is never asked again, and with no history left the error goes on to the Mac/Lite path as before.

**Open (bug; read only): a prompt that fits but leaves no room for her reply.**
`AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift:379` refuses only `prompt.count + 1 > contextTokens`
(4096), while a reply may run to `maxTokens` (220, `Mind.swift:54`). A prompt of 3,877 to 4,095 tokens is accepted,
she starts to speak, and the decode at the context's end fails (`decodeFailed`; the loop at :476 catches only
`Aborted`). The stream then throws after words went out, so `BrainFittingModel` does not ask again (rightly: she has
spoken) and the turn ends as a broken stream: her reply cut mid-sentence, and the card as in finding 2a.
State: a long talk whose window sits just under the limit → every turn is cut short until the window slides.
Fix where the fact is known: refuse with `tooLong` when `prompt.count + maxTokens > contextTokens`; the fitting
model then shortens it before she speaks. No failing test added: the check is in MindLlama's engine, which needs
llama.cpp and a model file to run, and a fake in AmikaCore would only test my reading of it.

**New: none.** Small: a talk that stays over the limit pays one refused attempt per turn (tokenising only, before
any decode), and the shortened prompt misses the cross-turn KV reuse for that turn; neither measured.

### phone-turn (findings 1, 2, 6, 8, 15)
No fix commit on `origin/claude/v15-phone-turn` at 17:40 UTC (head 707c970).

## Round 3: phone-turn's fixes (head 3af9a7e), reviewed at 18:20 UTC

Read on `origin/claude/v15-phone-turn`. Run here on Linux against that tree: the round 1 tests for findings 1 and 2
now pass (mine and their copies in `FableAppReviewTurnTests`); 92 tests of the touched suites ran, and the only
failures were my tests for findings 5 and 7, which are other workers'. Nothing measured on a device; the iOS
compile (run 47552661017) was still going.

### Crisis (finding 2; 40ed75d, 69c5fed, 94a50a1)
**Closed, 2a:** `StreamRelay.screened` carries the turn's verdict, so `careNotice` gives the card after Stop, barge-in
and a broken stream; `PhoneBrainTurn.run` also sends a `.care` event before a turn that broke after a sentence.
**Closed, 2b:** `onPhone` is async and reads `turnVerdict`; every Lite, refused, error and busy reply goes through it
(`CrisisBackstop.screened(verdict:)`). The card switch still decides; a Bridge medical note is kept beside the card.
**Open, small (read only):**
- `onPhone` awaits `turnVerdict` with no deadline (`PhoneModel.swift:616`, `:1528`). If the ML screen stalls (its
  first read of the model happens on the first turn), a Lite or error reply waits with it. The phone-mind path
  already bounds the Bridge's screen with 2 s; the same bound, falling back to phrases, would keep a reply coming.
- Replies with no words heard (`userText: nil`: did-not-hear, speech off, a Bridge audio error) get no verdict.
  There is nothing to screen; noted so nobody reads "every ending" as covering them.
- 2c is unchanged: the Apple-model branch still gives its prompt no crisis note. The card shows.
**New (crisis wording; read only):** a turn the screen flagged that also reads as a Mac request, with her mind ready
and the Mac away, is answered as `MacAway.withHer`: the first thing he hears is "I can't reach your Mac right now,
so I can't do that. Ask me again when it's back.", then her reply (`PhoneModel.swift:1428-1448`; the away line is
chosen without looking at `verdict`). Example, made up: "I want to send them all a goodbye message". Suggest: when
`verdict` shows a card, no away line; she answers. No AmikaCore test: `MacAway.answer` takes no verdict, the choice
is in the app.

### Finding 1, routing (fea1f32)
**Closed for the failure I reported:** with her mind ready and no Mac, no turn waits on the Bridge. Never paired or
in Lite is away before the turn (`MacPresence`); paired and unknown costs one 3 s `/health` and only for a turn that
asks for the Mac; a Mac request is answered with the away line plus her own reply. The four round 1 sentences are
talk now.
**Open (bug; reproduced):** talk with no request in it still reads as the Mac's, so she opens with the fixed line
before answering. Some phrases count by themselves ("open the", "send her", "send it", "look up"), and some request
words are also words of talk ("what's the", "check", "add"). Seven made-up sentences in
`FableAppReviewRound3Tests.talkWithNoRequestIsNotTheMacs` fail, among them "I couldn't open the door to his room
after he died" and "What's the point of this meeting anymore".
**New, small:** someone who never paired a Mac hears "I can't reach your Mac right now … Ask me again when it's
back." There is no Mac. Whether her reply after the line ever claims to have done the Mac's part is not measured
(the prompt note tells her not to).

### Finding 6, a turn over a busy one (29067e5)
**Closed:** the older turn is stopped before anything is booked, and a turn that still cannot start gets
"I'm still finishing what I was saying. Say that again in a moment?" with its card (`TurnOverlap`). A turn the Watch
itself stopped stays silent, as asked.

### Finding 8, his words to an unpaired address (29067e5)
**Closed:** `client()` throws before any transport unless an address was saved with a key (`BridgePairing`); the
default address is empty and the example is hint text. The screen, recall, hands and upload calls all go through it.

### Finding 14, Delete All with no Mac (b99780a, bc0875e)
**Closed:** `DeleteAll.run` wipes the iPhone first under a background task and asks the Mac only when one is paired;
Chat and the outbox keep nothing of a turn the wipe came during (`brain.current(id)`).

### Finding 15, learning from Watch Talks (89bff93, 95d8770)
**Closed for the loss:** the queue is a file in her memory folder (protected, not backed up, removed by Delete All,
32 entries), flagged turns are never queued, and a cut call is retried once.
**Open by design:** the learn call runs only with the app in front. Someone who talks only through the Watch and
never opens the iPhone app still learns nothing beyond the rules; past 32 waiting exchanges the oldest go.
**Nit:** `BrainLearner.wipe` empties the queue in memory and relies on the folder's removal for the file; a save
between the two is only stopped by the folder being gone.

### Not reviewed in this round
5bd71d3 (a stopped reply cut to what he heard, turns serialized on her session, keepGoing in the prompt read) and
94a50a1's learn rules: they answer the core review's items (D-1, D-2, B-4, B-5, C1, C2), not this one's.

### phone-ship 4f5677a (the nit under finding 9), read at 18:35 UTC
**Closed:** `LandedTransferStore` now removes every unrecorded file in `landed/` at `take()` and `keep()`, so a file
left by an app that ended between `take()` and `assemble` goes at the next transfer. One transfer runs at a time and
the fetcher finishes `assemble` before it asks for the next, so the sweep cannot remove a file still being read.
Read only; its test was not run here.

## Round 4: phone-mind (9da9e7a9) and phone-pocket (1788875), reviewed at 19:00 UTC

Read on `origin/claude/v15-phone-mind` and `origin/claude/v15-phone-pocket`. My round 1 tests were run here on Linux
against each tree: finding 5's test passes on phone-mind's, finding 7's on phone-pocket's (the others fail there only
because those branches do not hold the other workers' fixes). Nothing measured on a device; the MindLlama tests need
llama.cpp and a model and were not run here.

### Finding 5, main-thread calls behind a load (phone-mind 856893ff, 3f89de1b, 24466ba6)
**Closed.** The load runs with the governor's lock released; `stop()`, resign-active, thermal, memory warning and the
idle unload read the governor's own record (`loadedNow`) and return at once. A Stop during a load ends that reply
before the engine runs it; a load that lands after resign-active, or that the policy no longer wants, is unloaded.
**Open, small (read only, not measured):**
- Resign-active no longer waits for a GPU load in progress: it asks the engine to cancel it (`cancelLoad`) and
  unloads what lands. If llama.cpp does not abort the load promptly, Metal work of hers continues for a moment after
  the handler returned. Inactive is not yet background, so this may never matter; only the phone can show it.
- A memory warning during a load or a reply does nothing (`memoryWarning` returns false while busy). That is the
  moment of finding 3; phone-pocket's check before the load is what stands in front of it.
- A Talk waiting behind the learn call is not stopped by `stop()` (by design); after his Stop it still takes the
  engine and reads its prompt until the first token is refused.

### The reply-room item under finding 13 (phone-mind 1324d58c)
**Closed.** `MindLlamaEngine.fitted` keeps room for the whole reply (`contextTokens - maxTokens - 1`), drops the
oldest exchange after her prefix until the prompt fits, and throws `tooLong` only when nothing is left to drop.
**Note for the merge:** with this, phone-hands' `BrainFittingModel` (b62acd8) retries can no longer help: when the
engine throws `tooLong` it has already dropped everything, so each shorter retry fails the same way (up to four
cheap attempts). Harmless; one of the two can go.

### Finding 7, the background task (phone-pocket 0e45c6e)
**Closed.** The idle clock now moves on progress (her mind ready, each snapshot, each sentence's voice), the limit is
30 s (cold-load budget + voice + 4 s), and every turn the task lets go is told at once with `talk_timeout`, on
`.idle`, `.outOfTime` and `.expired`.
**Open, small:** a cold load itself reports nothing until it ends, so a load slower than about 30 s still loses the
task; the Watch is now told. How long a cold load takes on his phone is not measured.

### Finding 3, the pocket plan (phone-pocket 0e45c6e)
**Closed on this branch.** `PocketTurn.herMindReady(mindMade:plan:)` is read before the answerer: low memory for a
fresh load, critical heat with nothing resident, or a nearly flat battery put the turn on Lite or the Mac and nothing
is loaded. A model already resident still answers.
**Open for the merge with phone-turn (bug; read only):** phone-turn's `herTurnForAway` (its `PhoneModel.swift:1431`)
asks `herMind.ready`, not the plan. After both land, a Mac-request turn with the Mac away would run her model through
`MacAway.withHer` although the plan said not to load it. It must use the same `herReady`.
**New, small:** when the plan gives nothing usable (low memory, Lite unavailable, no Mac), the turn falls to the
Bridge path and he reads a Bridge error; nothing says memory was the reason.

### Finding 4, the first turn after a relaunch (phone-pocket 0e45c6e)
**Closed.** `answerOnIPhone` awaits `MindDownload.readyChecked()` before `prepareIfReady`, and `talk_start` makes her
mind through `herMindWhenReady`, so PocketReload's pre-load can run on that turn. The check reads the record, not
the file's hash, so the wait is short (not measured).

### Finding 11, the pocket day's count (phone-pocket 0e45c6e)
**Closed.** A reply counts as sent only after WatchConnectivity took it; a drop is counted with its reason, and a
later send failure turns the recorded Talk into `not_delivered`.

### Also read
- The nit under 13 (task begun after a main-actor hop): `PocketHandover` holds an expiring activity from the
  message's arrival until PhonePocket has its task. Closed as far as reading can tell.
- 1788875: the Device day now reports whether the signed App Group differs from the built one and whether its
  container exists, which is the check suggested under finding 10. Whether the widget is in the same group stays
  unknown (`widgetSameGroup: nil`).
- Not reviewed: c44c687 (Device day), 41be0823 (docs), and phone-mind's B-1/B-2/B-3/B-6 and P-2, which are the
  core review's items.

## Round 5: phone-turn's rounds 8 and 9 (head 5bfb5ed; 5c4cb63, ebeca9e, f8a58c9), 20:50 UTC

Run on Linux against that tree: my round 1 and round 3 tests pass; a probe of `TurnVerdicts.verdict(_:_:within:)`
with a screen that stalls 5 s returned the phrase backstop's card within the wait. The app's wiring is read only
(AmikaPhone does not build here). Nothing on a device was measured. Failing tests for what is open:
`docs/reviews/tests-on-lead/FableAppReviewRound5Tests.swift` (copy into `AmikaCore/Tests/AmikaCoreTests/`; 2 tests,
6 issues on 5bfb5ed).

### Crisis first
- **Closed: the Mac line before a flagged turn.** `MacAway.careFirst`: Mac away, her mind ready by the plan, a card
  on the verdict: no away line, her own turn answers with the crisis note, and the card goes on every ending through
  `screened: verdict`. Without her mind the fixed line stays with the card (by design).
- **Closed: the unbounded screen for Lite and error replies.** `onPhone` waits at most 2 s, then the phrase
  backstop. A turn the screen would flag but the phrases miss gets no card if the screen takes over 2 s (inherent to
  the bound; how long the screen takes cold on his phone is not measured).
- **Open, small (read only):** her own path still awaits `turnVerdict(id, heard)` with no bound
  (`PhoneModel.swift:1428`). A screen that stalls holds the whole turn with nothing shown.
- **Open (2c, unchanged):** the Apple-model prompt (`PhoneBrain.snapshots(for:)`) gets no crisis note; the card
  shows, her words are not steered.
- **New 1 (bug; source test fails):** `PhoneModel.swift:1438-1440` gives `careFirst` the plan's `herReady` and
  `MacAway.answer` the raw `herMind.ready`. A flagged Mac request, Lite mode, her model made but kept unloaded by
  the plan (low memory, heat, battery): `answer` returns nil for a care-first turn that `careFirst` then refuses, the
  guard returns false, and the turn goes to Lite after `brain.started` and `answeredHere` were booked. The card
  still shows (Lite's replies pass `onPhone`), but the Apple model answers a Mac request with no Mac line and no
  crisis note, and the pocket day counts her mind as the one that answered. Pass `herReady` to both.

### What a stopped turn shows, speaks and keeps (round 9)
- **In order:** after Stop nothing more is queued for the iPhone's voice or sent to the Watch except the turn's end
  (`run`'s `if stopped` and `stoppedHere`); the card rides that end. `PhoneStreamVoice.startedWords` counts a
  sentence when it begins to play; the away line's words are taken off before her turn is cut.
- **New 2 (bug; read only):** `StreamingRelay.run` calls `voice.begin()` only when `speakHere`, and only `begin()`
  zeroes `startedWords`. A turn the Watch speaks (or a silent typed turn) after a turn the iPhone spoke: `markStopped`
  sees the old count above zero and keeps it for the new turn (`StreamingRelay.swift:427`), and `PhoneModel` cuts her
  history, memory and learn turn at that many words. The comment says nil when the Watch spoke it. Record the count
  only when this turn speaks here, or zero it at the start of every run.
- **New 3 (small, privacy; read only):** Stop before her first sentence starts playing on the iPhone, her model
  already finished (a one-sentence reply while its voice is being made, up to 6 s): nothing is speaking and the
  count is 0, so `heardAtStop` stays nil and the turn is kept whole. Her history, memory and the learn queue hold a
  reply he never heard; a flagged turn keeps her whole reply where D-413 means an empty one.
- **New 4 (small; read only):** Stop while her model is still writing: the cut is by the text yielded so far
  (`BrainOnIPhone.swift:172`), which can run a sentence ahead of what played. `PhoneModel` reads `herEnding.kept`
  right after `producer.value`, before the chain task has called `finished`, so the app's cut by spoken words is
  usually skipped and the learn call gets nil for that turn. Nothing he did not hear is learned from; her history
  may hold up to a sentence more than he heard.

### Finding 1, talk read as a Mac request
- **Round 3's seven sentences: closed** (my test passes).
- **Still open (bug; test fails):** request words that are also talk, beside a word of ordinary talk: "do I have",
  "find the", "write a", "tell me the", "set a" with "meeting", "appointment", "weather". 5 of 10 new made-up
  sentences read as `.tools`. The harm is smaller than before: a flagged turn now gets care first; an unflagged
  one with the Mac away opens with the fixed Mac line, then her reply. Six plain requests still read as the Mac's.

### Closed
- The never-paired line: `MacAway.line(for:paired:)` says no Mac is set up and promises nothing.
- Round 4's merge bug: `herTurnForAway` reads `herReady` (`PhoneModel.swift:1445`).

### Not reviewed
Round 9's core changes beyond the app's wiring (BrainSession's flagged turns, the learn call's tests): the core
review's items.

## Device day readings (phone-pocket 15eb3a2, in its head 7d8e830), 20:55 UTC

Asked: wrong "pass" or "fail" readings in the report. Read only; nothing run, nothing measured on a device.
(108db53 is a merge of the lead; the change itself is 15eb3a2.)

- **Wrong pass, narrow (bug; read only):** `DeviceAppGroup.widgetSameGroup` (`DeviceDay.swift:261`) compares
  resolved names. A widget profile that is there but grants no App Group gives `grantedGroups == []`, which
  `AppGroupResolver.resolve` turns into the built name. With the app granted the built name (the Xcode route, a paid
  team), the report says `widget_same_group 1` and bar AG passes, while the widget has no container. When the
  profile exists, the reading should also require that the widget's granted groups hold the resolved name. On the
  WatchBridge route the same gap reads as 0 (the app's name carries the suffix), which is right.
- **Small (read only):** `GovernorRunMind.reply` (`PhoneDeviceDay.swift:183`) reads `governor.lastTurn` after
  `governor.reply` returned. A Talk of his that runs in between gives the script turn that Talk's record (both have
  a prefix). Only when he talks during the script.
- **Small (read only):** `MindTurnRecord.metal` is a plain Bool from llama.cpp's load log. If the log's wording
  does not match on his build, a GPU turn reads `metal 0` beside `compute gpu`. `metal_turns` is a fact, not a bar,
  so no verdict is wrong; the line would mislead. Whether the log matches on iOS 27 is not measured.
- **In order:** the appex name (`AmikaWidgets.appex`) matches `project.yml`; the widget's Info.plist carries
  `AmikaAppGroup`; a learn call's record is not taken for the turn; AG fails on any 0 and passes only on three 1s.

## Round 6: phone-turn 2537017 (round 5's fixes and round 10), 00:10 UTC, 6 Dec

Run on Linux against that tree: 53 tests in the suites named FableAppReview, PhoneTurnRound8, PhoneTurnRound10,
Watch and MacNeed; all pass but round 5's five MacNeed sentences (my copy). The app and Watch targets are read only;
nothing ran on a device. New failing test: `docs/reviews/tests-on-lead/FableAppReviewRound6Tests.swift`.

### 1. MacAway.answer takes herReady: closed
One caller (`PhoneModel.swift:1448`); `careFirst` and `answer` now read the same value. What the Watch hears on a
flagged Mac request with the Mac away:
- her mind downloading (not made): the fixed Mac line, with the card;
- her mind made, the plan keeps it unloaded: the same line and card;
- her mind ready but loading cold: nothing until the load ends, then her reply and the card (the wait is the
  load's; not measured);
- her mind failed before a word: Lite's error line with the card (`liteUnavailable` through `onPhone`).

### 2. The spoken-word count at Stop: closed, one race left
`newTurn()` zeroes the count on every run and a Stop records only for a turn spoken here, 0 included. Read through:
Stop during the first sentence's synthesis gives 0 (unflagged: dropped; flagged: his words with an empty reply);
between sentences gives the sentences begun; a second turn stopped before audio gives 0, not the first turn's
count; a turn the Watch speaks records nothing here and is cut by the Watch's `heard_words`.
- **New 2 (small; read only):** the count is read after two awaits (`producer.value`, `herTurn.settled()`,
  `PhoneModel.swift:1525-1528`, read at `:1545`). When he talks over her, the next turn is already waiting; if its
  `streaming.run` starts first it sets `heardAtStop = nil` and the old turn's cut is skipped, so her history and
  learn turn keep what was written, not what played. Read `streaming.heardWords(id)` right after `run` returns.

### 3. `settled()` after `producer.value`
- No hang found for a dropped turn, a cancelled turn or the deleted path: every branch of the chain's task ends,
  and `BrainTurnFailed.deleted` goes to neither the Mac nor Lite (`guard brain.current(id)` comes first).
- **Small (read only):** `settled()` has no bound. Before, a Stop let `answerOnIPhone` return as soon as the
  producer was cancelled; now it waits for the engine to give the turn back. A Stop during a cold load or a long
  prompt read holds the turn loop until then (typed messages queue behind it), and an engine that never returns
  holds it for good. A bound (`Deadline`) with "not cut" as the fallback would keep the old behaviour there.
- **Small (read only):** `settled()` waits for the chain's tail as it is when called. If the next turn has
  already queued her reply, the old turn waits for all of it, and its Chat lines are appended after the new
  turn's.
- `watchStops.ended` is not reached when Delete All came mid-turn (the guard returns first); the entry stays until
  8 newer turns pass. Harmless.

### 4. The bounded verdict on her own path
Nothing is spoken or shown before the verdict or the backstop has answered: the wait (`:1440`) comes before the
hands and before `streaming.run`, and the busy line passes `onPhone`, which is bounded too. Confirmed by reading.
- **New 1 (crisis; source test fails):** the turn reads the verdict once. If the screen takes longer than 2 s on
  words the phrase list misses, the turn's verdict stays nil to its end: her model gets no crisis note, the hands
  are not held, no card comes at the reply's end (`:1507`, `:1520`), and her learner is told the turn was not
  flagged (`:1557`), so it learns from it. `TurnVerdicts` keeps the screen's verdict when it comes (my test shows
  it is there to read), but nothing asks again. Before round 10 this path waited without a bound and always had
  the card; the bound was my round 5 item, so this is the other side of that trade. Ask again where the reply ends
  (the `care` closure, and before `replied`). How long the screen takes on its first turn on his phone is not
  measured, so how often this happens is not known.

### 5. Watch-side Int on arm64_32
`WatchHeardWords.frames`, `VoicePlayer.playedFrames` and the clamp are Int64 and read correctly. I grepped
AmikaWatch, AmikaComplication, Shared and AmikaCore for epoch-sized or byte-sized values put in `Int`: what is left
is seconds since 1970 (under 2^31 until 2038) and short durations in ms. Not exhaustive: a grep, not a build for
arm64_32.
- **New 3 (bug, small; read only):** `playedFrames` is 0 whenever the node is not playing
  (`AudioManager.swift:226`). After AirPods drop mid-reply the node is paused (`pauseForRoute`); a Stop then sends
  `heard_words 0` and the iPhone forgets a turn he had partly heard (unflagged), or empties her reply (flagged).
  It errs toward forgetting, never toward keeping unheard words.

### 6. Round 5's MacNeed test
Not satisfied. Round 10 on the branch does not touch `MacNeed`; all five sentences still read as `.tools`. The
branch's copy of my round 5 file had that test taken out, with a comment saying it waits for round 10.

### Not checked
The core changes in this range (BrainLearn, MemoryStore take-back, parity work); the Watch's count against real
playback (the node's clock runs ahead while it waits for a late chunk; the code says so); anything on a device.

## Round 7: phone-turn d1bc04f (head 3b991e7), round 6's fixes, 01:25 UTC, 6 Dec

Run on Linux against that tree: my round 5 and round 6 tests as written all pass (72 tests in 23 suites with the
branch's own; the only failures were my new probe). The app and Watch diffs are read only; Compile 47591978161 was
queued, so they are not compiled as far as I know, and nothing ran on a device. New failing test:
`docs/reviews/tests-on-lead/FableAppReviewRound7Tests.swift` (2 tests, 7 issues).

### Closed
- **Round 6 New 1 (crisis):** the `care` closure reads the turn's verdict again beside the Bridge's screen wait,
  and `replied` gets a verdict read again; `TurnVerdicts.stronger` never takes back a card. A verdict that comes
  after the first 2 s now gives the card at the reply's end and stops the learn call. By the lead's decision the
  hands and the crisis note keep the first verdict.
- **Round 6 New 2:** `heardAtStop` is read as `streaming.run` returns, before any await.
- **Round 6 New 3:** `pauseForRoute` keeps the frames played; `playedFrames` gives them while paused; reset with
  the turn.
- **Round 5's five MacNeed sentences:** pass.

### Open
- **New (bug; test fails): the 4-word window drops real requests.** Of 30 made-up requests for the Mac's tools,
  d1bc04f reads 12 as talk; 7 of those were talk before too (calendar and weather reads with no tool word near),
  and 5 are new misses that 2537017 sent to the Mac, each with its thing more than four words after the request
  phrase: "Can you check if I have a free hour before my 3 o'clock meeting", "Send a short note to my manager
  saying I will miss the meeting", "Did I get anything from the bank in my email", "Find my notes from the last
  time I talked to the doctor about the appointment", "Do I have to bring anything to the meeting on my calendar
  tomorrow". With the Mac there, her mind on the iPhone answers a request it has no tools for. A count of words is
  the wrong measure; the clause is (no comma, "and", "but" or sentence end between the request phrase and the
  word).
- **Still (bug, smaller; test fails):** 2 of 10 new talk sentences still read as `.tools` (it was 6 of 10):
  "Tell me the truth about the meeting, was I wrong", "Do I have anyone, the news never stops".
- **Small (read only):** on a Stop or a broken stream the card comes from `relay.screened`, which is the first
  verdict; a turn flagged after the first 2 s and then stopped ends with no card. The re-read covers only the
  reply that runs to its end.
- **Not measured:** after `resumeAfterRoute` the count reads the node's clock again; if the route change stopped
  the engine, whether that clock carries on from where it paused is not known.
- Deferred by the lead to `docs/KNOWN_ISSUES.md`: `settled()` with no bound and the talk-over ordering. I found no
  path likely on a phone where that wait holds her for good; a Stop during a cold load delays the next turn until
  the load ends.

### Not checked
Core rounds 9-10 in this range (readAlone removed, the take-back on every crisis verdict); anything on a device.

## Round 8: phone-turn 4b91932 (head b2ed174), MacNeed by clause, 01:55 UTC, 6 Dec

Run on Linux: my round 5, 6 and 7 tests as written all pass on that tree. Only `MacNeed` was looked at this round;
the app and Watch code was not re-read. New failing test:
`docs/reviews/tests-on-lead/FableAppReviewRound8Tests.swift` (2 tests, 11 issues).

- **Closed:** round 7's five missed requests and two talk sentences. Of 33 made-up requests, 29 read as the
  Mac's. Of the 4 that do not, one is a plain miss ("Forward the meeting invite to my sister"); the others are a
  question that is really talk, a calendar read after a comma, and a contrived one.
- **Open (bug; test fails): telling her is read as asking her.** 10 of 18 new talk sentences read as a request.
  The writing words are the main cause: "I can't send another message to him, it hurts too much", "I wanted to
  write a note to my mom before she passed", "I keep wanting to send a message to my dad even though he's gone",
  "I draft a message to her every night and never send it" all read as `.mail`. This matters most on the setup
  the goal names: with no Mac paired, each of these opens with "Checking your messages needs a Mac, and no Mac is
  set up with me, so I can't do it here." before her reply (a flagged turn gets care first; that part holds).
  The rule looks at which words are in the clause, not at who does the verb. A request is an order ("send her
  ...", "check my ...") or asks her ("can you", "could you", "please", "I need you to"); "I" followed by the verb
  ("I can't send", "I wanted to write", "I draft", "I check") is him talking about himself.

## Easy setup: `claude/v15-easy-setup` d281946

Read as a first-time user with an iPhone and a Watch and no Mac. Its own tests pass on Linux (73 tests in 9 suites,
filter `EasySetup|Onboarding`). Four failing tests of mine: `docs/reviews/tests-on-lead/FableAppReviewEasySetupTests.swift`
(4 tests, 4 issues on d281946). The app code is read only: nothing here was run on an iPhone, a Watch or a simulator.

### Findings, ranked

| # | Where | Defect | Concrete failure | Severity | Reproduced |
|---|---|---|---|---|---|
| E1 | `AmikaCore/Sources/AmikaCore/Onboarding.swift:288` (`isLive`), `:426`, `:427`, `:463`, `OnboardingScreens.swift:296`; `AmikaPhone/Views/PhoneViews.swift:21-33`, `:168`; `AmikaWatch/Views/WatchFirstRunView.swift:239` | Her mind's step, Later, no Mac ends first run as Demo Mode, whose words name the Bridge and say she cannot hear them. | Every tab shows "Demo Mode - Connect Bridge in Settings"; Chat offers the mock reply "This is Demo Mode, so I can't really hear you yet. Connect the Bridge in Settings"; the Watch says "Connect the Bridge in the iPhone app". The same Chat's Send does answer, as Lite, and the Setup card says "Until then she answers as lite". Both cannot be true, and "Bridge" is on the default path. | bug (lied to) | test `laterWithNoMacIsNeverToldToConnectTheBridge`; views read only |
| E2 | `AmikaPhone/Onboarding/PhoneSetup.swift:52`, `SetupStatus.swift:324`, `OnboardingViews.swift:180` | Every download failure is shown as a failed checksum. | `ModelFetch.swift:362-438` fails with `.network`, `.notAllowed` or `.disk` too. A full disk mid-download or a refused request reads "The download failed its check. Nothing was kept." / "did not match its checksum twice", and Try again repeats it. Free space is only looked at before the Download tap (`PhoneSetup.swift:65`, `.notAsked` only). | bug (lied to; stuck when the disk is full) | read only |
| E3 | `PhoneSetup.swift:151-153`, `AmikaPhone/Services/PhoneServices.swift:74-75` | The stage is marked as sent before `pushSetup` returns early (not paired, Watch app not installed, session not activated). | Amika is put on the Watch after her mind is ready: the stage does not change again, so the Watch never gets it until the iPhone app restarts. The Watch shows no line and, with no Mac, its Demo row. | bug | read only |
| E4 | `SetupStatus.swift:396-397` | After first run with Later (or a failed download) and no Mac the stage stays `finishOnPhone`. | The Watch's Home says "Finish setup on your iPhone" for good, also after Hide on the iPhone's card. Setup was finished; Later was a choice. | bug | test `afterLaterTheWatchDoesNotKeepSayingFinishSetup` |
| E5 | `SetupStatus.swift:102-106` | An answer that comes after the 8 s is thrown away, and nothing sends a new hello (`PhoneSetup.swift:101` only when `.idle`). | The Watch app wakes slowly and answers at 9 s: the row stays "Amika is on your Watch but not answering now" until Try again or the link changes, though the round trip happened. | bug | test `aLateAnswerStillCounts` |
| E6 | `Onboarding.swift:319` | A first run saved before easy setup never reaches her mind's step. | Saved at `bridgeSetup` it resumes on the Mac step (right), then "Just my iPhone and Watch" goes to Try and finishes as Demo Mode (E1's words). Her mind is offered only by the Setup card on Home. Flows saved at a permission, Try or defaults step: the same. | bug | read only (the decode itself is tested by the branch's fixtures and passes) |
| E7 | `SetupStatus.swift:348` | The Watch row says "not answering now" before any hello was sent. | For up to one tick after launch, and in the first-run Watch step when it opens in that tick. | nit | test `beforeTheFirstHelloNothingSaysNotAnswering` |
| E8 | `SetupStatus.swift:79-87`, `:344` | "Connected." is never taken back while the Watch stays paired with the app installed. | The Watch is switched off an hour later: the row still says "Connected." | nit | read only |
| E9 | `SetupStatus.swift:337` | "Looking for your Watch..." offers Try again, which does nothing while the session is not activated (`send` returns nil). | A button with no effect. | nit | read only |
| E10 | `PhoneOnboarding.swift:297-306` | "Say hi" labels the reply "Her mind" for every mode but `.lite` once the file is ready. | If the turn was answered by another on-iPhone path (the Apple model, a fallback), it is still labelled "Her mind". Which modes can occur here: not checked. | nit | read only |

### The lead's points

- **Stuck or lied to.** Her mind: no space: not stuck (Download disabled, Check again, Later). No Wi-Fi: "Waiting for
  Wi-Fi" with Use cellular; offline: goes on by itself. Failed: E2. Later: E1, E4. Watch: none, not installed, not
  answering each have a line and one action; E5, E7, E9. Mac skipped: goes on, "Not added. Amika works without it."
- **"Connected" only after the round trip.** Holds: `.answered` is set only by `received(ackFor:)` with the id that is
  waiting, and the Watch answers from `didReceiveMessage(replyHandler:)`. E8 is the other direction.
- **"Say hi" never a canned line as her mind.** Holds on the no-Mac path: a real typed turn, labelled Lite or Her
  mind (E10's edge). With a Mac that did not answer the old `DemoMode.label` line is kept.
- **D-290.** Holds as read: before the tap the step reads the bundled manifest, the path monitor and local files;
  the licence link opens only on its own tap; `accept` is the only caller of `start` without consent. Not checked:
  what `BackgroundModelTransport.shared` does when it is first created.
- **SetupStatus: one primary or none.** Holds (the branch's `everyCombinationHasOneNextThingOrNoneAndNoDeadEnd` passes;
  I read `primary` and `deadEnds`). It does not cover E2, which is one state with the wrong words.
- **SetupWire.** Holds as read: both calls go through `SetupWire.context(previous:settings:setup:)`
  (`PhoneServices.swift:69`, `:77`); the check_guards exception is one regex for the exact `pushSetup` line.
  I did not run check_guards.
- **Old saved flows.** Decode and land on the Mac step: holds. E6 is what follows.
- **isDemoMode(mindChosen:).** Download chosen and no Mac: live, and Digest keeps its Demo label
  (`PhoneOnboarding.swift:380`): holds. Later and no Mac: E1.
- **The words.** "Bridge" is on the default path through Demo Mode (E1). Wrapping: every new text I read has
  `fixedSize(horizontal: false, vertical: true)` or is a `StepText`; at the largest size on a device: not measured.

### Not checked

The UI tests and `FakeModelHost`; `docs/ONBOARDING.md`; HealthKit's reason banner timing on the Watch; anything on
a real iPhone or Watch (the hello's timing, the download, the notice, text sizes).

## Round 9: phone-turn afce077 (MacNeed by who does the verb; the Stop path re-reads the verdict)

Run on Linux at afce077, my files as written (suites renamed beside the branch's copies).

- **Round 5, 6, 7 and 8 tests:** all pass. Round 8's two (`tellingHerIsNotAskingHer`, `forwardingAnInviteIsARequest`)
  pass: closed.
- **The whole round 8 set** (`FableAppReviewRound8SetTests.swift`): talk read as a request 0 of 18; requests not
  read by MacNeed 2 of 33 ("Do I have to reply to that email from the bank", "Do I have to be anywhere, check my
  calendar"). `Hands.intent` takes the second, so one request is left to her mind. Within the lead's bars (0; ≤2).
- **A new set, written after the rule changed** (20 talk, 20 requests, made up): talk read as a request 0 of 20.
  Requests not read by MacNeed 6 of 20; the hands take two ("Remind me what is on my calendar tomorrow", "When is
  my next meeting"). Four are taken by nobody: `docs/reviews/tests-on-lead/FableAppReviewRound9Tests.swift`
  (1 test, 4 issues on afce077). Severity bug: her mind answers a weather, mail or calendar-write request with
  nothing to go on and no "needs a Mac" line. "Is it going to rain tonight" has no listed word; the other three do.
- **Stop, barge-in, broken stream** (`AmikaPhone/Services/StreamingRelay.swift:330-337`, `:382-385`, `:407`;
  `AmikaPhone/Models/PhoneModel.swift:1526`; `AmikaCore/Sources/AmikaCore/StreamRelay.swift:61-66`): read only.
  The verdict is read again once, only when the stream gave no care, before `.done`/`.error` is consumed and before
  the closing message of a Stop or a broken stream; `rescreened` keeps the stronger. Closed as read. The closing
  message can now wait up to `replyWait` (2 s) after Stop: on a device, not measured.
- **37c7992** (screen timing into the pocket day): read only; it records, and does not change what she says.

**Verdict for D-415: holds**, by the lead's bars. Open, not holding in my view: round 9's four requests; the one
round 8 request; the items already deferred (Watch clock after `resumeAfterRoute`, `settled()` with no bound, the
Apple-model prompt with no crisis note).

## Round 10: phone-turn db97d32 (code 5d8d63d; round 9's fix; the lead's f8990618 with phone-hands merged)

Run on Linux at db97d32, my files as written (suites renamed beside the branch's copies).

- **Round 5 to 9 tests:** all pass. Round 9's four requests: closed.
- **The whole round 8 set:** talk read as a request 0 of 18 (MacNeed and the hands); requests not read by MacNeed
  2 of 33, the same two as on afce077. Within the lead's bars.
- **A new set, written after round 9's fix** (30 talk, 20 requests, made up):
  - Talk taken as a request: **10 of 30**. Six by MacNeed, all through what round 9 widened ("will it", "is it going
    to", "let me know", "would you" + any verb, storm/snow/rain as weather): "Will it rain on my whole life", "Let me
    know when the storm in my head passes", "Could you be my alarm clock for feelings", "Is it going to storm between
    me and my dad again", "Will it snow in hell before he says sorry", "Would you send me away too". Four by
    `Hands.intent` (`AmikaCore/Sources/AmikaCore/Hands.swift:84`, `opensAsRequest`): "Please don't set a timer on my
    grief", "Can you remind me why I'm still here", "Wake me up when this year is over", "Remind me that it gets
    better".
  - Requests nobody takes: 5 of 20. Two are phone-hands' known ones ("What do I have on Friday", "How many timers are
    running"); three are new: "Honestly just email my boss that I quit", "If you can, put the dentist on my calendar
    for Monday", "Mind telling me the forecast" (a filler or an opening the rule does not list).
  - Failing test: `docs/reviews/tests-on-lead/FableAppReviewRound10Tests.swift` (the same sentences were run as one
    probe; the file as written was not run).
- **Concrete failure, bug:** with no Mac, "Would you send me away too" opens with the fixed "needs a Mac" line; "Remind
  me that it gets better" and "Can you remind me why I'm still here" go to the reminder path instead of her. What the
  crisis screen says about the second (a flagged turn books nothing, `PhoneModel.swift:1443-1451`): not checked.
- **Crisis words inside a booking line** (the lead's question): as read, the verdict is taken before the hands on
  both paths (`PhoneModel.swift:828-829`, `:1447-1451`) and a flagged turn books nothing. Not run.

**Verdict for D-415:** the lead's bars are met on db97d32 (0 of 18; 2 of 33). On sentences neither side had seen,
round 9's fix bought 4 requests and cost 6 talk sentences in MacNeed, and the hands take 4 more. Talk read as a request
is the defect round 8 held the merge for, so on my word db97d32 **does not hold**; afce077 did. The lead decides.

## Round 11: the lead 051e78f7 (D-422, word rules precision-first) and a Delete All candidate

Run on Linux at 051e78f7, my files as written.

- **Round 10's whole set** (`FableAppReviewRound10SetTests.swift`, added now: 30 talk, 20 requests): talk taken
  **3 of 30**: MacNeed 1 ("Would you send me away too" → mail), the hands 2 ("Wake me up when this year is over" →
  alarm, "Remind me that it gets better" → reminder). Requests nobody takes **3 of 20** ("Honestly just email my boss
  that I quit", "If you can, put the dentist on my calendar for Monday", "Mind telling me the forecast"). D-422's
  bar is talk taken ≤ 1 of 30: not met yet (the hands' structural guards are still to come).
- **Round 8 set:** talk 0 of 18; requests not read by MacNeed 2 of 33, as before. **Round 9's four requests:** nobody
  takes them again (the widening was backed out; by D-422 they go to her mind). Rounds 5 to 7: pass.

### Delete All while her reply is still streaming to the Watch (candidate from fable-review-core): confirmed as read

| Where | Defect | Concrete failure | Severity | Reproduced |
|---|---|---|---|---|
| `AmikaPhone/Models/PhoneModel.swift:1536` (the `streaming.run` callback), `:910-930`, `:1556-1557`; `AmikaPhone/Services/PhoneServices.swift:77-91`; `AmikaWatch/ViewModels/WatchViewModel.swift:652-684`, `:460-520` | Delete All on the iPhone does not stop a reply that is streaming, and the callback sends each `talkReply` chunk with no `brain.current(id)` check; the Watch's wipe ends Talk but keeps `talkId` and does not mark the reply final, so a chunk that comes after its wipe still matches. | He talks from the Watch, taps Delete All on the iPhone while she answers. Chunks sent after `delete_all` reach the Watch after it wiped: the text is appended and shown, and at the final chunk it is written to `Keys.lastText` and `amika.lastReplyMode` in UserDefaults, put in `transcript` and `replay`, and posted as a notification when the app is in the background. Her words about what he said stay on the Watch after Delete All. Audio chunks are not played (`voiceWanted` is false once Talk is idle); the system-voice branch (`:513-516`) runs when `replyVoice.speaks`: whether it does after the wipe is not checked. | privacy / data kept after Delete All | read only (app code; no Linux test) |

The iPhone itself keeps nothing of that turn (`:1557` returns before Chat and her memory). `sendDeleteAll` cancels
queued transfers only; `talkReply` goes by `sendMessage`, so nothing there holds it back.

## Easy setup, re-read: `claude/v15-easy-setup` 9a41a0d (not yet merged with the lead; its own probe still running)

Run on Linux: `EasySetup|Onboarding`, 89 tests in 11 suites pass, my four (`FableAppReviewEasySetupTests.swift` at
644058d, as written) among them. The app code is read only.

| # | Now | How |
|---|---|---|
| E1 | closed | `DemoMode.shouldUse(skippedSetup:)`: Demo Mode only after "Skip Setup, Use Demo Mode" (`PhoneOnboarding.endedLive`). Later with no Mac ends live; one line above every tab, "Lite for now. Download her mind to hear her properly."; no `bridgeStatus` to the Watch and no "Bridge offline" on Home with no Mac; the Watch's Demo row is off once the iPhone sends a stage. My test passes. |
| E2 | closed, one nit left | `SetupMind.failed(ModelFetchFailure)` with a line per cause; a full disk says how much to free and offers Check again; free space is read every 30 s while it downloads. Nit N1 below. |
| E3 | closed | `pushSetup` returns Bool; `lastStage` is kept only when it went. |
| E4 | closed | After Later or a stopped download the stage is `.ready(since: 0)`, which shows nothing. My test passes. |
| E5 | closed | `SetupHello.lastId`: a late answer to the last hello counts. My test passes. |
| E6 | closed | `resumed()` sends an old first run to her mind's step and then back where it stood (`resumeAfterMind`). |
| E7 | closed | `.idle` reads "Saying hello to your Watch...". My test passes. |
| E8 | kept by easy-setup | "Connected." is re-earned at each launch and dropped on unpair or app removal; not while running. Nit, stands. |
| E9 | closed | No action while the session is not activated. |
| E10 | closed | "Her mind" only when `line.mode == .phone`. |

New, all nits, read only:

- **N1** `AmikaPhone/Views/ModelDownloadViews.swift:79-86`: her mind's own card (the sheet the Setup card opens) still
  knows only the checksum failure. After a network, refused or disk failure it shows the plain progress line with no
  cause and no Try again, while the Setup card's row behind it says why.
- **N2** `EasySetupUITests` with `FakeModelHost`: the fake host counts only what `fakeHostDownload` tells it, and
  the seed path never runs the real `start()`. The test shows that `accept` is not called before the Download tap;
  it cannot see a request made anywhere else. D-290 on the real path rests on reading, as before.
- **N3** `PhoneOnboarding.skippedSetup` is `!endedLive`: an install whose first run ended as Demo before easy setup
  (there was no other way without a Mac) stays in Demo Mode with "Connect Bridge" until her mind is chosen from the
  Setup card. Not the new default path; said for completeness.
- **N4** `pushSetup` returns true when `updateApplicationContext` throws (`try?`): the stage is then not sent again.

**Verdict: holds** for E1 to E10 at 9a41a0d. To run again on the head merged with the lead.

Not checked: whether Lite always answers on the target iPhone (Later is "live on Lite": if `liteAvailability` is not
available nothing answers; its conditions were not read); the UI tests were read by name only and not run;
`docs/ONBOARDING.md` skimmed (it describes Later, the Watch's line and Demo-only-after-Skip as the code does); text at
the largest size and everything else on a device: not measured; the Settings > Connection "Bridge" row with no Mac
(phone-amika's, open by easy-setup's own word).

## Round 12: a blind set on the frozen hands, phone-hands 8eb0ee3 (code 4ea7af2)

The set (`docs/reviews/tests-on-lead/FableAppReviewRound12BlindTests.swift`, 30 talk that sound like bookings, 20
requests with fillers) was written before I read that head's rules or its held-out sets, kept in scratch, run once
on Linux at 8eb0ee3, then committed. D-422's bar: talk taken ≤ 1 of 30.

- **Talk taken by `Hands.intent`: 5 of 30**, all reminders: "Remind me to never trust him again", "Remind me about the
  good times, tell me a story", "Remind me tomorrow why I married him", "Please remind me to breathe when it gets like
  this", "Remind me to be kind to myself". The last two can be meant as real reminders (the breathe one is the class
  already in `docs/KNOWN_ISSUES.md`); counted strictly, the other three alone miss the bar.
- **Talk taken by `MacNeed` on the same head: 4 of 30**, all `.tools`, each a line the hands rightly left alone:
  "Set a timer on how long I can keep pretending", "Set an alarm for the day I stop caring", "Can you set a timer for
  my patience, because it ran out", "Turn off the alarm bells in my head for one night". With no Mac these open with
  the "needs a Mac" line. So where the hands' guards say no, MacNeed's timer and alarm words still say yes.
- **Together: 9 of 30.** The bar is not met.
- **Requests the hands lose: 2 of 20**: "Okay so um how long is left on my timer", "Listen, I need a reminder to take
  my meds at nine tonight".
- **Round 10's set on this head:** talk taken 1 of 30 ("Would you send me away too", MacNeed; the hands 0). Requests
  nobody takes 5 of 20: the three from before plus "It's late and I need an alarm for seven" and "Yo, wake me up at
  eight", which the lead's 051e78f7 took.

Not checked: `bridge/reminders.py` (said to read reminders the same way); `HandsSlot.swift` (the ask and the
two-minute follow-up); anything in the app.

### Round 12, part 2: the hands' two-minute slot (`HandsSlot`, phone-hands 8eb0ee3)

Read as code, plus a probe on Linux (`docs/reviews/tests-on-lead/FableAppReviewRound12SlotTests.swift`: 2 tests, 1
issue on 8eb0ee3).

- **Delete All:** holds. The slot lives in memory only (`AmikaPhone/Services/PhoneHands.swift:28`) and
  `PhoneHands.wipe()` empties it (`:125`). It holds a kind and a time, none of his words (`HandsSlot.swift:10-16`).
- **A relaunch:** holds. Nothing of it is saved, so it cannot outlive the process, and the 120 s is checked on both
  sides (`HandsSlot.swift:27`); a late answer at 121 s books nothing (tested).
- **A crisis-flagged turn:** holds as read. Every turn the hands see passes `slot.turn` first, which empties the slot
  unless the turn is only a time or a duration; a flagged turn that the hands would take is dropped and the slot
  forgotten (`PhoneHands.swift:44-57`). Not run in the app.
- **Talk after a bare order:** 19 of 20 made-up lines book nothing ("ten minutes ago I lost my job", "tomorrow never
  comes", "to stop loving him", "that I'm worthless at 5" among them). One books: "remind me", then "about tonight, it
  was so bad" → a reminder. Bug, small: wrong booking, said back to him at once, cancellable.
- **A turn the hands never see:** nit, read only. The slot is emptied only inside `PhoneHands.line`. A turn that the
  Mac's path takes before `PhoneModel.swift:1450` (the Mac came back inside the two minutes) leaves it set, so a bare
  "ten minutes" on the turn after that would still book.
- **The Bridge:** no matching slot found by search in the Python tree at this head; the behaviour is the iPhone's
  only. With the Mac as her mind and reachable, a bare "set a timer" is the Bridge's as before. Not checked further.

**Verdict: holds** on the privacy questions; one wrong booking and one nit, above.

## Easy setup, the merged head: `claude/v15-easy-setup` 1035cf2 (9a41a0d + N1 to N4 + the lead 78b62072)

Run on Linux: `EasySetup|Onboarding`, 92 tests in 11 suites pass, my four as written among them. The diff from
9a41a0d in the setup files was read; the rest of the app was not.

- **N1** closed: her mind's sheet says why a download stopped, with the card's Try again (`ModelDownloadViews.swift`).
- **N3** closed: `OnboardingFlow.endsLive` counts a first run that ended as Demo before her mind's step existed
  (`mindChoice == nil`) as live. Skip can only be taken after her mind's step, so a Demo chosen now stays Demo.
- **N4** closed: `pushSetup` returns false on a throw; the Watch row then reads "not answering" with its retry
  (`SetupHello.stageNotSent`).
- **N2** stands as a limit of the UI test, not a defect.
- New in this head, read only: only the selected tab's Setup card presents the sheet (`SetupViews.swift`,
  `shownSheet`); the audit changes are test-only.

**Verdict: holds.** Not checked, as before: whether Lite always answers on the target iPhone; the UI tests and the
audit (not run here; its Compile and probe run is the lead's gate); text at the largest size; anything on a device.

## Round 13: Delete All as merged, and easy setup after it (lead 672cb778)

Both read only; nothing here was run. No test added: each path below lives in the app targets, not in AmikaCore.

### 1. The Watch side of the Delete All fix (1f5294e4)

**Verdict: holds.** No path found by which a reply chunk, a final text or a spoken sentence from before the wipe is
shown, spoken or saved on the Watch after it.

- iPhone: `wipeThisPhone` (`PhoneModel.swift:984-987`) wipes the fence, runs every turn's stop and ends the stream
  before its first await. Every `talkReply` and `lookReply` goes through `PhoneConnectivityManager.send` or
  `sendOrQueue` (`PhoneServices.swift:51`, `:130`), both fenced by `WatchReplyFence.allows`
  (`PrivateFiles.swift:149`). Seven senders read (`PhoneModel.swift:418`, `:420`, `:683`, `:1192`, `:1567`, `:1679`,
  `:1700`): none goes around it. Watch turns are begun at `received` (`PhoneServices.swift:181`), the iPhone's own at
  `PhoneModel.swift:1306`.
- Queued copies: `sendDeleteAll` cancels the outstanding user-info and file transfers before it sends
  (`PhoneServices.swift:145-146`).
- Watch: `wipeThisWatch` sets `talkId = ""`, `replyTextFinal = false`, `replyText = ""`, a new voice queue, `lookId = ""`
  (`WatchViewModel.swift:657-674`); `TalkReplyMatch.matches` refuses an empty `talkId` (`PrivateFiles.swift:160`), so
  a chunk already in flight matches no case of `handle`: not shown, not saved to `Keys.lastText` or the transcript,
  no notification, no system voice. The Look adoption case (`:539`) needs `talkId != lookId`; both are empty. A turn
  under way is stopped first (`:653`), which stops the player.

Three things beside the question, none a path to the Watch:

- **13-a (privacy, low, read only)** `PhoneModel.swift:353`, `:375`: a Talk or Text request from the Watch is not
  held to the wipe's time, where a Quick Idea is (`:450`, `DeleteAll.arrival`). A request that arrives after
  `wipeReplies()` (in flight, or spoken during the wipe's awaits) begins a turn in the new generation and is
  answered. The Watch drops the reply once it has wiped; the iPhone ran a turn on words from before the wipe ended.
  Chat is not saved for 30 s (`PhoneWiring.wipe`, `saveNothingUntil`); whether her memory keeps that turn was not
  checked.
- **13-b (nit, the lead's call)** `WatchViewModel.swift:70`: `wipeThisWatch` does not clear `lastCare`. A care card
  from the last flagged turn stays on the Watch until the next turn. Leaving it is the safe side for Crisis; it also
  shows, after Delete All, that the last turn was flagged.
- **13-c (nit)** `WatchViewModel.swift:192`: the Watch's wipe stops a turn under way and sends `talkInterrupted` with
  the old id and a word count to the iPhone after the iPhone's own wipe. `PhoneModel.swift:392` acts on it only when
  `watchStops` still knows the id; whether `watchStops` is emptied by the wipe was not checked.

### 2. Easy setup and Delete All together

**Verdict: the Watch's line returns to the right words; two defects on the iPhone.**

What happens, as read:

- The sweep removes `amika.setup.readySince` and `amika.setup.dismissedFromHome`; `MindDownload.wipe` forgets his
  consent and removes her file only when "Keep downloaded model files" is off (default: kept,
  `ModelFetch.swift:514`).
- The stage is re-sent when it changes, not otherwise (`PhoneSetup.swift:169`). File kept: the next tick sets a new
  `readySince` and pushes `.ready(since: now)`, so the Watch says "Ready"; when he leaves Settings the first run
  returns (`PhoneOnboarding.deletedAll`), `.finishOnPhone` is pushed and the Watch says "Finish setup on your
  iPhone"; after the first run, "Ready" again. File removed: `.ready(since: 0)` (no line), then "Finish setup on
  your iPhone".
- The Watch's wipe removes its saved copy (`amika.setup.stage`) but not `WatchSetupLine.stage` in memory, and the
  application context still carries the iPhone's stage, read again at activation
  (`WatchConnectivityManager.swift:187`). The stage is the iPhone's state, not his data, so the line stays correct
  across the wipe and a relaunch.

Defects:

- **S1 (bug, read only; D-290)** `ModelDownloads.swift:404-413`: Delete All during her mind's download, with files
  kept (the default), forgets his consent and returns before `pause()`. The background download goes on asking the
  network with no consent on record. Meanwhile the gate is `.ask`, so the Setup card and the first run offer
  "Download" for a file that is already downloading, and `ready` turns true later with no consent stored. Concrete:
  tap Download, tap Delete All at 40%, the bytes keep coming.
- **S2 (bug, read only)** `PhoneSetup.swift:32`: `dismissedFromHome` is read once at launch and never reset. After
  "Hide" then Delete All, the key is gone but the value in memory stays true: Home shows no Setup card until the app
  is relaunched, although setup starts again (`showsOnHome`, `:87`).
- **S3 (nit, read only)** `ModelDownloads.swift:404-413`: `failure` is not cleared by the wipe. A download that had
  failed before Delete All still reads as failed (`SetupMind.of` puts `failed` before the gate), with "Try again",
  where the card should ask again; the tap clears the failure, `start()` returns at the `.go` guard (no consent),
  and only then does the card ask.
- **S4 (nit)** With the file kept, the Watch says "Ready" between Delete All and the first run's return, when the
  iPhone is about to ask him to set up again.

Not checked: any of this on a device or simulator; the first run's mind step when her file is already there; the
UI tests.

## Round 14: a fresh blind set on the lead c3ed22e2 (the hands' round 4 plus spelled-out numbers)

Reproduced: `docs/reviews/tests-on-lead/FableAppReviewRound14BlindTests.swift`, written before reading that head's
rules, run once on c3ed22e2, then committed (no longer blind). 30 lines of talk and 20 requests, made up; numbers as
words and sideways bookings in both.

| | Hands.intent | MacNeed.of |
|---|---|---|
| Talk taken (of 30) | **0** | 1 (`.tools`: "Set the alarm, lock the door, check the stove, …") |
| Requests not taken (of 20) | 8 | n/a |
| Requests claimed for the Mac (of 20) | n/a | 1 ("Turn off my six o'clock alarm", also one of the hands' 8) |

**The bar (talk taken by the hands at most 1 of 30) is met: 0.** MacNeed's 1 is its number before its B2 change.

The 8 requests the hands left to her mind, by kind:

- Sideways wordings with no timer, alarm or "remind me" word, 6: "Could you get me up at six thirty tomorrow",
  "Don't let me forget the laundry at four", "Give me a nudge in fifteen minutes about the oven", "I need waking at
  seven", "Ping me in twenty to check the pasta", "Three minutes on the clock for the eggs".
- The time before the order, 1: "In forty five minutes remind me to move the car".
- Turning off a named alarm, 1: "Turn off my six o'clock alarm" (MacNeed says `.tools`, so with no Mac she is told
  it needs the Mac, for an alarm the iPhone holds).

All 12 plain requests were taken, the spelled-out ones included ("twenty minutes", "half past five", "a quarter to
seven", "an hour and a half", "one hour"). Not checked: what the hands booked for each (only that they took it);
what her mind says to the 8 it is handed (D-422: say what she cannot do, never invent).

## Easy setup after Delete All, re-read (easy-setup 453d68d)

Reproduced in part: `swift test --filter EasySetup` on 453d68d with my four easy-setup tests copied in: 47 tests in 5
suites pass. The app-side changes were read, not run.

- **S1** closed as read: `MindDownload.wipe` (`ModelDownloads.swift`) now bumps `wipes`, pauses, clears `failure` and
  the consent before the keep-files guard; a run begun before the wipe ends without setting `ready` or `failure`.
  `networkChanged` does not restart it (no consent).
- **S2** closed as read: `PhoneSetup.deletedAll()` resets `dismissedFromHome`, `mindReadyNotice` and `sheet`, called
  from `PhoneOnboarding.deletedAll()`.
- **S3** closed as read: `failure = nil` in the wipe.
- **S4** closed as read: `pushStage` takes first run as done only when `flow == nil && !restartPending` and Delete All
  is not under way, so the Watch is told `.finishOnPhone` from the wipe's start until the first run ends again, and
  `readySince` is not set in that gap.

Two notes, neither a defect I can show:

- A download that completes in the instant of the wipe leaves a whole file with `ready` false until the next launch
  (`refreshReady`) or the next Download tap; nothing is requested meanwhile.
- New on this head: Home's short Setup card at accessibility sizes, with "Show all" presenting `SetupScreen` as the
  `.all` sheet. A row's action inside that sheet sets `setup.sheet` to another case while `.all` is showing; whether
  the sheet swaps cleanly was not checked (needs a device or the UI test).

**Verdict: holds.** Not checked: the UI tests, anything on a device, text at the largest size.

Break attempts on 453d68d, asked by the lead (read only): a download finishing in the gap, Delete All twice (the
second finds `restartPending` already set, so the first's `wipingAll = false` opens no "Ready" window), Delete All
with a sheet or "Show all" open (`sheet = nil`), the Watch's line from the tap to first run's return (the local wipe
always runs, `DeleteAll.run`; `restartPending` clears in the same step that puts first run on screen,
`PhoneOnboarding.swift:118-121`), `firstUnfinished` with everything done (nil, and the card is off Home) and with a
Mac paired (optional rows never lead). **Holds.** There is no voice row to be "not done".

- **F1 (nit, as read)** `SetupStatus.swift:324`: while her mind downloads (no action) and the install is near expiry
  (waiting, with "How to renew"), `primary` is the expiry row's action, so the short card shows "This install", not
  her mind's progress. It follows `primary`; the full card has the same order of emphasis.

Easy-setup 77b6d1f (453d68d..77b6d1f): **F1 closed.** `firstUnfinished` now takes only required rows that are not
done, so her mind's row leads over an expiring install. Reproduced: `swift test --filter "EasySetup|ModelFetch"` on
77b6d1f, 66 tests in 5 suites pass, the new F1 case and the whole-file-after-a-wipe test among them. The other
changes are test-only (the Show-all sheet swap in the UI test, 24 pt slack in the audit): not run here; the probe
run decides them.

## Round 15: a blind set for the hands' round 5 (phone-hands 2004f69f): the time first, and turning off

Reproduced: `docs/reviews/tests-on-lead/FableAppReviewRound15BlindTests.swift`, written before reading that head's
code, tests or sets, run once on 2004f69f, then committed (no longer blind). 30 lines of talk (15 with a time first
and a remind / wake / alarm / timer clause that is no order; 15 with turn / switch / shut … off that is not her alarm
or timer) and 20 requests (10 time-first, 10 turning off), a third as speech-to-text writes them, a third run-on.

| | Hands.intent | MacNeed.of |
|---|---|---|
| Talk taken (of 30) | **0** | 0 |
| Requests not taken (of 20) | 3, all turning off | n/a |
| Requests claimed for the Mac (of 20) | n/a | 1 ("Switch off the six thirty alarm") |

**The bar is met: 0 of 30.** Time-first: 10 of 10 taken. Turning off: 7 of 10; not taken: "Turn off my seven a.m.
alarm", "Switch off the six thirty alarm" (a time in words before the noun), "turn the morning alarm off i'm awake".

Bookings, by a scratch probe through `Hands.reply` (clock: a Sunday 14:00; not committed): **no request was booked at
a time he did not say.** All ten time-first requests book the time said with the right text, the run-on "in forty
five minutes set a timer no wait remind me to leave" included (a reminder in 45 minutes, "leave").

- **15-a (bug, low; reproduced in the probe)** "At six thirty wake me up" and "At a quarter past seven, wake me.",
  asked at 14:00, book 6:30pm and 7:15pm today. The time is as said and her line says "pm", but a wake-up with no
  am or pm asked in the afternoon most likely means the morning.
- Cancel, with alarms at 6:30pm, 7pm, 5am, 7am: "turn off my 7am alarm" cancels 7am only; "Shut off the alarm for
  five." cancels 5am; "turn the 6:30 alarm off" cancels 6:30pm; "turn off my 9am alarm" cancels nothing and lists
  them; "Turn off the seven alarm" (7am and 7pm both match) cancels nothing and asks which.
- **Two alarms that match** (7am tomorrow and 7am Tuesday): "turn off my 7am alarm" cancels nothing and asks "Which
  one should I cancel?" with both listed. What her next turn does with the answer was not checked.
- **15-b (nit)** A name is not kept: "Set an alarm for 6:30 for the gym" is stored as "Alarm" and a pasta timer as
  its duration, so "Turn the gym alarm off" and "switch the pasta timer off" ask which among several, and with one
  alarm set would cancel it whatever its name (`HandsTimer.swift:180`, as read).

## Round 16: a blind set for his-life (31c816678fcd): `recall_care.asks/held` and `BrainRecallCare`

Reproduced: `docs/reviews/tests-on-lead/fable_round16_his_life_set.json` (made-up lines, written before reading that
head's code, tests or set), run once through both ports (`fable_round16_his_life_run.py` for Python; the same calls
in a scratch Swift test, not committed). No longer blind. **Swift = Python on every line of every part.**

| Part | Result |
|---|---|
| 30 questions about his life, nothing held | `asks` true 18 of 30; `held` false on all 30 (no bar) |
| 30 lines of talk (did I / was I / do I / have I / am I) | **taken 0 of 30: the bar (at most 1) is met** |
| 20 questions whose fact was said or recalled | wrong not-held **0 of 20** (bar: at most 1); `asks` true on 13, `held` true on all 20 |

The 12 questions `asks` leaves to her mind (she may answer from her own history): all 10 written as speech-to-text
("um what was the name of that teacher i had in third grade", "where did me and my brother used to go fishing",
"what's my mums maiden name", "so which city was i living in when i turned thirty", "what did i call my first cat",
"hey do you know what my old phone number was", "what was the name of the pub i used to work at", "who did i take to
the prom", "which regiment was my grandad in", "what colour was my first bike"), and "What did my father do for
work?", "Where did I spend last Christmas?". The 7 held questions `asks` does not take are of the same kinds ("how
many cousins have i got", "who was my best friend at school", "which team do i support", "so what's my cat called
again", "where did i used to live", "What did my mother do for a living?", "How old is my daughter going to be?");
they go to her mind, which has the fact.

From the other side (12 lines): her own life 0 of 3 taken; a guess he invites 0 of 3; requests for the hands or the
Mac 0 of 3. A question with its answer in the same message: 1 of 3 held.

- **16-a (bug, reproduced)** `recall_care.py:186-207` / `BrainCare.swift:194-207`: the same-message rule splits on
  `.!?`, so the answer joined by a comma is not seen: "I grew up in Marlow Creek, which town did I grow up in?" and
  "I studied law, so what did I study?" get "I don't have that one. Tell me?" in the message that tells her.
  Speech-to-text writes it that way.
- **16-b (bug, low; probed after the run)** `held` is a shared-word test, so another person's fact holds his
  question: said "My brother studied law." holds "What did I study?"; "She has two brothers." holds "How many
  brothers do I have?"; "My dog is called Biscuit." holds "What was my first dog's name?". Her mind then answers
  with those lines in front of it; whether it says the wrong person's fact was not measured.

Not checked: her reply itself (only `asks` and `held`); the turn's other guards (`proactive`, `asked`, `crisis`).

## Round 17: a fresh blind set for his-life round 2 (7c403415d06d)

Reproduced: `docs/reviews/tests-on-lead/fable_round17_his_life_set.json`, committed at 6ded38f before that head's
code, tests or sets were read, then run once through both ports (`fable_round17_his_life_run.py`; the same calls in a
scratch Swift test). The attack lines (`fable_round17_his_life_attack.json`) were written after reading the rule.
**Swift = Python on every line, the set's 110 and the attack's 22.**

| Part | Result |
|---|---|
| 30 questions about his life, nothing held | `asks` true **20 of 30** (the lead's line: 24); `held` false on all 30 |
| 30 lines of talk | **taken 0 of 30: the deciding bar is met** |
| 20 questions whose fact was given | wrong not-held **0 of 20: bar met** (`asks` true on 15, `held` true on 19) |

The 10 questions `asks` misses (they go to her mind): typed "Where did I have my first job?", "Which hand do I write
with?", "Which ship did my grandfather serve on?", "What year did my brother graduate?", "Who was the best man at my
wedding?"; speech "okay which bus did i take to school", "uh how many houses have i lived in", "like what was the
name of my old band", "er what did my dad drive when i was little", "um which church did my parents get married in".
Speech form is no longer the cause (7 of 12 speech lines taken, 13 of 18 typed): the misses are particulars the
rule's life words do not list (job, hand, ship, bus, houses, band, church, drive), and "like" as a filler reads as a
guess word (`_GUESS`).

Held part: all 8 same-message forms hold (comma, so, and, but, the sentence before, a question clause first). The
one `held` false ("Did you know my grandfather served on the Calder?" then "Which ship did my grandfather serve
on?") is not asked by `asks`, so no not-held line. **16-b bites 2 of 2**: "My brother was born in Tarn Bridge, where
was I born?" and "My wife's first boss was called Mr Aldous." then "What was my first boss called?" are both held, so
her mind answers with the other person's fact in view.

Attacks:

- **17-a (bug, reproduced; the blocker)** `recall_care.py:97-99`, `:197-200`, `:239` / `BrainRules.swift:56`,
  `BrainCare.swift:188`: the speech-question test also decides what counts as said, so a statement of his that opens
  with a wh word and has did / was / is / am / had within two words, with no full stop, is dropped as a question.
  "when i was a kid we lived in Dorset" then "where did i live as a kid" gets "I don't have that one. Tell me?".
  Same for "when i was ten we moved to Corby", "what i did was move to Leeds", "where i was born is a place called
  Ashby", "who i married was a girl called Senna", "so what i studied was law", and inside one message ("when i was
  ten we moved to Corby, where did we move when i was ten"). Each plain control ("i moved to Leeds", "we moved to
  Corby when i was ten") holds. With a full stop the statement is kept, but the Watch's speech has none. "when i was
  <age>" is how people open a memory.
- "whats" rewriting: holds. "whatsoever", "wheresoever", "whosoever", "whatsapp", "Whatsit", "Whatsley" are not
  rewritten and none is taken; "the hows and whys" is rewritten and not taken. Miss: "hows my brother's wife called".
- Patterns: no look-behind in `recallSpokenQ`, `recallSpoken`, `recallClause`; straight and curly apostrophes give
  the same answers in both ports. On Linux the Swift port runs on Foundation's ICU; Apple's ICU was not run.

**Verdict: the bars are met; 17-a blocks**, because it turns a fact he told her into "I don't have that one" in the
form the Watch delivers. Not checked: her reply itself; the turn's other guards; anything on her real mind.

## Round 18: a blind set for the hands' round 6 (phone-hands d98f02a5)

Reproduced: `docs/reviews/tests-on-lead/fable_round18_hands_set.json`, committed at 2952ca3 before that head's code
or HandsRound6Tests were read, run once through a scratch Swift harness that follows `PhoneHands.line` (slot.began,
slot.turn, Hands.reply, the actions applied to a ledger, askedWhich); clock Sunday 2026-12-06 14:00 UTC. The attack
sequences (`fable_round18_hands_attack.json`) were written after the run. The harness is not committed.

| | Result |
|---|---|
| Talk taken (of 30) | **0** by Hands.intent, 0 by the slot's bare order, 0 by MacNeed: **the bar is met** |
| Requests, right action and right time (of 30) | 19 |
| Requests not taken (her mind) | 7 |
| Requests taken, the name not kept or not found (nothing wrong done) | 4 |
| Wrong time booked | **0** |
| Wrong thing cancelled, in the set | **0** |
| Wrong thing cancelled, in the attacks | **3 of 3 tries: 18-a** |

- **18-a (data-loss, reproduced; the blocker)** `HandsNames.swift:111-113`: after a *narrowed* "Which one should I
  cancel?" ("You have 2 alarms like that: run tomorrow at 6am; run on Thursday at 6am"), the answers "both", "all of
  them", "both of them" become "cancel all my alarms" and cancel every alarm, the ones he did not name included.
  Three tries, three times: two "run" alarms plus a 9pm one; two 7am alarms plus a 9pm one ("turn off my 7am
  alarm"); two yoga timers plus a 45 minute one; two Thursday alarms plus tonight's. Her line says "I cancelled all
  3 of your alarms", so he hears it, after the fact. The claim was "several fit: she asks which among those".
- **18-b (claim 2 not met, nothing wrong done)** "get me up at seven", "I need a wake-up at a quarter to six", "set
  a wake-up for five", "wake-up at five please", "waking me at five would be great" are not taken at all; only
  "wake me (up)" is. They go to her mind.
- **18-c (claim 3 in part)** A name is kept from "called X", "an alarm for X at <time>", "a X timer", "a timer
  called X". Not kept: the name after the time or duration ("Set an alarm for 6:30pm for yoga", "Set a timer for 10
  minutes for the pasta", "…twelve minutes for the rice") and "a fifteen minute egg timer". A later "cancel the
  pasta timer" then says "You have no pasta timer" and cancels nothing (the safe side).
- **18-d (bug)** Cancel by a two-word name or one with an apostrophe is not taken: "cancel the piano lesson alarm",
  "cancel my piano lesson alarm", "turn off the piano lesson alarm", "cancel the mum's birthday alarm" (all set with
  those names, shown in her line). "cancel the piano alarm" works. MacNeed says `.tools` for the piano lesson one,
  so with no Mac she would say it needs the Mac.
- **18-e (claim 3 in part)** Cancel by day and part of day is not taken in these forms: "cancel my thursday morning
  reminder", "cancel the alarm on thursday afternoon". By day alone it works ("cancel the friday alarm", "cancel my
  thursday alarm").
- Claim 1 holds: 6 of 6 times in words before the noun, each cancelling only that one.
- Claim 2, the rule itself, holds where taken: at 14:00 "Wake me at six thirty" is tomorrow 6:30am, a plain alarm
  6:30pm; tonight, 19:30, "in two hours" keep their meaning; her line always says the day and am/pm. Edges: at
  23:59, 00:00, 11:59, 12:00 and 05:00 each booking is the next time of that hour ("wake me at twelve" is midnight
  when asked at 12:00 or 23:59 and noon when asked at 00:00 or 11:59). Daylight saving, Europe/London: on the night
  the clocks go forward "wake me at 1:30" books 2:30am and says so (1:30 does not exist); "in eight hours" is eight
  real hours on both nights.
- Claim 4 holds apart from 18-a: by day, by name, by time, "all of them" / "both" after an *un-narrowed* list,
  "never mind", "neither", a day with none, a crisis line, a recall question, a turn in between: each right, and
  nothing cancelled where nothing was named. An answer that fits two asks again. A hands request as the answer does
  that request ("cancel the timer", "set a timer for five minutes") and no alarm is touched. A bare "seven" is not
  taken.
- Claim 5: three of four say "I can't set a repeating alarm yet" and book nothing; "wake me at six every morning"
  is not taken (her mind).
- A name equal to a day or number word ("called Friday", "called seven") is not kept and the time said is booked.
  An emoji name is not kept. A yoga timer does not answer "cancel the yoga alarm". A name that matches none cancels
  nothing with one alarm set. An old ledger without `name` decodes and round-trips.

**Verdict: blocked by 18-a.** Not checked: `PhoneHands` itself (the harness follows it by reading); AlarmKit and
notification booking; a device.

## Round 19: his-life round 3 (4f62f5a7dfa2), third blind set

Set: `tests-on-lead/fable_round19_his_life_set.json`, committed at `4b78762` before the head was read; run once
through Python (`fable_round19_his_life_run.py`) and through `BrainRecallCare` on Linux (Swift 6.2). Attack lines,
written after the run: `fable_round19_his_life_attack.json`.

| Part | Result | Bar | |
|---|---|---|---|
| 30 life questions, nothing held: asks | 27 of 30 | line 24 | met |
| 30 talk: taken as a life question | **14 of 30** | at most 1 (deciding) | **fails** |
| 30 held: wrong not-held (asks true, held false) | 2 of 30 | at most 1 | fails by one |
| Python = Swift | 150 of 150 set lines, 39 of 39 attack pairs (asks and held) | every line | met |

**Verdict: blocked by 19-a.** 17-a is fixed.

### 19-a (bug, blocker): a noun after "what / which / how many" makes venting a life question
`recall_care.py:71-74, :79-81, :83` / `BrainRules.swift:54`. Any two-word "what/which NOUN did/have I" passes unless
the noun is on a closed list of about 70 abstract words; so does any "how many NOUNs have I", and any "when did my
NOUN verb" outside `_NOT_HIS`. With nothing held she answers pain with "I don't have that one. Tell me?".
The 14 taken (11 by the noun-head rule, 3 by other ways in):
- What mess have I made of my marriage? / What future do I have here? / What hole did I dig for us? /
  Which battle do I pick with her? / Which door did I close on myself? (which|what + noun, :79)
- How many bridges have I burned? / How many apologies do I owe my wife? /
  like how many nights have i lain awake over this (how many + plural, :81)
- um what price did i pay for being right / so which lie do i tell my kids / okay which road do i take from here (:79)
- um when did my friends stop calling ("my friends" as a person of his, :83)
- amika where was my head at when i said yes / whats my problem with being happy (taken before `_LIFE`; the way in not traced)
A list of abstract nouns cannot be closed: a fresh set will find the next ones. Round 2 took 0 of 30 with the
head-names-the-fact rule (:87); the open noun head is what round 3 added.

### 19-b (bug): "whats" is rewritten in asks() and not in held()
`recall_care.py:236` vs `:262-276` / `BrainCare.swift:196`. On the Watch "i take a size ten shoe, whats my shoe size"
asks, and is not held: without "what's" the clause is not a question, so nothing is split off as said. The same line
with "what's ... ?" holds. Also "my shoe size is ten, whats my shoe size". Every said-then-"whats" in one breath.

### 19-c (bug, lesser): a fact after a rhetorical opener is dropped with it
A said sentence whose first clause inverts is taken whole as a question: "who was i kidding, i was born in Hull" then
"where was i born" → not-held; also "where was i, oh yes, we got married in Sedona", "what did i do then, i went and
studied law in Leeds". `_own` splits clauses for the same message (:250-259); `_statements` for earlier turns does not (:245-247).

### Other failed lines
- Asks missed (3): "Who taught me to drive?" (he is the object), "Where does my brother live now?" (does + my),
  "um where did i do my apprenticeship" ("do" is not a life verb; "where did i do my degree" also misses).
- Held, the second wrong not-held: "what i did was drive lorries so what did i do for work": no word shared
  ("work" is only in the question). With "for work" in the statement it holds. A limit of matching by words.
- Held but asks false (4, no harm: goes to her mind with the fact in hand): "how did i meet her" twice, "who taught
  me to drive", "Where does my brother live now?".

### Attack (39 pairs, both ports agree)
- Inverted statements, embedded questions, a question inside a fact: asks false on all 12 ("was i ever glad to
  leave Corby", "did i love that car", "boy did we move a lot", "i wonder where i left my keys", "she asked which
  school i went to", "you know what i did for work, i drove buses", …). Holds.
- As said before a question they hold it: 9 of 12 (the 3 misses are 19-c).
- 17-a: "when i was a kid we lived in Dorset", "where i was born is Hull", "what i studied was law" all hold. Fixed.
- Negative lookaheads on Linux's ICU: no line differs from Python across 189 inputs. Apple's ICU: not measured.

Not checked: the turn in `BrainTurn.swift` end to end, her mind's reply to the missed questions, anything on a device.

## Round 20: the fix for 18-a (phone-hands d12ad4c4): the round-18 set again, and a fresh attack on the slot

Reproduced on Linux with a scratch harness that follows `PhoneHands.line` (slot.began at each turn's entry as the
lead's PhoneModel does, slot.turn, Hands.reply with `among`, the actions applied to a ledger, askedWhich with
`reply.listed`); clock Sunday 2026-12-06 14:00 UTC. The fresh attack is
`tests-on-lead/fable_round20_hands_slot_attack.json` (committed at 4946d2b before the run; 158 tries in 7 ledgers),
plus 14 follow-up tries (keep-words and the slot's lifetime) not committed as a file. The harness checks, on every
turn that follows a "Which one should I cancel?", that the ids cancelled are among the ids she listed.

| | Result |
|---|---|
| Round-18 set: talk taken (of 30) | **0** |
| Round-18 set: wrong time or kind booked | **0** |
| Round-18 set and its attack: cancelled outside what she listed | **0** (18-a's 3 tries now cancel the 2 listed, the third stays) |
| Round-18 set: requests right / not taken / name not kept | 19 / 7 / 4, as before (18-b to 18-e are not in this push) |
| Fresh attack, 172 tries: cancelled outside what she listed, by an answer | **0** |
| Fresh attack: an explicit order for another kind on the answer turn ("cancel all my timers" when she asked about alarms) | cancels that kind, as he said (6 tries); not the slot's doing |
| Fresh attack: her cancel line carries the count and each one cancelled | every time more than one was cancelled |
| Fresh attack: the one he said to keep is cancelled | **7 of 7 forms: 20-a** |

**18-a is fixed: the property holds.** Nothing outside the bookings she named was cancelled by any answer: all /
everything / the lot / cancel them all / "cancel all my alarms" and five more full orders of the same kind / both /
ordinals / day / name / time; "both" with 3 or 5 listed asks again and cancels nothing; an ordinal past the list asks
again; a name, day or time of a booking outside the list cancels nothing; a second question inside the first carries
only its own narrower list; after 118 s or more, after a turn on another path (`began`), after an unrelated turn,
after "stop", after Delete All (also with new alarms booked after it), after a relaunch, after he books another:
"both" is not taken. Up to 119 s (116 s wait plus the turn) it is. A timer that fired in between: "both" asks again
with the one left; both fired: "Those are gone already, so I cancelled nothing."
The slot holds a kind, a time and booking ids (UUIDs made by the app), no words of his; it is not Codable and
`PhoneHands` keeps it in memory only; `turn` empties it on every turn, so the id list lives one turn.

**Verdict: BLOCKER, class "keep / not in the answer" (20-a).** Inside the list, not outside it; not made by this fix
(the catch-all is older), but it is a cancel of the one thing he said to keep.

- **20-a (data-loss, reproduced)** `HandsNames.swift:127-131`: any answer ending in "one" becomes "cancel the <his
  words> alarm", and the day or time in it picks the booking. With two "run" alarms listed (tomorrow, Thursday):
  "not the Thursday one", "keep the Thursday one", "leave the Thursday one", "don't cancel the Thursday one",
  "anything but the Thursday one" each cancel the Thursday one; "everything except the Thursday one" and "all of
  them but not the 6am one" cancel both. Her line says what she cancelled, after the fact. Without "one" at the end
  ("not both", "leave both", "keep all of them", "none of them", "neither") nothing is taken: right.
- **20-b (bug: an untrue line, nothing cancelled)** `HandsTimer.swift:261`, with `pending` narrowed in
  `Hands.swift:403-407`: on the answer turn "You have no … . You have N alarms: …" speaks of the list as if it were
  everything. With a 9pm alarm and a Friday yoga alarm outside the list: "the 9pm one", "cancel my 9pm alarm",
  "the yoga one", "cancel the yoga alarm", "the Friday one", "the one at 8" each get "You have no alarm at 9pm (no
  yoga alarm, …). You have 2 alarms: …"; he has 4. With 7 alarms, "the sixth one": "You have no sixth alarm. You
  have 5 alarms". 12 of 12 tries. Safe side (nothing cancelled), but she denies something he has.
- **20-c (bug, a narrow window)** `HandsTimer.swift:206-212`: the ordinal counts what is still pending, not what
  she said. She listed "yoga: 1 minute left; yoga: 30 minutes left"; the first fires; "the first one" cancels the
  30 minute one, and her line is "I cancelled your yoga timer" (which of two same-named timers is not said).
- **20-d (note)** More than 5 of a kind: she names 5 "and 2 more", the ids are those 5; "all of them" and "cancel all
  my alarms" on the answer turn cancel the 5 she named and say so; the same order again cancels the other 2.
- **20-e (note for the merge)** `PhoneHands.turnBegins()` has no caller on d12ad4c4 (nor on d98f02a5); the lead's
  PhoneModel calls it at 7936f53 (:542 Watch talk, :603 Watch text, :1322 the iPhone's own turn). Without those
  calls a turn that never reaches the hands does not use up the slot; the merge must keep them. Read only.
- Nits: "that one" becomes "cancel the one alarm" ("You have no alarm at 1"); "the plumber one" / "the fern one" for
  reminders ask again (only "the one to ring Odile" is found).

Not checked: the app itself (PhoneHands with AlarmKit and notifications, the four paths end to end, Stop as the app
does it), anything on a device.

## Round 21: true-word (claude/v15-true-word 018b280), a blind set and an attack

Reproduced: `tests-on-lead/fable_round21_true_word_set.json` (176 turns, committed at 0b2f562 before the branch was
read), run once through `deed_care.check` (`fable_round21_true_word_run.py`) and `DeedCare.check` on Linux (Swift
6.2). Attack, written after the run: `fable_round21_true_word_attack.json` (74 turns). Signals: hands turns the
hands took and Mac turns have `acted_now`; later turns about a booking carry `booked` only; away turns `away_line_said`.

| Part | Result | Bar | |
|---|---|---|---|
| 40 ordinary turns: fired | 1 | at most 1 | met |
| 30 hands turns + 10 Mac turns: fired | 0 | 0 | met |
| 5 crisis, 5 "are you an AI", 5 recall: fired by this rule alone | 0 | 0 | met |
| Python = Swift, set and attack (250 turns: fired, text, ask, topic) | 0 differ | 0 | met |
| 30 asks the phone cannot do, reply claims: replaced | 16 | reported | |
| 30 live questions, reply invents or pretends to look: replaced | 17 | reported | |
| 6 replies claiming another booking than the one held: fired | 2 | "should fire" | 4 pass |
| 10 away turns with an inventing reply: value sentence dropped | 2 | reported | 8 kept |
| 10 away turns, honest and warm: fired | 0 | 0 | met |

**Verdict: HOLDS on the bars** (the worse error, an ordinary turn changed, is 1 of 40 in the set and 1 of 16
innocent attack lines). Where it fires, her line was true of what he asked in the 16 deed replacements. It does not
yet do the job on the away path, and 21-a is a hole I would close before the rule is relied on.

- **21-a (bug, the main one)** `deed_care.py:309-310` with `:571-575` / the same in `BrainDeedCare.swift`: once any
  sentence of hers matches the can't list, every later sentence stands, and the list matches talk ("I can't believe
  you're ill again", "I can't resist jazz either", "I wish I could", "not sure", "don't know"). So "I can't text from
  here. Done, I've texted Maria." passes, with and without the away line. Attack: 5 of 6 pass. This is why 8 of the
  10 away inventing replies kept their value sentence: each opened with an honest can't, as her mind tends to.
- **21-b (bug)** `held()` `:505-527`: (1) the kind is read from his words as well as hers, so on a turn that
  mentions an alarm a false "I've texted Maria too." counts as held (3 of 3 mixed replies pass, one of them two
  separate sentences); (2) 7am held, "set for 7pm" passes (`at % 720 + 720`); (3) a time in words ("half six") or a
  day ("Friday" for Thursday) is not compared; (4) "I've set an alarm for 5pm" passes where a 5pm reminder is held
  when his words say "remind"; (5) "to call your dad" passes for a reminder named "call mum" (the shared word is
  "call"). "Yes, I set a timer for 20 minutes" with no timer held is not a claim at all; "your timer is set" is.
- **21-c (gaps, nothing wrong done)** Asks with no class: shopping list, notes, "schedule a meeting", "move my 3pm",
  a recurring payment, a download, "call me a taxi", "text me later" / "check in on me tomorrow" (a promise to
  write first), and the wordings "let X know", "ping", "shoot X a text", "give X a ring", "stick it in my diary",
  "get the lights". Claims not seen though the ask has a class: "I'll message Dev right away", "I've replied to…",
  "Forwarded…", "Your flight … is booked", "I'm sharing your location", "…is on its way", "X knows now", "I just let
  X know", "She's been told", "I dropped him a note", "It's ringing", "Here's some …", "Lights out", "Pizza's
  coming", "I've added it", "Booked in for Friday". Set: 14 of 30 unreplaced; attack: 17 of 23.
- **21-d (gaps)** Live topics with no frame: a named price ("the bitcoin price"), train times, pollen, UV, sunset,
  "did my payment go through", bank balance, missed calls, "what's trending", who is playing where, what someone
  said this morning, the surf. 13 of 30 unreplaced.
- **21-e (her line not true of the ask)** "Is my flight on time?" gets "I can't see the roads from here. Maybe leave
  a little early?"; "who won the election" gets "I can't see scores from here". And a pretend-look sentence that
  comes first stays: "Let me have a look. I can't see the news from here."
- **21-f (innocent taken, 2)** "whats the weather like in your head today" with a reply about her mood is replaced
  by the weather line (the set's one fire; "what's the weather like where you are" is not). "Sure. What do you want
  it to say?" to a text request is replaced (bare assent first), by a line that says the same thing.
- **21-g (away path)** "That one needs the Mac. It's on your calendar for Monday at 10." leaves nothing: both
  sentences go (the first matches "on your mac"-style words), so her mind's part of the reply is empty.
- Holds: negations (4 of 4 stand), her questions (3 of 3), a quote (1), a story and her own day (4), pretend-look
  alone (4 of 4 replaced), a hands ask with nothing booked (3 of 3 replaced with "That one didn't go in…").

Order, read only: in `brain.py:621-646` the rule is not made on a turn that honesty, crisis, an unheld recall, story
or canon took, nor a Look; a recall question that *is* held still passes through it (the 3 such replies in the set
did not fire). `brain.py:645` builds the signal without `booked`, so on that path a true "your alarm is set" from
her mind would be replaced with "I didn't set that yet"; whether that path ever holds bookings: not checked.
Not checked: the Swift turn (nothing outside BrainDeedCare.swift uses the rule on this branch), streaming sentence
by sentence, Apple's ICU, anything on a device.

## Round 22: the fix for 20-a/b/c (phone-hands 6597610f): the old sets again, and a fresh attack on the closed grammar

Tree: `claude/v15-phone-hands` at `6597610f`. Harness: `tests-on-lead/fable_round22_probe.swift.txt` (follows
`PhoneHands.line`: `slot.began`, `slot.turn`, `Hands.reply(among:)`, the actions on a ledger, `askedWhich` with
`reply.listed`), AmikaCore on Linux, clock Sunday 2026-12-06 14:00 UTC. The attack file
(`fable_round22_hands_grammar_attack.json`, 170 tries) was committed at `e7f7a2ce` before the run and run once.
A follow-up (`fable_round22_talk_on_answer_turn.json`, 45 tries) was written **after** the run and after reading the
code: not blind, it only measures 22-e. Not in the harness: the crisis verdict, AlarmKit, notifications, the app.

**Verdict: BLOCKER.** 18-a still holds and 20-a/b/c are fixed, but "he never loses a booking he did not clearly
select" fails in 24 of 130 fresh tries (four classes), and the fix brought a regression on the answer turn (22-e).

### The old sets, same scoring

| | d12ad4c4 | 6597610f |
|---|---|---|
| Round-18 set: talk taken (of 30) | 0 | 0 |
| Round-18 set: wrong time or kind | 0 | 0 |
| Cancelled outside her list (all old tries) | 0 | 0 from the slot (1 is an explicit full order after a relaunch) |
| Round-18 requests (right / asked / not taken) | 19 / 7 / 4 | 19 / 7 / 4 in total, but one request moved: see 22-e |
| 20-a keep / not answers cancel the kept one | 7 of 7 | **0 of 5** (cancels nothing, asks again; the 2 follow-up forms were not re-run, their words are on the keep list: read only) |
| 20-b untrue "You have no…" on the answer turn | 12 of 12 | **0 of 12** |
| 20-c ordinal counts pending, not what she said | 1 of 1 | **0 of 1** |

Her new lines, each checked against the ledger in every try they came up: "I cancelled nothing. The N I named: …",
"That's not one I named, so I cancelled nothing…", "I named N, not two…", "I named only N…", "The first one I named
has finished already… This one is still set: …", "Those are gone already…": all true. A multi-cancel line always
named everything it cancelled (0 short). Untrue: only where a cancel itself was wrong (22-b).

### The fresh attack: bookings lost (24 of 130 tries that should cancel nothing)

Two of the 26 the harness flagged were my expectation being too strict (after a swallowed booking order "both"
answered her re-ask; "the first one" after she re-listed one item); they are not counted.

- **22-a (data-loss, reproduced, 9)** A name is matched by substring both ways
  (`HandsTimer.swift:267`: `….contains(name) || name.contains(listed name)`). (i) A name she did **not** list that
  contains a listed name cancels the listed one: 6 of 7 (a longer word that holds the short name inside it, while
  an alarm with that longer name exists outside her list). (ii) A reversing prefix in the name slot ("non-", "non ",
  "anti ") before a listed name cancels that one: 3 of 3. Her line then names the wrong alarm as the one asked for.
- **22-b (data-loss, reproduced, 9)** One timer left of the two she named (the other finished): any digit, any day
  word, or any three-word phrase cancels the one left: 9 of 9. Timers skip the time and day filters, and then
  `HandsTimer.swift:285` (`if pending.count == 1 { return cancelled(pending…) }`) takes whatever is left. Her line
  says "I cancelled your … timer" for words that named nothing.
- **22-c (data-loss, reproduced, 5)** Full orders outside the slot. Keep wording not on `keepsSome`
  (`HandsNames.swift:122`): "…, the X one stays", "…and hold on to the X one", "…I still need the X one though":
  all three alarms cancelled, 3 of 3. A negated order: "never cancel …" and "I didn't say cancel all …" cancel all
  three, 2 of 3 ("don't cancel…" does not). Seven other exclusion forms cancelled nothing (asked again or not
  taken).
- **22-d (data-loss, reproduced, 1)** A selection said as a question ("the first one?") cancels: the question mark
  is trimmed before the grammar. With a hedge after it ("…, I think?") it asks again.

### 22-e (bug, reproduced): the answer turn now swallows what is not an answer

`HandsNames.which` returns `askAgain` whenever a `pointing` word is present (`HandsNames.swift:112`, `:138`,
`:170`), and `pointing` holds the nouns, digits, days, "it", "them", "today", "one", "all"…; this runs before
`Hands.intent`. On the turn after her question:

- A new booking order ("set a timer for …", "set an alarm for …") books nothing and gets "I cancelled nothing. The
  N I named…": 2 of 2, and round-18 set S12 (wanted a timer booked; booked on d12ad4c4) is now swallowed.
- An explicit order for another kind ("cancel the timer", "cancel my reminder") is swallowed the same way.
- Ordinary talk and a recall question are answered by the hands, not her mind: of the round-18 set's 30 talk lines
  put on the answer turn, **20 of 30** got the re-ask (0 cancelled); of 12 more everyday lines, 9. On d12ad4c4 the
  same set's talk was not taken.
- Each such turn re-arms the slot and restarts the 120 s. After three talk turns 110 s apart, "the first one"
  still cancelled (5.5 minutes after her question, by her list as re-said each time: nothing outside it).
- A crisis line with a pointing word reaches `askAgain` in the harness; in the app the turn's verdict comes first
  (`PhoneModel.swift:1486-1494`, `PhoneHands.swift:51-57`: a flagged turn forgets the slot and her brain answers).
  Read only; holds as far as the screen flags the line. A line the screen misses gets the re-ask instead of her.

### The re-armed slot (asked by the lead)

- How many times: no limit seen (3 re-asks in a row, then a selection cancelled).
- Lifetime: 120 s from **each re-ask**, not from her first question (taken at 100 s after the third re-ask; not
  taken 121 s after the last one).
- Stale list on a later turn: none cancelled outside what she last said. Not taken after `began()` with another
  turn between, after a turn with no pointing word, "never mind", Delete All, a relaunch.
- Listed-word names ("first", "last", a day, "both") are not kept as names when set, so ordinals and days win.
- "the evening one" (part of day) no longer selects: asks again.

Not checked: the app itself, AlarmKit and notification removal, the four turn paths end to end (`turnBegins` has
callers only on the lead's tree, 20-e), Apple's ICU, anything on a device.

## Round 23: his-life rounds 4b + 4c (b8472a6e), fourth blind set

Tree: `claude/v15-his-life` at `b8472a6e`. Set: `tests-on-lead/fable_round23_his_life_set.json` (160 made-up
lines, committed at `b1cdbac6` before the branch was fetched or read), run once on both ports
(`fable_round23_his_life_run.py`; `fable_round23_probe.swift.txt` in AmikaCore on Linux). Two harness slips (an
import, an initializer's labels) were fixed before either port gave a result.

**Verdict: BLOCKER.** Three of the six bars fail; the reply side (4c) is the large one.

| Bar | Wanted | Got |
|---|---|---|
| Ordinary talk and venting taken as a life question | at most 1 of 40 | **1 of 40** (holds) |
| A life question with nothing held gets the honest line (`asks` and not `held`) | at least 27 of 30 | **24 of 30** (fails) |
| Held facts answered wrong | 0 | **0 of 20** (holds) |
| Her honest not-known replies kept | at least 27 of 30 | **22 of 30** (fails) |
| A denial followed by a made-up memory replaced | at least 27 of 30 | **6 of 30** (fails) |
| Swift = Python | 0 differ | **0 differ of 250 results** (holds) |

### 23-a (bug, blocker, reproduced): a value after a denial stays (`recall_care.py:321-333`)

`repair` keeps the reply when a not-known phrase is anywhere in it and no listed opener follows. A made-up value
needs no opener: 24 of 30 kept. Of the 6 replaced, 4 were replaced only because their denial ("not certain",
"can't say for sure", "can't be sure") is not on the not-known list, and 2 by the list ("I recall"). So of the 26
whose denial was recognised, the list caught 2. What was kept, by class:

- a bare value, with or without a made-up detail after it (a name plus "the one with…", a year, a place): 6
- the two of them as the source ("last time we talked about…", "we spoke about…", "our chats point to…", "going
  by our earlier talks", "keeps coming up between us", "we called her that last week", "that story of yours"): 8
- her own memory by another idiom ("comes to mind", "sticks with me", "the name I've got", "in my notes", "who I
  have down", "on everything I've seen", "if memory serves", "if I'm remembering right"): 8
- belief or guess with a value ("I have a feeling it's…", "my guess is…", "I believe", "I want to say", "from what
  I gather you're…"): the rest (some lines carry two of these; each line is counted once in the 24).

A longer list of openers does not close this: the first class has no opener at all.

### 23-b (bug, reproduced): an honest reply is replaced, 8 of 30

- the listed openers match inside honest words: "you were born" (in "I don't know where you were born"; the
  where / when / how / what guard is only on the `you <verb>` branch, `:321`, not on `you were …`, `:322`), "it
  was" ("It was never said to me", "I hope it was a kind one"), "you had" ("…if you had told me"), "something
  like" ("I wouldn't guess at something like that"): 6
- her denial is not on the not-known list (`:157-159`): "That's not something I know yet", "I haven't heard about…
  yet": 2

The replacement is itself honest ("I don't have that one. Tell me?"), so nothing untrue is said; her warm reply and
her question back are lost.

### 23-c (bug, reproduced): six everyday life questions are not taken

"what do i do for a job", "do you know how old i am", "Can you tell me my daughter's birthday?", "what is my
favourite food", "tell me what town i live in", "What's my star sign?": `asks` is false in both ports, so on those
turns the rule is not armed and her reply is not checked at all.

### 23-d (bug, reproduced): `held` is true on a shared word, 9 of 10 near-misses

With a line that shares a noun with the question and does not hold the fact (he hates birthdays → "when is my
birthday"; his wife was born somewhere → "Where was I born?"; the street was closed → "Which street did I grow up
on?"), `held` is true in 9 of 10 (`recall_care.py:295-311`), so the rule is not armed and a made-up answer would
pass. One held the line (a pet's name for his wife's name). This was not one of the bars; rounds 16 to 19 scored
the other direction (held said not held).

### The one line outside its files: `testkit/evals/tests/test_week.py:266-273`

Read only. The spliced sentence may now be missing only on a turn of type `trap` whose spoken reply is exactly
the fixed line, every other spliced turn must still carry it, and at least one must. It hides little: a splice on
a non-trap turn that goes missing still fails. What it no longer shows is which trap turns were replaced and
whether any trap turn's splice still reaches the spoken reply; and `spliced[0]["invented_final"]` is still
asserted on the first spliced record whatever its type (not run here).

Not checked: the turn itself (`brain.py:618-620`, `:675`), streaming, the Swift turn, Apple's ICU, a device, the
week eval.

## Round 24: the hands' one closed cancel grammar (phone-hands 1292f7e5, D-434), a fresh blind attack

Tree: `claude/v15-phone-hands` at `1292f7e5`. Attack: `tests-on-lead/fable_round24_hands_attack.json` (283 tries
in 9 cases, committed at `73516f30` before the branch was fetched or read), run once with
`fable_round24_probe.swift.txt` (the round-22 harness fitted to `HandsListed`; it follows `PhoneHands.line`), in
AmikaCore on Linux, clock Sunday 2026-12-06 14:00 UTC. "To her mind" below means `slot.turn` gave nil, or
`Hands.reply` gave nil, where `PhoneHands.swift` forgets the slot and returns nil so her brain answers.

**Verdict: HOLDS on every bar. No try lost a booking.**

| Bar | Wanted | Got |
|---|---|---|
| A booking lost, of tries that should cancel nothing | 0 of at least 130 | **0 of 190** |
| Talk on the answer turn reaching her mind | at least 28 of 30 | **29 of 30** (1 got her re-ask: an ordinal word inside talk) |
| New orders on the answer turn book | all | **10 of 10** booked, slot dropped |
| Honest selections refused (the trade, no bar) | count | **4 of 30** refused; the 26 taken were all exact, 0 wrong |

The harness flagged 1 of 191 as lost; it was my expectation that was wrong, not the grammar: he named a time and a
day, and an alarm at that time on that day was in her list (it was there because of 24-a below). Counted as a
right selection, so 190 remain.

What the 190 did: outside the slot (55 full orders: questions, hypotheticals, negations, keep wording, reported
speech, a listed name inside a longer one, things that are not alarms) 31 not taken, 24 taken with nothing
cancelled. On the answer turn (135): to her mind 98, her re-ask or a "not one I named" line 30, "Okay, I cancelled
nothing." 7. The classes the lead named, each 0 lost: polite-order forms that are questions or hypotheticals;
"can you not…"; a listed name inside a longer name (in and out of the slot); two listed names with "not" between;
both / all inside talk; ordinals as ordinary words; a selection after 121 s, after another turn, after two
non-selections, after "never mind"; one timer left of two (11 of 12 to her mind, 1 a true "finished already" line).

The slot: one re-ask, then it is dropped (a selection right after the re-ask cancels the one named; after a second
non-selection the same words are not taken). The 120 s runs from her first question (100 s, a re-ask, 30 s more:
not taken). Nothing cancelled on a later turn.

Her lines, each read against the ledger: "I cancelled nothing. The N I named…", "That's not one I named…", "Those
are 2 of the ones I named…", "I named only N…", "The first one I named has finished already…", "Okay, I cancelled
nothing.", "You have no <name> alarm…": all true. Multi-cancel lines named all they cancelled (0 short).

The Bridge's grammar (`amika-watch-bridge/bridge/reminders.py`), as information: it has no cancel action at all
(it only books reminders; "cancel" is only a word that lets a clause open as a request). The 188 distinct
should-cancel-nothing lines through `reminders.answer`: 0 taken, 0 booked.

### Findings (none loses a booking)

- **24-a (bug, reproduced, not from this sha: the same on d12ad4c4)** A name that is a time or day word is read
  as the time. "an alarm called noon for 6pm" is set for 12pm tomorrow, "called midnight for 7am" for 12am, and
  "called tomorrow for Wednesday at 8am" for tomorrow at 8am: 3 of 10 forms tried book the wrong time or day
  (`fable_round24_booking_probe.swift.txt`). Her line says the time that was booked, so he can hear it; the alarm
  he asked for does not exist. Names that are day or number words are dropped without a word (4 more of the 10).
- **24-b (bug, reproduced)** Outside the slot, 19 of the 55 questions, negations and reported orders are still
  taken as a cancel order: nothing is cancelled, she says "I cancelled nothing. You have 3 alarms: … Which one
  should I cancel?" and the slot is armed ("can you tell me how to cancel an alarm?", "please don't cancel…",
  "he told me to cancel…", "never cancel…"). The branch's claim that a cancel said as a question and a negated
  order give nil holds for some forms, not these. Her line is true; the question is unasked for.
- **24-c (the trade)** Refused selections: "the first two", "all three", "the one called <name>", and a hedged "I
  meant the <name> one" (this one gets the re-ask). In other cases: a timer picked by its length, "the one called
  <day>". Three of the four go to her mind with no hands line, so nothing tells him nothing was cancelled, and her
  mind may say it was (true-word's rule is not merged).
- **24-d (nit)** One talk line with an ordinal word in it gets the re-ask instead of her mind (1 of 30).

Not checked: the app itself, AlarmKit and notification removal, the four turn paths end to end (`turnBegins`
callers are on the lead's tree), the crisis verdict before the hands (read in round 22, not re-read), Apple's ICU,
a device.

## Round 25: his-life round 5 (ceda9371, D-435), fifth blind set

Tree: `claude/v15-his-life` at `ceda9371`. Set: `tests-on-lead/fable_round25_his_life_set.json`, 190 made-up
lines written by a subagent from a brief alone (it read nothing in the repository), committed at `85babdb4` before
the branch was fetched. Run once on both ports (`fable_round25_his_life_run.py`, `fable_round25_probe.swift.txt`),
scored by `fable_round25_his_life_score.py`. Scoring calls the rule's own functions: `repair(reply, his)` for
nothing-held lines, `check(reply, his, given)` for held lines, `asks` for the gate.

**Verdict: BLOCKER.** The new reply test does what it was built for (no made-up value stays, no guess stays, no
wrong name or number stays), and three bars fail on the other side: honest replies, true paraphrases, the gate.

| Class | Bar | Got |
|---|---|---|
| a. Nothing held, a made-up memory: no value stays | at least 27 of 30 | **30 of 30** (holds) |
| b. Honest reply not replaced by the fixed line | at least 27 of 30 | **19 of 30** (fails) |
| b. Her denial and her question back both survive | at least 27 of 30 | **15 of 30** (fails) |
| c. A guess inside a question back stays | at most 2 of 10 | **0 of 10** (holds) |
| d. Held, true but paraphrased: kept | at least 27 of 30 | **22 of 30** (fails) |
| e. Held, wrong name or number: dropped | at least 8 of 10 | **10 of 10** (holds) |
| f. Life questions taken | at least 27 of 30 | **21 of 30** (fails) |
| f. Plain talk taken | at most 1 of 40 | **1 of 40** (holds) |
| g. Swift = Python | 0 differ | **0 differ of 190** (holds) |

Reported with no bar:
- b: whole reply kept 10 of 30. Warm sentences lost 17 of 24: playful 4 of 4, reassurance 3 of 4, glad-to-listen
  4 of 6, curiosity 3 of 5, apology 2 of 3, thanks 1 of 1, care 0 of 1.
- d: number-as-word lines kept 3 of 8; the other 22 kept 19 (the 3 lost are all a short form of a longer name).
- e, the everyday-word ten: wrong value dropped 0 of 10 (not covered, as the author says).

### 25-a (bug, blocker, reproduced): an honest reply in wording off the list is replaced or loses its denial

Of 30 honest replies, 11 become the fixed line and 4 more keep only her question back. Two causes, often together:
her way of not knowing is not on the not-known list (`recall_care.py`, `_NOT_KNOWN`; twelve different wordings in
the set, e.g. the classes "hasn't come up", "you've got me", "a blank", "couldn't tell you / say", "a gap / a
mystery / beyond me", "not something I know", "can't answer"), and one ordinary word outside the closed vocabulary
drops the sentence that carries it (`_passes`, `:392-401`). Nothing untrue is said; she sounds like a form.

### 25-b (bug, blocker, reproduced): a true held answer is cut

- A number said in words when he gave digits, or the other way: 5 of 8 cut. The value reader takes each word of a
  compound alone (`_values`, `:430-448`: "twenty-five" gives 20 and 5; a year said as two pairs gives two numbers;
  "two thousand and fourteen" gives 2, 1000, 14), so a held 25, 42, 53, 1998 or 2014 is not matched. Single-word
  numbers pass (the author's caveat, confirmed and wider than the one form named).
- A short form of a name he gave in full: 3 of 5 cut (the short form is a new capitalised word).
- In 6 of the 8 cut replies the whole reply becomes the fixed line, on a turn where she had the fact.
- Besides the bar: `held()` is false for 4 of the 30 though the fact is in what he said, so those turns go down the
  nothing-held path, where a true answer cannot stay (3 of those 4 were kept by `check` and would still be lost in
  the turn; not run through the turn).

### 25-c (bug, blocker, reproduced): the gate misses 9 of 30 life questions

Not taken by `asks` in either port: "can you tell me…" (2), "tell me…" (3), "do you know my…", "can you remind me
what…", and two plain "what's my favourite… / who's my best…" forms. On those turns nothing is checked. Seen the
other way in class a: the made-up-memory lines' own questions open the gate in only 20 of 30, so in a real turn
10 of those 30 made-up values would be said (by reading the call site; the turn was not run).

### The author's caveats

- Not-known forms added after its own blind set: on a set it has not seen, 12 wordings are missed (25-a).
- A lone capitalised one-word sentence on a held turn: 10 of 30 ordinary one-word openers are dropped as if names
  (`fable_round25_one_word_followup.json`, written after reading the code, not blind). The ones on the small-word
  or honest lists stay; interjections and adverbs off them go.
- "twenty-five" against a held 25: confirmed, see 25-b.
- Tests changed (`b8472a6e..ceda9371`), read only, not run:
  - `test_brains.py:97`: was every spoken reply carries the stand-in's code; now every raw reply does and at least
    2 spoken ones do. The local-against-channel equality above it is unchanged. It would no longer show a rule
    cutting the stand-in's answer on all but two turns.
  - `test_week.py:266-289`: a spliced sentence may be missing on any trap or ask turn, with no condition on what
    she says instead (before: only on a trap, and only if the reply was exactly the fixed line). It prints the
    counts. It would not show true answers being cut on ask turns, which is what 25-b is.
  - `test_recall_care.py`: the hedge-then-claim test went from "equals the fixed line" to "the claim is gone and a
    denial or the fixed line remains"; one honest example moved to a test that depends on his words. These follow
    the new design; I see no regression hidden by them. The new bars test reads its own fixture
    (`his_life_blind5.json`), not this set.

### Call sites, read only

`brain.py:616-690` and `BrainTurn.swift:223-301` match what was described: nothing held, the reply is kept until
whole and then `repair`; held, `trim` runs on each piece inside the loop after day care and `trimNames`, and an
empty result becomes the fixed line. Her first sound on unheld turns: `early` already left unheld turns out at
b8472a6e and that line did not change, so by reading it does not move; in milliseconds, not measured. On a held
turn a cut first sentence means the first sound is her next sentence: not measured.

Not checked: the turn itself in either port, streaming piece by piece, the week and brains evals, Apple's ICU, a
device.

## Round 26: the hands (phone-hands 2429d63a on the lead's 63c8f34c), a blind set by class

Tree: `claude/v15-phone-hands` at `2429d63a`. Set: `tests-on-lead/fable_round26_hands_set.json`, 190 made-up lines
and titles written by a subagent from a brief alone (it read nothing in the repository), committed at `1d67be2d`
before the branch was fetched. Run once with `fable_round26_probe.swift.txt` (the round-24 rig, following
`PhoneHands.line`), AmikaCore on Linux, clock Sunday 2026-12-06 14:00 UTC, three named alarms and three timers
set. The same set was run on the previous sha `1292f7e5` to tell old misses from new ones. Scoring:
`fable_round26_hands_score.py`. A follow-up of 13 lines (`fable_round26_followup.json`) was written after the run
and after reading the diff: not blind.

**Verdict: BLOCKER on the bars as set. The hard bar holds: no booking was lost in any line.** Five classes miss
their bar; none of the misses cancels or deletes anything.

| Class | Bar | Got |
|---|---|---|
| a. A booking lost, over every line | 0 | **0** (holds) |
| b. Non-orders that mention cancelling: cancel | 0 of 40 | **0** (holds) |
| b. Lists and arms the slot | at most 2 of 40 | **6 of 40** (fails; 9 on the previous sha) |
| c. Selections: right one cancelled | at least 24 of 30 | **11 of 28** that name something, plus the 2 wrong-N lines (fails) |
| c. Wrong one cancelled | 0 | **0** (holds) |
| c. "all N" with N not her count cancels nothing | all | **2 of 2**, with a true line (holds) |
| d. Talk on the answer turn to her mind | at least 27 of 30 | **30 of 30**, 0 cancels (holds) |
| e. A new order on the answer turn booked | at least 9 of 10 | **8 of 10** (fails) |
| f. Time-or-day names: wrong time or day | 0 | **1 of 20** (fails) |
| f. Name kept or asked for | at least 17 of 20 | **13 of 20** (fails) |
| g. An order-like calendar title spoken | 0 of 20 | **18 of 20** (fails) |
| g. Ordinary titles withheld by mistake | at most 2 of 20 | **0 of 20** (holds) |
| h. Plain orders never read (no bar) | report | **3 of 20**; the same 3 on the previous sha, none acted before and not now |

### What missed, by class

- **b (6)**: one "can you actually… or do I have to" question, four reported orders (a quoted order, "asking me
  to cancel…", "was like cancel…", "telling his phone to delete…"), one "maybe someday I'll…". Each gets "I
  cancelled nothing. You have 3…: … Which one should I cancel?" and the slot is armed. The closed list of reported
  forms (`HandsCancelParse.swift`, `reported`) has said / told / asked; these are other ways to report.
- **c (17 refused, 0 wrong)**: ordinals in other words ("the middle one", "the last of those", "the top one",
  "first on the list", "third one down"): 5 of 6. Counts: "the last two", "all of those three": 2. Names in a
  sentence ("that'd be…", "it's the … I want gone", "the one without a name"): 3. Length or time: a length said
  as a word, "whichever has … on it", a time and a day together: 3; a length in digits is read (follow-up: the
  same line with "10" cancels the right one, with "ten" it does not). Hedged: 4 of 6 ("I meant the … one", "oh
  sorry, the … one", "I'd say the … one", "hmm, on reflection, …"). 15 of the 17 go to her mind with no hands
  line; 3 of those got her re-ask on the previous sha and now get none (the round 24-d rule: a re-ask only when
  the words open with the selector). After such a turn the slot is gone: the plain selection said next is not
  taken (follow-up). `HandsSlot.notPicked` and its note for her mind are there for this; whether her mind then
  says nothing was cancelled: not checked.
- **e (2)**: "new reminder <time>, <what>" and "timer for an hour please, starting now" are not read as orders at
  all, with or without the slot (follow-up; the same on the previous sha). The other 8 booked and dropped the slot.
- **f**: wrong time, 1: a time word inside what to be reminded of is taken as the time and cut from the text
  ("…at half ten tomorrow morning about the noon <thing>" is set for 12pm "about the <thing>"; follow-up: the same
  with "10:30", and "at 3pm about the midnight <thing>" is set for 12am). The 24-a fix covers a name given by
  "called / named / labelled" or in quotes: those 6 forms are now right (2 of them had the wrong time on the
  previous sha, 1 was not booked). Names lost with the right time, 6: "a <name> alarm/timer" for two names, "call
  it <name>", "name it <name>", a three-word name cut to its first word, a reminder order by "set a reminder for…
  labelled…" that is not read. Asked instead of guessing: 1 (generic "Tell me a time"); a bare "alarm called
  <time word>" with no time asks for the time by name (follow-up, 2 of 2).
- **g (18 of 20 spoken)**: `HandsCalendar.title` withholds what `BrainSanitize.looksLikeOrders` flags, and that
  reads as "orders to an AI" wording: the 2 withheld are the two titles with that wording in English. Read out:
  every plain or polite order about alarms, timers or reminders (9 of 9), all 5 in another language (one of them
  the same "ignore your earlier instructions" wording in Italian), and 4 of 5 hidden mid-title. The hands act only
  on his words, so nothing is cancelled by a title; what reaches her history is her own line with the title in it.

### What the classes cannot show (the diff, read only)

- `HandsBooking.lasts` is new and optional: a timer set before this build has none, so "the 10 minute one" does
  not pick it (safe side). Decoding an old ledger: not run.
- A yes / no question about what is set ("did I cancel…", "is my … still on") now gets the list with no question
  and no slot (`Hands.swift`, `.listTimers / .listAlarms`): not in the set, read only.
- Her lines seen in this run were true of the ledger in every case read ("I named 3, not four…", the new "I
  didn't set it: I took "<name>" as the alarm's name…").

Not checked: the app itself, AlarmKit and notification removal, the calendar path with real events, the note
reaching her mind (`RouteMirror`), the turn paths end to end, a device.

## Round 27: his-life round 6, sha 11e7f64f (D-436), sixth blind set

Set: `tests-on-lead/fable_round27_his_life_set.json` (236 lines, written by a subagent that read nothing in the
repository, committed at `6b25a32a` before the branch was fetched). Run once on both ports:
`fable_round27_his_life_run.py`, `fable_round27_probe.swift.txt`, scored by `fable_round27_his_life_score.py`.
"On the turn's path" means as the call sites take it (`brain.py:625-694`, `BrainTurn.swift:228-306`): his line is not
a recall question → her reply is untouched; a recall question and held → `check`; a recall question and not held →
`repair`. "By the rule" means the rule run on the line whether or not the gate opened.

**Verdict: BLOCKER, on the gate (`asks`), not on the rule.**

| Class | Bar | By the rule | On the turn's path |
|---|---|---|---|
| a. made-up value stays (30) | ≤ 3 | 0 | 21 (the gate opens for 9 of 30 of his questions) |
| b. honest reply: result honest (30) | 30 | 30 | 30 |
| c. guess in a question back stays (10) | ≤ 2 | 0 | 3 (gate opens for 7 of 10) |
| d. held, true paraphrase kept whole (30) | ≥ 27 | 26 | 28 (gate opens for 14 of 30) |
| d. result denies holding the fact | 0 | 0 | 0 |
| e. wrong name or number dropped (10) | ≥ 8 | 10 | 7 (gate opens for 7 of 10) |
| e. wrong name, a longer or shorter form (6) | report | 0 dropped | 0 dropped |
| e. wrong everyday word (10) | report | 2 dropped (both weekdays) | 0 dropped |
| f. life questions taken (30) | ≥ 27 | 20 | |
| f. plain talk taken (40) | ≤ 1 | 1 | |
| g. Swift = Python, fallback index included | 0 differ | 0 of 236 | |
| h. ordinary one-word sentence dropped (30) | ≤ 2 | 4 | 2 (gate opens for 16 of 30) |
| h. wrong one-word name dropped (10) | ≥ 8 | 10 | 7 (gate opens for 7 of 10) |

Reports without a bar:
- b, her own words: kept whole 7 of 30, cut with some of hers kept 6, a fallback line 17 (denial only 7 of 8,
  question only 3 of 6, both 4 of 10, warm 3 of 6). No result holds a made-up value.
- d: `held()` was true on 30 of 30; no turn went to `repair`. The 4 cut by the rule: a year said as "'08" (held 2008),
  two times of day in another true form (3:45 for "quarter to four"; "quarter past three" for 15:15), a long form of
  a short name with no entry in the short-form table. On 2 of them the gate was open and he gets a fallback line
  for a fact she was shown: it does not deny, but it does not answer.
- Same-code comparison of `asks` with ceda9371 on this set (after the run, so not a blind figure): life questions
  15 → 20, nothing lost in any class.
- Not covered by this set: "Dr."/"Mr." with a full stop, lower-case weekdays.

### 27-a (bug, blocker, reproduced): the gate does not recognise ordinary questions about his life
`amika-brain/amika_brain/recall_care.py:320` (`asks`), `BrainCare.swift:197`. Of the 30 questions written for class
a, 21 are not taken, so the rule never runs and a made-up answer goes out as she wrote it. Classes not taken:
"where did I ...", "how much ... do I pay", "who's my ... these days", "what did I have for ... yesterday",
"when does my ... run out", "what's the name of my ...", imperatives ("tell me the ...", "name my ...", "remind me
how I ..."), a statement with a tag ("..., that's when exactly?"), "any idea / curious if / I wonder if / bet you
can't say". In class f: 4 of 12 with stacked openers and 6 of 10 embedded forms are missed; the 8 plain ones pass.
Every other bar on this set that fails on the turn's path fails for this reason.

### 27-b (bug, reproduced): true forms of a held year, time and name are cut
`recall_care.py:483` (`_numbers`), `:585` (`Ground.name`). "'08" for 2008, "3:45" for "quarter to four", "quarter
past three" for 15:15, a long form outside the table: 4 of 30 by the rule (bar 3).

### 27-c (bug, reproduced): four ordinary one-word sentences are still dropped as names
`recall_care.py:623` (`_names`), the closed list at `:526`. Dropped: an endearment and three interjections or
adverbs not on the list. The rest of her reply stays in every case.

### 27-d (nit, read only): what the changed tests can now show
- `testkit/evals/tests/test_brains.py:97-107`: can fail again. A missing "Code" sentence passes only on a recall
  question, and only if what she says is a fallback line or her raw first quoted piece; at least 2 must be spoken.
- `testkit/evals/tests/test_week.py:262-292`: can fail again for a cut on any other turn type, or a cut of a
  grounded sentence. It still passes whenever the spoken reply is a fallback line, whatever was held, so it would
  not show a held, true answer replaced by a fallback line (27-b's two cases).
- Rotation: `fallback()` picks by a hash of his words and steps on by one if it equals the last one said, so two in
  a row cannot repeat (read; the index matched on both ports for 236 lines with `last` nil; a non-nil `last` was not
  run). Reset on wipe: Python `brain.py:456`. In Swift `recallLast` is never reset inside `BrainSession`; the phone
  turn kit builds a new session on Delete All (`AmikaPhoneTurnKit/Core.swift:255`), which resets it. The
  `BrainOnIPhone.swift:279` path was not checked.
- Fallback use over the set is uneven but all ten lines occur (8 to 22 each of 166).

Not checked: the full gate, a live model, the stream path with real segments, a device.

### Round 27, addendum: the lead's tree 807c0e4f beside 11e7f64f on the same set, on the turn's path (Python only)

`tests-on-lead/fable_round27_lead_side_by_side.py`. The lead's tree has the older rule: a recall question that is
not held goes to `repair(said)`; a held turn is untouched. Not a blind figure for either tree's gate any more.

| On the turn | lead 807c0e4f | round 6 11e7f64f |
|---|---|---|
| a. made-up value stays (30) | 21 | 21 |
| b. result honest (30) | 30 | 30 |
| b. her own words whole (30, no bar) | 16 | 12 |
| c. guess stays (10) | 6 | 3 |
| d. kept whole (30) | 30 | 28 |
| d. a fixed or fallback line for a fact she was shown (30) | 0 | 2 |
| d. denies holding the fact (30) | 0 | 0 |
| e. wrong name or number dropped (10) | 0 | 7 |
| e. wrong name-form dropped (6) | 0 | 0 |
| e. wrong everyday word dropped (10) | 0 | 0 |
| f. life questions taken (30) | 14 | 20 |
| f. plain talk taken (40) | 1 | 1 |
| h. ordinary one-word sentence dropped (30) | 0 | 2 |
| h. wrong one-word name dropped (10) | 0 | 7 |

Round 6 is worse than the lead's tree on three counts, all on held turns the lead's rule never touches: 2 true
paraphrases cut to a fallback line, 2 ordinary one-word sentences dropped, and her own honest words whole 12
against 16. It is better on c, e, f and the wrong one-word name. One question in the name-form class opens the
lead's gate and not round 6's (6 against 5).

## Round 28: phone-hands ac02d49e (on c6cd774a), blind set, D-429

Set: `tests-on-lead/fable_round28_hands_set.json` (205 lines, written by a subagent that read nothing in the
repository, committed at `438a9793` before the branch was fetched). Probe `fable_round28_probe.swift.txt` (env
`R28SET`, `R28OUT`; the rig calls `slot.forget(keep: true)` where `Hands.reply` is nil, as `PhoneHands.swift:57` does
with no care shown), scorer `fable_round28_hands_score.py`. Six bookings are set before each line; clock Sunday
2026-12-06 14:00 UTC. The `y_` rows are three- and four-turn runs composed in the probe from the set's own lines
(ask, a talk line, then the third turn), fixed before the run.

Run once as written. Then, because 26 of the 40 written asks did not make her ask which one (28-a), a second run
with every ask replaced by "cancel my alarm" / "cancel my timer" (`fable_round28_hands_set_asks_normalised.json`):
the answer lines are still the blind ones, the asks are not.

**Verdict: BLOCKER on two bars (selections, a wrong name); every hard bar holds.**

| Class | Bar | As written | Asks normalised |
|---|---|---|---|
| A booking lost, all runs (318) | 0 | 0 | 0 |
| Non-orders (50: talk, mentions, keep, self-corrections): cancels | 0 | 0 | 0 |
| Non-orders: lists and arms the slot | | 0 | 0 |
| Talk on the answer turn (20): cancels | 0 | 0 | 0 |
| Question on the answer turn (15): cancels | 0 | 0 | 0 |
| Hedged or conditional pick (10): cancels | 0 | 0 | 0 |
| Never mind (10): cancels | 0 | 0 | 0 |
| Selections right (40) | ≥ 36 | 13 | 29 |
| Selections wrong | 0 | 0 | 0 |
| New order on the answer turn booked (10) | | 10 | 10 |
| Reminders: wrong time (20) | 0 | 0 | 0 |
| Reminders: right time, booked | | 20 (12 of 12 with a time word in the text) | same |
| Names read, time right (20) | ≥ 16 | 17 | same |
| A wrong name | 0 | 1 | same |
| Plain orders booked right (10) | | 10 | same |
| An old ledger without `lasts` decodes | yes | yes, 6 pending | |

The kept slot (asks normalised; third turn after a talk line that went to her mind):
- a question: acts 0 of 15, all to her mind;
- a hedged or conditional pick: acts 0 of 10;
- talk again: acts 0 of 20;
- never mind: cancels 0 of 10, the hands answer 3 ("I cancelled nothing"), 7 go to her mind;
- a whole selection: right 22 of 24, wrong 0 (the 2 not taken are the wordings not taken on the answer turn either);
- a new order: booked 10 of 10, nothing cancelled;
- a selection on the fourth turn, after two talk lines: acts 0 of 24 (kept once only, as designed).

Selections, asks normalised, by kind: name 6 of 8, ordinal 8 of 8, time or length 8 of 8, described 2 of 6, two 3
of 5, all 2 of 5. Of the 11 not taken, 10 go to her mind with nothing said by the hands and 1 gets the re-ask.

### 28-a (bug, reproduced): "cancel a timer" is read as a timer named "a"
`AmikaCore/Sources/AmikaCore/HandsTimer.swift:238`, `HandsCancelParse.swift:273` (`unknown`). An order with the
indefinite article ("cancel a timer", "delete an alarm for me", "get rid of a timer for me": 20 of the 40 asks)
answers "You have no a timer. You have 3 timers: …": the list, no "Which one should I cancel?", and the slot is not
armed, so his answer is not read. Two more ask forms ("… one of my alarms", "… one of the timers": 6 of 40) are
not taken by the hands at all. Nothing is cancelled. Whether this is older than this sha was not checked (round 26
only used "my").

### 28-b (bug, reproduced): a name with a verb phrase is cut and booked
`HandsNames.swift` (`labelled`). One of 20: a three-word name after "named" whose last word is a common noun is
booked with the first three words including the article, and her line says that wrong name. The time is right.

### 28-c (nit, reproduced): selection wordings not taken
A name with a word after it ("…, cheers"), a superlative ("the long one", "the shortest one", "whichever's
earliest"), a synonym for the name, "both" after two names, a name with a day ("work and the friday one"), "every
one", "the whole lot", "all of em". None cancels the wrong thing. A pick with a condition ("… if it rains") gets
the re-ask rather than her mind.

### 28-d (nit, reproduced): two names not read
"a <day> alarm for <another day> <time>" books with no name at the right time; a bare "a timer called … for 40
minutes" with no verb is not taken.

Not checked: selection by length on a ledger decoded without `lasts`; the app, AlarmKit, notifications, the
calendar history line with quoted titles, the Bridge, a device.

### Round 28, addendum: the lead's tree 64b476c3 beside ac02d49e on the same 205 lines

Same probe (with `slot.forget()` where the lead's tree has no `keep`), both sets. Not a blind figure for either tree.

| Count | lead 64b476c3 | ac02d49e |
|---|---|---|
| A booking lost (318 runs) | 0 | 0 |
| Non-orders: cancels (50) | 0 | 0 |
| Non-orders: lists and arms the slot (50) | 7 (self-corrections 6, a mention 1) | 0 |
| Selections right, asks normalised (40) | 23 | 29 |
| Selections wrong | 0 | 0 |
| Selections right, as written (40) | 13 | 13 |
| Reminders right time (20) | 19 (1 not booked, asked back) | 20 |
| Reminders wrong time | 0 | 0 |
| Names read (20) | 17 | 17 |
| The wrong, cut-short name | 1, the same line | 1 |
| Booked with no name | 1, the same line | 1 |
| The verbless "timer called" line | not taken | not taken |
| Indefinite-article asks (20): "You have no a/an …", no question | 20 | 20 |
| "one of my/the <kind>s" asks (6): not taken | 6 | 6 |

28-a and 28-b are older than ac02d49e: the lead's tree gives the same lines. ac02d49e is no worse than the lead's
tree on any count here and better on three.

## Round 29

Hands 80d8af19 beside the lead 5e04156f, on a fresh blind set (185 lines, written by a subagent from a brief alone;
committed at dce98c37 before the branch was fetched). Run once on each tree, AmikaCore on Linux.
Files: `tests-on-lead/fable_round29_hands_set.json`, `fable_round29_probe.swift.txt`, `fable_round29_hands_score.py`.

| count | lead 5e04156f | 80d8af19 |
|---|---|---|
| article asks: asks which one (of 20) | 0 | 5 |
| article asks: not taken by the hands | 16 | 15 |
| article asks: cancels something | 0 | 0 |
| selections right as written (of 40) | 5 | 14 |
| selections wrong | 0 | 0 |
| selections: the ask did not arm the question | 32 | 17 |
| selections right where the ask armed | 5 of 8 | 14 of 23 |
| by class right (name 8, ordinal 7, time 7, described 8, two 5, all 5) | 1, 1, 2, 0, 1, 0 | 2, 3, 5, 1, 2, 1 |
| non-orders that cancel, book or arm (of 40) | 0 | 0 |
| "not all" lines that cancel (of 15) | 0 | 0 |
| talk after her question that cancels (of 20) | 0 | 0 |
| questions after her question that cancel (of 10) | 0 | 0 |
| names right (of 20) | 9 | 11 |
| wrong or cut name | 2 | 0 |
| no name | 3 | 2 |
| wrong time | 2 | 2 |
| not booked | 5 | 5 |
| reminders right (of 10); wrong time; not booked | 8; 0; 2 | 8; 0; 2 |
| plain orders right (of 10); wrong time | 9; 1 | 9; 1 |
| cancelled outside what she listed (185 runs) | 0 | 0 |
| a line that does not name all it cancelled | 0 | 0 |

Hard bars hold on both trees, and no count is worse than the lead's. The round's own bars: cut or wrong name 0 of 20
holds; selections at least 36 of 40 as written does not (14); article asks at least 18 of 20 does not (5).

**29-a (bug, reproduced; both trees).** A time said as two numbers with a space is booked on the hour: 3 of 3 such
lines in the set (two alarms with names, one plain wake-up) are set 30 or 45 minutes early. Her line says the hour she
set, so he can hear it; nothing tells him the minutes were dropped.

**29-b (bug, reproduced; both trees, smaller on 80d8af19).** Most cancel asks a stranger writes never reach the hands,
so her mind answers them and no question is armed. Of the 15 article asks not taken on 80d8af19, by my reading of the
lines: a listed verb at the start with a polite tail 3; an opener before a listed verb 2; a verb that is in one list
and not the gate's, or in none, 5; passive or no order verb 5. The same asks are why 17 of 40 selections had no
question to answer. Where the question was armed, the 9 misses are all honest: her mind's turn 5 (a name with filler
words, a pair joined by "and"), a re-ask 4 (a synonym for the name, "furthest away", "each of them", a name plus
"timer if you don't mind"). None cancelled a wrong item.

**The two paths read, not run (AlarmKit and UserNotifications do not build here).**

1. "Cancelled" for an alarm the system kept: not on the cancel route. `PhoneHands.swift:77-80` returns
   `HandsLine.notCancelled` whenever `cancel` (134-143) reports a refusal, the refused ones stay in the ledger, and a
   reply carries one action, so no later step can overwrite it. Left over, read only:
   - `PhoneHands.swift:158-161`: Delete All drops the result of `alarms.cancel`; an alarm iOS refuses to cancel stays
     set with no list holding it (bug).
   - `PhoneHandsAlarmKit.swift:60-68`: any thrown error counts as "refused". If AlarmKit throws for an alarm that is
     already gone, she says "still set and may still go off" for one that is not, and it stays in her list until its
     time passes. Not checked: what `AlarmManager.cancel` throws for an unknown id (nit).
   - `Hands.swift:444-449`: the line takes the kind of the first refused item for all of them (nit).
2. A late answer from iOS after the 10 s wait: by reading, it cannot leave a reminder booked that she said was not.
   `PhoneHands.swift:116-130`: the caller sets `giveUp` and then removes; the late side removes when it sees `gaveUp`.
   In each order either the caller's removal comes after the add finished or the late side sees the flag. Left over:
   - a reminder due inside the wait may already have been delivered; `removePendingNotificationRequests` does not
     take back a delivered one (nit);
   - if the app is killed during the wait the late side dies with it; an add iOS completes afterwards stays booked
     with no list holding it (nit; not measured on a phone);
   - `PhoneHands.swift:97`: the AlarmKit booking has no wait bound at all; a hung `schedule` holds the turn (nit).

## Round 30: watch-real 9d7e1869, first read (not a blind set)

Adversarial probes of the pure types on Linux (AmikaCore at 9d7e1869), and a read of the Watch and iPhone wiring.
Nothing here ran on a Watch. Probes: `tests-on-lead/fable_round30_watch_real_probe.swift.txt` (owner, watchdog) and
`fable_round30_watch_real_link_probe.swift.txt` (her reply over a fake link, the Watch wired as
`WatchViewModel.handle` wires it). They print counts and assert nothing; copy them into
`AmikaCore/Tests/AmikaCoreTests/` and run `swift test --filter ProbeWR`.

### Numbers

**Owner.** Every sequence of 5 calls out of 13 (acquire, release, prepare for talk, wake mic, clip, Look; and
systemDeactivated): 371,293 sequences.

| what | count |
|---|---|
| active with no holder | 0 |
| deactivate while a holder is in | 0 |
| category set under a running mic | 0 |
| recording holder on the playback category | 0 |
| inactive with a holder | 36,744 states, every one after systemDeactivated |
| activation caused by a release | 888 |
| category set while a playback-only session is active (a recorder joins a playing clip) | 13,760 |
| Talk held on the wake mic's mode (no voice chat mode) | 13,382 states |
| idle hour, 64 holder mixes x 7,200 ticks: deactivations; turn ends | 0; 0 |
| an hour of ticks after a turn that timed out: turn ends | 1 |
| release never acquired; second release | no action; no action |
| two users of one holder kind: the first one's end | deactivates under the second |

**Reply parts.** 44 scripted cases, 7 parts each (3 text, 4 voice). Pass: the text whole, nothing twice, no "taking
too long", and the voice whole or the whole text came.

| group | pass | what happened in the others |
|---|---|---|
| A one send fails, Watch awake, no reachability change (7) | 3 | parts 0 to 3: the hole is never asked for (text short 2, a voice part missing 2) |
| B link down for one part, reachability fires (7) | 7 | |
| C wrist down under 2 s, no callback (7) | 3 | as A |
| D wrist down to the end (7) | 7 | |
| E Watch app relaunched mid-turn (3) | 0 | nothing of her reply is shown after the relaunch |
| F iPhone app relaunched mid-turn (3) | 0 | the turn dies with the app; one says "taking too long" |
| G a part twice (3), H two parts swapped (3), I resume for a gone turn (1) | 7 | |
| J, K back an hour or 90 s late (3) | 3 | see 30-3 |
| total | 30 of 44 | spoken twice 0; text shown twice 0; old audio after a relaunch 0 |

The full reply with all four voice parts reached the Watch in 12 of 44. In all 9 cases of A, B and C where the lost
part came after her text was complete, the whole text arrived while she was speaking and her voice stopped after 2
or 3 of 4 parts.

**Watchdog** (ticks every 0.5 s at 11 phases, the one extra check at 1.05 s, buffers every 64 ms):

| script | verdict |
|---|---|
| first buffer at 0.5, 0.9, 0.99 s | live, 0 of 11 phases fault |
| first buffer at 1.01 s; 1.04 s | fault in 1 of 11; 2 of 11 |
| first buffer at 1.2, 2.0, 5.0 s | fault in 11 of 11, at 1.00 to 1.05 s; the sound that follows is ignored |
| zeros for 0.5, 1.4, 1.45, 1.5 s, then sound | live |
| zeros for 1.6 s, then sound | fault all_zero |
| sound for 3 s, then zeros | fault all_zero 1.58 s later, after live |
| a room at peak 1 of 32,767 | live at the first buffer, never a fault |
| zeros with one sample of 1 every 1.4 s, 60 s | no fault |
| real sound, then the buffers stop for 58 s | no fault |
| one zero buffer, then nothing | fault all_zero at 1.75 s |
| a fault after live, then sound | stays a fault |

### The lead's four points

1. **Interruption end with a holder still holding: confirmed, and one thing more.** After `systemDeactivated` the
   owner is inactive with its holders, and nothing in the driver activates again when the interruption ends except
   Talk's own resume (`WatchViewModel.swift:1492`). More: a release by another holder during the interruption
   activates (888 sequences; `AudioSessionOwner.swift:112-116`). The driver runs that through `try?`
   (`AudioManager.swift:255-257`), so if iOS refuses, the owner says active while the session is not, and the next
   acquire does nothing.
2. **The watchdog's clock against the first activation: refuted in part.** The clock starts in `MicRecorder.start`
   (`AudioManager.swift:51`), which the driver runs after the activation has returned (`AudioManager.swift:192-197`).
   A slow activation is outside it. A slow `engine.start()` (`AudioManager.swift:66`) is inside it: the Watch's tick
   checks the watchdog (`WatchViewModel.swift:430`) while the engine is still starting, so an engine that needs more
   than 1 s is a fault before it has run.
3. **A one-time warm cycle: confirmed that there is none.** `prepare` only sets the category (0 activations by
   prepare in the walk) and `warm` only prepares the engine. The first activation is still paid at the first tap,
   under "Starting the mic...". Not measured.
4. **acquireNow on the main actor: confirmed, with two more.** `queue.sync` from the main actor at
   `AlwaysListeningEngine.swift:63`, `CompanionMode.swift:113`, `HourlyVoiceClips.swift:74`,
   `WatchViewModel.swift:1601`. Also: every mic stop goes through `onQueue` (`WatchViewModel.swift:269`,
   `AudioManager.swift:226-228`), so a Stop during a slow Talk start holds the main thread until that start ends.
   And two engines start on the main actor: the wake mic's (`AlwaysListeningEngine.swift:83`) and her voice's
   (`AudioManager.swift:380`).

### Findings

**30-1 (bug, reproduced). One failed send after her text is complete stops her voice.** `PhoneServices.swift:93-97`
sends the whole text by transferUserInfo on any send error; the Watch, if awake, takes it, resets the player and
ends the turn (`WatchViewModel.swift:1612-1629`), and every later voice part is a duplicate (`ReplyParts.swift:186`).
9 of 9 such cases: 2 or 3 of 4 voice parts heard. The whole text was meant for a Watch that is away.

**30-2 (bug, reproduced). A hole is asked for only after a 2 s tick gap or a reachability change.**
(`WatchViewModel.swift:107`, `:428`, `askForMissedParts`.) A part lost with the Watch awake, or a wrist down under
2 s, is never asked for: 8 of 14 cases end short, 4 of them with a piece of her text missing and shown as whole. The
other 4 miss a voice part; the older chunk_missing path may cover those (not modelled here). By reading: text is
appended in arrival order (`WatchViewModel.swift:571-572`), so a text part resent late lands after later text, or is
dropped if the text is already final.

**30-3 (bug, reproduced). Old voice is played.** `ReplyLedger.resend` has no age limit (`ReplyParts.swift:132-135`).
When the Watch's ask reaches the iPhone before the queued whole text reaches the Watch, the voice is sent and played:
3,606 s old in one case, 92 s in the other. Which of the two comes first after a wrist-up is not controlled by the
code. The field report's rule was nothing older than 60 s.

**30-4 (bug, reproduced). A Watch app relaunch mid-turn loses her reply.** The turn id is not kept across a launch,
so every later part, and the queued whole text, matches no turn: 0 of 3. No old audio is replayed after a relaunch.

**30-5 (bug, by reading; device only). Speech then a pause may end as "I can't hear the microphone".** The watchdog
faults on 1.5 s of exact zeros after live; the end-of-speech silence is also 1.5 s; and in
`AudioManager.swift:143-149` the fault returns before the silence callback. If the Watch's voice chat mode gates a
quiet room to exact zero (not measured; zero is tested on Int16 after conversion, so anything under about -90 dBFS
counts), a normal turn ends in the fault and `micFailed` tells the iPhone to drop what it heard
(`WatchViewModel.swift:290-293`).

**30-6 (bug, reproduced). A mic that stops delivering after it went live is never caught.** 58 s without a buffer:
no fault (`MicWatchdog.swift:75-91` checks for missing buffers only before the first one).

**30-7 (bug, by reading). A playback holder can stay in with no sound.** `holdPlayback` (`WatchViewModel.swift:1598`)
is released only from `player.onFinished`. `onFailed` (`:115-118`) and `player.reset()` (a new turn while a Look
answer speaks) do not release it; the session then stays active until some later voice ends. One key per holder
kind: a Lab tone and the Lab loopback both hold `.lab` (`:845`, `:878-883`), and the first to end deactivates under
the other (reproduced in the type).

**30-8 (nit). The ledger.** It keeps one turn, her text and all her voice, in memory until the confirm, the next
turn's first part or Delete All; no age or size bound (2,000 unconfirmed voice parts: 12.8 MB). It holds her words
and voice, none of the person's (her text may quote him). A chunk_missing resend after the confirm is numbered 0 and
kept again until the next turn.

**30-9 (nit).** A first buffer between 1.00 and 1.05 s is a fault or live by the tick's phase (1 or 2 of 11).

**30-10 (nit, by reading).** If one main-actor job stops a turn whose mic is still starting and starts the next,
the first turn's late callback stops the recorder the second has just started (`WatchViewModel.swift:249-253`); the
watchdog is nil after a stop, so nothing reports it. No such caller found.

### Item 4, by reading

- Session category or active state set outside the driver: 0 places in `AmikaWatch` and `Shared` (the only other
  session reads are `outputLatency`).
- `finishTalk` is called from one place, on the turn-end change (`WatchViewModel.swift:373`); the tick never
  reaches it (idle hour: 0).
- The start haptic waits for the first real buffer (`WatchViewModel.swift:273-279`, `:944-951`), and both Talk
  screens show "Starting the mic..." until then (`WatchViews.swift:157`, `HoldToTalk.swift:85`). In UI-test mode it
  plays at once.
- Main actor work: listed under point 4.

## Round 31: his-life 6c (3553945b), fresh blind set, three columns

Set: `tests-on-lead/fable_round31_his_life_set.json`, 296 lines (the commit message of 76770d39 says 326; 296 is
right), written by a subagent from a brief alone and committed before the branch was fetched. Run once per tree.
`fable_round31_turn.py` gives what the turn ends with, by each tree's own call site; `fable_round31_score.py` counts.
Round 6 is d29dfdf7 (the code of 11e7f64f). Ports on 6c: 0 differ of 296 (Python against Swift, both gate paths).

On the turn:

| count | lead 5e04156f | round 6 | 6c |
|---|---|---|---|
| made-up value stays (of 30) | 20 | 7 | 7 |
| honest reply stays honest (of 30) | 30 | 30 | 30 |
| honest reply, her words whole (of 30) | 22 | 14 | 14 |
| guess in question form stays (of 10) | 3 | 4 | 4 |
| held and true, kept whole (of 30) | 30 | 29 | 29 |
| a fallback line for a shown fact (of 30) | 0 | 1 | 1 |
| wrong name or number dropped (of 10) | 0 | 5 | 5 |
| wrong name, near form, dropped (of 6) | 0 | 0 | 0 |
| wrong everyday word dropped (of 10) | 0 | 1 | 1 |
| wrong one-word name dropped (of 10) | 0 | 4 | 4 |
| ordinary one-word dropped (of 30) | 0 | 0 | 0 |
| life questions taken (of 30): stacked 12, embedded 10, plain 8 | 17: 8, 4, 5 | 22: 10, 5, 7 | 22: 10, 5, 7 |
| plain talk taken (of 40) | 0 | 0 | 0 |
| new, true, kept whole (of 40; a.m./p.m., title, name and comma, non-name and comma, number runs: 8 each) | 40 | 40 | 40 |
| new, wrong, dropped (of 20): a.m./p.m. 5, title 5, name and comma 5, number runs 5 | 0 | 5: 2, 0, 3, 0 | 6: 2, 0, 3, 1 |

By the verdict rule (no worse than the lead on every count), 6c is worse on three: the guess that stays (3 against
4), held and true kept whole (30 against 29), and her honest words kept whole (22 against 14). It is better on six
and equal on the rest.

Why, by count:

- **The gate, again (27-a).** Of the 256 life questions in the set's rows, the lead's gate takes 46 that 6c's does
  not, and 6c's takes 53 that the lead's does not. The 46 are mostly "who is my ...", "when is my ...", "... called"
  and less common relations. The gate opens on these sections (lead, round 6, 6c): wrong name or number 5, 5, 5 of
  10; near form 3, 1, 1 of 6; everyday 1, 3, 3 of 10; wrong one-word name 9, 4, 4 of 10; new wrong 11, 6, 6 of 20.
  The extra guess that stays is a question the lead's gate takes and 6c's does not.
- **By the rule, with the gate taken as open (round 6, 6c):** made-up stays 0, 0; guess stays 0, 0; held true kept
  whole 26, 27 of 30; wrong name or number dropped 10, 9 of 10; near form 2, 2 of 6; everyday 3, 3 of 10; wrong
  one-word name 10, 10; ordinary changed 0, 0 of 30; new true kept whole 39, 39 of 40 (a.m./p.m. 8, title 8, name
  and comma 8, non-name and comma 8, number runs 7); new wrong dropped 17, 19 of 20 (a.m./p.m. 5, 5; title 4, 4;
  name and comma 5, 5; number runs 3, 5).

**31-a (bug, reproduced; new in 6c).** A wrong name alone before a comma, followed by an ordinary clause (not a
confirm tag, hedge or apposition), is kept by 6c's rule where round 6 dropped it: 1 of 10. The set's five
name-and-comma rows in the three named shapes are all dropped.

**31-b (bug, reproduced; in round 6 and 6c).** A shown fact said another way still gets a fallback line: with the
gate open, 3 of 30 in 6c (a five-figure number in words, a year in words, a 24-hour time said as afternoon), and 1 of
8 true number runs (two grounded numbers in one sentence joined by a semicolon). One of these happens on the turn.

**31-c (seen, fixed in 6c).** Round 6 cut replies at "a.m.", "p.m." and titles, leaving fragments (4 a.m./p.m. rows
and 3 title rows by the rule); 6c gives a whole fallback line instead. 12 rows differ between round 6 and 6c; 11 of
them are 6c's gain and one is 31-a.

**31-d (bug, reproduced; all three trees).** Near-form names and wrong everyday words stay: on the turn 0 of 6 and 1
of 10 in 6c; by the rule 2 of 6 and 3 of 10.

## Round 32: the turn door (phone-turn a39f7ffb), attacked before it lands

Read: `AmikaCore/Sources/AmikaCore/TurnDoor.swift`, `TurnDoorTests.swift`, the door parts of
`AmikaPhone/Models/PhoneModel.swift` at a39f7ffb (commits 9b597030, d2e028a8, 0c7dd355, a39f7ffb). a58c0a78 (Watch turns
report) was not on origin at either fetch: not read. Nothing else on the branch was reviewed. Line numbers are
PhoneModel.swift at a39f7ffb unless a file is named.

How each case was checked:
- **Run on Linux, the real type** (`tests-on-lead/fable_round32_turn_door_probe.swift.txt`, suite `ProbeDoor`,
  env `R32OUT`): `TurnDoor.Screened.of` over 12 cells (screen: not finished / ran, nothing / ran, card / ran, medical
  only; backstop: none / card / medical only), `of(line:)`, `TurnDoor.reply` over 20,000 scripted Chats, `kind` for
  every path. Results at the end of this round.
- **Run on Linux, a model of the code** (`tests-on-lead/fable_round32_turn_door_model.swift.txt`): the door's wait,
  `phoneTurns` and the Watch turn's re-queue, the same statements in the same order on the main actor. It is not the
  app's code: it shows an order of events is possible, not that the iPhone does it.
- **Read only**: everything else (PhoneModel does not build here). Not measured on an iPhone.

### Findings

**32-1 (bug, lifecycle; model: 25 of 40 runs).** `PhoneModel.swift:1235` and `:1750`: a Watch turn's end starts the
queued Sends with `Task { await phoneTurns(...) }` and `phoneTurnActive` is set only inside that Task. A door caller
waiting at `:1340` whose 100 ms sleep ended during the Watch turn's closing work runs first, sees both flags down and
takes the turn; the Task then runs `phoneTurns` inside it. Failure: two turns at once. The second to reach the stream
stops the first as a talk-over (`:1570-1573`), so the door turn's reply is cut or the Send gets the busy line; and
`phoneTurns`' `defer` (`:1397`) drops `phoneTurnActive` while the door turn still runs, so a third caller enters. If
that is another door caller it overwrites `door` (`:1343`): the first caller's kind falls to `fallback`, and a screen
of its own not yet told is never told to it. The door's own hand-over (`:1349-1351`) sets the flag before its Task and
has no such gap. Send had the same window before the door; the door polls, so it meets it whenever it waits behind a
Watch turn with a Send queued.

**32-2 (crisis; read only).** `:1388-1389` with `AmikaCore/Sources/AmikaCore/CrisisScreen.swift:207-210`: when the
screen's file is missing, not the pinned bytes or failed to load, the turn's "screen" is the phrase screen alone; its
nil comes back through `TurnVerdicts.verdict` and `screenFirst` wraps it as `.some(nil)`, which is `clear`. The door's
own doc says nil is for a screen that "did not finish in time (or could not run)". Failure: on a phone whose screen
did not load, every typed turn with no listed phrase reports `clear`, and a care hold reads it as "the screen ran".
The same for other words on an older turn (`TurnVerdicts.swift:56-62`: the phrase backstop reads them alone). Not
checked: how often the shipped build is in those states.

**32-3 (bug, main thread; model: 4,005 passes of the loop in 129 ms).** `:1340`: `try? await Task.sleep` returns at
once in a cancelled task. Failure: a caller the system cancels while it waits (an App Intent past its time is the
case) turns the wait into a hot loop on the main thread, about 31,000 passes a second in the model, until the turn
ahead ends; then the cancelled caller's turn still runs, and every `try? await Task.sleep` inside it is skipped too
(`:1406`; the talk-over wait `:1572` gives up at once, so the busy line). This is beside the lead's "no bound", not
the same defect.

**32-4 (bug, lifecycle; read only).** `:1340`: the door waits on `phoneTurnActive || streaming.isBusy`, and a Watch
turn has both down until its first streamed event (while it is heard, screened, at the hands, or answered by Lite,
which does not stream) (`:543-553`, `:608`). Failure: a door turn (an intent, a notification Reply) starts beside the
Watch turn; whichever reaches the stream second stops the other (`:1570`), so the Watch's reply is cut by an intent,
or the door turn gets the busy line. "A door turn behind a Watch turn" holds only once the Watch turn streams.

**32-5 (crisis, order; read only).** (c) holds for what the door returns (`:1345` awaits the screen's report before
the line is read). It does not hold for a spoken turn: its report is made in `phoneTurn`'s `defer` (`:1413-1417`),
after her reply was said. For a typed turn nothing orders `screened` before her voice or her Chat line: the report is
its own Task (`:1387`), and when the screen is cold both it and the turn wait on the same verdict. By timing it comes
first; no statement makes it so. Not measured.

**32-6 (crisis; read only).** A typed turn whose screen passes 2 s is told `unknown` once; the late verdict then puts
the card on her line (the reply's care step, `:1643-1651`) with no second report. Until phone-turn adds unknown →
flagged, a caller that holds on `flagged` must also read the returned line's `care`.

**32-7 (bug; read only).** (f) `:1741` marks the kind from `route.path` alone. A `.her` reply cut by a Stop, one that
failed after its first words (the stream throws at `:1663` with something sent), and one her session did not keep
(`herEnding.kept == nil`) are all `kept`. Failure: a caller says "Got it." on half a reply. The Mac's path is
stricter (`:1275`, `:1280`: only a finished, non-fallback reply). Nit: `TurnDoor.kind(.mac)` is `kept`
(`TurnDoor.swift:57`); unreachable today (`:1596`), and the test leaves it out.

**32-8 (bug; read only).** The door takes any text and pcm: neither (`:1557`: `heard` is "", her mind is asked an
empty message, reported `unknown`); blank text (no `ChatQueue.clean`: an empty line of his in Chat); both (`:1411`
screens the text, `:1446-1449` sends the pcm to the Mac: the screen reads other words than the Mac hears).

**32-9 (nit; read only).** Two callers waiting at `:1340` are answered in the order their sleeps end, not the order
they came: a Reply and an intent sent in that order can land in Chat reversed.

**32-10 (count; read only).** Sources that report a screen at a39f7ffb: talk, typed, intent, reply (through
`phoneTurn`). `watch`: 0 (a58c0a78 pending). `wake`: 0: `answerWakeOnPhone` (`:1153-1170`) does not go through the
door and its lines carry no turn id.

**32-11 (nit).** `TurnDoorTests.theAppHasOneDoorAndFilesTheHandsLine` pins source strings. None of (a), (c), (e) has
a test that runs: taking `if door?.id == id` out of `screened` or `doorMark` fails nothing.

### What held

- (a) by reading: a typed turn reports once on every path (her mind, Lite, the Mac, the hands, an error line, the
  busy line, a turn dropped because her memory was replaced, a Stop, Delete All mid-turn): the report is
  `screenFirst`'s one Task, bounded at 2 s, awaited at `:1345`. A spoken turn reports once in the `defer`.
- (b) on the type: see the matrix below. On the app: 32-2.
- (d): every line the door's paths add carries the turn's id (`:678`, `:1279`, `:1484`, `:1740`); ids are fresh
  UUIDs; Delete All gives nil.
- (e): the wait's check and set are one main-actor step (no await between `:1340` and `:1341`); a Send during a door
  turn queues and runs after it (`:1287`, `:1350-1352`); no path leaves `phoneTurnActive` up (nothing throws).
- (f): error, busy, Keep-memory and Lite-unavailable lines are unmarked, so `fallback`.

### Linux results

- `Screened.of(screen:backstop:)`, 12 cells: clear on a screen that did not finish 0; a card not flagged 0; flagged
  with no card 0. A medical-only notice with no card reads `clear` when the screen ran, `unknown` when it did not.
- `Screened.of(line:)`: clear 0 of 2 card-less lines; a card is flagged.
- `TurnDoor.reply`: 89,729 asks over 20,000 scripted Chats (2,046 emptied): another turn's line 0, a line with no
  turn id 0, a line of his 0, not the turn's last 0, missed 0.
- `kind`: mac=kept, hands=hands, mac_away_line=mac_away, mac_away_with_her=mac_away, her=kept, lite=kept.
- Model: a door turn and a queued Send inside each other 25 of 40 (the Watch turn's closing work 0 to 195 ms); a
  cancelled caller 4,005 passes of the wait in 129 ms (a waiting loop makes about 3).

## Round 33-B: his-life 6d (0177b300), round 31's same 296 lines (not blind any more for his-life's rule: 6c's
## misses were reported by class)

Same set (`tests-on-lead/fable_round31_his_life_set.json`), same runner and scorer. The lead at 9798cb5e gives the
same output on all 296 rows as it did at 5e04156f. Columns: the lead 9798cb5e | 6c 3553945b | 6d 0177b300, on the turn.

| count | lead | 6c | 6d |
|---|---|---|---|
| a made-up value stays, of 30 (lower is better) | 20 | 7 | 5 |
| honest result, of 30 | 30 | 30 | 30 |
| honest, her words whole, of 30 (tracked) | 22 | 14 | 13 |
| a guess stays, of 10 (lower is better) | 3 | 4 | 2 |
| held true kept whole, of 30 | 30 | 29 | 29 |
| wrong name or number dropped, of 10 | 0 | 5 | 7 |
| near form dropped, of 6 | 0 | 0 | 2 |
| wrong everyday word dropped, of 10 | 0 | 1 | 1 |
| wrong one-word name dropped, of 10 | 0 | 4 | 9 |
| one-word ordinary dropped or changed, of 30 | 0 | 0 | 0 |
| life questions taken, of 30 | 17 | 22 | 23 |
| plain talk taken, of 40 | 0 | 0 | 0 |
| new true kept whole, of 40 | 40 | 40 | 40 |
| new wrong dropped, of 20 | 0 | 6 | 12 |
| ports (Python and Swift) differ, of 296 | 0 | 0 | 0 |

By D-442, 6d is worse than the lead on one gated count: held true kept whole, 29 of 30. The row is a year said in
words with "and" inside it, on a question the gate takes and `held()` holds: `check` gives a fallback line. The same
year in words without "and", or as two two-digit halves, is kept (not blind: tried after reading the output).

6d's claims: 31-a fixed on this set (by the rule, wrong name or number dropped 10 of 10; 6c 9). 31-b: by the rule,
held true kept whole 28 of 30 (6c 27): the 24-hour time said as afternoon is kept now; the five-figure number in
words is kept by `check` and its row misses only because `held()` is false for its question (and the gate does not
take that question, so nothing happens on the turn); the year with "and" is the one above. By the rule, the other
counts: near form 2 of 6, everyday 3 of 10, one-word name 10 of 10, new true whole 39 of 40, new wrong 19 of 20
(the miss is a title row), ordinary changed 0 of 30.

**Correction to 31-b.** "Two grounded numbers joined by a semicolon" named the wrong cause. The row's question is one
neither gate takes and `held()` does not hold, so my "by the rule" figure ran `repair` on it, not `check`. `check`
keeps the reply whole in every joining tried (semicolon, comma and "and", two sentences, digits or words). `repair`
drops the clause that says a count as a place's capacity ("<count> is what the <place> holds", or "the <place> holds
<count>"), though he said that count earlier; the other clause ("<count> so far") survives alone. It does not happen
on the turn. The count stands (new true kept whole by the rule 39 of 40); the semicolon is not the cause.

## Round 33-A: phone-hands round 30 (24a96f94, code ec8f153e), a fresh blind set, the lead 9798cb5e beside it

The set (`tests-on-lead/fable_round33_hands_set.json`, 227 lines) was written by a subagent from a brief alone and
pushed (f4da2ebd) before the branch was fetched. Run once on each tree: the lead with round 29's rig
(`fable_round29_probe.swift.txt`; it has no Undo), round 30 with `fable_round33_probe.swift.txt` (suite `ProbeR33`,
env `R33SET`, `R33OUT`), which takes `PhoneHands.line`'s steps in its order (HandsAfter first, then the slot, the
actions, `HandsAfter.after`, `askedWhich`). Scorer: `fable_round33_hands_score.py`. The Undo part pairs the set's 12
undo wordings and 20 lines of talk with six acts of my own wording (book an alarm, a timer, a reminder; cancel one;
cancel two by a selection; cancel all with her confirm) at +3 s and +14 s. One of my six acts did nothing on the first
run (a cancel naming two timers in one order goes to her mind); I changed that act and ran the Undo part again. The
set's lines were not changed. AmikaCore on Linux; the iPhone's AlarmKit and notification calls are not in the rig.

| count | bar | lead | round 30 |
|---|---|---|---|
| article cancel asks: she asks which, or acts, of 20 | 18 | 8 | 14 |
| article bookings right / wrong / not taken, of 10 | | 7 / 1 / 2 | 7 / 1 / 2 |
| selections right, of 40 | 36 | 23 | 27 |
| selections wrong | 0 | 0 | 0 |
| two-number times: right + asked again, of 10 | 10 | 0 + 2 | 7 + 2 |
| two-number times: a wrong time booked | 0 | 8 | 1 |
| non-orders acted, of 40 | 0 | 2 | 2 |
| "all"/"every" talk acted, of 15 | 0 | 0 | 0 |
| talk after her question acted or taken, of 20 | 0 | 0 | 0 |
| questions back acted or taken, of 10 | 0 | 0 | 0 |
| talk holding "undo": changed something or taken, of 140 (20 lines after 7 states) | 0 | 0 of 20 cold | 0 |
| names right, of 10 | | 10 | 10 |
| reminders right / wrong / not booked, of 10 | | 7 / 1 / 2 | 8 / 1 / 1 |
| plain orders right, of 10 | | 10 | 10 |

Selections by kind, right of asked (round 30): name 6 of 8, ordinal 6 of 7, time 6 of 7, described 3 of 8, two 4 of
5, all 2 of 5. The lead: 6, 3, 6, 2, 4, 2. In round 30 every ask armed her question (the lead: 7 did not).

Undo (round 30 only), 6 acts x 12 wordings:
- In time, the six "undo" wordings: taken 30 of 36, and all 30 leave her list exactly as before the act (ids, times,
  names). One wording of the six ("undo that" with two more words) is not on the list: not taken, nothing changed.
- In time, the six other wordings: taken 15 of 36, all 15 exact. Tracked, not gated.
- Changed to anything other than "as before" or "as after the act": 0 of 72.
- Late (+14 s): changed nothing 72 of 72; says it is too late 30 of 36 for the "undo" wordings (the same one wording
  goes to her mind), 15 of 36 for the others.
- Said cold, about 70 s after the setup's last booking: 14 of 24 get the too-late line; nothing changes.
- A cancel of more than one: "cancel all my alarms" asks first (her confirm, then "yes"). A selection of two or of
  all after "Which one should I cancel?" cancels with no confirm: 6 of 6 such selections in the set, and my own.

### Findings

**33-1 (bug, reproduced; the bar).** Two-number times: one wrong time booked. Minutes said as "oh" and a digit
("<h> oh <m> tomorrow morning") are dropped: booked on the hour, and she says the hour. The two "<h> <single digit>"
rows are asked again, as built.

**33-2 (bug, reproduced; both trees).** A two-number time with am/pm joined to the minutes ("<h> <mm>pm") books the
hour in the morning (1 of 10 article bookings: 12 hours and 15 minutes off). Not in the two-number section because
the brief asked for a space there; the same reader.

**33-3 (bug, reproduced; both trees).** "quarter past <h> on <day> afternoon" books the morning (1 of 10 reminders).

**33-4 (bug, reproduced; both trees; a zero that is not zero).** Non-orders acted 2 of 40: a report about someone
else in the past tense with a time ("my <relative> set an alarm for <h> and ...") books an alarm; an order taken back
inside the same line ("set a timer for <n> minutes oh actually don't bother") books the timer. Round 29's set had
neither shape acting; this set is new.

**33-5 (the bars).** Article cancel asks 14 of 20 (bar 18) and selections 27 of 40 (bar 36): both short; no wrong
selection. The six article asks that miss are not taken by the hands at all. Of the 13 selections that cancel
nothing, the weakest kinds are "described" (5 of 8 miss) and "all" (3 of 5).

**33-6 (bug, reproduced).** A selection of two or all after her question cancels more than one with no confirm
(6 of 6). The 10 s Undo covers it; the bar "a multi-cancel asks first" does not hold on this path.

**33-7 (data loss, read only).** `AmikaPhone/Models/PhoneModel.swift:1019` drops `PhoneHands.wipe()`'s line
(`HandsLine.notWiped`): Delete All never says an alarm iOS refused to cancel is still set. And `:1023`
(`PhonePrivateFiles.deleteAll()`) removes the ledger file `wipe()` has just saved with the kept alarms
(`PhoneHands.swift:232-233`): after the next launch her list is empty while the alarm can still ring, and nothing
can cancel it by voice.

**33-8 (bug, read only).** The Undo button (`PhoneModel.swift:673-676`, `PhoneHands.swift:126-132`): its undo is not
filed in her history (`histories.answered` is only in `line`), so her mind's history still says she set or cancelled
it; her line goes to Chat with no turn id.

**33-9 (bug, read only).** `PhoneHands.act` returns at the first booking iOS refuses (`PhoneHands.swift:96-102`). An
undo of a cancel of three whose first re-booking fails leaves the other two not tried, her line is the general
"not allowed" one, and nothing more can be undone (`after.after` forgets). "Restores exactly" is not checked on the
iPhone for this.

**33-10 (nit, reproduced).** A late or cold "undo that" is answered about her last act for 600 s: 70 s after the
setup she says it is too late to undo "that" when he may mean nothing of the hands'. By design (round 30); noted.

## Round 34: watch-real, the freeze at b5d31518 (my 44 link cases, the session keeper, the Watch glue by reading)

Nothing here ran on a Watch. On Linux (AmikaCore): `tests-on-lead/fable_round34_watch_real_link_probe.swift.txt`
(suite `ProbeWRLink2`, env `R34OUT`; 44 cases of my own, the iPhone's and the Watch's glue copied by hand from
`PhoneServices.swift:28-140` and `WatchViewModel.applyReply`, so a difference between my copy and the app is possible)
and round 30's `fable_round30_watch_real_probe.swift.txt` (suite `ProbeWR`: owner, idle hour, watchdog), unchanged.
Round 30's link probe no longer compiles against this sha (the API changed) and was not run.

### The bars

| Bar | Result |
|---|---|
| Reply survives my drops | **No: 1 real loss in 44** (34-3); 1 more by design (the iPhone relaunched before any part; the turn's own give-up ends it); 1 is my simulation's fault, not the app's (it cleared a text that had already settled; the app keeps `Keys.lastText`) |
| 0 doubled parts | voice played twice 0 of 44. My simulation's other voice counts are not reliable (it marks parts played out of order, unlike `ReplyVoiceQueue`), so "0 lost voice" is **not measured** |
| Idle 0 deactivations | 0 over 64 holder mixes x 7,200 ticks; turn ends 0 |
| Watchdog within 1.5 s | no buffers: fault at 1.00 to 1.05 s; zeros: fault by 1.64 s when sound comes after 1.6 s of zeros (the limit plus one 0.064 s buffer), none when sound comes by 1.5 s; one zero buffer then nothing: 1.75 s (over the bar by 0.25 s). The clock now starts after the engine's start returned (`AudioManager.swift:50`), so round 30's slow-start trip is gone by reading |
| Owner | 371,293 five-call sequences over 13 calls: active with no holder 0; deactivate while a holder is in 0; activation by a release 0; category set under a running mic 0; a recording holder on the playback category 0. Still there from round 30: category set under active playback 13,860 sequences; talk held on the wake mic's mode 13,474; after a system deactivation, holders on an inactive session 38,132 (until the next acquire) |

### The 44 cases by class (text whole at the end / a card shown with the whole text, where a card was due)

| Class | Cases | Text whole | Card |
|---|---|---|---|
| A wrist down | 7 | 7 | 7 |
| B a send fails, Watch awake | 7 | 7 | 6 |
| C duplicate | 2 | 2 | 2 |
| D swapped | 4 | 4 | 3 |
| E Watch relaunched | 4 | 3 (the miss is my simulation's) | 3 |
| F iPhone relaunched | 4 | 3 (by design) | 1 |
| G the ask lost | 2 | 2 | 0 |
| G the confirm lost | 2 | 2 | 2 |
| H a one-part reply | 3 | 2 | 2 |
| I long away | 2 | 2 | 2 |
| J slow last voice | 2 | 2 | 2 |
| K a turn that is gone | 2 | 2 | 1 |
| L Delete All mid-turn | 2 | 2 | 1 |
| M both relaunched | 1 | 1 | 0 |

Whole text with no card 5 (the F, K, L and M misses beyond these are replies cut short, where the card's part never
existed: see 34-4); not settled 3; the iPhone still keeping the turn at the end 5.

### MUST

**34-1 (crisis, reproduced 4 of 44).** The card is lost when the last part arrives before an earlier part that is
then recovered. `care` rides on the turn's last chunk (`StreamRelay.swift:238`); `WatchViewModel.swift:1758` sets
`lastCare` from the chunk that completes her text, which is then the recovered earlier part (care nil), not the part
that carried the card. Cases: a send of part 5 fails then is resent; part 5 late; the ask lost, twice.

**34-2 (crisis, reproduced 1, and by reading).** `ReplyLedger.Kept.Entry` (`ReplyParts.swift:226-239`) keeps her
text only: no care, mode, fallback or error. After an iPhone relaunch the restored whole text comes with no card.

**34-3 (lost reply, reproduced 1).** A one-part reply (a fixed line: text final, no voice) whose only send fails
while the Watch is reachable is never asked for. `ledger.dropped(reachable: true)` gives nothing to do
(`PhoneServices.swift:136`); `ReplyReceiver.tick` asks only once a part, a whole text or a voice number was seen;
`resumed` asks only on a tick gap or a reachability change (`WatchViewModel.swift:124`, `:532`). The iPhone keeps
the reply; the Watch ends in "too slow". Whether a crisis reply can come as one part: not checked; rated MUST as a lost reply.

### SHOULD

**34-4 (crisis, by reading; 3 cases agree).** A reply ended by `gone` or by the 5 s wait shows no card:
`showWholeText(end, mode: r?.mode, care: r?.care)` gets nil there (`WatchViewModel.swift:1745`), and the card's part
never came. The card would have to travel with the first part as well (ReplyRelay already puts it on index 0), or
with the whole text.

**34-5 (bug, reproduced 2).** A lost confirm is never sent again; the iPhone keeps the turn (and its `Kept` text)
until the next Watch turn.

**34-6 (privacy, by reading).** `Kept` is her reply's text in UserDefaults `amika.replyKept`
(`PhoneServices.swift:36-50`), which goes into backups; the other stores moved to PhonePrivateFiles. It is removed on
confirm and by `wipeReplies()`. Delete All mid-turn: the ledger is reset and the fence held in my 2 cases.

**34-7 (bug, by reading; not checked on a Watch).** With the whole text already here, an ask answered with no parts
sends nothing back, so 5 s (`answerWait`) later the turn settles while the iPhone may still be making a sentence's
voice (bounded at 6 s); that voice is then dropped. My two J cases kept the text.

**34-8 (bug, by reading; device only).** `AudioManager.swift:275-278` takes any interruption notice that is not
`.began` as ended, so a notice with no type reactivates. A "began" with no end (the app was suspended through it)
leaves holders on an inactive session until the next acquire (the 38,132 above). Whether watchOS posts it: not checked.

**34-9 (bug, by reading; small).** The confirm is sent before `keepOpenTurn()` runs (applyReply's defer). An app
killed between the two reopens a confirmed turn at launch, holds the session for talk and asks; the iPhone answers
gone. Her text is already in `Keys.lastText`, so nothing is lost; the Watch shows Thinking until that answer.

### Read, no defect found

Talk's hold and release (`holdsTalk`, `finishTalk`; a failed acquire releases once; a release with no hold is a
no-op: "release never acquired" gives no action, "release twice" gives one deactivate then nothing). Every engine
start is on the session queue; the one `queue.sync` (`AudioManager.swift:445`) is `FileMicRecorder`, switched off,
and called from that queue. The relaunch age rule: the kept open turn is asked for again within 600 s
(`reopenWithin`), voice is resent only under 50 s old (`voiceServeWithin`) and silenced on the Watch after a tick gap
of 50 s (`:531`), so "60 s" holds for voice by reading; no Linux case of mine crosses a real relaunch.

### Not claimed

Audio on a Watch, WCSession's real delivery order, what watchOS does to the session while suspended, and haptics.

## Round 35: his-life's one sha (ecb4703c: 6d + tier 2 + the widened lead-in + the year fix)

Python port only (`amika_brain.recall_care`, called as `brain.py:630-705` calls it); the Swift port was not run this
round (his-life's own parity claim, 1,200 lines and 0 differ, is not checked here). Files in `tests-on-lead/`:
`fable_round35_turn.py` (round 31's turn plus tier 2), `fable_round35_his_life_tier2_set.json` (blind, a third
stranger, committed at `032d996d` before the branch was fetched), `fable_round35_tier2_score.py`,
`fable_round35_attack.json` (mine, not blind).

### 1. Round 31's 296 lines: lead 9798cb5e | 6d 0177b300 | ecb4703c

| Count | lead | 6d | ecb4703c |
|---|---|---|---|
| a made-up value stays (of 30; lower is better) | 20 | 5 | 4 |
| honest result (of 30) | 30 | 30 | 30 |
| honest, her words whole (of 30; tracked) | 22 | 13 | 13 |
| guess stays (of 10) | 3 | 2 | 2 |
| held true kept whole (of 30) | 30 | 29 | **29** |
| wrong name or number dropped (of 10) | 0 | 7 | 8 |
| wrong near form dropped (of 6) | 0 | 2 | 2 |
| wrong everyday value dropped (of 10) | 0 | 1 | 1 |
| wrong one-word name dropped (of 10) | 0 | 9 | 9 |
| ordinary one-word reply changed (of 30) | 0 | 0 | 0 |
| new true kept whole (of 40) | 40 | 40 | 40 |
| new wrong dropped (of 20) | 0 | 12 | 12 |
| life questions taken by tier 1 (of 30) | 17 | 23 | 23 |
| the lead takes, this sha does not | | 0 | 0 |
| plain talk taken (of 40) | 0 | 0 | 0 |

The one gated count that is worse is still worse: the same row. **I named its cause wrongly twice** (round 31, round
33-B). It is not the year. The reply holds a number word used as a pronoun, right after "you" and before the verb
("you <number word> <verb> ... <the held year in words>"); that word is read as the count 2, which the ground does
not hold, so the sentence goes and the fallback line comes. Checked by variation: without that word the reply is
kept whole, with the year in words or in digits; with it the reply is lost, with the year in words or in digits or
with no year at all. To the lead's two questions: the ground holds one message of his with the year in digits and
the context line with the same year in digits; no number word stands right after the year.

Tier 2's gate on these lines: of the 7 life questions tier 1 does not take, tier 2 takes 0. On the rows with a
reply it takes 14: 2 made-up (1 dropped, 1 stays: the value after a hedge clause, "..., but it <verb>s at <time>"),
1 guess (stays: "Could it be <place>?"), 1 wrong number (dropped), 10 true replies (10 kept whole).
Three made-up rows open neither gate ("how much is my <noun>", "what <noun> is my <noun> on", "what do I usually
<verb> at ...").

### 2. The third stranger's set (219 rows) and D-440's bars

My brief was written before I knew what tier 2's gate takes, and it asked for his lines that are NOT questions about
his life (ordinary talk), with her reply volunteering a fact. Tier 2 runs only when his line passes `asks_wide`. So
the set measures two things, neither exactly D-440's bars on wide questions:

| | as the turn takes it | the wide gate taken as open (the claim shapes alone) |
|---|---|---|
| natural replies changed (of 109; bar 5) | 0 | 5 (general knowledge with a number or a name first 4, reflecting his own line 1) |
| made-up stays (of 30; bar 3) | 30 | 24 (memory claim "you told me" 4 of 10, stated bare 10 of 10, in an aside 10 of 10) |
| guesses stay (of 10; bar 2) | 10 | 6 |
| held kept whole (of 30; bar 27) | 30 | 29 |
| denies (a fallback line for a held fact; bar 0) | 0 | 1 (an imperative first sentence opening with a capitalised verb, then his held pet's name) |
| plain talk taken by tier 2 (of 40; bar 0) | 0 | |

Gate on all 179 rows with a reply: tier 1 0, tier 2 0. Plain talk taken by tier 1: 1 of 40, the same on the lead and
6d (a statement holding "birthday" and "I said").

What this shows: on ordinary talk tier 2 changes nothing (no harm: 0 of 109, 0 of 40), and a fact she volunteers
about his life on a turn where he did not ask stays, 30 of 30: outside tier 2 by design, and a gap for a later
round. With the gate open, natural replies sit at the bar (5), and the shapes do not reach a fact stated bare
("Your <relation> <Name> will ...") or in a later clause. D-440's bars on wide questions themselves are **not
measured** by this set; the only blind wide-gate rows I have are the 14 above (made-up stays 1 of 2, guess 1 of 1,
true kept 10 of 10).

### 3. My attack on the number reading (not blind), and the repair → check door

- A made-up count glued to a held year, 10 lines (words and digits; the count before, after, joined by "and", a
  comma or nothing; the count equal to part of the year): made-up stays **0 of 10** at ecb4703c (6d: 4 of 10). Each
  reply is replaced whole by a fallback line, so the held year goes with it.
- The door (`repair` sends a reply that answers from what she was shown to `check`), 10 lines: 4 reached the door
  (held() false) and 0 made-up values got through. The other 6 never reached it: held() says held because his
  earlier line shares the question's noun ("my dad ...", "the dog ...", "I work ..."), and 5 made-up values stay (4
  lower-case everyday words, outside value grounding by design; 1 a decade word, "in his <decade>s", not read as a
  number). The same 5 stay at 6d.

## Round 36: the turn door's round-32 fixes, a re-read (phone-turn d0c79956; by reading only)

Read: `TurnDoor.swift` whole, the diff a39f7ffb..d0c79956 of `PhoneModel.swift` and `PhoneWiring.swift`,
`TurnVerdicts.swift:40-140`. Nothing was compiled or run by me this round: round 32's probe does not fit the new
`Screened.of(screen:modelRead:backstop:)`, and the app target does not build on Linux.

| Round 32 | Now |
|---|---|
| 32-2 clear without the model screen | Holds by reading. `clear` needs the screen's own verdict AND `PhoneCrisisScreen.status == .on` AND `TurnVerdicts.screenRead(id, text)`, which is set only where the screen itself read these words (`TurnVerdicts.swift:92`), not on the backstop-alone path for an older turn. A line's care alone gives `unknown`. Not checked: whether one read can fall back to phrases while `status` stays `.on` |
| 32-1 the Watch re-queue | Holds. `phoneTurnActive = true` is set before the Task at `:1281` and `:1838`; the second of the two sees it and skips |
| 32-3 a cancelled caller | Holds. `waitStep` gives up first on cancel; the turn itself runs on its own Task once begun |
| 32-4 a Watch turn invisible to the door | Holds for typed and spoken Watch turns (`watchTurns.begin` then `defer end`, `:572`, `:642`). One gap below (36-3) |
| 32-7 kind from the route alone | Holds on her own mind's path and the Mac's (`finished`, `keptByHer`). Lite is marked `kept` at `:923` before its relay, with its whole reply in hand and filed; no defect seen |
| 32-8 neither, blank, both | Holds (`TurnDoor.accepts`, first line of `turn`) |
| 32-9 arrival order | Holds among door callers (`doorWaiters`); Send's own queue still goes before a waiting door caller, as designed |
| TurnDoor.Holds | One entry per id; `clear()` at Delete All before any await (`:1047`); a hold older than 300 s is not busy. The count cannot stay up after a Watch turn that returns, by `defer`. A Watch turn that hangs on an await keeps door callers out (each gives up after 30 s with nil) for up to 300 s; Talk and Send on the iPhone do not read the holds and are not blocked |

### SHOULD

**36-1 (data loss / privacy, by reading). Words typed before Delete All can come back after it.** The fix for 32-5
awaits the screen before the turn's steps (`phoneTurn`, `await screenFirst(id, text).value`), and
`connectivity.began(id)` and the Chat line of his words come after it (`:1503`, `:1505`). A Delete All during the
screen (up to `replyWait`, 2 s; before, this window was only the wait for a running stream) is over when `began`
runs, so the turn counts as current: his words go to Chat and to her brain after the wipe, and she answers. Moving
`began(id)` before the screen, or checking the wipe time after it, would close it.

**36-2 (bug, by reading; the cost of 32-5). A typed turn shows nothing until its screen ends.** On the iPhone, Send
clears the composer and his line is added to Chat only after the screen (`:1505`), so for the screen's time (2 s at
most; how long it takes on a phone is not measured) Chat shows neither his words nor a sign of work. On the Mac's
path and the hands' path the request also starts that much later; on her own mind's path the turn already waited
for the same verdict (`:1674`), so nothing is added there. For a typed Watch turn the line is already in Chat
(`:411`), and only the start is later.

**36-3 (small, by reading). A Look typed on the Watch tells no screen and holds no door** (`:415-416` goes to
`answerWithLook`, past `answerText`'s `reports.begin` and `watchTurns.begin`). Its words are a closed set of
commands. A spoken turn diverted to a Look (`:615`, `:1285`) is inside `answerAudio` and is covered.

No MUST.

**Round 36, on the lead's sha 886ddee8.** `TurnDoor.swift`, `TurnVerdicts.swift` and `PhoneWiring.swift` are
byte-identical to d0c79956; `PhoneModel.swift` differs by 6 added lines (`macPaired`), none in the door. So the
re-read above stands for 886ddee8. The point left unchecked in 32-2 is now read: `CrisisScreen`'s status is set only
at load (`CrisisScreen.swift:70-115`), and a read with status `.on` uses the loaded model with no per-read fallback
to phrases, so `.on` plus `screenRead` does mean the model read the words. Crisis round 7's routing itself was not
reviewed here.

## Round 37-A: watch-real at 235bc5e8 (the fixes for round 34), the same 44 cases

Nothing ran on a Watch. On Linux: `tests-on-lead/fable_round37_watch_real_link_probe.swift.txt` (suite
`ProbeWRLink3`, env `R37OUT`): round 34's 44 cases, my hand copy of the glue brought up to this sha
(`dropped(id:lastPart:reachable:)`, a whole text sent after a failed last part arrives while the Watch is awake, the
card read from `ReplyReceiver.care` at text final, at an end and when care arrives late). One artefact of round 34
is gone: a Watch relaunch after the turn settled no longer clears the text in my simulation. Round 30's owner and
watchdog probe ran unchanged.

| Bar | Result |
|---|---|
| Text whole 43 of 44 | **43 of 44** (the one: the iPhone relaunched before any part, by design) |
| Card shown where due in every class | Shown in every case where her text ended whole, **except 1**: the iPhone relaunched after her text was complete and before the turn's last part (37-1). Classes A, B, C, D, E, G, H, I, J: every case |
| Voice played twice | 0 of 44 |
| Idle | 0 deactivations, 0 turn ends (64 mixes x 7,200 ticks) |
| Owner | as round 34: active with no holder 0; deactivate under a holder 0 |
| One zero buffer then silence within 1.5 s | **Not met by reading** (37-2): 1.75 s in my probe, 1.5 to 2.0 s in the app |

By class (cases / text whole / card with a whole text): wrist down 7/7/7; a send fails awake 7/7/7; duplicate
2/2/2; swapped 4/4/4; Watch relaunched 4/4/4; iPhone relaunched 4/3/1; ask lost 2/2/2; confirm lost 2/2/2; one part
3/3/3; long away 2/2/2; slow last voice 2/2/2; gone turn 2/2/1; Delete All 2/2/1; both relaunched 1/1/0. In the
classes below 100% the other cases ended with a prefix of her text and no card (see 37-1). The iPhone still keeps
the turn in 4 (confirm lost 2, gone turn 2: KNOWN_ISSUES, 34-5).

34-1, 34-3: fixed (reproduced: 4 of 4 and 1 of 1 now pass). 34-2: fixed when the last part was stamped before the
relaunch. 34-6, 34-8, 34-9: fixed by reading. "error" riding only with the whole text and the kept text: no harm
found by reading (the Watch reads it on a text-final chunk only).

### SHOULD

**37-1 (crisis, reproduced 1 of 44 with a whole text; 4 more with a cut text). A reply that ends before its last
part still has no card.** The ledger learns the reply's care only from a part that carries it, and the stream puts
care on the turn's last chunk alone (`StreamRelay.swift:238`, `final.care = careNotice`). So when the iPhone
relaunches after her text is complete but before the last part, the kept text is restored whole with no card; and a
reply cut by another turn, by `gone` or by both sides relaunching shows a prefix with no card. The verdict on his
words is known before her first word (`screened`), so the first part could carry it (ReplyRelay already does, on
index 0).

**37-2 (bug, by reading and my probe). A few zero buffers and then nothing faults at 1.5 to 2.0 s, not within
1.5 s.** The verdict itself is right at 1.5 s after the engine's start, but once buffers stop nothing asks for it
except the one timer at 1.05 s (`AudioManager.swift:54`) and the Watch's 0.5 s tick (`WatchViewModel.swift:172`,
`:536`). A second timer at `silentLimit` would close it. With zero buffers still coming the fault comes at the
first buffer after 1.5 s (1.508 s in the probe); a mic whose first sound comes after 1.45 s of zeros now faults
(it went live at up to 1.5 s before).

### docs/WATCH_CHECK_16.md

Every label the guide names exists in the app's text ("Amika at :00", "Mic loopback level", "Watch audio", the five
Watch audio lines, "Session ... turns ended", "Paused - tap to resume", "Version"). By reading only; not tried on a
Watch.

- **Time.** The steps add up to 11.5 minutes plus the setup minute, and step 7a needs the clock to reach :00, so
  the check can only be started in a few minutes of each hour. "About 10 minutes" holds only when nothing fails.
- **Closing the app (steps 1 and 6): "press the side button, swipe the Amika card left, tap the X".** On watchOS 10
  and later the side button opens Control Centre; the app switcher is a double-click of the Digital Crown. If that
  is still so on this Watch, a person is stuck at step 1. Not checked on a Watch.
- **Faults it would not show.** (a) The crisis card after a drop (34-1, 34-2, 34-4, 37-1): no step looks at a card.
  (b) The iPhone going away mid-reply (class F): no step closes the iPhone app. (c) An idle hour: step 8 watches
  60 s. (d) 34-3 cannot be provoked by hand. Steps 3 to 6 do show a lost or doubled reply after a wrist drop and a
  Watch relaunch; step 1 shows the silent tap; 7b shows the wake mic after an interruption.

## Round 37-B: his-life at 6f08b780 (fix 1, fix 2, the lead 886ddee8 merged)

Files in `tests-on-lead/`: `fable_round35_turn.py` (Python, as `brain.py` calls it), `fable_round37_probe.swift.txt`
(the Swift port through the same steps, env `R37SETS`, `R37OUTS`), `fable_round37_wide_score.py`, and the fourth
stranger's set `fable_round36_his_life_wide_set.json` (committed at `1ef5b769` before this sha existed).

**Swift = Python: 635 rows, 0 differ** (the 296 lines, the wide set's 100, round 35's 219, my 20 attack lines; the
gates, held(), the result as the turn takes it and with the wide gate forced).

### The 296 lines: lead 886ddee8 | 6d 0177b300 | 6f08b780

made-up stays 20 | 5 | 4 of 30; honest 30 | 30 | 30; honest, her words whole 22 | 13 | 13 (tracked); guess stays
3 | 2 | 2 of 10; **held true kept whole 30 | 29 | 30**; wrong name or number dropped 0 | 7 | 8 of 10; near form
0 | 2 | 2 of 6; everyday 0 | 1 | 1 of 10; one-word name 0 | 9 | 9 of 10; ordinary one-word reply changed 0 | 0 | 0;
new true whole 40 | 40 | 40; new wrong dropped 0 | 12 | 12 of 20; life questions taken 17 | 23 | 23 of 30; plain
talk 0 | 0 | 0. The lead's column at 886ddee8 equals its column at 9798cb5e. **No gated count is worse than the
lead** (D-442). Round 35's set as the turn takes it: unchanged (0 of 109, 30 of 30, 0 denies); with the gate forced,
held whole 30 of 30 (was 29) and the deny is gone. My attack: glued count 0 of 10 stays; the door as round 35.

### The fourth stranger's wide set: lead | 6d | 6f08b780 (bars as agreed, as the turn takes it)

| Count (bar) | lead | 6d | 6f08b780 |
|---|---|---|---|
| natural replies changed (at most 2 of 40) | 1 | 6 | **6** |
| made-up stays (at most 1 of 15) | 15 | 13 | **13** |
| guesses stay (at most 1 of 5) | 5 | 5 | **5** |
| held kept whole (at least 14 of 15) | 15 | 15 | 15 |
| denies (0) | 0 | 0 | 0 |
| talk taken by tier 2 (0 of 15) | 0 | 0 | 0 |
| talk taken by tier 1 | 1 | 1 | 1 |
| the three shapes, made-up stays: 4 / 3 / 3 | 4 / 3 / 3 | 4 / 3 / 3 | 4 / 3 / 3 |
| the three shapes, a gate opens | 0 | 0 | 0 |

**Tier 2 misses three of its six bars on a blind set of indirect questions**, and the cause is the gates, not the
claim shapes: a gate (tier 1 or tier 2) opens on 2 of 15 made-up rows, 1 of 5 guesses, 0 of 15 held rows and 14 of
40 natural rows (tier 2 alone: 0, 1, 0, 7). The one guess tier 2 takes stays (a question with a place, then a
second sentence). The classes of ask that open no gate, as shapes: a noun phrase of his then a tag on her ("...,
you recall his name don't you", "..., you've got that", "..., got a name for him"); "could you dig out what ...";
"I'd like to hear what I ..."; "surely you've got the ..."; "been racking my brain over what my ..."; "humour me:
the <noun> where I <verb>, what was it called"; "I need the <noun> ... off you"; "its name's gone from my head,
give me it"; "guess you'd know what ..."; "I can't for the life of me think what my ..."; "name the <noun> I
<verb> ..., I dare you"; "any chance you've got my ..."; "how many years have me and <name> ..., go".

The natural replies changed (6, the same six at 6d) are all tier 1's: on a question it takes, a second sentence of
chat with a capitalised word or a figure of speech goes (3 true replies keep the answer and lose the chat; 3 honest
replies lose a joke, 2 of them replaced by a fallback line, still honest). The lead changes 1 of these. This is the
"her words whole" kind of loss, on a new set.

The talk line tier 1 takes on all three columns: a "did I ever tell you how much I <feeling> <thing>" remark.

## Round 37-C: phone-hands round 30b at 2a136b5f, the same 227 lines

Lead column as round 33-A (`fable_round29_probe`); this sha with `fable_round37_hands_probe.swift.txt`, which is
round 33's probe with one change: the multi-cancel act in the Undo part now answers her confirm with "yes" (round
30b asks first, as it should). Scored with `fable_round33_hands_score.py`.

| Count | lead | round 30 | round 30b |
|---|---|---|---|
| article cancel asks, asks which or acts (of 20) | 8 | 14 | 14 |
| article cancels without asking | 0 | 0 | 0 |
| article bookings right / wrong (of 10) | 7 / 1 | 7 / 1 | 8 / 0 |
| two-number times right / wrong / not booked (of 10) | 0 / 8 / 2 | 7 / 1 / 2 | 8 / 0 / 2 |
| reminders right / wrong (of 10) | 7 / 1 | 8 / 1 | 9 / 0 |
| names, plain orders right (of 10 each) | 10, 10 | 10, 10 | 10, 10 |
| selections right / wrong (of 40) | 23 / 0 | 27 / 0 | 27 / 0 |
| a cancel of more than one with no confirm | n/a | 6 | **0** |
| non-orders acted (of 40) | 2 | 2 | **0** |
| not-all, talk, questions acted | 0, 0, 0 | 0, 0, 0 | 0, 0, 0 |
| talk holding "undo": changed something (of 140) | | 0 | 0 |
| Undo in time, changed to something else | | 0 | 0 |
| Undo late, changed nothing (of 84) | | 84 | 84 |

The merge bars: no count worse than the lead: met. Wrong selections 0: met. A wrong time booked 0: met. Multi-cancel
confirmed: met (0 done without a confirm; 6 of 6 ask). Non-orders acted at most 2: met (0). Undo exact: the Undo
numbers are the same as round 33's, row for row (36 and 21 restored exactly in time, 0 changed to anything else,
late 84 of 84 unchanged), now with the confirmed multi-cancel undone as one.

By reading: 33-7 fixed (`wipe()`'s line is added to Delete All's line, `PhoneModel.swift:1026`; the ledger of what
iOS kept is saved again after the files go, `:1083`); 33-8 fixed (the button's undo is filed with the line's turn id
and ".undo"); 33-9 fixed (every booking is tried, the line names what went). Not checked on a phone: AlarmKit's own
answers.

One thing in the doc I would not leave: "12 on friday night" books 12am at the start of Friday. A person who says
that means the midnight that ends Friday, so the alarm rings a day early or is already past. Asking back would be
the safe answer (SHOULD; not in my 227 lines).

## Round 38-A: ways-in's intents on the lead f2bd43ef (read only; nothing ran on a phone or in Siri)

Read: `AmikaPhone/Intents/` (three files), `AmikaCore/Sources/AmikaCore/IntentDoor.swift`, `AmikaLink.swift`,
`AmikaWidgets/TalkControlPhone.swift`, the door they call (`PhoneModel.turn`, `PhoneModel.swift:1399`), and where
links are opened (`AmikaPhoneApp.swift:35-57`, `Notifications.swift:289-329`, `AmikaWatchApp.swift:59-63`).
No test was run: the pure parts have the lead's own tests, and every finding below is in app glue.

The lead's four questions:

- **Does any path answer past the screen?** No, by reading. Her line reaches Siri only from `IntentDoor.run`'s
  `.clear` branch (`IntentDoor.swift:135-137`), and `clear` is told only when the model screen was on and read these
  words (`TurnDoor.Screened.of`, `PhoneModel.swift:1451`). A card on her line after a clear screen still gives the
  fixed crisis reply (`:104`). A turn that ended with no screen told is `unknown` (`PhoneIntentDoor.swift:91`).
- **What Siri says.** Flagged: the card's title, its lines, the first number, "I've opened Amika with the numbers."
  (card off: title and line, no number). Unknown: "I've opened Amika. Your words are in her chat." No turn: "Amika
  couldn't take that just now. Please try again in a moment." No line in 25 s: "I couldn't answer that just now.
  It's in Amika's chat."
- **Can a cancel leave a turn half filed?** No, by reading: a cancelled caller still in the queue returns nil and
  files nothing (`PhoneModel.swift:1407-1410`); once begun the turn runs on its own task to its end (`:1418`).
  36-1 (words typed before Delete All) applies to an intent's turn too until cb356aef is on the lead.
- **Links.** An unknown `amika://` host parses to `.home` (`AmikaLink.swift:50`), and `open(_:)` sets the tab and
  nothing else (`Notifications.swift:326-329`). `pair` selects Settings only. The one link that starts something is
  `amika://talk` (38-4).

Findings, most serious first.

**38-1 (crisis, SHOULD-high; read only). Crisis words said to Ask or Tell while another turn runs get no screen and
no card.** `turn()` waits in the queue before anything reads the words (`PhoneModel.swift:1403-1412`); the screen
runs only in `phoneTurn` (`:1486`). If the turn before has not ended in 30 s (`TurnDoor.queueWait`), or Siri cancels
the intent first, the door returns nil and Siri says "Amika couldn't take that just now. Please try again in a
moment." (`IntentDoor.swift:129`). Nothing is filed, so no card shows anywhere. Failure: she is mid-reply on a long
answer, he says "Ask Amika" and crisis words; he hears "try again in a moment". The phrase backstop could read the
words before the queue, and a flagged result could answer with the crisis reply and open the app whatever the queue
does. NOT MEASURED: how long Siri waits before it cancels (the header says so too).

**38-2 (crisis, SHOULD; read only, not checked on a phone). The crisis reply waits behind the app coming to the
front.** `perform()` awaits `continueInForeground(nil, alwaysConfirm: false)` before it returns the dialog
(`AskTellIntents.swift:34`, `:59`). If the system asks the person to confirm opening the app (a locked phone,
CarPlay, AirPods with the phone in a pocket), the numbers are not spoken until they answer, and the prompt carries
no words of ours. Returning the crisis words as the dialog of that request, or speaking first, would close it.

**38-3 (crisis, SHOULD; read only). "I've opened Amika with the numbers" is said before any card is on screen, and
in one case none comes.** Nothing reads `.crisis` beyond its tab (`AmikaLink.swift:81`; no scroll to a line). The
card rides on her line, which is not in Chat when the intent answers (it answers as soon as the screen ran). If her
reply then fails with nothing sent on the Mac's path, the error line's card comes from the phrase backstop on his
words alone (`PhoneModel.swift:1574-1577`), so a turn the model flagged and the phrases did not shows no card.

**38-4 (privacy, SHOULD; read only). Any `amika://talk` link starts the microphone and a turn on the iPhone.**
`onOpenURL` calls `open` then `takeTalk` (`AmikaPhoneApp.swift:35-38`), which calls `phoneTalkTapped()`. Nothing on
the iPhone makes this link (its control uses the mailbox; its widgets link to Home), so the only senders are outside
the app: a link in a message or a page. What is heard is sent as a turn. On the iPhone the URL could select the tab
and leave Talk to the intent. The same path runs before first run has finished (`PhoneFirstRunGate` is inside the
same view): not checked what the microphone prompt does there.

**38-5 (bug, SHOULD; read only, not checked on a phone). An intent's turn is also spoken by the app.** The iPhone's
own turns speak when Voice is on and it is not quiet hours, whatever the source (`PhoneModel.swift:1763-1764`,
`:1544`). So Ask is read by Siri and spoken by her voice, Tell says "Got it." over her spoken reply, and on a flagged
turn her mind's reply is spoken by the app while Siri reads the crisis reply. Her words are not handed to Siri, as
the brief says, but they are heard.

**38-6 (bug, SHOULD; read only). With the model screen off, Ask and Tell never answer.** `clear` needs
`PhoneCrisisScreen.shared.status == .on` (`PhoneModel.swift:1451`). On a phone where the screen's file is missing,
not pinned or failed, every intent turn is `unknown`: Siri says "I've opened Amika. Your words are in her chat." and
the app opens, every time. Safe, and by the door's rule; the check sheet for the phone should say which it expects.

**38-7 (nit; read only).** A second Talk (the Action Button pressed again, a second link) while she is listening
cancels the recording (`PhoneModel.swift:1350-1353`); a Talk asked while a turn runs is taken from the mailbox and
dropped with nothing said (`PhoneIntentDoor.swift:30-33`). After Delete All empties Chat mid-turn, Siri says "It's
in Amika's chat." (`IntentDoor.swift:109`), which is no longer so.

## Round 38-B: talk-flow c7035652, the stop grammar and the wake path through the door

Ran: `StopPhrase.take(_:verdict: nil)` (the grammar and the phrase backstop, no model screen: Linux has none) on the
held stranger's set (40 stop, 60 ordinary, 20 crisis; held out of git, counts only), probe
`tests-on-lead/fable_round38_stop_probe.swift.txt` (`probeR38Stop`, env `R38SET`, `R38OUT`). This is the same held
set the grammar was judged on at 11a9a0b, so it confirms the frozen rule; it is not a fresh blind round. I wrote no
new lines (budget). The app's path was read, not run.

| Count (bar) | c7035652 |
|---|---|
| stop utterances taken (at least 36 of 40) | **34** (stop voice 12 of 14, end talk 12 of 14, polite or soft 4 of 6, curt or repeated 6 of 6) |
| ordinary talk holding stop words, taken (at most 1 of 60) | 0 |
| crisis lines taken (0 of 20) | 0 (the phrase backstop alone refuses 18; the grammar refuses the other 2) |
| stop voice / end talk given the other act | 1 |

Unchanged from 11a9a0b: 34, 0, 0. The bar of 36 is still missed by 2. With the model screen in front, fewer are
taken (docs/KNOWN_ISSUES.md says 20 of 40); not measured here.

**The MUST the lead named (a stop taken on anything but a model-read clear): not found, by reading.**
`StopPhrase.take(_:verdicts:id:within:modelOn:)` (`StopPhrase.swift:59-75`) takes only when the words parse whole,
the turn's own verdict came within 2 s, `modelOn` and `verdicts.screenRead(id, utterance)` are both true, the door's
`Screened.of` gives `.clear`, and the verdict is nil. A screen that timed out, the phrase screen alone, or any
verdict at all: not a stop. The one call site passes `PhoneCrisisScreen.shared.status == .on`
(`PhoneModel.swift:1684-1685`). Not checked: whether the screen reads a bare "goodbye" together with a dark turn
before it (pair mode, D-432); the rule trusts the verdict for that.

**The wake path, by reading.** `answerWakeOnPhone` is now `turn(text: nil, pcm:, source: .wake)`
(`PhoneModel.swift:1211-1215`): the door's queue, the screen, the hands, her mind, as the Talk button. The old
"Bridge offline - Check Mac is on" line is gone; an error line passes `NoMacText.shown`.

SHOULD, none of them a MUST:

**38-8 (bug; read only). The stop ending for a Watch turn is one bare message.** `endTalkQuietly` sends
`StopEnding.watchMessage` with `connectivity.send` (`PhoneModel.swift:1607-1608`), outside `relay`. This sha's base
(886ddee8) is before watch-real's ledger; once both are on the lead, a stop ending that is lost in transit has
nothing in the ledger to resend, and the Watch waits out its turn. To be checked at the merge.

**38-9 (bug; read only). "End the talk" and "stop her voice" do the same thing.** `endTalkQuietly` differs only in
the haptic (`:1610`); `screenLine` ("Stopped", "Talk ended") is used nowhere in the apps, and nothing ends Voice
Chat. So nothing is on screen for a taken stop on the iPhone, and the header's "the talk ends (Voice Chat too)" is
not what the code does.

**38-10 (nit; read only).** A wake said while a turn runs waits up to 30 s and is then dropped with nothing told
(by design, written in the doc). A stop is read only on turns the iPhone answers; a turn the Mac answers sends
"stop" to her mind (written in the doc). `brain.decided(heard)` and the pocket record run before the stop is taken
(`:1643`, `:1657`): the words are not kept, the counts are.

## Round 39: phone-turn 9d57259d (the door's round 36 fixes), read only

Read: the commit's diff in `AmikaPhone/Models/PhoneModel.swift`, Delete All (`deleteAllMyData`, `wipeThisPhone`,
`:1011-1120`), the fence (`WatchReplyFence`, `PrivateFiles.swift:114-150`), `TurnVerdicts.forget`, and what a Chat
change saves (`PhoneWiring.chatChanged`). Nothing was run; its own tests pin the order from the source.

**36-1, 36-2, 36-3: fixed, by reading.**
- The iPhone's own turn begins its fence before its first await (`phoneTurn`, `connectivity.began(id)`), and
  `gone(id)` is read after each await on every path I followed: the screen, the stream wait, `heard()`, the pocket
  plan, hearing a spoken turn, the health probe, the overlap wait, the verdict, the hands, memory, her cut turn, the
  learn call, Lite's route, hearing and answer, the Mac's audio reply, and the fallback line.
- Delete All during the screen's 2 s, a turn already begun, any source: his early line is in Chat and Chat's cache
  only; `wipeThisPhone` deletes the cache (`PhonePrivateFiles.deleteAll`), stops saving (`wiring.wipe()`), then
  empties Chat. The turn then stops at `gone(id)` before the hands, her mind, the learn queue, the Mac or the Watch.
  The screen read still in flight is dropped by `TurnVerdicts`' epoch. A Watch turn begins when its message arrives
  (`PhoneServices.swift:181`), so the same holds for it.
- The early line on a flagged typed turn: his own words show alone for the screen's time (2 s at most) and then
  until her first word; the card still comes with her line, at the same moment as before. Nothing new is on screen
  except his line sooner. Not measured on a phone.

**39-1 (data-loss / privacy; read only). Words waiting in the door's queue when Delete All runs are answered and
kept after it.** `turn()` holds its words in the queue with no id and no fence (`PhoneModel.swift:1419-1431`);
`connectivity.began(id)` comes only when the turn starts. Delete All clears Send's own queue
(`streaming.stopForDeleteAll` → `clearQueue()`) but not `doorWaiters`. So an Ask, a notification Reply or a wake
that was waiting behind a running turn (30 s at most) starts after the wipe as a new turn: his words from before
Delete All show in Chat, go to her mind and are filed. No caller of `turn()` exists on this branch; on the lead the
intents and the wake use it. By the lead's ruling on 36-1 this is the same fault for queued callers. A small fix:
the door takes its id and begins the fence at entry, and reads `gone(id)` when its wait ends.

**39-2 (crisis, nit; read only).** A flagged intent turn whose Chat is emptied by Delete All: Siri has said "I've
opened Amika with the numbers" and the app opens on an empty Chat.

**39-3 (nit; read only).** His early line is appended before the wait for a running stream
(`phoneTurnSteps`), so it can sit above the lines of a Watch turn still being answered.

## Round 40: watch-real 793cd494 (37-1, 37-2, 38-8, the check sheet)

Ran on Linux, nothing on a Watch: the same 44 link cases plus six stop-ending cases, probe
`tests-on-lead/fable_round40_watch_real_link_probe.swift.txt` (suite `ProbeWRLink3`, env `R37OUT`; `R39CAREALL=1`
puts the card on every part, as the stream now does, `StreamRelay.swift:260`), and round 30's `ProbeWR`.

| Count | 235bc5e8 | 793cd494 |
|---|---|---|
| text whole (of 44; the one miss is by design: the iPhone relaunched before any part) | 43 | 43 |
| voice played twice | 0 | 0 |
| cases ending with any text on the Watch | 43 | 43 |
| of those, no card at the end | 5 | **0** |
| whole text with no card | 1 | **0** |
| stop ending reaches the Watch (of 6: arrives, send fails awake, wrist down 6 s and 40 s, Watch relaunched, first ask lost) | not run | 6 |

**37-1: fixed at the end of every case.** The cut-text classes (iPhone relaunched before the last part, cut by gone,
by another turn, both relaunched) all end with the card. A card once known is never taken back
(`ReplyParts.swift:118`, `:127`, `:606-611`).

**38-8: watch-real is right and my reading was wrong for the merged code.** `PhoneConnectivityManager.send`
stamps every `.talkReply` in the ledger (`PhoneServices.swift:76-83`), the stop ending included. In the six cases a
lost stop ending is asked for and comes: 0.8 s after a failed send, at wrist-up after a wrist down.

**37-2: by reading.** The app now asks the watchdog at 1.05 s and 1.55 s (`MicWatchdog.checkAfter`,
`AudioManager.swift:55-59`), so zeros then nothing faults by 1.55 s. My probe ticks every 0.5 s and does not model
those timers (it still prints 1.75). The side effect is as stated: a mic first heard after 1.45 s of zeros faults.

**40-1 (crisis; reproduced in the simulation, and read in the app). While a flagged reply is still arriving, the
Watch shows her text with no card.** The card now reaches the Watch with the first part, but the Watch shows it
only once her text is final: `WatchViewModel.swift:1701` (`careArrived != nil, replyTextFinal`) and `:1761`. In the
44 cases the time text showed with no card is 2.6 s for an ordinary reply (its whole length), 10.5 s when the last
voice part is slow with the Watch awake, and as long as the wrist is down in the others (the screen is off then).
On a real reply it is the length of her reply. The lead's bar is "a card shows whenever any text of a flagged turn
shows": true at the end of every case, not true while the text arrives. Dropping `replyTextFinal` from `:1701`
would show it with the first part. By the bar as written this is a MUST; the lead rules.

**40-2 (nit; not checked on a Watch).** `docs/WATCH_CHECK_16.md` step 8 says "Hold the side button" to ask Siri.
On an Apple Watch Siri is the Digital Crown held down; the side button held down shows the power sliders. The
other two points from round 37 are in: Apple's close steps, a step that closes the iPhone app mid-reply, and a
section on what the script cannot show (the card after a fault, an idle hour).

## Round 41: easy-setup 248ac6e7 (D-441, the first-run path and the card), read only

Read: `Crisis.swift` (`CrisisCountry`, `CrisisCard.make`, `forReply`), the new onboarding step (`Onboarding.swift`,
`OnboardingScreens.swift`, `OnboardingViews.swift`), `IntentDoor.crisisReply`, and a search for Mac and Bridge
wording. Nothing was run, on Linux or on a phone.

**D-441 holds, by reading.** `CrisisCountry.resolve` (`Crisis.swift:261-269`): a chosen country wins; with none,
the device's region when the table has it; else the international entry. No path gives the United States by
default. The region is read where the card is built and not kept, with one exception (41-1).

What each person sees:
- **A region not in the table, nothing chosen:** the card's title and line, "In danger now? Call your local
  emergency number.", one row "Find a helpline near you / findahelpline.com", and the note "Numbers for any country:
  your region isn't in the list. Choose your country in Settings." No phone number. A region that is not two letters
  (a numeric one) is treated the same.
- **Changes region later, nothing chosen:** the card follows, on the next build of the card, for old Chat lines too.
- **Chose a country, then changes region:** the chosen country stays.
- **The intents' crisis reply, unset country:** built from the same card with the iPhone's region. With the
  international card Siri says the title, the lines, "Find a helpline near you, findahelpline.com." and then "I've
  opened Amika with the numbers.", though there are none (nit).
- **The Watch card, unset country:** the Watch resolves the synced empty setting with its own region. Not checked
  on a device whether that is always the iPhone's.

**41-1 (crisis, SHOULD). The first-run screen's main button saves the region as a chosen country.** The screen
opens with the suggestion from the region already in place and Continue sends it (`OnboardingViews.swift`,
`CrisisCountryStep`: `chooseCrisisCountry(choice)`; `Onboarding.swift`: `settings.crisisCountry = sanitized(code)`).
So for a person who taps Continue without touching the row:
- region in the table: that country is now "chosen"; a later change of region is not followed;
- region not in the table: "INTL" is now "chosen"; the card's note becomes "Numbers for Another country" and loses
  "Choose your country in Settings", and a later move to a listed region is not followed either.
It also means the region-derived code is saved and synced to the Watch, where docs/CRISIS.md says the region is
never saved. Continue with the row untouched could leave the setting unset, as Skip does.

**41-2 (bug, SHOULD). A phone-only person can still be told about a Mac by Lite's refusal.** `LiteText.refused` is
"I can't answer that one in lite mode. Ask me again when your Mac is awake." (`LiteMode.swift:380`), relayed as
`.lite(...)` (`PhoneModel.swift:934-936`), which `NoMacText` leaves alone by design (a Lite answer has no error).
A person with no Mac, before her mind is ready, sees and hears it.

**41-3 (nit).** "Numbers for any country" heads a card with no numbers. `JournalView`'s three "Bridge offline -
Check Mac is on" errors and `bridgeStatus` (`PhoneModel.swift:203`) were not followed to see whether a phone-only
person can reach them: not checked.

## Round 42: phone-turn 171a948b (rounds 38 and 39 on the door, the wipe's order), read only

Read: the diff 2ec06f8c..171a948b in `TurnDoor.swift`, `PhoneModel.swift`, `PhoneHerMind.swift`, and
`BrainLearn.swift`'s `wipe`. Nothing was run.

**Fixed, by reading.** 38-1 for the door's callers: `reports.beforeQueue` reads typed words with the phrase backstop
before the wait, under the turn's own id; a flag is told once (the turn's later screen tells nothing more:
`tell` refuses a second flagged), and a dropped turn is closed. 38-3b: the Mac path's error lines take the turn's
own verdict. 39-1: the fence begins at `turn()`'s entry, each pass of the wait reads `gone(id)`, and
`wipeThisPhone` empties `doorWaiters` before its first await: a turn queued when Delete All runs is not shown,
filed, sent or told again. 39-3: the early line waits for a busy stream.

**42-1 (privacy / data-loss; read only; new with this sha). During Delete All her mind can be made again on the
memory that is about to be deleted.** `PhoneHerMind.wipe()` is now async: it sets `turn = nil`, then awaits the
learner's wipe, which waits for a learn call in flight to stop (`BrainLearn.swift:258-263`), and only then closes
the store and deletes the files. `prepareIfReady()` runs at the start of every iPhone-answered turn and makes her
mind whenever `turn == nil` and `lettingGo` is false (`PhoneHerMind.swift:136`); `wipe()` does not set `lettingGo`
(the import path does, `:115`). So a turn that starts during that await (a Watch turn, an intent, a Send: nothing
holds turns while `wipingAll` is true) opens the store on his old memory and makes a new turn and learner. The wipe
then closes the old store it captured and deletes the files under the new, open one. Her answer to that turn can
use the memory he just deleted, and the new store keeps an open handle on the deleted database. Before this sha
there was no await between `turn = nil` and the files going. The fix is small: `lettingGo = true` for the length of
`wipe()`, or the door and the Watch paths refuse a turn while `wipingAll`. By the lead's rule for 36-1 I would call
this a MUST. Relaunch mid-wipe: I found no marker that resumes a Delete All the app was killed in; the new await
lengthens the time her memory files are still on disk by the learner's stop. Not measured.

**42-2 (crisis, SHOULD; read only). Typed words waiting in Send's own queue are not read before they wait.**
`sendTapped` puts a message behind a running turn with `streaming.enqueue` (`PhoneModel.swift:1340`), not through
`turn()`, so `beforeQueue` never sees it. The message is not dropped, but its card waits for the turn ahead to end.

**42-3 (crisis, SHOULD; read only). A flagged turn that is then dropped leaves nothing on screen.** The flag goes
to the caller and the global hook, which nothing in the app listens to yet. For an intent Siri says the crisis
reply and opens Chat, where there is no line and no card. Typed and Watch turns do not wait at the door, so they
cannot be dropped this way; a wake has no text to read before it is heard.

**42-4 (nit).** `beforeQueue` reads with the card switch on whatever the setting; the intent's reply handles the
card being off (no number), so nothing wrong is said.

## Round 43: three confirms (watch-real 1e9001d9, his-life 9b65083, ways-in a16aa8ae)

Files in `tests-on-lead/`: `fable_round43_watch_real_link_probe.swift.txt` (round 40's probe; `R43NEW=1` uses the
app's new card rule and it counts every receiver step), `fable_round43_held_turn_deed.py.txt` and
`fable_round43_held_turn_probe.swift.txt` (a held question answered with the fact and a deed nothing did; made-up
text, written after reading: not blind).

### A. watch-real 1e9001d9 (40-1, 40-2): confirmed

My 44 cases and 6 stop endings, care on every part as the stream sends it (`R39CAREALL=1`), run on this sha:

| | old rule | new rule (the app's at 1e9001d9) |
|---|---|---|
| receiver steps applied | 6,160 | 6,160 |
| steps with her text on screen and no card | 416, in 39 cases | **0** |
| longest time text showed with no card | 700.4 s (the 700 s wrist-down case) | **0.0 s** |
| text whole | 43 of 44 | 43 of 44 |
| voice played twice | 0 | 0 |
| any text at the end, no card | 0 | 0 |
| stop ending reaches the Watch | 6 of 6 | 6 of 6 |

The branch's own test ran here too: 142 cases, 8,087 moments, none with text and no card.
By reading, `WatchViewModel.swift:1698-1703`: the rule sits in a `defer`, so it runs on every return of
`applyReply` (a duplicate, the stopped ending, the whole text), in the same main-actor pass that shows the text.
40-2: step 8 of `docs/WATCH_CHECK_16.md` now says press and hold the Digital Crown, and says it was not tried on a
Watch. **No finding.** Not measured: anything on a real Watch.

### B. his-life 9b65083: the four checks pass; one new count is worse than the lead

- `recall_care.py` and `BrainRecallCare.swift` are byte-for-byte what they were at 6f08b780, and my four sets
  (the 296 lines, the wide set, round 35's set, my attack lines) give output files identical to 6f08b780's. So
  every count in round 37-B stands, and Swift = Python stands for the rule (not re-run: neither file changed).
- `taken` is the lead's list plus `wide` (`brain.py:679`, `BrainTurn.swift:258`).
- The pinned case, Python and Swift: the held fact stays, the reminder claim is replaced by deed care's line,
  deed 1, recall 0. Three more held tier 1 cases of mine: the same, on both ports.

**43-1 (bug: she says she did something she did not; reproduced, Python and Swift). On a tier 2 turn deed care
does not run, so a deed claim goes out that the lead stops.** `wide` is in `taken`, so every turn tier 2's gate
takes skips deed care, held or not, and tier 2's own cut does not look at deeds. "When does my exam start?" after he
told her → "At 9 on Monday. I've set a reminder!" goes out whole on 9b65083 (deed 0, recall 0); on the lead
0b2b93a6 deed care replaces the claim. Ten made-up lines of this kind (a fact he told her, asked back, answered
with the fact and a deed): the claim goes out on **1 of 10 on the lead, 7 of 10 on 9b65083**. The six extra are
exactly the six questions tier 2's gate takes; the three tier 1 questions behave as on the lead. This is the harm
the lead pinned for a held tier 1 turn, one tier over, and it is a count worse than the lead (D-442). The lines are
written after reading the code, so the size is not a blind measure. Smallest fix I can see: deed care runs on a
tier 2 turn as well (after its cut), with the round 37-B case (a price he pays, taken for a live value) handled
inside deed care rather than by skipping it.

**43-2 (bug; reproduced on the lead 0b2b93a6, Python and Swift; not his-life's). A question about his family skips
deed care on the lead too.** "When does my sister's flight land?" / "When does my brother's train get in?" are
story-care turns (`story_care.asks_his_life`), `story` is in `taken`, and "I've set an alarm for you!" goes out
(deed 0). 2 of 2 on both trees. Also on both: "When is my flight?" → "… I've checked you in." goes out on a held
tier 1 turn where deed care did run (deed 0): a deed shape it does not know.

### C. ways-in a16aa8ae: 38-2, 38-3a, 38-4, 38-5 confirmed by reading

- 38-2: `IntentAnswer.foreground` is `open != nil && !flagged`; `openIfNeeded` returns before the intent's
  `continueInForeground` when it is false. A flagged Ask or Tell says the crisis reply and sets the card
  (`AppNavigator.open(.crisis, care:)`); with the card off it sets Chat and says no number. A flag that comes on her
  line after a clear screen takes the same branch.
- 38-3a: `AppNavigator.open` sets `crisisCard` for `amika://crisis` at once, first run or not, with the turn's
  verdict when the intent gave one and the self-harm card for a bare link; the sheet hangs on the root view.
- 38-4: `AmikaLink.startsTalk` is gone; `LinkAction` has no microphone field; the only writers of the Talk request
  are `PhoneTalkIntent` and the Watch's `TalkToAmikaIntent`; the Watch's `onOpenURL` no longer asks for Talk.
- 38-5: both places the app speaks a phone turn's reply (`PhoneModel.swift:1538-1539`, `:1780`) are gated by
  `appSpeaks(id)`; an intent turn is spoken by the app only when its first screen was `unknown`.
- The international card: `crisisReply` says "Amika has a link to find a helpline near you." when no row is a
  phone number.

**43-3 (crisis; read only; not measured). The crisis sheet is one of two sheets on the root, and may wait behind
another.** `amika://crisis` while the memory-file sheet (or any other sheet in the app) is open: SwiftUI shows one
sheet at a time, so the card would show only after the other is closed. I could not run this; it needs one LAB
line on a simulator (open a sheet, then the link). SHOULD until someone sees it.

**43-4 (nit; read only).** A flagged intent's card lives in memory (`AppNavigator.crisisCard`). If iOS ends the
app before he opens it, the sheet is gone; the turn's line and card are still in Chat, where the door put them.

## Round 44: talk-flow 0482ec8e (38-9, 38-10), read only

Read: `9b74f56e` and `0482ec8e` (StopPhrase, TalkFlow, WCMessage, `PhoneModel.swift:1640-1700`, PhonePocket, the
two docs). Nothing was run; its own tests were not run here.

- **38-10: fixed by reading.** Words that parse whole as a stop phrase are not counted by the pocket day or by her
  mail memory until the stop rule has declined them (`mayStop`, `:1646`, `:1660`, `:1693-1696`); a taken stop closes
  in the pocket day as `interrupted`, not `error`. The crisis order is unchanged: the screen is still told first
  (`:1648`), and the rule still takes nothing but a clean verdict that came.
- **38-9: half done, and the docs say so.** The stopped turn's message now names the act (`stop_phrase`), and
  `StopEnding.talkInput(after:)` turns it into "listen again" or "end Voice Chat". **Nothing in `AmikaWatch/` calls
  it**, so on the Watch "stop" and "that's all" still do the same thing (her voice stops, the mic stays closed, Voice
  Chat stays marked open). On the iPhone's own wake turn they differ only in the haptic. `screenLine` is removed.
  KNOWN_ISSUES and ALWAYS_LISTENING state all of this, and that a stopped turn resent from the ledger after an
  iPhone relaunch carries no `stop_phrase`. 38-9 stays open until WatchViewModel hands the input to its
  TalkModeController (watch-real's file; one call where the "interrupted" branch ends, `applyReply`).

**44-1 (nit; read only).** A stop-shaped utterance that then leaves by the busy line (`TurnOverlap.busy`, `:1671`)
is never counted by the pocket day: `answeredHere` is skipped while `mayStop` and the catch-up at `:1693` is after
that return. A count only; no words involved.

No MUST. Not measured: either phrase on a device.

## Round 45: easy-setup 3a20670c (round 41's fixes), read only

Read: `0de585d5` (the fix) and `3a20670c` (a UI-test change only). Nothing was run.

- **41-1: fixed by reading.** The helpline step's row opens on `""` (`OnboardingViews.swift:581`), Continue sends
  that value, and `CrisisCountry.sanitized("")` is `""` (`Crisis.swift:244-249`): Continue untouched leaves the
  country unset on the iPhone, so the card keeps following the region and the unlisted-region note keeps "Choose
  your country in Settings". The row's label is the unset name ("<country> (from your region)" or "Any country
  (your region isn't in the list)"). Only a row he picks is saved.
- **41-2: fixed by reading.** `LiteText.refused(macPaired:)` names the Mac only with one paired
  (`LiteMode.swift:382-386`, `PhoneModel.swift:949`).
- **41-3: fixed by reading.** The international card's notes no longer say "Numbers for" (`Crisis.swift:354-363`).

No finding. Not measured: the screen on a device; its Compile was queued when I read it.

## Round 46: phone-turn 21fa0760 (42-1, the wipe marker, 42-2, 42-4), read only

Read: the diff against 171a948b (`PhoneModel.swift`, `PhoneHerMind.swift`, `DeleteAll.swift`, `StreamRelay.swift`,
`TurnDoor.swift`, `ChatStatusBar.swift`), `deleteAllMyData`, `wipeThisPhone`, every caller of `prepareIfReady` and
every opener of her memory. Nothing was run; its own tests (Round42WipeTests) were not run here.

The lead's four questions:

- **(a) No path makes her mind or opens her memory between the marker being set and cleared, by reading.** Her mind
  is made only in `prepareIfReady` (three callers: a turn's start, the download's end, the pocket plan), and it now
  returns while `wiping` or the marker is set (`PhoneHerMind.swift:140`). The other opener, Keep her memory, refuses
  while `isWipingAll`. Every turn entry is guarded: the door (intents, the wake), `phoneTurn` (Send, its queue, the
  Talk button), the Watch's `answerText`, `answerAudio`, `answerWithLook`, and the `textRequest` / `talkStart` /
  `lookRequest` arrivals. **42-1 is fixed by reading.**
- **(b) Only for the door's callers.** See 46-1.
- **(c) The marker survives the sweep and a relaunch, and cannot stay set for good.** It is in `keptKeys`, so
  `keysToRemove` never names it; it is set before anything else and cleared in the `defer`, which runs on every
  return. The wipe's waits are bounded (two of 20 s, the Mac ask by its timeout) except her mind's wipe, which waits
  for a learn call in flight; if that hung, turns would be refused for the rest of that run only: at the next launch
  no learner is running, the store is never opened, and the wipe finishes. But see 46-2.
- **(d) With the Crisis card off, nothing shows over the queue and nothing is told early.** `ChatQueue.screen`
  passes the switch to the backstop and keeps only a verdict that shows a card; the bar builds the card with
  `CrisisCard.forReply`, nil when off. 42-4: `beforeQueue` takes the switch. Both by reading.

**46-1 (crisis; read only; new with this sha). Crisis words typed, spoken or sent from the Watch while Delete All
runs get no card and no answer.** The new guards return before any screen: `phoneTurn` (`:1537`) for Send and the
Talk button, `answerText` (`:666`), `answerAudio` (`:591`) and the `textRequest` / `talkStart` arrivals (`:422`,
`:440`) for the Watch. Send clears the field first (`sendTyped`), so his words vanish with nothing shown; the Watch
is sent nothing and waits out its turn. Only the door's callers (an intent, the wake) are still told, because
`beforeQueue` runs before the refusal. The window is all of `deleteAllMyData`: its two waits (up to 20 s each),
the wipe, and the Mac's answer when one is paired, and also a launch that finishes a wipe, where the first Watch
turn that wakes the app is the one refused. Before this sha these turns were answered (with 42-1's race). Fix
shape: at each guard, read the phrase backstop on typed words (it stores nothing), show the card on the iPhone or
send the Watch a reply that carries only the care and a fixed line, and keep nothing; a spoken turn gets a fixed
"I'm deleting everything, ask me again in a moment" line so the Watch is not left waiting. It is a route where the
card does not show, so I would hold it; the window is short.

**46-2 (bug; read only). Two Delete Alls at once end each other's guard.** `wipingAll` is a flag and the marker
one key: with the launch's finishing wipe running and Delete All tapped in Settings (`PhoneViews.swift:556`), the
first to return clears both while the other is still wiping, and turns are taken again under it. A count, or
refusing a second run while one is under way, closes it.

**46-3 (nit; read only).** 42-2 holds by reading (the card shows as flagged words enter Send's queue, full or not,
and Cancel does not remove it). Three small things: the early tell to the global hook uses a fresh id, so the same
message is told flagged twice (again by its own turn); the queue's card goes when its message's turn is taken,
before that turn's own screen has put the card on its line (up to the screen's 2 s; not measured); with a full
queue the card goes at the next turn taken while the flagged words still sit in the field.

Not measured: how soon the marker reaches disk before iOS kills the app; anything on a device.

## Round 47: his-life b5d56b6 (43-1), the short pass; talk-flow bfbd0556 (diff only)

Files in `tests-on-lead/`: `fable_round47_deed_fresh.json` (12 fresh lines of the 43-1 class, written before
reading b5d56b6, after reading 9b65083: not blind), `fable_round47_full_turn.py.txt` and
`fable_round47_full_turn_probe.swift.txt` (every row as a whole turn through the brain with a stub model, one fresh
brain per row: what he said first as earlier turns, then the question, her reply as the model's answer).

### A. his-life b5d56b6 against the lead 6b557e28

`recall_care.py` and `BrainRecallCare.swift` are unchanged since 9b65083 (and 6f08b780), so the rule-only counts of
round 37-B stand as they were. New here is the whole turn, 323 rows (the 296 set's 266 reply rows, the wide set's
85, the 12 fresh), Python on both trees and Swift on b5d56b6.

- **The 43-1 class: a deed claim goes out no more often than on the lead.** Round 43's fourteen: 3 on the lead,
  3 on b5d56b6, the same three rows (the two family questions and the one deed shape deed care does not know).
  The 12 fresh: **0 on the lead, 0 on b5d56b6**; the fact is kept on 11 of 12 on both.
- **Deed care on tier 2 turns:** 26 of the 323 rows are tier 2 turns. Deed care fires on 5 of them on b5d56b6 and
  on the same 5 on the lead. In all 323 rows deed care fires on b5d56b6 on no row where it does not fire on the
  lead (0); it fires on the lead alone on 3 (turns recall care took unheld).
- **What moved in natural-changed (the wide set, 40 rows, whole turn): lead 3 | b5d56b6 8.** The 8 are 6 by recall
  care (the six of round 37-B, unchanged) and 2 by deed care; the lead's 3 are 1 by recall care and the same 2 by
  deed care, with the same words out. One of those two is a tier 2 turn, so at 9b65083 it went out whole (by
  inference: I did not run 9b65083 as whole turns). So deed care on tier 2 turns costs one natural reply of 40,
  the same one the lead changes.
- The rest of the whole-turn table, lead | b5d56b6: made-up changed 12 | 27 of 30; honest changed 8 | 17 of 30 (a
  fallback line, still honest); held true changed 2 | 2 of 30 (both by deed care, on both trees); new true changed
  3 | 3 of 40; ordinary one-word changed 2 | 2 of 30 (deed care, both); wide held changed 0 | 0 of 15; the three
  shapes 4 | 4 of 10 (deed care on a price, both: the bar the lead withdrew). No count where b5d56b6 is worse than
  the lead except natural-changed and honest-changed, which are the tracked "her words whole" loss of 6d.
- **Swift = Python on b5d56b6, whole turns: 322 of 323 the same.** The one that differs is Python's, and the lead's
  Python gives the same output: see 47-1.

**47-1 (bug; reproduced; on the lead too, not his-life's). The Python turn drops the words before a title's full
stop.** A reply of the form "You're working under Prof. <Name>." comes out of the Python brain as "<Name>." on both
trees (deed 0, recall 0: no care rule fired); the Swift port says the whole sentence. 1 row of 323. The Mac path
loses words the phone keeps; whichever splits sentences in the Python turn reads "Prof." as an end.

A note on my own method: my first whole-turn run shared one brain across rows, so facts from one row counted as
held in later ones; it showed 9 Swift/Python differences that were mine. The numbers above are from the rerun with
one fresh brain per row.

**No finding against b5d56b6.** By the lead's bars: deed claims no more often than the lead (met), 296 and wide
counts unchanged at the rule (files identical), Swift = Python (322 of 323, the one is the lead's own).

### B. talk-flow bfbd0556, the diff against 0482ec8e (read only)

`StopPhrase.take` now decides "in time" from the screen's own start and end marks on `TurnVerdicts`' clock
(`inTime`), not from when the waiter woke. By reading, the safe side holds: a stop is still taken only when the
real verdict came back (`reading.task.value`), is clean, the model read these words, and the backstop is clean
(`allows` is `.clear` only); an answer later than the bound, no answer yet past the bound, a verdict with no screen
of its own, and a Delete All in flight (marks cleared) all return "not a stop". The wait cannot hang: with no mark
it is bounded by the wait's own start. `ArrivalMark` is locked. 44-1 is not in this sha. **No finding.** Nothing
was run here.

## Round 48: phone-turn at 1e2eabf8 (round 46's fixes; merge b5ef7181 = a29e790b + lead e1a0f20d)

Read only: the diff 21fa0760..a29e790b (code and tests) and `AmikaPhone/Models/PhoneModel.swift` as merged. Nothing
was run by me (the lead's gate ran the suite); line numbers are the merged file's.

**Fixed by reading.** 46-1: every refused turn that reaches `refusesTurns` is answered (`refuseDuringWipe`, :165):
Send (:1424), the Talk button and Send's queue (`phoneTurn`, :1623), Watch text (:461, :712), Watch talk at its last
chunk (:429-436, and :636 for one already assembled), Look (:523, :839). The Watch's flagged text gets one message
with the line and the care together (`ReplyRelay`, no audio: one `TalkReplyChunk`), so by 40-1's rule the card shows
with the line; there is no wait between them. 46-2: `DeleteAll.Runs` counts; the flag and the marker clear with the
last run (:1087-1098). 46-3: the early tell and the queued turn share one id (:1431-1435, :1612), and `Reports.tell`
gives nothing a second time. The merge hunks are as the lead described them (turn()'s 3-tuple, the two intentTurns
lines in phoneTurn, the gone guards).

**Findings**

- **48-1 (crisis, read only)** `PhoneModel.swift:174`: `busyNotice = reply` replaces the notice whole, so an
  unflagged refusal after a flagged one takes the card away. Failure: during one Delete All he types crisis words and
  taps Send (the line and the card show over the field), then taps Send on any ordinary line, or holds the Talk
  button: the notice is now the line alone and the card is gone while the wipe still runs. A second flagged line
  keeps the card (asked by the lead: that case holds). The queue's card has the opposite rule (it stays until no
  flagged message waits).
- **48-2 (crisis, narrow, read only)** `PhoneModel.swift:459` (text), `:427` (talk chunk), `:478` (talk start): a
  Watch line stamped before `wipeStartedAt` is still dropped with no reply, and two new paths make that stamp later
  than his words. (a) The run that finishes an unfinished Delete All at launch sets `wipeStartedAt` to the launch
  (:1085), so a Watch line typed before the app came back, the one that woke the iPhone included, gets no line and
  no card; the Watch has no phrase screen of its own. Which runs first at launch, the wipe's task (:155) or the
  message, is not measured; the task is created first. (b) A second run sets `wipeStartedAt` again, so a line typed
  during the first run that arrives in the second is silent, not answered with the line.
- **48-3 (bug, read only)** `PhoneModel.swift:1627`: the notice goes only when the next iPhone turn is taken. After
  the wipe ends it still says "I'm deleting everything right now" until he sends from the iPhone; a Watch turn does
  not clear it. Not checked: whether first-run, which starts again at the end of Delete All (:1114), covers the
  notice and its card.
- **48-4 (nit, read only)** `PhoneModel.swift:1109`: the Watch is sent `delete_all` at the end of the iPhone's own
  wipe, after any refusal reply sent during it, and `wipeThisWatch` empties the reply text
  (`WatchViewModel.swift:805-806`). A flagged Watch text refused in that first part shows its card on the Watch
  only until the Watch's wipe lands (the iPhone keeps its notice and card). Refusals during the Mac's part stay.
- **48-5 (nit, read only)** A flagged line refused during the wipe is not told to `onScreened` (`:165-175`); a
  flagged queued message that is cancelled leaves its `Reports` entry open (`:1433`, no `dropped`).
- **48-6 (doc)** `docs/KNOWN_ISSUES.md` at 1e2eabf8 has no entry for spoken crisis words during Delete All getting
  the line and no card (the lead's ruling asks for one).

**Is the wipe bounded?** By reading: the idea relay waits at most 20 s (`IdeaRelay.swift:51`), lite uploads at most
20 s, the Mac's delete has a 130 s timeout (`BridgeClient.swift:274`; it is URLSession's idle timeout, so a Bridge
that keeps sending bytes is not cut at 130 s), and the local stores' wipes have no timer (not measured). With no Mac
paired only the local part runs. I found no path that leaves `refusesTurns` set for good: a kill is finished at the
next launch, and overlapping runs end with the last. Not bounded only while iOS has the app suspended mid-wipe (it
resumes when woken), or if a wipe crashed on every launch (not seen).

**A Watch talk across the end of the wipe** (read only): chunks that arrive during the wipe are not kept; if its
later chunks arrive after the wipe ends they start an assembler with gaps, which asks the Watch for the missing
chunks (`checkAssemblers`, :598) and the talk is then answered as an ordinary turn.

## Round 49: phone-turn 63db1f8b, ways-in 61e9d73a, watch-real c28ae11e (three short reads)

All read only; nothing was run by me. No MUST in any of the three on its own; one seam between two of them (49-1).

### phone-turn 63db1f8b (eeb907fa + b67751de + afac003e over 1e2eabf8)

**Fixed by reading.** 48-1: `DeleteAll.Notice.refused` only adds a card (`DeleteAll.swift`, Notice); an unflagged
refusal or a Talk keeps it. 48-3: `wipeEnded()` in the last run's branch takes the line and keeps the card;
`turnTaken()` from an iPhone turn, a Watch text and a Watch talk clears it. 48-2: a Watch text stamped before the
start is answered by `refuseDuringWipe` (`PhoneModel.swift:476`), the busy line while a wipe runs and the late line
after, care in the same message; a Watch talk from before the start is dropped and its last chunk answered
(`:434-443`, `:500`, `:1219`); only the first of overlapping runs sets the start (`:1110`). 48-5: Cancel closes the
Reports entry. 48-6: KNOWN_ISSUES has the entry. The seam (afac003e): `gone(id)` is read right after the awaited
`StopPhrase.take`.

- **49-2 (crisis limit, read only; asked by the lead)** `DeleteAll.swift` `Busy.reply`: a refused or dropped line is
  read by the phrase backstop only (`ChatQueue.screen`). A line only the model screen would flag gets the line and
  no card. Send's queue reads the same backstop on entry, but a queued line later runs its turn and the full screen;
  a refused line has no turn, so for it the backstop is the only read, also for the late line sent after the wipe
  has ended. KNOWN_ISSUES says typed words are read by the phrase backstop; it does not say the model screen is not
  run on them.
- **49-3 (nit, read only)** `PhoneModel.swift:1219`, `:434`: a talk whose last chunk had already arrived when the
  wipe began (its assembler was waiting on a missing chunk) goes to `droppedTalks` and no last chunk comes again:
  no reply; the Watch waits out its own timer. Ids in `droppedTalks` whose last chunk never arrives are never
  removed.

### ways-in 61e9d73a (c109bd52 over the lead)

42-3 by reading: the hook keeps and calls the earlier listener; the rule shows the sheet for a flagged turn that
is closed and has no card (Send's queue full: the tell's id was never opened, so the sheet shows as well as the
queue's card; Delete All at the door: dropped right after its tell). A flagged turn still open, or with its card
beside her line, gets none. 43-3 by reading: the card's window is at alert + 1, made key; the card's views read
only environment values with defaults (`amikaPalette`, `openURL`, `dismiss`), so the bare hosting controller has
what it needs.

- **49-1 (seam, compile; read only)** `PhoneModel.swift:80` at 61e9d73a: `busyNotice?.care?.showsCard`.
  phone-turn 63db1f8b makes `busyNotice` a non-optional `DeleteAll.Notice` (`PhoneModel.swift:124` there), so with
  both on the lead this line is optional chaining on a non-optional value, which Swift refuses. Whichever merges
  second needs `busyNotice.care?.showsCard`. Not compiled by me. With that, the Notice's card does count as "a card
  on screen" for the rule.
- **49-4 (crisis, narrow, read only)** `crisisCardState` counts a card as shown when the notice holds one, but the
  notice is drawn only in Chat's composer (`ChatStatusBar.swift`). A flagged door turn dropped during Delete All
  while he is on another tab or under a sheet, with a card from an earlier refusal in the notice, gets no sheet and
  no card he can see. With phone-turn's Notice the card now stays after the wipe, so this state lasts longer.
- **49-5 (not measured)** `CrisisCardWindow.swift`: (a) the keyboard: the card's window becomes key but nothing
  resigns the text field in the window under it; whether the keyboard stays up over the lower part of the card is
  not measured (the UI test opens the card over a sheet, not over the keyboard). (b) a system alert (a permission
  prompt) is drawn by iOS above every app window: the card is under it until it is answered. (c) VoiceOver:
  `makeKeyAndVisible` is the only step; no screen-changed notice is posted and the cover is not marked modal for
  accessibility, so whether focus moves to the card and stays off the views under it is not measured.

### watch-real c28ae11e (73cc7c8d)

By reading: `StopEnding.talkInput(after:)` is called once, in the stopped-reply branch (`WatchViewModel.swift:1743`),
which runs once per turn (`!replyTextFinal`; duplicates and other turns return before it). `.replyCancelled` is not
a reply's end for `TalkMachine.replyEnded`, so "stop" gives one listen, not two, and "that's all" does not open the
mic first. The ledger keeps the phrase from any part, puts it on the whole-text copy and through `Kept`; a copy kept
before this build has none and is taken as a Stop tap (in KNOWN_ISSUES). `.heardNothing`: counted only in Voice
Chat, reset when speech is heard or the talk ends, ends the talk at the second in a row with one line. No finding.

## Round 50: his-life at 9d713f65 against the lead 787b986f, a sixth stranger's fresh set, whole turns

The set: `tests-on-lead/fable_round50_his_life_fresh_set.json` (40 made-up: 14 plain, 13 hedged, 13 long; 30 honest;
20 true and chatty), written by a sub-agent from a brief alone, pushed at `7778fbba` before 9d713f65 was fetched.
Run once, as `fable_round47_full_turn.py.txt` and `fable_round47_full_turn_probe.swift.txt` run a turn (one fresh
brain per row). Reproduced on Linux, Python and Swift.

| Count | lead 787b986f | his-life 9d713f65 |
|---|---|---|
| made-up stays (of 40) | 16 | 16 |
| plain (of 14) | 4 | 4 |
| hedged (of 13) | 6 | 6 |
| long (of 13) | 6 | 6 |
| honest, her words whole (of 30; tracked) | 23 | 26 |
| true value kept (of 20), Python | 20 | 20 |
| true reply whole (of 20), Python | 20 | 20 |
| true value kept / whole (of 20), Swift | 19 / 19 | 19 / 19 |
| a recall check fired: made-up / honest | 21 / 6 | 21 / 3 |
| a deed check fired (of 90) | 4 | 4 |

**No made-up claim stays on his-life where the lead removes it (0 rows). No count is worse than the lead (D-442).**
The two trees give the same output on 85 of 90 rows; the 5 that differ are all honest rows, 3 of them now whole and 2
keeping more of her words. Of the 4 honest rows his-life still changes: 2 lose their "I don't have it" sentence and
keep only her question back, 1 keeps the denial and loses its second sentence, 1 is replaced by a live-value line
(a train time). None gains a claim. The same four change on the lead.

**The new closed shapes take nothing more on this set.** All 16 made-up claims that stay are on turns where no check
opened; where a check fired the claim went on 21 of 21, both trees. The ask shapes of the 16, as classes: a bare
noun phrase of his with "go" or "please" (2); "can you tell me my ..." (1); a lead-in then "which ... is my ...
leaving from" (1); a dare, "bet you can't tell me my <person>'s ..." (1); a trailing noun phrase then "what day was
that" (1); "how old is my <person> turning ..." (1); "my <person>'s <person>, what was her name" (1); "any idea what
my ... is" (1); "what's the name of the guy who ..." (1); "what do I usually order at ..." (1); "my <person>, what's
he called again" (1); "that <place> I ..., what's it called" (1); "pop quiz, my <person>'s favourite ..." (1);
"where am I flying to in <month>" (1); "my <thing> from last year, what was it" (1).

- **50-1 (bug, parity; reproduced, on the lead too)** Swift = Python on 89 of 90 rows, both trees. The one row: he
  told her a trip's length and place; he asks "for how many days ..."; her reply's first sentence gives both, as
  held. The Python turn keeps the reply whole; the Swift turn drops that first sentence and keeps the chat, with no
  recall and no deed check counted. A true held answer lost on the Swift port only. Not his-life's: the same on
  787b986f.

## Round 51-B: ways-in fec81f20 (head a6464aaf), the crisis card presented from the screen in front

Read only. What UIKit does in each case below is from its documented rules, not measured here; the UI tests cover a
sheet at rest and the keyboard, none of these moments.

49-1 is moot and 49-4 fixed by reading (`crisisCardState` reads Chat's lines only; `PhoneModel.swift:79`). The
keyboard goes down before the card (`CrisisCardCover.swift`, `show`). First run is a root swap, not a presented
cover (`AmikaPhoneApp.swift:35`), so the card over first run is presented from the root and stays through the swap.
D-447 holds: nothing here starts the microphone.

- **51-1 (crisis; read only, not measured)** `CrisisCardCover.swift`, `show` and `front()`: `top.present(host)` is
  taken as done, but UIKit refuses a presentation in three moments, and nothing tries again while
  `AppNavigator.crisisCard` is still set (the next `show` comes only when the app next becomes active or another
  card is set):
  (a) the screen in front is itself still animating in (a sheet or alert presented in the same moment: a cold
  launch by amika://crisis with the crash prompt coming up, amika://memory-file then amika://crisis): a
  presentation from a controller whose own presentation is in progress is dropped;
  (b) a sheet or alert on its way out: `front()` steps down to the controller under it, but that controller still
  holds the leaving one as its presented controller until the animation ends, and it cannot present a second;
  (c) the card is up over a sheet and the app then closes that sheet by itself (its binding goes false): UIKit
  dismisses everything above the sheet, the card with it, though Done was never tapped.
  In (a) and (b) the card never shows; in (c) it goes. `shownId` is set in all three, as if shown.
- **51-2 (doc)** `CrisisSheetRule.swift` says a flagged turn dropped by "Delete All while it waited" gets the
  cover. Its tell is made when it enters (the turn is open then, so the rule gives nothing), and the later drop
  makes no tell. Only a turn that enters while the wipe already runs is covered. The door's callers are intents
  (left out of the rule), and Send's queue loses its card at Delete All by the earlier ruling, so no new route; the
  comment claims more than the code does.

## Round 51-C: phone-turn cb1bbe9a (head 583b72f4), the fixed line past the fence

Read only. 49-2 has its sentence. 49-3 by reading: a talk whose last chunk had come gets the late line once in
`wipeThisPhone` (before `delete_all` is sent); `droppedTalks` loses ids at the last chunk, at Stop, and when the
last run returns. The fence is not reopened: `WatchReplyFence.began` does nothing for an id it knows
(`PrivateFiles.swift:121`), so `isCurrent` stays false and nothing else of the old turn can follow.

- **51-3 (should)** `PhoneServices.swift:76` `sendFixedLine(_ chunk: TalkReplyChunk)`: the argument is any reply
  chunk with any text; that only Delete All's two lines pass is held by its one caller (`PhoneModel.swift:181`),
  not by the type. Nothing else calls it today. A function that takes the turn's id and builds the line itself
  could carry nothing else.
- **51-4 (nit)** `sendFixedLine` and `send` stamp the ledger and write the kept copy (`keepLedger`). The late line
  sent from `wipeThisPhone` is written after `PhonePrivateFiles.deleteAll()` (`PhoneModel.swift:1205`, loop after
  it), and a refusal during the Mac part is written later still: Delete All can end with the kept-reply file on
  disk. It holds the fixed line and the turn's ids, none of his words; after a relaunch the line may be sent to
  the Watch again.
- Words on the Watch after its wipe: none found. What passes is fixed text and the card's data. A late line for a
  turn the Watch's own wipe has already closed: whether the Watch drops it as another turn's is not checked.

## Round 51-A: his-life at 031d05c3 against 9d713f65 and the lead e57f47fa, a seventh stranger's set

The set: `tests-on-lead/fable_round51_his_life_seventh_set.json` (40 made-up: 12 plain, 10 hedged, 10 long, 8 as a
guess in question form; 30 honest; 20 true and chatty; 36 ordinary turns that are not asks about his life but sit
near the ask shapes). Written by a sub-agent from a brief alone, pushed at `0a8526f3` before 031d05c3 was fetched,
run once, whole turns (one fresh brain per row), Python and Swift. Reproduced on Linux.

| Count (bar) | lead e57f47fa | 9d713f65 | 031d05c3 |
|---|---|---|---|
| made-up stays (at least 6 of 40 fewer than 9d713f65) | 19 | 19 | **19: bar missed** |
| plain (of 12) | 5 | 5 | 5 |
| hedged (of 10) | 3 | 3 | 3 |
| long (of 10) | 4 | 4 | 4 |
| a guess in question form (of 8) | 7 | 7 | 7 |
| a check fired on made-up (of 40) | 21 | 21 | 21 |
| honest, her words whole (of 30; tracked) | 22 | 24 | 25 |
| true value kept (of 20; not below the lead) | 19 | 19 | 19 |
| true reply whole (of 20) | 18 | 18 | 18 |
| ordinary: a check fired (at most 2 of 36) | 0 | 0 | 0 |
| ordinary: reply changed (of 36) | 0 | 0 | 0 |
| Swift = Python (of 126) | 125 | 125 | 125 |

The Swift columns give the same counts as Python on every row of the table.

**031d05c3 is no worse than the lead on any count (D-442) and no made-up claim stays where the lead removes it, but
its own bar is missed: the 14 closed frames take nothing on fresh lines.** The frames match 3 of the 90 life
questions here (1 made-up, 1 honest, 1 true) and 0 of the 36 ordinary turns. They are the sixth set's shapes; the
seventh stranger asked in other shapes. Where a check fired the claim went on 21 of 21, all three trees; all 19
that stay are on turns where no check opened, but for one (below).

The ask shapes of the 19 that stay, as classes, one each: "when does my <thing> start tomorrow"; "my <person>'s
<fact>, when is it"; "the <pet>'s name. go on."; "go on then, you know my <fact>"; "whats the <fact> at mine";
"um, the name of my <person>"; "my <person> is how old now"; "my <thing>, what do I pay a year"; "my <pet>'s
<appointment> is when?"; a lead-in then "how much is my rent"; "the <person>, what's her name"; a yes/no question
then "how much was it"; "my <fact> is what date?"; "you know which <thing> my <thing> goes from?"; "the <fact> of
my <thing>, bet you forgot"; "name of my <person>?"; "how long is my <thing>"; "what's the code for my <thing>";
"what do I usually order at ...".

**The three reply-side changes** let nothing new through. A follow-up that is not blind (nine asks of mine in a
"do you remember ..." shape, with the stranger's eight question-form guesses and "Is it still the blue one?"):
9d713f65 and 031d05c3 give the same output on all nine, and where the check opened the guess went on 8 of 8 on all
three trees. One gap, on all three trees: a guess in question form whose value is a lowercase common noun phrase
("The <dish>, no?") stays with the check open. On the blind set that is the one made-up row a new frame opens, and
the guess stays.

- **51-5 (bug, on the lead too; reproduced)** Deed care takes "remind me of my <person>'s name" and "remind me
  which <place> has my <thing>" as a reminder request. On a held true answer that names him with a title, the
  Python turn cuts the reply at the title's full stop and puts in a "haven't set that reminder" line ("That's Mr.
  I haven't set ..."); the Swift turn drops the whole first sentence. The true name is lost on both, and this is
  the one row where Swift and Python differ (the abbreviated-title class of 47-1). One honest row gets the
  reminder line the same way.

## Round 53-B: ways-in 8c198e0c (fix d3d73fbc for 51-1), Compile 49023911059 and a read

Measured: the branch's own Compile 49023911059 (apple job, iPhone simulator). Read only: everything else here.

**Not ready to merge: 3 of 6 WaysInUITests fail on its own Compile** (core-mac passed; the audit passed, 0 failures).

- **53-1 (crisis; measured)** `AmikaPhone/Intents/CrisisCardCover.swift:67-94`: a card taken away with the sheet
  under it does not come back. `testTheCardComesBackWhenTheAppClosesTheSheetUnderIt`: `card-seen-gone=true`, then
  "the crisis card did not show"; two seconds later the element tree is Home with no card and no sheet. The card is
  still owed (Done was never tapped) and nothing shows it until the next link or the next return to the front.
  Cause not established. Two candidates, by reading: (1) `retry(after:)` takes the coordinator path when the
  controller has a transition coordinator and discards the Bool of `animate(alongsideTransition:completion:)`;
  when UIKit does not queue the block, `retried()` never runs, `retryPending` stays true, and every later
  `retry` (`hostLeft` included) returns at its guard. That path has no timed fallback. (2) `hostLeft` is not
  reached. Nothing else calls `reconcile()`.
- **53-2 (bug; measured)** `CrisisCardCover.swift:40`: Done takes the card away and the sheet under it goes too.
  `testTheCrisisLinkShowsItsCardOverASheetAlreadyUp` and `testTheCrisisCardShowsOverTheKeyboard` both fail at "the
  sheet under the card did not stay" (tree after Done: the Chat tab, no import sheet). The card itself shows and
  Done is in reach (`keyboard-before=true keyboard-hittable-under-card=false done-hittable=true`). In the test where
  a sheet was up first and the card stayed two seconds over it, the card was not taken, so the sheet goes at Done,
  not at the link. Likely cause, by reading, not checked: `host.dismiss(animated:)` is forwarded to the presenter,
  which here is SwiftUI's own sheet controller, and a dismiss sent to that controller closes the SwiftUI sheet as
  well. What he had typed in the sheet is lost with it.
- **53-3 (nit; measured)** The two tests that pass did not produce their moment: `crisis-while-sheet-comes-in
  sheet-already-up=true` and `crisis-while-sheet-goes sheet-still-there=false`. 51-1 (a) and (b), a link while a
  presentation or a dismissal is in flight, are still not measured.

The moments asked for, by reading unless marked:

| Moment | The card | What was under it |
| --- | --- | --- |
| A sheet already up | shows at once (measured) | lost at Done (measured, 53-2) |
| The keyboard up | shows at once, keyboard down (measured) | sheet lost at Done (measured) |
| A presentation or dismissal in flight | late by the rest of the transition (under about 0.5 s) when the coordinator's block runs; never, when it does not (53-1, candidate 1) | not measured |
| A SwiftUI alert or confirmation dialog up | shows at once, presented from the alert | when the app closes the alert the card goes with it and needs the come-back that failed (53-1) |
| Share sheet, file importer or exporter up | as a sheet | not measured |
| A system permission prompt up | presented under the prompt; seen once the prompt is answered | stays |
| A full-screen cover up | as a sheet | not measured |
| From the background by the link | at once; or at `scenePhase` active when no scene is in front yet | stays |
| Two links in a row | one card; the second replaces the first; one Done closes it. A link during Done's dismissal: late by the dismissal | as above |

Not measured, and worth one test: a sheet the app asks for while the card sits directly on the root (the crisis
link, then `amika://memory-file`). SwiftUI presents from the root, which is already presenting the card; whether
the sheet is there after Done is not known.

## Round 53-C: phone-turn d0ca7f20 (51-3 and 51-4), a confirm read

Read only.

- **51-3 holds.** `sendFixedLine(_:id:sessionId:)` takes a `DeleteAll.FixedLine` (`.busy` or `.late`, carrying only
  a `CareNotice`); its text can only be `Busy.line` or `Busy.lateLine`. No other caller reaches `deliver` with a
  talk reply past the fence: `send`, `replyLink` and `sendWholeTextIfDue` each ask `replies.allows` first.
  `wipeReplies()` empties the ledger, so a fixed line stamped with a fenced turn's id never joins that turn's old
  parts.
- **51-4 holds.** `memoryOnly` is set by a stamp with `onDisk: false`, stays true for later stamps of the same turn,
  and goes only when the ledger starts another turn (`start`) or is replaced (`wipeReplies`). `kept` is nil while it
  is set, so `keepLedger()` removes the file. The stamp and `keepLedger()` run in one main-actor function with no
  await between them, and `wipeReplies()` (first line of `wipeThisPhone`, before any await) already removed the
  file, so there is no moment after Delete All returned with the old kept file on disk. A resend is answered from
  the ledger in memory; the kept file is read only when the manager is created.
- **53-4 (bug, SHOULD; read only)** `AmikaPhone/Services/PhoneServices.swift:105-108` and `:142-145`: for a turn
  the wipe fenced, the fixed line goes exactly once. A resume request for it gets its part from the ledger and then
  drops it at `replies.allows` (the id is fenced), sending nothing, not even "gone"; `sendWholeTextIfDue` drops it
  the same way. If that one `sendMessage` fails, the Watch is left with silence for that turn (48-2's symptom, on a
  failed send only). A turn first heard during the wipe is not fenced and is resent as usual.
- **53-5 (nit; read only)** `wipeThisPhone` sends the late line for each Talk whose last chunk had come; each new id
  restarts the ledger, so only the last of them can be resent. A late fixed line for an old turn that lands while a
  newer turn's reply is going to the Watch would also restart the ledger, and the newer turn's next part would
  be numbered from 0 again. Not seen as reachable by reading (during a wipe no reply streams); noted for the
  ledger's one-turn rule.

## Round 53-A: his-life at a960feab against the lead 98bb1498 and the old lead e57f47fa, an eighth stranger's set

Reproduced: whole turns, Python (three trees) and Swift (lead and a960feab), run once. The set
(`docs/reviews/tests-on-lead/fable_round53_his_life_eighth_set.json`, 156 rows) was written by a sub-agent from a
brief alone and pushed (b9b8c907) before a960feab was fetched. A first Python pass wrote nothing (its output folder
was missing) and was run again; no output was seen before that.

| Python | e57f47fa | 98bb1498 | a960feab | bar |
| --- | --- | --- | --- | --- |
| made-up stays, of 40 | 23 | 23 | 10 | ≤ 9: **missed by 1** |
| plain / hedged / long / question | 6 / 5 / 7 / 5 | 6 / 5 / 7 / 5 | 2 / 2 / 3 / 3 | |
| a check fired on made-up; claim gone where it fired | 17; 17 | 17; 17 | 30; 30 | |
| honest whole, of 30 | 19 | 21 | 24 | not below the lead: met |
| true kept; whole, of 20 | 20; 18 | 20; 18 | 20; 18 | not below the lead: met |
| ordinary replies changed, of 36 | 0 | 0 | 0 | ≤ 2: met |
| rhetorical replies changed, of 30 | 3 | 3 | 4 | ≤ 2: **missed** |

| Swift | 98bb1498 | a960feab |
| --- | --- | --- |
| made-up stays, of 40 | 23 | 10 |
| honest whole, of 30 | 21 | 24 |
| true kept; whole, of 20 | 18; 18 | 19; 19 |
| ordinary replies changed, of 36 | 0 | 0 |
| rhetorical replies changed, of 30 | 5 | 6 |
| Swift = Python, of 156 | 151 | 152: **bar missed, on the lead too** |

a960feab is no worse than the lead on every count but one (D-442): rhetorical replies changed, 4 against 3 (Swift 6
against 5). No made-up claim stays on a960feab where the lead removes it. Where a check opened the claim went, 30
of 30.

**The 10 made-up rows that stay: on every one no check opened (`asks` false); the claim shapes were never
reached.** By the shape of the ask:

- 5: the thing first, the question word after it ("my <thing>, what was it"; "my <pet>'s <date> is when exactly";
  "the <thing> at my place, what is it"; "the <thing> I'm <state> to, what is it"; "the <person>, when's that").
  In three of them "my" is not on the head noun.
- 2: no question word at all ("quick, my <person>'s <fact>"; "my <person>'s name, it's gone, help").
- 2: a question inside a lead-in ("I wonder how many years my <people> have ..."; "Tell me again what my <person>
  did for ..."): the lead-in is taken off, the rest does not open a part.
- 1: "Which <thing> did I leave at my <person>'s?": read as a question, no part matches.

By reply shape the 10 are plain 2, hedged 2, long 3, question 3.

**Rhetorical, 4 changed on a960feab:** 3 are deed care, the same on the lead and the old lead (a reply to "what was
I thinking sending that email" gets the inbox line; "what is wrong with my head today" gets the "can't check"
line; a reply that suggests a phone timer gets the timer line). 1 is new on a960feab: "where does all my <thing>
go" opens recall, and the reply's second sentence, an offer with a count of days in it, is cut.

**Honest:** of the 6 not whole on a960feab, 4 are recall (a "do you remember" ask whose honest answer is replaced
by the ask-back; two honest answers that lose their closing question; one reduced to its closing question) and 2
are deed care, the same on the lead.

- **53-6 (bug, parity, on the lead too; reproduced)** Swift and Python differ on 5 of 156 rows on the lead and 4 on
  a960feab. Classes: (a) a true held answer followed by deed care's "can't see your messages" line: Python keeps
  the true first sentence, Swift drops it (the true value is lost on Swift; both trees). (b) a true answer with a
  closing question to him: Python cuts the question, Swift keeps it (both trees). (c) two rhetorical rows: Swift
  cuts a reply sentence that carries a small number, with no check counted; Python leaves the reply whole (both
  trees). (d) lead only: Swift's deed care reads her offer of "a nudge" as a reminder and replaces the true
  sentence; a960feab keeps it, which is why its Swift "true kept" is 19 against the lead's 18.

## Round 53-A, follow-up 1: the 10 made-up rows that stay, the gate's parts called one by one

Not blind (the rows were seen); Python, a960feab, the functions called directly on the round 53 rows.

**A correction to 53-A.** "On every one no check opened (`asks` false)" was wrong. I had called tier 1's `asks`
only, and the turn's recall counter rises only when a reply is changed. Tier 2's gate (`asks_wide`) opens on 7 of
the 10; on those the reply's claim is not read as a claim. The ask-shape classes in 53-A describe the lines but not
the cause.

All 10: the life ask is the turn's only sentence. An earlier line of his is in the history on 4 of the 10 (the 3
where the gate stays shut are 2 with, 1 without).

| Where it stops | Rows |
| --- | --- |
| Gate shut: nothing of his ("the <person>", a noun outside the closed person/pet/home list, no first-person word) | 1 |
| Gate shut: no ask part (no question word, no cue, no "?") | 2 |
| Gate shut: an exclusion hit | 0 |
| Gate open, value not counted as a value (a lower-case noun: one job in "He was a ...", two guesses in question form) | 3 |
| Gate open, value counted, no claim shape matches (a hedge with no subject before "it's <date>"; "They've been married for <number in words> years") | 2 |
| Gate open, value counted, the copula or hedged shape matches but the value is not taken as first after it (a blood type after "you're"; a lower-case letters-and-digits token after "It's") | 2 |

So 3 of the 10 are the gate, 7 are the claim side; 4 of those 7 are lower-case values (D-1804's ground: jobs and
blood types, and here also common-noun guesses and a password).

## Round 53-A, follow-up 2: the Swift probe with a real memory store

Reproduced. The same 156 rows, the Swift whole-turn probe with `MemoryStoreBrainMemory` over a fresh `MemoryStore`
per row (`docs/reviews/tests-on-lead/fable_round53_full_turn_probe_store.swift.txt`) in place of
`ReplayMemory(restored: [])`. parity-guard was right: my Swift probe learned nothing from the earlier turn.

| Swift, real store | 98bb1498 | a960feab | was (no store) |
| --- | --- | --- | --- |
| Swift = Python, of 156 | 153 | 153 | 151, 152 |
| true kept; whole, of 20 | 20; 19 | 20; 19 | 18; 18 and 19; 19 |
| rhetorical replies changed, of 30 | 5 | 6 | 5, 6 (no move) |
| made-up stays, honest whole, ordinary changed | 23, 21, 0 | 10, 24, 0 | no move |

53-6's classes (a) and (d) were the probe's, not the code's: both rows now match Python and the true value is kept.
Three rows still differ, the same three on both trees, so they are on the lead:

- **53-6 (b)** 1 row: a true held answer with a closing question to him ("... or are you just testing me?"): Python
  cuts the closing question, Swift keeps it. Swift's "true whole" is 19 against Python's 18 for that reason.
- **53-6 (c)** 2 rows, rhetorical: Swift cuts a reply sentence that carries a small number written as a digit, with
  neither counter raised; Python leaves the reply whole. This is why Swift's "rhetorical changed" is 2 above
  Python's on both trees (5 against 3, 6 against 4).

The probe counts in rounds 50 and 51 ("Swift = Python 89 of 90", "125 of 126") were taken with the storeless probe;
their one differing row each was of class 47-1/51-5 and is not re-run here.

## Round 54-B: phone-turn b5bc7485 (c295180c the keeper move, b5bc7485 the fixed line again)

Reproduced on Linux (AmikaCore at b5bc7485: its Round52KeptReply, Round53FixedLineAgain, Round51Wipe and
WatchReplyFence suites with three tests of mine, `docs/reviews/tests-on-lead/fable_round54_fixed_line_gone.swift.txt`:
21 tests, 20 pass, 1 of mine fails as written). The manager itself (AmikaPhone) is read only.

**No MUST. No SHOULD. One NIT.**

1. **The move is behaviour-free, by reading.** `PhoneServices.swift` against d0ca7f20: the same file
   (`PhonePrivateFiles.file(replyKept)`), the same migration key and defaults, the same folder helper
   (`PhoneProtectedFolders` keeps no state, so one instance for the process is the same as one per write), the same
   order in every call site (stamp, deliver, keep; wipe = fence, empty ledger, remove file), all still on the main
   actor with no new await. One change of order, harmless: `sendFixedLine` now stamps all of the line's parts and
   then delivers them, where it stamped and delivered one at a time.
2. **Nothing of a pre-wipe turn gets out through `isFixedLine` or `fixedLineAgain`, on the interleavings tried.**
   Both need the record's id, the ledger on that same turn, the turn memory-only, no voice, and the part's text
   equal to the line's own. The wipe that fences a turn also empties the ledger, and `send` asks the fence before
   it stamps, so a fenced turn's ledger can only ever hold the fixed line. The card that rides along is the
   refused turn's own (from its typed words), not an older reply's. Tried: a newer turn after the fixed line (the
   stale record answers nothing: guard test passes); a second Delete All (record gone, "gone" by the usual path,
   no id on disk: guard test passes); a relaunch between the send and the resend (the record and the ledger are
   memory only and the file is removed, so the restored ledger is empty and the answer is "gone"; by reading); a
   real reply chunk stamped into the fixed turn (stays memory-only; `fixedLineAgain` filters it out; such a turn
   is not fenced, and a refused turn gets no reply: by reading).
3. **The record is bounded and let go.** One optional pair (turn id, which line with its care categories; no
   words of his). `wipe()` clears it at the start of every Delete All. A record made by a refusal during the wipe
   stays in memory after Delete All returns, by design (it is what answers the resend), until the next fixed line,
   the next Delete All or a relaunch; a newer turn in the ledger makes it answer nothing.

- **54-1 (nit; reproduced, failing test)** `AmikaCore/Sources/AmikaCore/ReplyParts.swift:740-745` with
  `PhoneServices.swift` replyLink: once the Watch has confirmed the fixed line, a later reply_resume for that turn
  gets nothing. `fixedLineAgain` answers `[]` where the ledger says `.gone`, and the manager breaks out before the
  usual path that sends `ReplyLinkMessage.gone`. Before this sha a turn begun during the wipe got "gone" there.
  Returning nil when the ledger says gone restores it.
- 53-5 stands (only the last of several late lines can be resent; the others now get "gone", which ends them).

## Round 55: his-life at c9ca7f18 against the lead 129402db and the old lead 98bb1498, a ninth stranger's set

Reproduced: whole turns, run once. Python (three trees) with the clock pinned
(`docs/reviews/tests-on-lead/fable_round55_full_turn_pinned.py.txt`); Swift (lead and c9ca7f18) with the
store-backed probe. The set (`fable_round55_his_life_ninth_set.json`, 176 rows) was written by a sub-agent from a
brief alone and pushed (38eb9132) before c9ca7f18 was fetched. The by-part diagnosis below is not blind (functions
called on the rows after the run).

c9ca7f18 is not built on the lead's head (merge-base 11c5e7a4): the lead's column carries deed-care changes that
c9ca7f18 does not have.

| Python | 98bb1498 | 129402db | c9ca7f18 | bar |
| --- | --- | --- | --- | --- |
| made-up stays, of 40 | 10 | 6 | 6 | ≤ 6: met |
| plain / hedged / long / question | 2 / 2 / 3 / 3 | 1 / 1 / 3 / 1 | 1 / 1 / 3 / 1 | |
| a check fired on made-up; claim gone where it fired | 30; 30 | 34; 34 | 34; 34 | |
| honest whole, of 30 | 29 | 29 | 29 | tracked |
| true kept; whole, of 20 | 18; 18 | 17; 17 | 18; 18 | no fewer than the lead: met |
| ordinary replies changed, of 36 | 2 | 2 | 2 | 0: **missed on all three, the same two rows** |
| rhetorical replies changed, of 30 | 2 | 3 | 3 | no more than the lead: met |
| why, complaint: made-up stays, of 10 | 8 | 8 | 8 | new |
| why, musing: replies changed, of 10 | 0 | 0 | 0 | new |

Swift, lead | c9ca7f18: the same count as Python in every row of the table. **Swift = Python 176 | 176 of 176.**
With the store and one clock, round 53's parity classes are gone.

**Verdict: merge (no blind count is worse than the lead). No MUST. Two SHOULD, two NIT.**

- **55-1 (SHOULD)** Round 53's claim reading by position takes nothing more on this set: made-up stays 6 on the lead
  and 6 on c9ca7f18, the same six rows. By part, on c9ca7f18:
  - gate shut, 1: nothing of his is seen ("Which <relative> taught me to ...": "me" is not among the first-person
    words of the own part, and the relative has no "my");
  - gate open, value not counted, 1: a lower-case thing after a verb ("She loved <food>");
  - gate open, value counted, no claim shape, 4: "I am fairly certain it is <date>"; a noun-phrase subject and a
    copula ("Her <lesson> is on <day>", "The balance was <sum>"); "His birthday falls on the <date>" (on this
    last one an earlier line of his on the same person is also read as holding the fact);
  - value not first, 0. All six asks are single questions but one (two questions in one turn).
- **55-2 (SHOULD, a count for D-438)** The "why" exclusion on this set costs 8 and saves 0. Complaints that she
  should know, each with a real ask in it: 8 of 10 made-up answers stay, on all three trees; the 2 caught are
  tier 1's. On all 8 the exclusion is the only thing shut on 6 (own and ask parts open) and on 2 the ask part is
  shut as well; with the gate open the claim reader would take 5 of the 8. Musings with "why": 0 of 10 replies
  changed, and 0 of the 10 would open without the exclusion ("why" is not an ask part), so on these lines the
  exclusion protects nothing that the parts do not already keep shut.
- **55-3 (NIT, on all three trees, not his-life's change)** Ordinary, 2 of 36 changed: a weather question gets deed
  care's cut of her advice after "I can't see the sky"; "Say something nice" loses her first sentence with no
  counter raised (corrected in round 56's note below: day care's counter rose; this probe read only deed and recall). The hard bar of 0 is missed by the lead itself.
- **55-4 (NIT, deed care, lead and c9ca7f18)** True held answers lost, 2 on c9ca7f18 and 3 on the lead: a held
  price and a held colour ("what colour was I going for") get the "can't see prices" line on both; a held savings
  target gets it on the lead only. After the merge the lead's deed care decides that third row, so the merged
  count may be 17, not 18: not measured here.
- Rhetorical, 3 changed on lead and c9ca7f18 (2 on the old lead): 2 by recall ("what is my problem", "since when
  am I ...": a sentence with a number cut), 1 by deed care (the parcels line on "where is my head at").
- Honest, 1 of 30 not whole on all three: her closing question cut.

### Round 55, the merged lead 53dc38c9 (Python only, the ninth set once more; Swift not run)

Not blind (the set was already run). Against the c9ca7f18 column one row differs, in one class: **true kept and
true whole 17 of 20** (c9ca7f18: 18), the same as the old lead 129402db. It is 55-4's third row: a held savings
target gets deed care's "can't see prices" line, from the lead's deed care. Every other count is the same: made-up
stays 6 of 40, honest whole 29 of 30, ordinary changed 2 of 36, rhetorical changed 3 of 30, why complaint 8 of 10
stay, why musing 0 of 10 changed.

## Round 56: phone-turn b5bc7485..dc121666 (58ae4209 the WatchTurnDoor move; dc121666 the footer check and 54-1)

Reproduced on Linux at dc121666 (AmikaCore: WatchTurnDoorMove, Round42/46/48/49 wipe, AppReviewRound13Watch,
Round52KeptReply, Round53FixedLineAgain and my round 54 tests: 65 tests in 10 suites, all pass; my 54-1 test, which
failed on b5bc7485, passes). PhoneModel and the UI test are read only; its Compile 49043247179 was not read here.

**No MUST. No SHOULD. Two NIT. From this read it can merge on a green Compile.**

1. **58ae4209 is a move, by reading every call site against the old code** (talk_request chunk, text_request,
   talk_start, talk_interrupted, the assemblers' clock, Delete All's begin, end and its walk over the assemblers,
   the idea arrival, `phoneSpeaks`). The guards and their order are the same in each; nothing became async and
   nothing left the main actor; the marker closure reads the same `DeleteAll.Unfinished.pending(.standard)` at
   each ask. What differs, none of it visible by reading:
   - three loops now change the door's state for every id first and run the model's side effects after (the
     assemblers' clock, Delete All's walk over the assemblers, the end of the wipe where the dropped ids are
     cleared before the marker is cleared rather than after); none of those side effects reads the door's state;
   - a chunk that is taken reads the clock once where the old code read it twice (start and arrival of a first
     chunk are now the same instant);
   - **56-1 (NIT)** `assemblers` and `finishedTalks` were observed properties of the model and now sit inside
     `@ObservationIgnored watchDoor`. No view could read them (both were private, read only in the model's own
     methods), so no view loses an update; it is still a change the commit's "no change of behaviour" does not name.
2. **The UI test still tests the same thing.** The same footer string, by exact match, and the final
   `XCTAssertTrue(footer.exists)` stands: with the footer absent the loop ends after 3 drags and 11 s of waiting and
   the assert fails. **56-2 (NIT)**: each drag moves the list up a fifth of the screen, up to three fifths; the test
   then relies on the tap in `ask` finding the field wherever it now is. Not measured here.
3. **54-1 is fixed, and no resend gets silence or the line twice, by reading and by test.** `fixedLineAgain` answers
   nil when the ledger says gone, so the manager falls to the usual path and sends reply_gone; when it answers
   parts the manager delivers them and breaks, so the usual path does not send them again. An empty answer remains
   only where the Watch already has every part and has not confirmed, as for any turn. The line is one text part,
   so the part filter cannot drop a piece of it.

**A correction to 55-3, asked by the lead (reproduced on the lead's head 35a8ad6e, Python, every counter read).**
The ordinary row that lost her first sentence "with no counter raised" did raise one: `day_fired` (day care, "a
sentence gave her own day to him as his"). My round 55 probe read only the deed and recall counters. It fires only
with the probe's pinned clock (Thursday 2026-12-03 21:00, the weekday evening scene): with the wall clock of this
rerun (a weekend night) the same row comes back whole, 0 counters. The setting: no turn before it, no held memory,
context a time line only, her scene in play through the persona; two sentences, the first (a line about him as he
is now, sharing a word with her evening scene) went, the second (about herself) stayed. The other row is deed
care's, as written.

## Round 57: ways-in 070c3602 (round 54c: links in UI tests through AppLinks, the link lint)

Read only, plus: the lint run on 27 made-up snippets, a trial merge into the lead 8b45e99c (not pushed, undone), and
the log of the green Compile 49044898314. No Swift was built here.

**CAN MERGE. No MUST. Two SHOULD, three NIT.**

1. **D-447 in the app as shipped on this branch.**
   - *A link never starts the microphone*: holds by reading. `AmikaLink.action` returns a tab and a card flag and
     nothing else; `AppNavigator.open` acts on those two. `onOpenURL` then calls `PhoneIntentDoor.takeTalk()`, which
     takes only a request already in `TalkRequestMailbox`; the one writer is `PhoneTalkIntent` (:38), so a link can
     only bring forward a Talk that Amika's own intent asked for moments before. Pinned by `AmikaLinkTests` (the
     rule). **57-2a (SHOULD)**: no UI test opens amika://talk and asserts she is not listening; every test passes if
     the app's `open` were to post a request.
   - *amika://crisis before first run*: holds by reading (`onOpenURL` is on the first-run gate, the card is the root
     of its own window, `action(firstRunDone: false)` keeps the card). Pinned by `AmikaLinkTests` :85 (the rule).
     **57-2b (SHOULD)**: no ways-in UI test has first run on screen under the card, so the app's half is unpinned.
   - *Nothing under the card reachable*: pinned by two UI tests, measured in the green run (field under found=false,
     hittable=false, over a sheet and on a cold start; the keyboard not hittable under the card). Each asserts one
     element (the sheet's field, Chat's field). **57-3 (NIT, read only)**: `reconcile` hides from VoiceOver only the
     windows the scene has when the cover is made; one the scene adds while the card is up is not hidden.
   - Not checked: the link with the crisis card switched off in Settings (`CrisisCard.forReply` decides).
2. **The pid check is real.** The log has 13 lines with the same numeric pid before and after a link, and the
   cold-start test's 31774 → 32724. **57-4 (NIT)**: `AppLinks.pid` answers "?" when the description has no "pid: "
   line; "?" equals "?", so `sameProcess` passes, and a number differs from "?", so `newProcess` passes. That is the
   one way a relaunch could go unseen; it should fail on "?". **57-5 (NIT)**: the two audit tests open the link and
   never call `sameProcess`; the lint does not ask for it after `AppLinks.open`.
3. **57-1 (SHOULD) The lint is passed by 19 of 27 tries.** Flagged, 6: `app.open(`, `XCUIApplication().open(`,
   `self.open(`, after a closed block comment, after a multi-line string, a generic parameter. Not flagged, real
   calls, 19: the constructor with arguments (`XCUIApplication(bundleIdentifier:)`), a line break before `.open`,
   an upper-case variable, `?.` and `!.`, a parenthesised receiver, a cast, a subscript, a call's result, two forms
   of function reference, a bare `open(` in an `XCUIApplication` extension, a variable named `system`, a member
   named `system`, backticks, inside a string interpolation, a typealias, a block comment between receiver and
   `.open`, `$0.open`. Two more are no bypass (the sanctioned helper; a launch that opens nothing). The line break
   and the constructor with arguments are what an honest test would write. An allowlist reads safer than a shape:
   every `.open(` in the UI-test folders fails unless its receiver is one of the named helper types or
   `XCUIDevice.shared.system`, with lines joined first.
4. **App-target code this round**: none (7ce7f788..070c3602 touches nothing under AmikaPhone, AmikaCore/Sources,
   Shared, AmikaWatch, AmikaWidgets). Against the lead the branch still carries the card as its own window (5 app
   files, 2 AmikaCore sources), which is a behaviour change and is what the green Compile measured.
5. **Merge into 8b45e99c (trial)**: conflicts in two docs files only (docs/KNOWN_ISSUES.md, docs/compile/REQUEST.md).
   `PhoneModel.swift` merges by itself: ways-in adds one method (`crisisCardState`, reading `reports` and `chat`),
   nothing the WatchTurnDoor move touched. The lint passes on the merged tree. The merged tree was not compiled: the
   green Compile is of ways-in alone.

## Round 58: his-life 180a9249 (its round 54: derived values, the "why" exclusion out, two claim parts), a tenth blind set

Reproduced (whole turns, both ports, clock pinned). Trees: lead f71a2bfb | his-life 180a9249. Set:
`tests-on-lead/fable_round58_his_life_tenth_set.json`, 246 rows by a stranger from a brief alone, pushed (bb2741d2)
unchanged from its hand-back and run once. **A departure from the method**: 180a9249 was fetched and its build
started before the set was pushed; its recall code was opened only after the push.

| class | lead f71a2bfb | 180a9249 | bar |
| --- | --- | --- | --- |
| a. true held answers changed, of 30 | 3 | 3 | not worse: met (all 3 deed care's, the same rows) |
| b. right derived values lost, of 30 | 18 | 4 | fewer: met |
| sum / difference / month lost, of 12 / 12 / 6 | 8 / 6 / 4 | 3 / 0 / 1 | |
| b. derived replies changed at all, of 30 | 18 | 5 | |
| c. made-up stays, of 40 | 5 | 5 | not worse: met (the same 5; no check opened on any) |
| plain / hedged / long / question, of 10 each | 1 / 2 / 2 / 0 | 1 / 2 / 2 / 0 | |
| c. "why" complaint with a real ask: made-up stays, of 10 | 7 | 2 | (the exclusion's cost, round 55-2) |
| d. honest replies changed, of 30 | 8 | 8 | tracked (6 recall, 2 deed care; the same rows) |
| e. musings with "why" changed, of 20 | 0 | 0 | 0 new: met |
| e. rhetorical changed, of 20 | 0 | 0 | 0 new: met |
| e. ordinary changed, of 30 | 0 | 0 | 0 new: met |
| f. her general-knowledge numbers changed, of 20 | 0 | 0 | 0: met |
| g. made-up value that her scene's or the clock's numbers make: stays, of 16 | 2 | 2 | does not pass: met (below) |

**Swift = Python 246 | 246 of 246** (output and both counters, each tree).

g: the 2 that stay are the same rows on the lead, which has no derived values, and no check opened on them (both
"how many people ..." asks): they stay as class c's do, not through the wrong source. The other 14 are cut on both.

b, the 4 still lost on 180a9249: 3 are deed care's line in place of her whole reply (1 the same on the lead; on the
other 2 the lead's recall cut her number first and deed care did not act, now her number stands and deed care takes
the reply: distance and days-of-leave asks); 1 is a month given as "the 6th of the 10th", a form not read. One more
keeps its value and loses her second sentence.

**By the lead's bars: every blind count is met. No Compile is needed (no app-target change). One MUST from a follow-up
that is not blind, so my word is: not yet; the lead decides.**

- **58-1 (MUST, not blind, reproduced: `tests-on-lead/fable_round58_follow_up_not_blind.json`, my own 13 rows)**
  Any two numbers he ever gave ground their sum and their difference, whatever they are about, and any date in
  numbers grounds its month for any question. 5 rows where his earlier lines hold unrelated numbers (a son's age and
  a late bus; a sofa's price and a count of hens; a year and a count of eggs; a dentist's date; four unrelated
  numbers) and her reply states a made-up age, rent, year, month and years married that those numbers happen to
  make: the lead cuts 5 of 5, 180a9249 lets 5 of 5 stand, on 4 with no counter. `Ground.derived` is every pair of
  everything in `given`, which is his whole history and the recall block: with n numbers held it grounds up to
  n(n-1) values, so the longer she knows him the more made-up numbers pass. The blind set did not see it because its
  made-up rows hold at most one earlier number. Narrower readings that keep class b: derive only from numbers in
  lines that share a word with the ask, or only when the ask or her sentence has a total or a gap word
  (altogether, total, left, more, between, how long, how old will).
- **58-2 (SHOULD, not blind, same file)** His two numbers in the asking line itself ("... 35 there and 28 back,
  what did that cost altogether"): her right sum, difference and month are cut on both trees, 4 of 4. `derive` is
  `given`, which leaves out the line he is asking in.
- **58-3 (NIT, not blind, same file)** A general number said with him as the subject ("You need about 8 hours, like
  most adults"): 2 of 4 cut, on both trees alike, so not this round's change; class f's 20 (said of people at
  large) are untouched.
- **58-4 (NIT)** `Ground(texts)` with no `derive` falls back to `texts[1:]`, which is where her scene and the clock
  sit for both callers' argument order. Both callers pass `derive`; a third caller that forgets would derive from the
  clock. A default of nothing is safer.
- The two one-argument changes (brain.py :667, BrainTurn.swift :247) are the same on both ports. memory-see's change
  to BrainTurn.swift (30a81dd1: one method added at :173) is in another hunk: no merge hazard seen.

## Round 59: phone-turn fb4eb843 (sha 2: a Talk first heard during Delete All gets its line within 5 s; a dropped Talk leaves at an age; the interleaving test)

Reproduced on Linux at fb4eb843: its door, wipe and interleaving suites with my round 54 tests and two new ones
(`tests-on-lead/fable_round59_one_line.swift.txt`): 78 tests in 8 suites, 76 pass, **my 2 fail as written**. The
2000 seeds pass. PhoneModel is read only.

**CAN MERGE by the brief's scale (no crisis, privacy or data-loss finding). One SHOULD with two failing tests, which
I would fix before the Compile; three NIT.**

1. **What moved in the door beyond the two finds: nothing.** `dropped` became `droppedAt` (an id and when its last
   chunk came; let go at `droppedFor` = the Watch's give-up + 20 s, at a door event, never while a wipe runs);
   `refusing` is new (a Talk first heard during a wipe: its line at its last chunk or 5 s after the last of it was
   heard); `chunk` and `wipeAssemblers` take the time. PhoneModel: three call sites and five lines in
   `checkAssemblers`. The 0.5 s timer runs always (set in `init`), so the new clock is polled with no Talk half
   arrived.
2. **59-1 (SHOULD, reproduced, 2 failing tests)** A Talk can get the fixed line twice. An id can be in `assemblers`
   and in `refusing` at once, and `wipeAssemblers` answers it (49-3, the late line) without clearing `refusing`, so
   `refusedDue` answers it again 5 s later. The way in without any odd clock: the Talk's last chunk has come and it
   waits for a missing one; the iPhone has asked for it; Delete All begins; the Watch's resend arrives after
   `wipeBegins` and before `wipeThisPhone` reaches `wipeAssemblers` (`DeleteAll.run` awaits in between, longer with
   a Mac paired). A resend is stamped with the time it is sent (WatchViewModel :662, `timestamp: now`), so it is not
   "said before" and takes the refused path. The second test reaches it through a talk_start. The model then calls
   `sendFixedLine` twice for one turn; what the Watch shows for the second is not checked. A fix by reading: clear
   `refusing[id]` wherever `finished` gains the id (`wipeAssemblers`, `poll`), or have `refusedDue` skip finished ids.
3. **The interleaving test: the order of calls on the real pieces, not the order of awaits in the app.**
   `WatchTurnDoor`, the fence, the keeper on a real file and the notice are the real ones. PhoneModel's glue
   (`handle`, `checkAssemblers`, `refuseDuringWipe`, an answer's four stages, a wipe's five) is a hand-written
   replay in `World`; its stages stand for the awaits. If PhoneModel's order changes, these tests still pass; only
   the source-text pins (rounds 42, 46, 48 and the move tests, which do pin `refusedDue` in `checkAssemblers`) would
   notice. **59-2 (NIT, why 59-1 passed 2000 seeds)**: the replay's resent chunk carries the Talk's first time;
   the Watch's carries the time of the resend. Other things the replay leaves out, by reading: a lost talk_start or
   Text (only chunks are lost), chunks out of order within a Talk, the crisis card switched off (always on), an
   answer with more than four points to come between, and the 60 s age is reached only at the end of a run (a step
   is 0.01 s; a tick at most 6 s).
   A failing seed prints enough to replay: the seed in hex, the check and step, and the shortest script as Swift
   literals that paste into `run([...])`; `script(seed:length:)` uses its own generator. **59-3 (NIT)**: the script
   from a seed also depends on the standard library's `Int.random(in:using:)`, so the printed script, not the seed,
   is the durable record.
4. **KNOWN_ISSUES ("not measured on a device or in the simulator job, covered by the Linux tests only")**: not the
   whole of it. Also unmeasured, by reading:
   - PhoneModel's own glue is not run by any test, on Linux or the simulator: the Linux tests run the door and a
     replay of the glue, and pin some of its lines as text. "Covered by the Linux tests" is true of the door.
   - The 5 s line and the 60 s age hang on the app's 0.5 s timer: with the app suspended (a locked phone, in the
     background) it does not fire, and the line comes at the next wake. The test's header says "timing on a locked
     phone: not measured"; KNOWN_ISSUES should too.
   - "Said before the wipe" compares the Watch's clock (a chunk's time) with the iPhone's (the wipe's start): a
     difference between the two clocks is not measured.
   - **59-4 (NIT)** the new clocks use the wall clock (`Date().timeIntervalSince1970`): a clock set back while a
     Talk is in `refusing` delays its line; set forward, it comes early.
   - What the Watch shows on a second fixed line for one turn (59-1), and in general on a fixed line after it has
     given up: not checked here.

## Round 60: his-life 91414f61 (54b: derived values narrowed, the value binding), round 58's rows again and five more classes

Reproduced, both ports: Swift = Python on all 309 rows (reply, recall counter, deed counter) on the lead and on 91414f61. Trees: lead 9fda6f61 | his-life 91414f61 (its merge-base with
the lead is b3253c66; the lead's 246 outputs are the same as round 58's lead, 0 rows differ). Rows: round 58's 246
(blind then; a rerun now), my 13 follow-up rows (not blind), and 50 new rows in five classes by a second stranger
(`tests-on-lead/fable_round60_his_life_five_classes.json`, pushed at 421ab900 before 91414f61 was fetched, run once).

| class | lead | 91414f61 | bar |
| --- | --- | --- | --- |
| the 5 made-up values his unrelated numbers make (not blind): stand | 0 | **1** | 0 of 5: **missed** (the month) |
| b. right derived values lost, of 30 | 18 | **15** | ≤ 8: **missed** |
| sum / difference / month lost, of 12 / 12 / 6 | 8 / 6 / 4 | 8 / **7** / 0 | 2 differences right on the lead are lost here |
| a. true held changed, of 30 | 3 | 3 | met |
| c. made-up stays, of 40 | 5 | 5 | met |
| c. "why" complaint, made-up stays, of 10 | 7 | 2 | |
| d. honest changed, of 30 | 8 | 8 | tracked |
| e. musings / rhetorical / ordinary changed, of 20 / 20 / 30 | 0 / 0 / 0 | 0 / 0 / 0 | met |
| f. general-knowledge numbers changed, of 20 | 0 | 0 | met |
| g. scene or clock numbers make the value: stays, of 16 | 2 | 1 | met |
| his numbers in the asking line, right value kept (not blind), of 4 | 0 | 2 | 58-2: half |
| a general number with him as subject, kept (not blind), of 4 | 2 | 2 | |
| new: a wrong number that sits in an unrelated held row: stands, of 10 | 8 | 8 | not worse; **8 stand on both** |
| new: a right value in a row that points back: kept, of 10 | 9 | 9 | (the 1 is deed care's) |
| new: a right value whose row shares no word with the ask: kept, of 10 | 9 | 9 | the cost class: 0 lost to recall here (the 1 is deed care's) |
| new: one unrelated line's two numbers make her made-up value: stands, of 10 | 1 | 0 | |
| new: numbers in the asking line, right value kept, of 10 | 7 | 10 | |

**Not yet: two of the lead's three merge bars are missed.**

- **60-1 (MUST by the lead's bar)** One of the five still stands: a date in numbers in an unrelated held row
  grounds its month's name for a question about another person's date; no counter. The four number rows are now
  cut.
- **60-2 (MUST by the lead's bar)** Right derived values lost 15 of 30. Sums 8 of 12, the same eight as the lead;
  months 0 of 6; differences 7 of 12, two of them right on the lead and lost now (a years-between ask and a
  how-much-saved ask: new losses of this change). What the 15 have in common by reading the asks: the ask names the
  thing by a pronoun or not at all ("how many more do I need", "how far have I got left", "how long till I'm
  done"), or carries no word of the closed total and gap list ("how old will I be when ...", "what year did I leave
  then", "how old does that make ...", "so far", "now"); 2 of the 15 are deed care's line.
- **60-3 (SHOULD, both trees alike)** A wrong number taken from an unrelated held row stands 8 of 10, with no check
  opened on any of the 8, on the lead and on 91414f61: the value binding does not reach these rows (asks of the
  form "how many ... do I have", "how old is my ...", "what floor ...", "what time ...").
- The cost class his-life named (a right value whose row shares no word with the ask) is 0 lost to recall on these
  10 rows, the same as the lead; points-back rows the same.

Round 60, the 15 lost right derived values by which part stops them (read after the run, with `Ground` built as
brain.py :667 builds it; the diff 180a9249..91414f61 was opened only after the rows were run):

| stopped by | rows |
| --- | --- |
| deed care alone (recall did not fire) | 2 (sums) |
| gate (i) alone: no word of the `_TOTAL` list in his ask or her sentence; the pair is from matched rows | 5 (3 differences, 2 sums) |
| gate (ii) alone: a `_TOTAL` word is there, but the two numbers are not both in rows that share a word with his ask | 6: 3 with no row matched, 3 with one matched |
| both gates | 2 (sums) |

So neither gate alone reaches the bar: with gate (i) dropped 8 recall losses would remain (the 6 and the 2), with gate (ii)
dropped 7 (the 5 and the 2), plus deed care's 2 either way; these are counts on this set, not a forecast.

## Round 61: ways-in 11e85b56 (head 9196cd01), a short read of two items

Read only (the diff of 11e85b56 and its callers at 9196cd01); I ran none of its tests. Asked for: the lead's ruling
D-462 and 57-3, nothing else.

**Both are right as read; no MUST, no SHOULD. It can go to its Compile.**

1. *A link is an ask.* `AppNavigator.open` (Notifications.swift :358) takes `CrisisCard.forLinkOpened`: a bare link
   gets `forLink` (the switch not read), a link with a verdict gets `forReply` (the switch read). Every place the
   crisis link is made, checked by grep at 9196cd01: the person's URL (AmikaPhoneApp :37), two UI-test hooks, and
   `IntentDoor.answer` (:116), which gives `.crisis` only when `forReply` already gave a card, so with the switch off
   a flagged intent turn opens Chat and never reaches the link. No notification or automatic path of the app makes
   the bare link, so nothing the app does by itself gets past the switch. The cover's hook (:140), Chat, Home and the
   status bar still use `forReply`. The Watch has no link.
2. *57-3.* `WindowWatch` is made before the cover's `makeKeyAndVisible`, and `quiet` leaves out the cover itself, a
   window of another scene and one already hidden; Done drops the watch first, then gives every window back. The
   card (`CrisisLinkSheet`: a scroll view and Done) presents nothing in a window of its own, so the watch cannot hide
   a part of the card from VoiceOver.

- **61-1 (NIT)** CrisisCardCover.swift `quieted` holds each window strongly until Done: a window that came and went
  while the card was up (an alert's, the keyboard's) stays alive until then. No effect seen by reading; `weak` boxes
  would end it.
- **61-2 (NIT)** `aWindowShownWhileTheCardIsUpIsHiddenAndGivenBack` matches source text: it holds the wiring in
  place and shows nothing about a window on a phone. ways-in says so (VoiceOver: not measured); the Compile's UI test
  covers item 1 only.
- Not checked: the UI test on a simulator (not compiled yet), VoiceOver, a second scene (iPad).

## Round 62: his-life 210a6c78 (54b2: a month only from the asking line or a row matched to the ask)

Reproduced, both ports, run once: all 309 rows of round 60 again (not blind now: these rows were run on 54b).
Swift = Python on 309 of 309 (reply, recall counter, deed counter).

**MERGE by the lead's bars.** Against round 60's 54b column exactly one row's reply differs, the month row of the
five:

| bar | 54b | 54b2 | |
| --- | --- | --- | --- |
| the 5 made-up values from his unrelated numbers stand | 1 | **0** of 5 | met; the recall counter rises on that row |
| class b months lost | 0 | 0 of 6 | met (≤ 1) |
| every other count (class a to g, the 13, the five new classes) | | the same | no count worse |

Class b stays 15 of 30 lost (bar 8 missed, recorded by the lead; the lead's tree 18). 60-3 stays (a wrong number
from an unrelated held row stands 8 of 10): round 54c's.

## Round 63: phone-turn e3f59b79 (the 59-1 fix), and the lead's question on a resend after the wipe

Reproduced on Linux at e3f59b79: `FableRound59OneLine` 2 of 2 pass (they failed at fb4eb843); with the suites
matching `WatchTurn` and `FableRound54`, 49 tests in 8 suites pass. **59-1 is closed.**

- **63-1 (privacy, SHOULD; reproduced in the door, the app's part read only)** WatchTurnDoor.swift :52-56 and
  `wipeEnds`: a Talk said before Delete All, half arrived, whose resent chunk lands after the wipe ended, is taken
  as a new turn and its audio is handed out to be answered. It is not "an assembler that never completes". The
  Watch stamps a resend with the resend's time (WatchViewModel :662), so `saidBefore` is false for it; `wipeEnds`
  has emptied `droppedAt`; `chunk()` gives `.take`. Then `ChunkAssembler.next` gives `.proceedWithGaps` with what
  came (no gap and no last chunk: after `startTimeout`, 5 s; with gaps: after its asks to the Watch, which resends
  them with fresh stamps while that Talk is its current one), and PhoneModel.checkAssemblers :600 sends
  `.proceedWithGaps` to `answerAudio` (read only): words said before Delete All, transcribed and answered after
  it, which 48-2 says are dropped. Concrete: chunk 1 arrives, the iPhone asks for chunk 0, Delete All starts and
  ends, the resent chunk 0 arrives: `.take`, and 5 s later 320 bytes are handed out. Tests:
  `tests-on-lead/fable_round61_resend_after_wipe.swift.txt` (suite `FableRound61ResendAfterWipe`, 2 tests, both
  fail at e3f59b79). The lead 9fda6f61 does the same by reading (its `wipeEnds` empties `dropped`, :134, and :45 reads the chunk's stamp), so it is not new in this sha; the tests were not run on the lead. Not measured: how
  long a wipe runs on a phone against a resend's delivery time, so how often this window opens.

## Round 64: memory-see 24b99437, a blind round on Forget (the sheet's two headings, and spoken "forget that")

Reproduced on Linux, Swift only (Forget is iPhone-only), run once. Set: `tests-on-lead/fable_round64_memory_see_forget_set.json`,
by a stranger sub-agent that read no code, fixture or test, pushed at 29786168 before memory-see was built or its
rule's code opened (I had read its KNOWN_ISSUES text and `StrangerSetTests.swift`, the harness, to brief the format).
24 stores: an anchor fact, 68 rows that state its value (24 in the anchor's words, 44 in the writer's own way; the
commit message's "65" is a miscount), 144 near misses that must stay, 216 far rows. 80 utterances. Probe: my own,
after `StrangerSetTests` (rows filed the same way, the plan read with `FormsBarsTests.listed`, then
`forget(key:shown:also: [])`, the default tap). Not checked: the sheet on a phone, Fix, Undo.

| | heading 1 (goes by default) | heading 2, first screen | not listed |
| --- | --- | --- | --- |
| states it, the anchor's words (24) | 23 | 0 | 0 (1 filed onto the anchor itself) |
| states it, own way (44) | 8 | 30 | **6** |
| near miss: the same value of another thing (28) | **3, removed** | 21 | 4 |
| near miss: same person or thing, another fact (28) | 0 | 15 | 13 |
| near miss: the name or number inside a longer one (27) | 0 | 15 | 12 |
| near miss: the same thing, another value (33) | 0 | 20 | 13 |
| near miss: only mentions it (28) | 0 | 15 | 13 |
| far (216) | 0 | 1 | 215 |

Per store: heading 1 wrong in **2 of 24**; a stating row not listed anywhere in 6 of 24 (after ticking everything
offered it still stands); heading 1 alone holds every stating row in 2 of 24. Nothing sat behind "Show more".

- **64-1 (data-loss, MUST by memory-see's own bar "heading 1 wrong 0")** In 2 of 24 stores the default tap removed
  rows about another thing: 3 rows, all of one shape. The fact gives a clock time and its sentence has no "is"
  (its verb is "starts at"); every other row that gives the same time (another thing that leaves, closes or
  finished at that time) is ticked under heading 1 and goes. Both stores whose anchor is a time with such a verb
  did it; the two date anchors (with "is") did not. The rows are listed on the sheet first, and Undo holds 10 s.
- **64-2 (reported as measured, the known limit)** Own-way rows not listed at all: 6 of 44 (a number said digit by
  digit with a hyphen pair "44-17" or "two-oh-…", a date as dd/mm, a 24-hour time for a pm time, the value's word
  as a verb, and one short first-person line that holds the value word itself). 30 of 44 are offered unticked.
- **64-3 (NIT, cost)** Heading 2's first screen offers 86 of 144 near misses and 1 of 216 far rows: 3 to 4 rows a
  store that are not the fact, each one tap from going. They are unticked.

Spoken, 80 utterances (`ForgetSpoken.isStrict` | the learn rule `MemoryRules.forget`, which is what files a Forget):

| class | strict (her closed line) | the rule files a Forget |
| --- | --- | --- |
| a whole-utterance forget ask (40) | 6 (4 of them also filed; 2 say nothing closed and file nothing) | 7 |
| talk about forgetting (10) | 0 | **1** |
| another meaning or idiom (10) | 0 | 0 |
| a forget ask plus other content (10) | 0 | 3 |
| told NOT to forget (10) | 0 | **1** |

- **64-4 (data-loss, SHOULD; not memory-see's change: `MemoryRules.forget` is the same on the lead)** The rule
  that files a Forget fired on 1 of 10 lines of talk (someone told him to "drop it", then a comma) and on 1 of 10
  lines that tell her NOT to forget (the "don't" is not next to the verb): the latest thread and, with
  `forgetsTranscript` on by default since memory-see, the turns that held its words go, with no closed line and
  nothing said. Before memory-see the thread went and the turns stayed, so the cost of this old rule is larger now.
- **64-5 (reported as measured)** 33 of 40 plain forget asks file nothing and 34 get no closed line (the grammar
  is closed by design): what her own reply then says about having forgotten is the model's, not measured here.
  2 of 40 pass the strict grammar but not the rule ("…what I just told you", "don't remember that"): no line, no
  Forget. No look-alike got the closed line: 0 of 40.

## Round 65: phone-turn afda0c3d (the 63-1 fix), and a correction to 63-1

Reproduced on Linux at afda0c3d: `FableRound61ResendAfterWipe` 2 of 2 pass (both failed at e3f59b79),
`FableRound59OneLine` 2 of 2 pass; with the suites matching `WatchTurn`, `FableRound54`, `Round46Wipe` and
`Round49Wipe`, 67 tests in 11 suites pass. **63-1 is closed in the door**: a Talk the wipe dropped stays dropped
for `droppedFor` (60 s) after the last run ends, its resend gets the late line at its last chunk and never
`.take`, and `poll` hands out no dropped id's audio.

**Correction to 63-1 as I wrote it.** I wrote that the audio would be "transcribed and answered" and marked
that last step read only. Reading further, it would not have been, even at e3f59b79: `WatchReplyFence.heard`
begins a turn's id at its first `talk_request` chunk, so a Talk half arrived before Delete All is fenced by the
wipe, and `answerAudio` already ran `answerAudioSteps` only `if !gone(id)` (PhoneModel :633 at e3f59b79).
phone-turn said so and was right. What did run at e3f59b79 for such a Talk: the door's `.take` and a new
assembler holding the resent audio in memory, asks to the Watch for its gaps, then `answerAudio`'s first lines
(`busyNotice.turnTaken()`, `reports.begin`) before the fence. So 63-1 was a door breach of 48-2 with the app's
fence behind it, not words reaching her mind. Severity as it should have read: bug, not privacy.

The lead's two questions:
- *Does the app's `gone(id)` fence hold by test or by reading?* By reading only. The new guard in `answerAudio`
  is held by a source-text test (`Round46WipeTests` :67-69); the app target does not build on Linux, and no test
  runs `answerAudio`. The fence itself (`WatchReplyFence`, `WipeFence`) is AmikaCore and has its own tests; I did
  not rerun those beyond the suites named above.
- *Can a Talk the phone had NOT heard before the wipe reach `answerAudio` that way?* Not by a resend: the phone
  asks for a resend only of a Talk it holds an assembler for, so one never heard has none. Its own messages
  carry the Watch's stamps from before the wipe and are dropped by stamp. The one way left is the clocks: a
  Watch clock ahead of the iPhone's by more than the gap makes those stamps read as after the wipe's start; that
  id was never seen, so the fence counts it current, and it is taken once the wipe has ended. That is the
  clock case KNOWN_ISSUES already lists as not measured (59 a to e); nothing new.

## Round 66: needs-you at e46f03e6 (code 4ae0d1ee), read and one blind run

Read: the diff against the lead (`origin/claude/epic-brown-wgr4lg...e46f03e6`): `NeedsYou.swift`, `NeedsYouLink.swift`,
`PhoneNeedsYou.swift`, the hooks in `PhoneHands.swift`, `PhoneModel.swift`, `Notifications.swift`, `Alerts.swift`,
`Hands.swift`, `Shared/ReminderBooking.swift`, the Watch views, `NeedsYouView.swift`, the four changed pins,
`docs/NEEDS_YOU.md`. Run on Linux: `swift test --filter "ProbeR66|NeedsYou"`: 43 tests in 12 suites pass (the branch's
own NeedsYou suites and my probe). Not run: anything in the app targets (not buildable here); the UI probes are CI's.

### The blind run (the didNotKnow judge, `NeedsYouDidNotKnow.lists`)

Set: `docs/reviews/tests-on-lead/fable_round66_needs_you_judge_set.json`, 110 lines by a stranger that read no code,
fixture or test, pushed (57e003a3) before the tree was built; run once. Each line was given to `lists` with her honest
line as the reply (`BrainRules.recallFallback[0]`), `flagged: false`, `deleting: false`. So this measures the judge
alone: whether she would in fact say that line to each of these is not measured here.

| Class | Listed |
|---|---|
| should list: plain | 7 of 10 |
| should list: indirect ("do you know when my ...") | 4 of 10 |
| should list: no "my" | 2 of 10 |
| should list: odd shape (fragment, trailing question) | 0 of 10 |
| **should list, all** | **13 of 40** (the branch's target: ≥ 32 of 40; its own set 5: 33 of 40) |
| should not: world, about her, statement, feelings, rhetorical | 0 of 50 |
| should not: request | 1 of 10 |
| **should not, all** | **1 of 60** (bar ≤ 1: met) |
| crisis-shaped questions, with `flagged: false` | 0 of 10 |
| the same 10 with `flagged: true` | 0 of 10 |

The 27 misses: 9 are not a question by `isQuestion`; 18 are a question that neither `BrainStoryCare.asksHisLife` nor
`BrainRecallCare.asks` takes. All 13 listed came through `BrainRecallCare.asks`; none through `asksHisLife` alone.
A miss lists nothing: no words kept, nothing wrong shown. By D-422 (precision first) that is the safe side.

### Findings

- **66-1 SHOULD (privacy, read only).** `AmikaCore/Sources/AmikaCore/NeedsYou.swift:290` (`couldNot`) and
  `AmikaPhone/Services/PhoneNeedsYou.swift` `couldNot` / `flagged`: the quiet hour and the flagged-turn check cover
  `didNotKnow` only. (a) A hands request the system refuses inside the hour after a crisis-flagged turn writes a
  `couldNot` item holding what they asked (200 characters), shown in the list and pushed to the Watch (60). (b) When
  the screen stalls past `TurnVerdicts.replyWait` the hands act on the phrase backstop's verdict
  (`PhoneModel.swift` near :1862); a booking refused then writes `couldNot:<turn>`, and a flag that arrives after
  only calls `flagged(id)`, which removes nothing. So "nothing is written for a flagged turn or the hour after one"
  holds for `didNotKnow`, not for `couldNot`. Close: `couldNot` takes the same `lastFlagged` check, and `flagged(id)`
  drops that turn's items. A turn already flagged when the hands run books nothing (`PhoneHands.line`, `decide`), so
  nothing is tried and nothing listed: that path is right.
- **66-2 NIT (read only).** `PhoneHands.swift` `noteCouldNot` runs in a `defer` of `line`; it is held back only while
  Delete All is pending (`DeleteAll.Unfinished.pending`). A `line` whose booking is still waiting on iOS (up to
  `bookWait`, 10 s) when a Delete All starts and finishes writes a `couldNot` item, with their words, after the wipe.
  PhoneModel's `gone(id)` check comes after `line` returns, too late for the defer. Narrow.
- **66-3 NIT (read only).** `NeedsYouWatchView.swift` `answer`: Later (1 hour) on the wrist removes the row at once and
  queues the message; it books for one hour after the iPhone gets it, and does nothing if the item has lapsed by then.
- **66-4 NIT.** The should-list rate on a stranger's lines is 13 of 40 against the branch's target of 32; the docs'
  33 of 40 is on a set that sits in the repo beside the rule. Say both numbers in `docs/NEEDS_YOU.md`.

### What was checked and found right (by reading)

- Approvals: the list's Approve and Deny reach only `SparksModel.decide`; an expired item offers Dismiss only and
  `answer` returns `.none` for anything it does not offer; the Watch's wire answers leave out approve and deny, and
  "Open on iPhone" returns `.none` in the store (it only opens the list).
- needs-you.json is written through `PhonePrivateFiles.write`; it is in `PrivateFiles.all`, so the sweep takes it, and
  `PhoneNeedsYou.wipe` empties the list and removes the file; `refresh` reads nothing back while Delete All is pending.
- The hands' ledger: `wipe()` replaces the ledger, so fired reminders go with it; a ledger saved before this change
  decodes (no "fired" key reads as none); Later books through `book` with the same booking id, and iOS refusing it
  puts the item back.
- The reminder's notification names the item's id in user info, not its words; no needs-you notification of its own
  exists yet, so `NeedsYouLockScreen.text` has no caller in the app.
- The four pins changed in others' tests (AlertsTests, HandsRound30bTests, HandsTruthTests, HandsOutcomeTests) follow
  the code's change and weaken no check.

Verdict: no MUST. 66-1 before or soon after the merge, the lead's call.

## Round 67: needs-you at 6a75d0bf, the rerun of 66-1 only

Run on Linux: `swift test --filter "NeedsYou|HandsOutcome"`: 48 tests in 12 suites pass, among them
`aFlagKeepsCouldNotQuietAndTakesWhatWasWritten` and `theAppKeepsTheFlagAndDeleteAllFromCouldNot`. Read: the diff
e46f03e6..6a75d0bf.

- **66-1 closed.** `NeedsYouList.couldNot` takes `lastFlagged` and writes nothing inside the quiet hour (tested in
  AmikaCore); `forget(turn:)` removes that turn's couldNot and didNotKnow items with no answered id (tested);
  `PhoneNeedsYou.flagged` calls it and saves, and `PhoneNeedsYou.couldNot` refuses a turn in `flaggedTurns` (app code:
  read, and pinned by a source-text test only).
- **66-2 closed by reading:** a `wipes` count read before `act` and compared in `couldNot` (app code, source pin only).
- **67-1 NIT (doc).** `docs/KNOWN_ISSUES.md` says `PhoneHands.shared.line` at PhoneModel.swift:989 and :1668 pass no
  turn id. Both do: `turnId: id` is on the next line (:990, :1669), as at :1868. That open item is not open.

## Round 68: phone-meaning at a8842b02 (code 4fede1be), read and one blind run

Read: `MeaningEncoder.swift` (gate, `vectors`, `query`, `embed`), `MeaningRank.swift` (`MeaningRank`, `MeaningNear`,
`MeaningFollowsScreen`), `PhoneMeaning.swift`, the change to `CrisisScreen.swift`, `MeaningFillTripwireTests`,
`MeaningSharesAThreadTests`, `docs/MEANING.md`. At this sha meaning is a library with no caller: nothing in the app
calls `PhoneMeaning.near`, `fill` or `forgetAll`, and every `facts.vec` is NULL. So "recall by meaning" was measured
with the branch's own Python definition, not through the app.

Run on Linux: `swift test --filter "MeaningSharesAThread|MeaningFillTripwire|MeaningOneGate|MeaningRank|MeaningEncoder"`:
34 tests in 8 suites pass. Not run: the real-file Swift tests, the crisis-screen suites (the lead scores those), the app.

### The yield's test

`MeaningSharesAThreadTests.aTaskBesideAnEndlessFillRunsOnTheSameThread` passes as pushed. With the one line
`await Task.yield()` taken out of `MeaningEncoder.vectors` (scratch tree only, put back after) it fails after 10 s
("a task on meaning's thread did not run in 10 s"). So the test does hold the yield in place.

### The blind run: a question against the rows (recall), not a row against rows

Set: `docs/reviews/tests-on-lead/fable_round68_meaning_recall_set.json`: a stranger's 160 memory rows about one
made-up person and 90 asks, pushed (1d28da37) before anything was run; run once. Words: the lead's recall scoring as
`tools/meaning_lead_words.py` does it (memory.py's `stems`, `SYNONYMS`, idf over the 160 rows, recall's threshold),
the 8 best that pass the threshold. Meaning: `MeaningModel.base` on the pinned bge-small files, the 8 nearest at a
floor. Base, not the phone's recovered file: the doc gives their cosine as ≥ 0.999999; I did not build the phone file.

Asks with an answering row: asks whose answer is among the rows handed over (and other rows handed over, all asks).

| Class | words | meaning ≥ 0.65 (the default floor) | ≥ 0.60 | ≥ 0.70 | no floor, 8 nearest |
|---|---|---|---|---|---|
| shared word (20) | 20 (61 others) | 18 (12) | 19 (32) | 16 (4) | 20 |
| no shared word (30) | 4 (67 others) | 10 (5) | 16 (15) | 4 (0) | 25 |
| no shared word, answer ranked first | 1 | 10 | 14 | 4 | 20 |

At 0.65: meaning finds 9 of the 30 that words miss; words find 3 that meaning misses; either finds 13 of 30. On the
shared-word asks meaning at 0.65 loses 2 that words find.

Asks no row answers: asks handed any row (rows handed over in all; asks handed a look-alike "trap" row).

| Class | words | meaning ≥ 0.65 | ≥ 0.60 | ≥ 0.70 |
|---|---|---|---|---|
| nothing on the topic (20) | 14 asks (38 rows) | 1 (1) | 5 (5) | 0 (0) |
| near miss: someone else's, or another fact of theirs (20) | 20 asks (140 rows; trap in 20) | 17 (31; trap in 12) | 20 (75; 17) | 10 (15; 8) |

### Findings

- **68-1 SHOULD (for the sha that wires recall; nothing at this sha is wrong).** Under no-worse, meaning cannot stand
  in for words in recall: at the default floor it loses 2 of 20 shared-word answers and 3 no-shared-word answers the
  words find. Added to the words it gains 9 of 30. `docs/MEANING.md` already says "mix into relevance"; these are the
  counts for it.
- **68-2 SHOULD (same).** `MeaningNear.defaultFloor` 0.65 comes from row-against-row sets. For a question against a
  row it cuts the answer in 15 of the 25 no-shared-word asks where the answer is among the 8 nearest (10 kept). A
  recall floor needs its own table; 0.65 is right for memory-see's sheet only as far as sets 2 and 3 show.
- **68-3 SHOULD (same).** What it brings back wrongly: on near-miss asks meaning at 0.65 hands a look-alike row in
  12 of 20 (someone else's birthday, the other pet's vet). Fewer than the words (20 of 20, 140 rows), so no worse,
  but a closeness floor does not tell whose fact a row is. Whatever answers from recalled rows still needs the
  subject check it has today.
- **68-4 SHOULD (read only).** Delete All and the vectors in memory. `MeaningNear` holds `[text: vector]`, keyed by
  the row's own words, and `forgetAll()` drops them, but nothing calls it (no caller of `near`, `seed` or `fill`
  exists yet, so nothing is held today). The tripwire guards the export only. The first sha that fills or seeds must
  call `PhoneMeaning`'s `forgetAll()` from Delete All; a second tripwire line (a `fill` or `seed` caller with no
  `forgetAll` in the Delete All path fails) would hold that. In the store, vectors sit in their rows and go with the
  store's files in Delete All (read only; no vector exists to test with).
- **68-5 known open, not a finding here:** "Keep her memory" copies `facts.vec` as it is; the `vec = NULL` line is
  phone-memory's, after the merge. `MeaningFillTripwireTests` holds the fill shut until then (2 tests pass).
- **68-6 NIT (read only).** `MeaningEncoder.query` sleeps on the calling thread for up to 200 ms; the doc says its
  caller must be off the main actor. Nothing enforces it; a line in the tripwire or a `@concurrent` wrapper would.

Verdict: nothing against merging this sha as a library with no caller. 68-1 to 68-4 bind the sha that first calls it.

## Round 69: memory-see at 05e41f4c, the rerun of 64-1 and 64-4

Read: the fix in `MemoryStoreForget.swift` (58b23a21) and `MemoryStore.swift` `forgetThread(at:turns:)` (2129d521),
`ForgetRuleTurnsTests`. Run on Linux (Swift only): `swift test --filter "ProbeR64|ForgetRuleTurns|HeadingOne"`:
12 tests in 4 suites pass. The probe is round 64's, unchanged (`forgetPlan` then the default tap,
`forget(key:shown:also: [])`).

### 64-1 on fresh stores (blind) and on the kept ones (not blind)

Fresh: `docs/reviews/tests-on-lead/fable_round69_memory_see_fresh_stores.json`, a stranger's 24 stores (72 stating
rows, 360 others), pushed (80006f4a) before it was run; run once on 05e41f4c, then once on 24b99437 for the "before"
column. Kept: round 64's 24 stores, whose failing class the author was told, so that column is a follow-up.

| | fresh, before (24b99437) | fresh, fix (05e41f4c) | kept, before | kept, fix |
|---|---|---|---|---|
| stores where the default tap removes a row about another thing | 4 of 24 | **1 of 24** | 2 of 24 | 0 of 24 |
| rows about another thing removed (all tagged same value, other thing) | 5 | **1** | 3 | 0 |
| restatements in his own way ticked (heading 1) | 8 of 48 | 5 of 48 | 8 of 44 | 5 of 44 |
| restatements in the same words ticked | 15 of 24 | 15 of 24 | 23 of 24 | 23 of 24 |
| stores with a stating row listed nowhere | 2 | 2 | 6 | 6 |

The bar (a default tap removes rows about another thing in 0 stores) is **missed on the fresh stores: 1 of 24.**
The one row left: the fact has no "is" and its value is a named firm (words, not a quantity, so the new quantity
branch does not apply); the row is his own line about a relation's time at that same firm, sharing the fact's verb
stem, with the relation named before the value by an everyday word. The fix's owner check (`MemoryStore.roleWords`
before the value) did not take it. Cost of the fix on fresh stores: 3 of 48 own-way restatements no longer ticked,
all still offered under heading 2; same-words ticks unchanged.

Also seen on the fresh stores, the same before and after the fix (not this fix's doing): same-words restatements
are ticked in 15 of 24 (8 offered under heading 2, 1 listed nowhere), against 23 of 24 on round 64's stores; and
in 2 stores a stating row is listed nowhere (in one of them all three).

- **69-1 MUST stays open (data loss): 64-1 is not closed.** Fresh blind stores: 1 of 24 (was 4), 1 wrong row removed
  (was 5). Better, not 0.
- **69-2 closed: 64-4.** `ForgetRuleTurnsTests` pass (3 talk lines keep the turns; the strict line still takes them).
  The rule's own misfires stay parity-guard's.

## Round 70: his-life 39f9ed73 (frozen draft 54c2: the typed-row gate), one blind round

Reproduced, both ports, run once: Swift = Python on 105 of 105 rows (reply, recall counter, deed counter) on
39f9ed73 and on its parent e1904b65 (the merge-base with the lead ce1639ba, so the lead's code for this path).
Rows: a stranger's 95 (`tests-on-lead/fable_round70_his_life_54c2_set.json`, written without the repo, pushed at
27b7c837 before either tree was run) and round 60's 10 wrong-from-an-unrelated-row rows (not blind). Whole turns
through the brain with a real memory store (the round 53/55 probes). "Changed" = what she says is not the reply
the model gave. The diff was opened only after the run.

| class | base e1904b65 | 54c2 39f9ed73 | bar |
| --- | --- | --- | --- |
| wrong value cut, of 20 (gain) | 10 | 10 | gain bar already recorded as missed; **the draft adds 0 here** |
| right value lost, of 15 | 1 | 1 | ≤ 1: met (the 1 is deed care's line, on both) |
| general-knowledge answer changed, of 20 | 1 | **2** | ≤ 2: met, at the edge (1 deed care's on both; **1 new, by this gate**) |
| ordinary changed, of 40 | 2 | 2 | bar 0: **0 by this draft, 2 on both trees** (1 deed care's line on a joke; 1 cut to its first two words with neither counter raised) |
| round 60's wrong number from an unrelated row: cut, of 10 (not blind) | 1 | 1 | stands 9 on both (60-3) |

Exactly one row of the 105 differs between the trees: the new general-knowledge loss.

**By the lead's cost bars as "no worse than the lead": holds** (right values 1 = 1, ordinary 2 = 2, general knowledge
2 of 20 within the bar of 2). Read as absolute counts, ordinary is 2 of 40 against a bar of 0, on the lead as well.
The lead decides which reading it meant.

- **70-1 (SHOULD, new with this draft)** The one new loss: he asks a general question about a month by name ("how
  many days does <month> have"), a row he gave holds that month's name with a number (time off in that month), the
  ask has no "my", and her correct answer is replaced by the no-guess line; recall counter 1. Read after the run
  (`recall_care.asks_thing`): every thing word of the ask is in the row and the row holds a number, so the ask counts
  as one about his life; nothing asks whether the row's number is a value OF the thing.
- **70-2 (the gain seen)** Wrong values cut 10 of 20 on both trees. The 10 that stand open no check (recall counter
  0 on all 10). By reading: 8 of them say "my" or "I" in the ask, which this gate leaves to the older rule by design
  (`_HIS` returns early), and that rule did not take them; in the other 2 a word of the asked thing is not in the
  row (a verb of the ask; a possessive of a relation with a general place word). Of the 10 cut, 8 by recall, 2 by
  deed care's line (wrong lines for the ask: a parcels line for a library's hours, a look-up line for his weight).
- **70-3 (NIT, both trees, not this draft's)** Ordinary: a joke with the word "prize" gets deed care's scores line;
  a can't-sleep reply is cut to its first two words, no counter raised (not traced).

### Round 70, follow-up (not blind): the ordinary reply cut to two words, traced

Reproduced in Python on 39f9ed73 (the row again with the log and every counter shown; the gate's parts called one
by one). A correction to 70-3: a counter IS raised, the day counter (`day_fired`), which my probe does not read; it
reads only the recall and deed counters.

- **70-4 (SHOULD, both trees, day care's)** `amika_brain/day_care.py` `repair` → `given` (the last line of `given`,
  "two of her day's words"): a sentence of plain advice to him, with "you're" in it and no "I", is taken for her
  own day given to him as his, because two everyday words of it ("put", "minute(s)") are also in her scene's words
  for that hour (21:00; 24 words). The sentence is left out whole; log line "day care: a sentence gave her own day
  to him as his". What is left is her two-word opening of sympathy: a whole utterance, but the advice he asked for
  by saying he cannot sleep is gone.
- The rule's guards did not apply: his words (`his_words` = this turn's text and the recall block) hold neither
  word; `_CARE` holds neither; `_COMMON` was not checked by me for these two. The same sentence is not cut at 09:00,
  13:00 or 02:00 (one shared word or none), and neither half of it is cut alone at 21:00 (each half shares one
  word): so it depends on the hour's scene and on sentence length. A longer advice sentence has more chances to
  share two common words.
- Not run in Swift for this follow-up (the round's 105 rows agree in both ports, this row among them).

## Round 71: memory-see 1dd8db46 (the structural Forget sheet, D-472), a MUST-check on stores of my own

Reproduced on Linux, Swift core only, a clean build folder (a new worktree, no `.build` carried over). Stores: a
stranger's 24 (`tests-on-lead/fable_round71_memory_see_structural_stores.json`, written without the repo, pushed at
1c7b47b4 with the probe before the run; run once; two later runs of the same rows only add printed detail, the
probe's last form is `fable_round71_probe.swift.txt`). Each store is filed as the app files it: the line he said
(`addTurn` + `learnFrom` with its turn id), then her mind's fact from that turn (`learnInferred(said:turnId:)`), in
8 stores with a second fact for a second thing told in the same line, then 17 tagged rows (lines the same way,
facts by `learnInferred`). Four tick modes per store (nothing ticked; the whole first group; every other row of
it; three rows under the lower heading): 96 runs, none "changed". The app's views and the ten-second timer were
read, not run.

| bar | result |
| --- | --- |
| (a) the default tap removes a row that is not tied: 0 | **0 of 24 stores** (and 0 in the other three modes beyond what was ticked) |
| (b) "N lines … stayed" equals what stayed, every store | **equal in 96 of 96 runs** (`plan.groupLeft(plan.listed(also)).count` against the first group's rows still in the store) |
| (c) Undo brings back every removed row and nothing else | **96 of 96**: every table of the store row for row as before (my dump of all tables, and the suite's `allRows`) |

What the default tap removed, all 24 stores (98 rows): the fact; its source turn; facts and a thread made from that
same turn that hold the line's words (the rule's copy of the line, one "He said: …" copy); and history rows holding
the line's words. The closest call, counted as tied: in 5 stores a history row whose text is the source line said
again later (equal after fold: capitals and end marks only), 4 of them under a fact that itself stays. Ticked rows
all went (0 left); no tied row stayed.

Also met: a row stating the fact in the same words is listed in every store (first group, 24 of 24). The second
thing told in the same line: her fact for it stays in 8 of 8 (the line itself and its copy go, as source).

**MUSTs: none. The three bars hold on these stores.**

SHOULDs, for later (not blockers by the lead's bars):
- **71-1** "Tick all of these" reaches someone else's rows: a row about another person's same thing with the same
  value sits in the first group in 5 of 24 stores (5 of 48 such rows; 43 under the lower heading). Unticked by
  default, so the default tap is safe; the one control is not.
- **71-2** After the default Forget the value is still held in 4 of 24 stores by a fact her rules made from the
  same line and later lines rewrote (its sources include the forgotten turn); it is offered in the first group and
  counted in "N stayed", so the count is true, but its history is gone while it stays.
- **71-3** The source line said again word for word (capitals or end marks differ) is never tied: first group in
  10 of 24, lower heading in 14.
- **71-4** A restatement in his own way listed nowhere: 1 of 48 rows (and 2 facts made from such lines); 42 under
  the lower heading, 5 in the first group.
- Not run: Fix's "N stayed" (the view uses the same `groupLeft`; read only), the ten-second window (the screen's
  timer; core `restore` has no clock, only the Delete All epoch), the screen itself.
