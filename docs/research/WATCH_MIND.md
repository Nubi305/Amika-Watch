# watch-mind: a small brain on the Apple Watch, for when the iPhone isn't there

Research for `docs/briefs/watch-mind.md`, 2026-12-21. No app code. Nothing here was run on a Watch: every number is
someone else's, with its source, and marked **verified** (read on the source's own page in this session) or
**unverified** (seen only in a search summary, or a single hobbyist report). "Inference" marks a conclusion of this
document's, not a source's.

## Verdict in short

| Piece | Verdict |
|---|---|
| Apple's on-device model on the Watch | **Not possible.** It is not on watchOS at all. |
| Apple's Private Cloud Compute model from the Watch | **Build later, and only on the person's decision.** It is a cloud model: their words leave the Watch. Free today within a daily quota; needs an entitlement Apple grants on request. |
| A tiny open model (GGUF) on the Watch | **Not now.** It would run, but nothing that fits can meet her bars (R-022), and no supported runtime targets watchOS. |
| The full crisis screen on the Watch | **Likely possible; measure first.** The 77 MB file cannot ship in the Watch app but can be sent from the iPhone. Memory and speed on a Watch are not measured. |
| A Watch that acts alone with no model (timer, reminder, Quick Idea, fixed lines) | **Build now.** Her own rule-readers already compile for the Watch; the crisis screen measurement is its first step and its gate. |

The brief's premise is half right. steal-sweep row 12 is correct that Foundation Models lists watchOS 27.0 and that the
MCP Swift SDK's integration does too. What reaches the Watch is the framework and the cloud model, not an on-device
model.

## 1. Apple's foundation model on watchOS 27

