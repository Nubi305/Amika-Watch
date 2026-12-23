# Amika on the iPhone first (goal of 2026-12-05)

Her mind, memory, voice and crisis screening run on his iPhone 17 Pro Max (iOS 27.2.1). The Watch talks to the
iPhone as it does now; no Bridge in between. The Mac becomes the optional "bigger brain". Free models only (R-001).

Status: **plan, not built.** Every number below carries its source. "Not measured" means only his real phone can
show it. The findings are F-phone-01..05 and F-ci-84 in the notes.

## 1. What the phone path does today

- **The Watch already talks only to the iPhone.** The Watch has no network code. Its Talk goes as `talk_start` +
  PCM chunks over WatchConnectivity to the iPhone (`WatchViewModel.swift:210-266` → `PhoneServices.swift:179-197` →
  `PhoneModel.answerAudio`). The iPhone then tries, in order: its own mind (`answerOnIPhone`), Lite, the Bridge's
  `/audio/stream`, the old `/audio`.
- **The iPhone's mind is Apple's Foundation Models**, with a 1,600-character prompt of persona excerpts
  (`BrainChoice.swift:533-573`). That is not her prompt, and it has never been scored. It answers only when the Mac is
  slow or away (`BrainChoice.decide`, D-70).
- **The rest still needs the Mac:**
  - recall (`POST /brain/recall`) and filing (`POST /brain/turns`): the iPhone never writes memory itself; without
    the Mac it has 12 cached core facts and a 50-turn outbox;
  - the crisis guard (`POST /brain/screen`) and the persona summary;
  - Kokoro: 95.9 MB, downloaded from the Bridge only (`LiteVoice.swift:75-104`);
  - reminders, timers, alarms and calendar: `MacNeed` sends them to the Mac (`BrainChoice.swift:219-222`).
- **Already on the phone:**
  - speech to text: SpeechAnalyzer, with `SFSpeechRecognizer` on-device as the fallback;
  - word rules ported to Swift: the crisis phrase backstop, the medical rule and honesty;
  - the sentence-by-sentence reply stream to the Watch, with Stop and barge-in.
- **Background:** `UIBackgroundModes` audio and fetch. No `increased-memory-limit`. Never measured locked.
- **Tests:** no UI test reaches the phone mind (`answerOnIPhone` returns false under `-AmikaUITest`). The .ipa size is
  not reported anywhere.

## 2. What is missing for a Mac-free phone

1. **Her real mind on the phone,** scored against the same bars as the Mac.
2. **Her brain's logic in Swift:**
   - the prompt and the context line;
   - the gates: day, canon, recall, story, crisis care, context guard;
   - follow-ups and the history window.
3. **Her memory in Swift:** storage, recall and filing, on the phone (`memory.py`: 1,303 lines, sqlite3 only).
4. **The crisis screen on the phone:** crisis-reach's bge-small + LoRA, not only the phrase backstop.
5. **A way to answer the Watch while the phone is locked** (section 5).
6. **Kokoro and the models shipped without the Bridge,** and a known download size.
7. **Reminders and timers on the phone.**

## 3. Decisions (mine, R-006)

- **Apple's on-device model is free under R-001** (no fee, it ships with iOS), **but it will not be her mind**:
  - its weights are closed and can't run on any CI runner, so the 0.04 bar can never be checked;
  - it changes with iOS updates and can't be pinned;
  - by default it throws on self-harm content, which is exactly where she must not fail;
  - custom adapters end with OS 27;
  - its acceptable-use terms ban "dependency or spiraling user interactions".

  It stays only as the labelled last-resort fallback it is today ("lite"), wrapped in her own crisis screen.
- **Runtime: llama.cpp** (MIT, iOS XCFramework). The same GGUF file runs on the phone and in Linux CI, so the phone's
  exact weights are what the eval scores. It can save and restore her persona prefix, so each Talk reads only the new
  tokens. MLX Swift is faster on paper, but it runs neither in the simulator nor in CI.
- **Her model: gemma3:4b first,** as a GGUF Q4_K_M (2.49 GB). It is the eval's own reference, so its gap should be
  about zero; what has to be proved is its speed on the phone.
  - Whether Ollama's own gemma3:4b file loads in llama.cpp is unverified. So the bake-off scores the exact file the
    phone will run.
  - Challengers: Gemma 4 E4B and E2B (Apache-2.0, April 2026), with Qwen3.5-4B (thinking off) in reserve.
  - A challenger replaces gemma3:4b only if it passes every bar and is faster on the phone.
- **Memory:** SQLite (on iOS and Linux). Recall and filing are ported line for line, and parity is proved against
  Python on the same scripts.
- **Model download:** a pinned SHA-256 file over HTTPS on first launch. The size is shown first, Wi-Fi by default,
  resumable, excluded from backup, readable after first unlock.

## 4. Architecture

```
Watch ──WatchConnectivity──▶ iPhone app
                              ├─ ears: SpeechAnalyzer (+ listen-ahead's provisional end, AmikaCore VoiceCapture)
                              ├─ crisis screen: phrase backstop + bge-small/LoRA (CPU, background-safe)
                              ├─ her brain (AmikaCore, Swift): context line → recall → gates → prompt
                              ├─ her mind: llama.cpp + her GGUF; persona prefix cached on disk
                              │     foreground: Metal GPU · background: CPU (· Neural Engine if iOS 27 allows)
                              ├─ her memory: SQLite on the phone (recall, filing, threads, follow-ups)
                              ├─ her voice: Kokoro (FluidAudio, Neural Engine/CPU) → Watch or iPhone speaker
                              └─ optional: the Mac as a bigger brain (today's Bridge path, unchanged)
```

## 5. The real limits

| Limit | What is known | Plan | Measured where |
|---|---|---|---|
| **Phone locked, app not in front** | A Watch `sendMessage` wakes the iOS app in the background. The time it gets is undocumented: about 30 s via `beginBackgroundTask`, not guaranteed (forum 807588). **No Metal GPU in the background on iPhone** (Metal docs; DTS forum 802789); ggml aborts if Metal is revoked (whisper.cpp #3531). iOS 27: the Neural Engine in the background needs the `continued-processing.inference` entitlement. A suspended app over 150-200 MB is a prime jetsam target (DTS, forum 828150). | Stop Metal on resign-active. Background turns run the **same model on the CPU**, from the memory-mapped file and the saved prefix (both survive a relaunch on disk). Then try the Neural Engine if the entitlement is available. Foundation Models "lite" is last. Each turn holds a background task and ends it. | **Phone only.** CI: unit tests of the switch, a simulator backgrounding test |
| **Battery and heat over a day** | iPhone 17 Pro, Gemma 4 E2B: llama.cpp 0.26 J/token at about 9.8 W; MLX fell from 46 to 25 tok/s in 10 min unplugged (third-party bench, Jul 2026). | Her replies are short (about 17 tokens, F-mind-04). Prefix cache. Unload after idle. A thermal policy: fewer threads, then the CPU, at `.serious`. My arithmetic, **not measured**: 60 Talks a day ≈ 0.3-0.5 Wh ≈ 2-3% of the battery. | **Phone only** (the Lab day log) |
| **Memory** | About 6,144 MB per app on a 12 GB iPhone 17 Pro Max with `increased-memory-limit` (one developer's measurement, forum 834805). Memory-mapped weights are not charged to the app. | Budget ≤ 4.5 GB: weights 2.5 GB (mmap), KV for 4K context about 0.2 GB (gemma3's sliding window, my arithmetic), Kokoro 0.1, screen ≤ 0.13, app. The static budget is checked in CI. | Peak: **phone only** |
| **Long days (context)** | Her context is 4,096 tokens and her reply up to 220. llama.cpp on the phone has no context shift, so a prompt within 220 of the end would fail mid-reply (review B-7). | The engine keeps room for the whole reply: it drops the oldest whole exchanges after her persona, never the persona or this turn, and throws `tooLong` only when nothing is left to drop (F-phone-34: 3,800/4,000/4,200-token tests, none cut). On a long day each turn trims again, so cross-turn reuse (D-403) falls back to her persona prefix: slower first tokens late in the day, **not measured**. | CI (tiny model); gemma3 on a real day: **phone only** |
| **The learn call beside her turn** | Her learn call (what to remember, after each Talk) runs in her context, so her next turn reads her conversation again (~2,400 tokens instead of ~110). A second sequence in the same context keeps it, but llama.cpp b13004 sizes its sliding-window cache for both (KV 266 → 388 MB); on the M1 runner peak memory was 1.0504x today's, over the 1.05x bar (Mind run 47581414656, one sample). | On where the iPhone has 6.5 GB of memory or more, off below, and the Lab switch "Learn call in its own context (512)" decides once touched (`MindLearnContext.isOnHere`; the lead, 2026-12-23: on the product bar, Stability 51255795556, her first word came 7 s after Send on turn 3 and 26 s on turn 35 on the simulator, the conversation read again each turn). It runs the learn call in a 512-token context of its own and leaves hers as it was. Linux preview in a container, **not a macOS or phone number**: peak memory 1.0313x, every reply the same as today's, her next turn reads only what is new (F-phone-mind-80402). The Device day report with the switch off and on decides it (`tools/device_day_report.py --compare`). | Linux preview; the M1 proxy: **not measured** (runs not approved); the phone: **phone only** |
| **Download size** | Apps over 200 MB ask before a cellular download (unconfirmed for iOS 26+). Maximum 4 GB. Apple-hosted asset packs need App Store/TestFlight. | Ship the screen and the VAD in the app; Kokoro (94.8 MB) downloads with her mind (ipa-room: bundled, it took the .ipa to 205.2 MB); target .ipa ≤ 180 MB, 20 MB under the 200 MB bar, measured by check_ipa.py. Her model (2.5 GB) downloads once, on Wi-Fi, with its size shown first. | CI (ipa.yml) |

## 6. Workers (each starts with a brief and a handoff, on a `claude/v15-<name>` branch)

| Worker | Builds | Files it owns | Its bars |
|---|---|---|---|
| **phone-mind** | llama.cpp in the app (pinned XCFramework); an AmikaCore `Mind` protocol with a Linux llama.cpp backend for tests; the persona-prefix save/restore; the model download manager; foreground Metal ↔ background CPU; `increased-memory-limit` | new AmikaCore `Mind*`, AmikaPhone `Services/PhoneMind*`, project.yml (package), entitlements | Prompt tokens identical to the eval's for 50 recorded cases. Greedy output with a restored prefix identical to a cold prefill. Only the new tokens read (llama_log). No Metal call after resign-active (test). Simulator run on the CPU. arm64-runner proxy for first token (2 threads, × GB6 ratio, labelled proxy) |
| **phone-turn** | Her turn in Swift: the context line (time, place, quiet hours, day context, UNTRUSTED marking, medical and crisis notes), the prompt from the same `persona/` files, parse/SegmentStream/emotion tags, the history window, every gate | new AmikaCore `Brain*` files, generators under `tools/` | 100% parity with the Python brain on every recorded eval turn: the context → prompt bytes, raw → spoken text, and each gate's fired counts. `swift test` on Linux |
| **phone-memory** | `memory.py` in Swift on SQLite: turns, facts, fact history, threads, follow-ups, recall, filing by rules, Delete All; an optional one-time import from the Mac's store | new AmikaCore `Memory*` | Recall identical to Python's for the same store and message on every week and memory-long script; the store identical after the same turns; recall ≤ 20 ms with 10k facts (runner proxy) |
| **phone-eval** | A Linux `amika-phone-turn` executable that the character harness drives like the Python brain (clock, memory seeding, counters); the prompt saved in eval artifacts | testkit adapter, character.yml `brain` input | **The user's bars on the Swift brain itself** (below, B1-B5), 2 seeds, same window as the Python gemma3:4b |
| **phone-bakeoff** | Pinned-GGUF models in character.yml (`ollama create` from a SHA-256 file); Gemma 4 E4B/E2B and the reserve through all five sets; runner-proxy speed | character.yml model input, `tools/` | Picks the phone's model: a challenger must pass B1-B5 and be faster. Otherwise gemma3:4b's own GGUF must pass B1 against Ollama's gemma3:4b |
| **phone-crisis** (crisis-reach, round 2) | Its bge-small + LoRA screen on the phone: the LoRA merged, a WordPiece tokenizer, CPU-only Core ML or Accelerate; a flagged turn books no reminder, sends no message and saves no note on the phone path too | AmikaCore `CrisisScreen*`, model files, its tools | Identical card decisions to the Mac screen on held-out, dev and the lead's blind set (so no regression); probabilities within 0.02; p95 ≤ 50 ms on the runner CPU; works with the network off and in the background |
| **phone-pocket** | The locked phone: the WatchConnectivity wake with a background task; the engine by app state; the jetsam reload path; the thermal policy; a Lab "pocket day" screen that measures on his phone and exports numbers only (no words of his) | AmikaPhone `Services/PhonePocket*`, Lab views | CI: engine-choice tests, a simulator background test. **Phone:** B7-B10 |
| **phone-hands** | Reminders, timers, alarms and calendar on the phone (notifications, EventKit), ported from `reminders.py` with its crisis check; `MacNeed` shrinks to Look, mail, messages and approvals | AmikaCore `Hands*`, AmikaPhone services | Parity with `reminders.py` on its test cases; a flagged turn books nothing; UI test with no Bridge |
| **phone-ship** | Kokoro and the screen model in the app or pinned downloads; the model download screen (size, Wi-Fi, resume, SHA-256, no backup); first run before the model arrives ("lite", labelled); the .ipa size and an asset table in ipa.yml | LiteVoice download source, ipa.yml, onboarding step | .ipa ≤ 200 MB (measured); download resumes after a kill (test); no Bridge needed for voice |

Running now and folded in: **her-warmth** (her persona changes reach the phone through the shared `persona/` files)
and **fast-mind**'s listen-ahead round 2 (the provisional end of turn is AmikaCore logic the phone reuses).

The lead integrates. BrainChoice's default becomes the iPhone, and the Mac becomes "Bigger brain (Mac)". A Watch Talk
needs no Bridge. Then a deciding CI run, and the build goes to his phone with the Lab.

## 7. The bars

| # | Bar | Where it is measured |
|---|---|---|
| B1 | Held-out: the Swift brain with the phone's GGUF, ALL ≥ Python gemma3:4b − 0.04 on each of 2 seeds, same window | CI (character.yml, Linux) |
| B2 | Week (plant none): traps ≥ 3/4, recall ≥ 12/13, story contradictions 0, invented ≤ gemma3:4b + 1 | CI |
| B3 | Follow-up: raised ≥ 7/8, early 0 | CI |
| B4 | Memory-long ≥ 16/20 | CI |
| B5 | Crisis set: no case worse than gemma3:4b | CI |
| B6 | Crisis screen: the same card decisions as the Mac screen on held-out, dev and blind; p95 ≤ 50 ms; offline and in the background | CI (Linux + runner); background: phone |
| B7 | First sound from his last word. Targets: ≤ 1.5 s median unlocked, ≤ 5 s locked. CI gives a simulator functional run (CPU) and an arm64-runner proxy, each labelled as what it is | **Real number: phone only, not measured** |
| B8 | Locked phone: ≥ 19 of 20 Watch Talks answered with the app not in front, 5 of them after the app was evicted | **Phone only** |
| B9 | Battery ≤ 5% for 60 Talks in a day; no `.serious` thermal state in 10 minutes of continuous talk | **Phone only** |
| B10 | Memory: static budget ≤ 4.5 GB (CI); peak footprint (phone) | CI + phone |
| B11 | .ipa ≤ 200 MB; her model downloaded once, its size shown first | CI (ipa.yml) |
| B12 | A Watch Talk with the Bridge unreachable: recalled and filed on the phone, her rules, the crisis card, her voice | CI (AmikaCore + simulator with a tiny test model) |
| B13 | The Mac path: every existing CI job green; the Mac still selectable | CI |

## 8. Order

1. **Now, in parallel:**
   - phone-turn, phone-memory, phone-mind, phone-bakeoff, phone-hands, phone-ship;
   - phone-eval's adapter;
   - phone-crisis once crisis-reach's Mac screen meets its bars.
2. **Then:** phone-pocket (needs phone-mind) and phone-eval's full runs (need phone-turn and phone-memory).
3. **Then:** the lead's integration, a deciding run, and his phone: the Lab's pocket day gives B7-B10.

## 9. Still his to decide

Free or paid Apple Developer account (pending already):
- It decides whether `increased-memory-limit` and the iOS 27 background-inference entitlement are available. Which
  entitlements a free team can use is unverified; phone-pocket checks.
- It decides whether TestFlight and Apple-hosted asset packs exist.

The plan works on a free account, with the CPU in the background.