- **No on-device model.** `SystemLanguageModel` lists iOS, iPadOS, Mac Catalyst, macOS and visionOS from 26.0, and no
  watchOS (verified:
  [SystemLanguageModel](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)). Apple's
  watchOS Group Lab: "you're not going to have models running on the device", and the Watch "does not use the on
  device model on the iPhone. It uses PCC over the network" (verified:
  [WWDC26 8014](https://developer.apple.com/videos/play/wwdc2026/8014/)). Building against it fails with
  "'SystemLanguageModel' is unavailable in watchOS" (verified as reported in
  [AnyLanguageModel issue 248](https://github.com/huggingface/AnyLanguageModel/issues/248)).
- **What watchOS 27 has:** `PrivateCloudComputeLanguageModel`, watchOS 27.0 and later (verified:
  [its page](https://developer.apple.com/documentation/foundationmodels/privatecloudcomputelanguagemodel)). "Private
  Cloud Compute makes it possible for us to bring the Foundation Models framework to watchOS" (verified:
  [WWDC26 241](https://developer.apple.com/videos/play/wwdc2026/241/)).
- **Context length:** 32,000 tokens (verified: WWDC26 241 and
  [Detecting available Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/detecting-available-apple-foundation-models)).
- **Speed and memory:** Apple gives no figure. "You're always going to have that network latency for those calls"
  (8014). On-Watch memory is not the model's concern, since it runs on Apple's servers. **Not measured.**
- **Network:** required. A plain `URLSession`-class request is allowed for any Watch app under TN3135
  (`docs/WATCH_NETWORK.md`); whether the framework's own transport counts as that is **not verified**.
- **Does it need the paired iPhone?** Apple's two sources disagree. The Group Lab says these calls "do not require you
  to be connected to your iPhone". The Detecting page says: "In watchOS, the watch needs to be paired with an iPhone
  that has Apple Intelligence enabled." Read together (inference): the iPhone need not be in reach, but it must have
  Apple Intelligence switched on. **Unresolved; needs a device.**
- **Which Watches:** Apple's pages do not list them. The availability check gives `deviceNotEligible` ("The device
  doesn't support Apple Intelligence") and `systemNotReady`. A forum thread says every watchOS 27 Watch
  (**unverified**). watchOS 27 itself is reported to run on Series 9 and later, Ultra 2 and later and SE 3
  (**unverified**, press).
- **Free (R-001)?** For now, with strings:
  - No cloud cost to a developer in the App Store Small Business Program with under 2 million first-time downloads
    who holds the entitlement (verified: [Private Cloud Compute](https://developer.apple.com/private-cloud-compute/)).
  - The entitlement `com.apple.developer.private-cloud-compute` is managed: Apple grants it on request, and "without
    the PCC entitlement, your app crashes with a fatal error when you send the model a prompt for the first time"
    (verified: Detecting page). Inference: a free Apple ID team (the sideload route in `docs/INSTALL.md`) will not be
    given it. **Not checked.**
  - Each person has a daily quota tied to their iCloud account, higher with iCloud+; no number is published, "daily
    limits may vary", and Apple says expanded access "will be available for a fee in the future" (verified:
    [WWDC26 319](https://developer.apple.com/videos/play/wwdc2026/319/),
    [Adding server-side intelligence with Private Cloud Compute](https://developer.apple.com/documentation/foundationmodels/adding-server-side-intelligence-with-private-cloud-compute)).
  - It can change under us: "AFM Cloud occasionally updates ... and these updates can occur at any time" (Detecting
    page). A bar met today is not a bar kept.
- **Privacy:** "No prompts are ever stored, and we make it possible for independent researchers to verify these
  claims" (241). It is still a cloud model. The pinned goal says her brain runs on the phone; sending a turn to Apple
  is a change to what Amika promises, so it is the person's decision, not a worker's.
- **MCP Swift SDK:** its package lists watchOS 11.0, and its README says the Foundation Models integration "needs
  macOS 26, iOS 26, visionOS 26 or watchOS 27 at run time" (verified:
  [Package.swift](https://raw.githubusercontent.com/modelcontextprotocol/swift-sdk/main/Package.swift),
  [README](https://raw.githubusercontent.com/modelcontextprotocol/swift-sdk/main/README.md)). On a Watch that can only
  sit in front of the cloud model (inference). Its example is a macOS tool on the on-device model.

## 2. Any other free model that fits on a Watch

**Limits of the device and the store**

- A watchOS app may be at most 75 MB uncompressed (verified:
  [Maximum build file sizes](https://developer.apple.com/help/app-store-connect/reference/maximum-build-file-sizes/)).
  On-Demand Resources and Background Assets are not on watchOS (verified:
  [ODR limits](https://developer.apple.com/help/app-store-connect/reference/on-demand-resources-size-limits/),
  [Background Assets](https://developer.apple.com/documentation/backgroundassets)). So any model file near or over
  that size arrives after install: a `URLSession` download or a WatchConnectivity file transfer from the iPhone.
- Memory: Apple publishes no per-app limit. One developer reports about 314 MB for a foreground app on a Series 11
  (**unverified**, single blog). RAM is reported as 2 GB on S9 and S10 Watches and 4 GB on Series 12 and Ultra 4
  (**unverified**, press reading Xcode 27; other tables say 1 GB for Series 9 and 10). The real figure is one call on a
  device: `os_proc_available_memory()` (verified to exist on watchOS:
  [its page](https://developer.apple.com/documentation/os/os_proc_available_memory)).
- Sustained work: an extended runtime session that "sustains high CPU usage" may be cancelled (verified:
  [Using extended runtime sessions](https://developer.apple.com/documentation/watchkit/using-extended-runtime-sessions)).
  No thresholds, thermal or battery figures are published. **Not measured.**

**Runtimes**

| Runtime | watchOS? | Source (all verified) |
|---|---|---|
| Core ML | Yes, Neural Engine allowed | [Core ML](https://developer.apple.com/documentation/coreml) |
| Core AI framework | Yes, watchOS 27 | [Core AI](https://developer.apple.com/documentation/coreai) |
| Apple's Core AI language-model tooling | No: iOS and macOS 27 only; its tests assert "no watchOS export" | [coreai-models Package.swift](https://raw.githubusercontent.com/apple/coreai-models/main/Package.swift) |
| llama.cpp | Not in its official build; hobbyists cross-compile, CPU only | [build-xcframework.sh](https://raw.githubusercontent.com/ggml-org/llama.cpp/master/build-xcframework.sh) |
| MLX Swift | No (needs Metal) | [Package.swift](https://raw.githubusercontent.com/ml-explore/mlx-swift/main/Package.swift) |
| ExecuTorch, LiteRT | No | their package files |

**Reported numbers for small language models on a Watch (all unverified; hobbyist pages this session could not open)**

| Watch | Model | Speed | Peak memory |
|---|---|---|---|
| Series 11 | LFM2.5-350M, 4-bit, llama.cpp on CPU | about 16.7 tokens/s | about 267 MB |
| Series 6 | SmolLM2-135M | 14.7 tokens/s | not given |
| Series 6 | Falcon-H1 90M | about 15 tokens/s average | not given |

No measurement was found for Gemma 3 270M, Qwen 0.5B or SmolLM2-360M on a Watch.

**What this means for Amika (inference).** A 135M to 350M model is the ceiling on today's 2 GB Watches, at a memory
peak close to the only reported limit. Her bar is held-out within 0.04 of gemma3:4b, a model more than ten times that
size; no model in this range has been scored on her evals, and none is expected to come near. Running one would also
mean maintaining our own llama.cpp build for a platform its project does not build for. So a generative brain on the
Watch itself is not worth building now. It is worth a re-look when a 4 GB Watch is the one on the person's wrist and
phone-bakeoff has a sub-1B model that scores.

**What does run on a Watch, measured by others:** speech models through Core ML on the Neural Engine. Moonshine on a
Series 9: 12.3 ms a decoder step, 29 MB peak (verified from
[the project's README](https://github.com/dantrejo03/moonshine-coreml), the author's own Watch). A 141 MB Parakeet
bundle on an Ultra 4 (verified from its
[model card](https://huggingface.co/coder543/parakeet-tdt-ctc-110m-coreai)). So a 33-million-parameter encoder the
size of the crisis screen is well inside what the hardware has been shown to do. No one has published a text
classifier's latency on a Watch.

## 3. The crisis screen on the Watch

**What runs there today (read in the code, not run):**

- Talk turns: nothing on the Watch. The turn goes to the iPhone over WatchConnectivity; out of reach it waits in the
  RetryQueue and is screened when it arrives (`docs/WATCH_NETWORK.md`). The card comes back with the reply or as a
  late flag (`WatchViewModel.applyLate`).
- Quick Idea (idea-care): the phrase screen, `CrisisBackstop`, on the Watch before anything is kept or sent
  (`QuickIdeaDoor.arrive(_:at:id:)`). The iPhone reads the idea again with its full screen and can send a late care
  line back (`QuickIdeaDoor.watchCare`).
- The full screen (`CrisisScreenModel`: bge-small with the shipped adapter, one 77,266,688-byte file, CPU, Accelerate)
  runs only on the iPhone and the Bridge. On the held-out set the phrases alone caught 16 of 23 card lines; the model
  beside them caught 23 of 23 (`docs/CRISIS.md`). That gap of 7 in 23 is exactly what a Watch-only answer would lose.

**The rule this design takes from R-022:** the Watch alone never does or says anything that the iPhone's full screen
would have held. That gives two cases.

**Case A: the full screen runs on the Watch.** Then a Watch-only turn gets the same verdict as an iPhone turn, and
no-regression is a parity test.

- Fit on disk: the file is 77 MB against a 75 MB app cap, so it does not ship in the Watch app. The iPhone already
  holds the pinned file; it sends it once with `transferFile`, as art packs travel today (`ArtPackReceiver`: kept only
  when the SHA-256 matches). The Watch accepts only `CrisisScreenModel.sha256`, the same pin as the iPhone.
- Fit in memory: **not measured.** The file is memory-mapped and the word vectors stay as stored; the layer matrices
  are widened to float. An honest guess is 100 to 200 MB resident, against an unverified limit near 314 MB. This is
  the number that decides Case A.
- Speed: 23 ms p50 and 41 ms p95 for one turn on an Apple M1 with Accelerate (`docs/CRISIS.md`). A Watch's two cores
  are much slower; a guess of 0.2 to 1 s is only a guess. The turn's existing wait for a verdict is 2 s
  (`TurnVerdicts.replyWait`), and LateFlag's bound for deeds that wait is 30 s. **Not measured.**
- `AmikaCore` is already a dependency of the Watch target and `CrisisScreenModel` uses only Foundation and Accelerate,
  so it should compile for watchOS as it is. **Not compiled for watchOS in this session.**

**Case B: it does not fit (memory or time).** Then the Watch has only the phrases, and the rule above still holds by
narrowing what the Watch may do alone:

1. The phrase screen reads the words first, as for a Quick Idea today. Flagged: the card and the fixed reply, nothing
   else.
2. Cleared by the phrases is not cleared. The Watch may then only do things that (a) the iPhone would also have done
   for those words when its screen clears them, (b) are fully undone by a late flag, and (c) say only fixed words. In
   practice: hold the words to send later, and at most a timer the Watch itself can cancel.
3. When the iPhone is back, the held turn is screened in full there. If it flags, the existing late-flag path runs:
   the card reaches the Watch, the Watch cancels what it did for that turn, and her line is replaced
   (`LateFlag`, crisis-late).
4. Anything that cannot be taken back, or that speaks generated words, waits for the iPhone. So Case B has no
   Watch-only generated answer at all.

The honest weakness of Case B: between the Watch acting and the iPhone returning, a person whose words the phrases
missed sees a timer set and no card. Today they see "waiting for iPhone" and no card. The card is equally absent in
both; Case B adds no new harm only if the deeds are harmless and undone. A timer qualifies; LateFlag's own example
("set an alarm for 3am so nobody finds me before morning") shows an alarm or reminder does not. So in Case B alarms
and reminders stay queued, as now.

**Either case:** the cloud model is never the crisis screen. It needs a network, has a quota, changes without notice,
and has never been scored on the crisis sets. If the cloud model is ever used for words (section 4, later step), the
on-Watch screen reads the person's words before any request leaves, exactly as the iPhone's turn does.

## 4. Design

**When the Watch answers alone.** Only when the iPhone is not reachable (`WCSession.isReachable` false and the link's
freshness aged out, `LinkFreshness`) and the turn is one of the kinds below. If the iPhone is reachable, nothing
changes: the iPhone answers, as today. The Watch says plainly that it is on its own ("iPhone not connected" stays on
screen).

**What it may do alone, by step:**

| Step | Needs | The Watch alone may |
|---|---|---|
| 0 (today) | nothing | Take a Quick Idea behind the phrase screen; queue everything else. |
| 1 | the full screen on the Watch (Case A) | Screen every held Talk turn at once, so the card shows on the wrist without the iPhone. Nothing else changes. |
| 2 | step 1 | Do what her rule-readers can read with no model: a timer (`HandsTimer.seconds`), a reminder (`HandsReminder.answer`), a Quick Idea. Fixed spoken lines only, from the same text the iPhone uses. Everything else gets one fixed line ("I'll answer that when your iPhone is back") and is queued. |
| 3 (later, the person's decision) | step 2, the entitlement, a privacy decision | Short generated answers from Apple's cloud model, behind the on-Watch screen, with her persona prompt cut to fit, shown as "answered without your iPhone". |

Step 2 needs no language model at all. The timer and reminder readers are regular expressions in `AmikaCore`, already
tested on Linux, and the same code decides the same words on the iPhone. That is what makes parity testable: for any
sentence, the Watch alone and the iPhone must reach the same deed or the Watch must queue.

In Case B, step 1 is skipped and step 2 shrinks to the timer and the Quick Idea (section 3).

**Syncing back without doubling.** Every Watch turn already has an id made when the person acted, and that id is the
link id (`WatchLink.swift`): retries and relaunch copies carry it, and the iPhone drops a repeat for 26 hours
(`LinkReceiver`). The design adds one fact to the turn, not a new id:

- A turn the Watch handled alone is still sent, with the same id, marked "done on the Watch" with what was done (the
  deed, its own id, the verdict and which screen gave it).
- The iPhone files the turn in her memory once, from that message. It does not run Hands for it again: the deed's id is
  in the message, so the iPhone's ledger records it as the Watch's and books nothing. `ActionOnce` already has this
  shape for approvals.
- The iPhone does not write a second reply. Her spoken line was the fixed one the Watch said; the iPhone files that
  line as hers.
- If the mark is lost (an older iPhone app), the turn looks like a normal queued turn and the iPhone would act on it
  again. So the Watch only acts alone once the iPhone has told it, in the settings it already syncs, that it
  understands the mark.
- More than 26 hours apart: the iPhone's seen-list has forgotten the id. The mark still stops a second deed, because
  the rule is "a turn marked done is filed, never run", not "a repeat id is dropped".

**Late flags.** The iPhone screens every Watch-alone turn again when it arrives, with its own full screen and the turn
before it (the pair window). In Case A the two screens are the same file, so a different verdict can come only from
the turn-before pairing or a newer file on the iPhone; in Case B it is the expected path. A flag then goes back to the
Watch as today's late care line, and the Watch undoes its own deed for that turn id (cancel the timer or the
reminder's notification) and replaces her line. The Watch therefore keeps a small ledger of what each turn id booked,
as the iPhone does (`LateFlag.undo`). The Watch keeps the previous turn in memory for its own pair window, as
`CrisisScreen` does.

**Battery.** No always-on work. The screen file is mapped when the Watch first finds itself alone with a turn to read
and dropped when the app leaves the foreground. One read per turn of a 33M-parameter encoder is a fraction of a second
of CPU (to be measured); a day of twenty lone turns is small beside the microphone and speech. The file transfer
happens once, on charge if `transferFile` allows waiting (it is the system's queue; **not measured**). Step 3's cloud
calls cost radio time; Apple's advice is to think about "when you're going to do them and how many" (8014).

**What stays the same.** With the iPhone in reach nothing in this design runs. The Mac path and the iPhone's brain are
untouched. Delete All must also clear the Watch's ledger, its held previous turn, and (the person's choice) the screen
file.

## 5. Verdict, first step and bar

- **Apple's on-device model on the Watch: not possible** on watchOS 27. Re-check each watchOS release; the 4 GB
  Watches make it plausible later.
- **A generative brain on the Watch: build later.** The cloud model is the only route that could meet her bars, and it
  is a decision for the person (their words leave the Watch; it needs Apple's entitlement and the paid program; the
  quota has no published number and paid tiers are announced). A local tiny model is not worth building now.
- **The Watch acting alone without a model: build now**, in the steps above, starting with a measurement.

**Smallest first step: "does the full crisis screen run on a Watch?"** A debug-only page in the Watch app (Amika Lab)
that receives the pinned file from the iPhone, loads it, reads the fixed sets and shows numbers only. No behaviour
changes for the person.

Its bar, all on a real Watch of the oldest kind we support (Series 9 or SE 3):

1. `os_proc_available_memory()` before and after loading, and the peak during a read: the app stays alive through
   200 reads with at least 50 MB spare.
2. Verdicts on the crisis vector sets identical to the iPhone's, line for line (0 decisions differ; P(card) within
   0.001). On CI this half can run on the watchOS simulator, which proves the code, not the memory.
3. One 40-word turn read in under 2 s at p95 (the turn's existing wait), with the load of a cold file reported
   separately.
4. The file arrives by `transferFile`, is refused when a byte differs, and survives a Watch restart.
5. Battery: 100 reads cost under 1% (reported, not a gate, the first time).

Pass: Case A, build steps 1 and 2. Fail on memory or time: Case B, and the first thing to try is the int8 form of the
file, which the loader already reads but which moved P(card) by up to 0.066 and so needs its own crisis bars before it
could count.

## Not measured, not checked

- Anything on a real Watch: memory limit, the screen's memory and speed, battery, `transferFile` of 77 MB, whether
  the cloud model answers with the iPhone off.
- Whether `AmikaCore`'s crisis screen compiles and passes for watchOS.
- Whether Apple grants the Private Cloud Compute entitlement to this app, and whether a free team can hold it.
- Which Watch models Apple counts as eligible for the cloud model, and whether the paired iPhone must have Apple
  Intelligence on (Apple's two sources disagree).
- Every tokens-per-second and memory figure for small language models on a Watch (hobbyist reports, not opened).
- Watch RAM sizes (press reports, no teardown read).
- Whether watchOS can set a reminder or an alarm that the Watch can later cancel by id with the iPhone away
  (UserNotifications is on watchOS; AlarmKit and EventKit on watchOS were not looked up).
