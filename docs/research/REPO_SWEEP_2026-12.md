<!-- Written by the lead from an eight-lane research sweep on 2026-12-19 (91 findings, each page opened by the researcher). Ideas only: no code is copied (R-017). Licenses are as each page stated them; flagged ones are ideas only. -->

# Research ranking: what to take for Amika

The user is called they/them throughout. Every idea here gets rebuilt in Amika's own code. No code gets copied (R-017). Where a source's license is non-commercial, copyleft, source-available or unclear, it is flagged and treated as ideas only.

## 1. Top 12 ideas to take

**1. Understand requests with a small tool-calling model that has an explicit "can't route" answer and a confidence gate**
- **Idea:** Replace the word rules with a small on-device tool caller.
  - It must always output a call. When it can't route, it says so: `intent_unclear(ambiguous | off_topic | incomplete | unsupported)`. An "incomplete" answer leads to a follow-up question.
  - The app acts on a call only when token confidence is high and every argument comes from the user's own words. Anything else goes to the main mind.
  - Copy Bobby's reminder tool rules:
    - set_reminder takes either a time or a delay, never both.
    - A time with no day means its next occurrence.
    - Delete only works on ids returned by a list call.
    - What she says to confirm is what was actually saved.
- **Sources:**
  - distil-home-assistant-qwen3, https://huggingface.co/distil-labs/distil-home-assistant-qwen3, Apache 2.0.
  - jarvis-router, https://huggingface.co/Ratnesh123/jarvis-router, gemma (the card says the Gemma Terms of Use apply). Gate design only; the card measures nothing.
  - Bobby, https://github.com/pebble-dev/bobby-assistant, Apache 2.0 (README: "Apache 2.0; see LICENSE for details").
  - The training method comes from PhoneAgent-1.7B, https://huggingface.co/alexc09/PhoneAgent-1.7B, Tag 'lfm1.0'; the card calls it 'LFM Open License v1.0' and says commercial use by entities with USD 10M or more annual revenue is not licensed. **Flag: revenue-capped, non-OSI.**
- **Effort:** M
- **Why #1:** Routing is 57% right today, and every errand depends on it. The explicit fallback keeps "0% ordinary talk taken as orders" testable while accuracy goes up.

**2. Location reminders ("when I get to X" / "when I leave X")**
- **Idea:** Use iOS region monitoring, so she never tracks location herself.
  - After about 10 minutes still, turn GPS off and arm a 150 m CLMonitor geofence that wakes on leaving. Significant-location change is the fallback.
  - Name the stop with MKLocalPointsOfInterestRequest.
  - Show region-monitoring failures in her UI and logs. Alert the user when background recording is interrupted.
  - Require a shared secret on any intent that changes location state.
  - A Shortcut can push "I'm here" when region monitoring is unreliable (Home Assistant's UpdateLocationAppIntent).
- **Sources:**
  - OwnTracks iOS, https://github.com/owntracks/ios, MIT License (LICENSE file; it also lists ISC, BSD and MIT-style notices for libsodium, CocoaLumberJack and ABStaticTableViewController).
  - Waytrace, https://github.com/lxyeternal/PathTracker, PolyForm Noncommercial 1.0.0 (per README; GitHub shows NOASSERTION). **Flag: non-commercial, ideas only.**
  - Remder, https://github.com/IneshS0154/Remder-intelligent-Reminders, None shown on the page. **Flag: no license.**
  - Home Assistant iOS, https://github.com/home-assistant/iOS, Apache-2.0.
- **Effort:** M
- **Why here:** Missing today, and it's the reminder a phone companion can't fake. No source gives battery measurements, so battery cost is not measured.

**3. Reminders that actually land: strength levels, one-tap Done/Snooze, nothing lost**
- **Idea:**
  - Give each reminder a strength:
    - **Gentle:** a notification with Complete and Snooze (5 to 60 min).
    - **Firm:** a Live Activity countdown that starts N minutes before the due time.
    - **Urgent:** an AlarmKit alarm that rings through Silent and Focus.
    - **Persistent:** follow-ups every 5 to 30 minutes until marked done.
  - Put Done and Snooze on the widget as interactive App Intents. Save locally first, and never roll back a done tap because sync failed.
  - Keep an outbox. If the Watch or phone is unreachable when a reminder fires, it waits in a persisted queue (newest 50, kept 24 h) and is delivered on reconnect.
  - Fixed-time reminders fire without calling the model.
- **Sources:**
  - Remder (above). **Flag: no license.**
  - Open Habit, https://github.com/zamai/open-habit, MIT.
  - glasses-platform, https://github.com/100yenadmin/glasses-platform, MIT license.
  - MochiBot, https://github.com/shikidmsh-rgb/mochibot, MIT ("MochiBot 采用 MIT 许可证").
- **Effort:** M (the Open Habit and outbox parts are S)
- **Why here:** This is the core "give me reminders" ask. She already has AlarmKit and reminders; this makes them hard to miss and one tap to clear.

**4. A proactive gate in code, not in the model**
- **Idea:** Every line she says first passes code gates:
  - **Active window:** start inclusive, end exclusive, overnight windows allowed, safe across daylight-saving changes. A one-shot that falls due in quiet hours waits; a recurring check in quiet hours is skipped.
  - **Daily budget by the user's local calendar day:** Omi counted by UTC, which allowed up to 18 notices in one Los Angeles day. Add a test for this.
  - **Repeats:** a per-topic cooldown (example 4 h), and a fingerprint of the content so nothing unchanged is said twice.
  - **Presence:** during a call or CarPlay, keep the card but silence her voice, and defer rather than drop.
  - **Snooze presets:** 1 h, 4 h, 8 h, and until 9 AM.
  - **Reason codes** for every held line (quiet_hours, duplicate_digest, suppressed_snoozed).
  - **Quiet outcomes** (no_change, progress, done, blocked, needs_attention), with the last meaningful result fed into the next check.
  - A new report replaces the unread one instead of stacking.
  - Only the user turns it on or off.
  - Finding a task never notifies by itself. Each line says why it matters now and offers one action: Do now, Later or Dismiss.
  - Pick the iOS interruption level (passive, active, time-sensitive) from need × affinity × context.
  - Score it on blind sets with four outcomes: Missed-Needed, Non-Response, Correct-Detection and False-Alarm. Report false alarms on their own.
- **Sources:**
  - OpenClaw, https://github.com/openclaw/openclaw, MIT license.
  - Omi, https://github.com/BasedHardware/omi, MIT license (README: "MIT. See LICENSE.").
  - Kai 9000, https://github.com/SimonSchubert/Kai, Apache-2.0 license.
  - proactive-agent-loop, https://github.com/MarkLernReBar/proactive-agent-loop, MIT license.
  - AttentionAI, https://github.com/AbinAcharya/AttentionAI, None shown (README 'License / scope note' only says "This is a personal project"). Ideas only. **Flag: no license.**
  - ProactiveAgent, https://github.com/thunlp/ProactiveAgent, Apache-2.0 (repo; the data is also Apache-2.0). The Hugging Face model card (YancyLee/ProactiveAgent) shows no license.
- **Effort:** M
- **Why here:** She already speaks first (the morning line, leave-time nudges, the daily follow-up), and ideas #5 to #9 add more reasons to speak. This gate keeps that from turning into spam. It makes the steal list's max-2-a-day and quiet-hours rule testable with fixed clocks. Omi's epic default (2 a day, 90 min apart) matches it.

**5. Facts that know their time: expiring plans, gentle checks, "Why do you remember this?"**
- **Idea:**
  - Each fact gets valid-from and valid-until dates and a link to the turn it came from.
  - A contradiction closes the old fact's window instead of deleting it, so she can still answer "where did I live before?".
  - Time-bound facts expire. After "exam tomorrow" passes, she asks once how it went, then archives it.
  - Uncertain facts climb from suspected to confirmed to established. She checks one naturally ("you're still at the bakery job, right?") instead of stating it as true.
  - A "Why do you remember this?" button shows the source turn, the date and how often she used the fact.
  - Chat only reads memory. Writes come only from recorded events.
- **Sources:**
  - Graphiti, https://github.com/getzep/graphiti, Apache-2.0.
  - supermemory, https://github.com/supermemoryai/supermemory, MIT.
  - Riverse, https://github.com/wangjiake/jkriver, "AGPL-3.0 — free to use, modifications must be open-sourced" (commercial/closed-source use by separate contact). **Flag: copyleft, ideas only.**
  - LongMemory / OpenMemory, https://github.com/CaviraOSS/OpenMemory, Apache-2.0 (the separate n8n community node is MIT).
  - Miru, https://github.com/kiyotakali/Miru, Apache License 2.0 (third-party parts under their own licenses; the README asks commercial deployers to notify the author, no approval or fee).
- **Effort:** M
- **Why here:** Turns memory into follow-ups that feel like someone was listening. It also fits R-002 (claim only what was checked). Build it in her SQLite store, with no graph database on the phone.

**6. Hear when they're done, and let them cut in**
- **Idea:**
  - **(a) End of turn:** run Smart Turn on each pause and end the turn only when it says the user is done, with a silence cap of about 2 s. Never run it while she speaks.
  - **(b) Barge-in rules** on the existing interrupt event:
    - Confirm a barge-in after 1.0 s of continuous speech.
    - Resume her if the user stops within 0.4 s.
    - Apply a 0.3 s guard after she stops playing.
    - Reset to Idle on empty speech-to-text.
    - Drive every timer from an injected clock.
  - **(c) Echo cancellation:** first try Apple's built-in voice processing with her playback moved into the same AVAudioEngine (free). If that fails, use LocalVQE v1.4-AEC (about 3 MB) with the exact rendered samples as the reference.
  - Keep the crisis screen on the raw mic. LocalVQE warns it may attenuate screaming or crying.
- **Sources:**
  - Smart Turn v3.2, https://github.com/pipecat-ai/smart-turn, BSD-2-Clause (README: "a truly open model (BSD 2-clause license)"; HF cards: bsd-2-clause).
  - speech-core, https://github.com/soniqo/speech-core, Apache-2.0.
  - LocalVQE, https://github.com/localai-org/LocalVQE, Apache-2.0 (weights trained on ICASSP 2023 DNS Challenge data, CC BY 4.0).
- **Effort:** S for Smart Turn, M for barge-in and echo cancellation
- **Why here:** The Watch's 1.5 s end cut in during the user's pause 25 times in the listen-ahead set (F-voice-13), and a cut-off request becomes a wrong errand. Barge-in is what makes talking to her feel like a conversation. Timing: Smart Turn's Core ML build runs at 3.5 ms mean on an M5 Pro; no source has measured an iPhone.

**7. Briefings and recaps built from sections and fired by events**
- **Idea:**
  - Build the morning, evening and weekly briefings as a declared list of sections (messages, calendar, health, news) that the user can switch on and off.
  - One failed source never blocks the rest, and there is a text-only fallback.
  - The morning check-in fires when last night's sleep data actually arrives from the Watch, or on a wake-up or Focus Shortcut trigger, not at a fixed time.
  - Every health number she quotes carries its source label.
  - Her health tool asks for summaries (get_sleep_summary, get_timeseries) and only the metrics the question needs go into the prompt.
  - Each message kind gets its own cap inside the global budget, with a "fewer of these" button.
- **Sources:**
  - OpenJarvis morning_digest, https://github.com/open-jarvis/openjarvis, Apache-2.0 license.
  - Open Wearables, https://github.com/the-momentum/open-wearables, MIT license.
  - HealthGPT, https://github.com/StanfordBDHG/HealthGPT, MIT License.
  - Steward, https://github.com/sujallchaudhary/steward, Apache-2.0 ("Apache License 2.0").
- **Effort:** M
- **Why here:** Evening and weekly recaps are missing today. Firing on events means she never comments on a night that hasn't synced. OpenJarvis's minimal preset uses a paid OpenAI voice; use her on-device voice instead (R-001).

**8. Her own promises, and the user's habits**
- **Idea:**
  - Keep a list of things she said she would do, shown on the memory screen.
  - She can leave herself a note to raise something later, separate from the user's reminders.
  - She brings back topics they left unfinished.
  - Habit check-ins with streaks and progress stats on the Watch.
  - Fixed-time reminders fire with no model call.
- **Sources:**
  - Miru (above), Apache License 2.0 (third-party parts under their own licenses; the README asks commercial deployers to notify the author, no approval or fee).
  - MochiBot (above), MIT ("MochiBot 采用 MIT 许可证").
- **Effort:** S (Miru) / M (MochiBot)
- **Why here:** Doing real tasks includes her keeping her word. Habits give the user a daily reason to raise their wrist. Anything she raises on her own goes through #4's gate.

**9. Birthdays and "our dates", from a nightly pass**
- **Idea:**
  - During a turn, do only a cheap timestamped write. While the phone charges, an iOS background task merges duplicates, settles contradictions, groups turns by topic and expires stale follow-ups (example: 30 days).
  - In the same pass, pull birthdays and anniversaries from contacts and from what the user says (for example, the first day they talked). Date each one by the real timestamp of its source message and mark it once a year.
- **Sources:**
  - LightMem, https://github.com/zjunlp/LightMem, MIT.
  - proactive-agent-loop (above), MIT license.
  - astrbot_plugin_private_companion, https://github.com/menglimi/astrbot_plugin_private_companion, 陪伴插件非商业源码共享许可协议 1.0 (LicenseRef-Private-Companion-NC-1.0): non-commercial, no paid use, modified versions must disclose source. The page says v7.6.5 remains under AGPL-3.0-only. **Flag: non-commercial, ideas only.**
- **Effort:** M (the dates part is S)
- **Why here:** Birthdays are missing today. The nightly pass also keeps live replies fast and the phone cool. iOS background time for it is not measured.

**10. One tap from the wrist: capture, confirm, choose**
- **Idea:**
  - A complication, a Control Center control or the Action Button starts capture on the Watch.
  - Audio waits offline, then moves to the iPhone over WatchConnectivity. It is transcribed and sorted into a note, reminder or task before the app is opened, and a one-line confirmation plus a haptic comes back to the Watch.
  - Distinct haptics for done, needs you and failed.
  - When she needs a choice, she shows numbered options to tap.
  - Watch states show where an errand stands: listening, thinking, working, needs you, done, blocked, sleep.
  - Quick-reply chips sit under her replies.
- **Sources:**
  - VivaDicta, https://github.com/n0an/VivaDicta, MIT.
  - Pebble mobile app, https://github.com/coredevices/mobileapp, GPL-3.0 (README: dual-licensed by Core Devices LLC under GPLv3 or a paid Core Devices Commercial License). **Flag: copyleft, ideas only.**
  - claude-watch, https://github.com/shobhit99/claude-watch, MIT.
  - Chums, https://github.com/lcoutodemos/chums, Apache License 2.0, for the code and the character art.
  - gemini-watch, https://github.com/cyroz1/gemini-watch, MIT License.
- **Effort:** S/M
- **Why here:** Extends the existing QuickIdea path from "save an idea" to "a real errand from the wrist, with proof it was saved". This answers the "easy access" ask.

**11. Smart home, safe by default**
- **Idea:**
  - Control HomeKit through HMHomeManager in the iPhone app (needs the HomeKit entitlement).
  - Read-only by default, with control tools hidden until the user opts in, and a device allowlist.
  - Dry-run every change first.
  - Report each write as verified, write_failed or write_unconfirmed, and treat unconfirmed as an error so she never claims a light is off when it isn't.
  - Add explicit confirmation for locks and doors; HomeClaw's README doesn't describe this.
- **Source:** HomeClaw, https://github.com/omarshahine/HomeClaw, MIT.
- **Effort:** L
- **Why here:** Missing today and a big step toward doing real things. It is ranked lower because the effort is L and HomeClaw runs as a macOS 26 Catalyst app, so the iPhone path is not proven by the source.

**12. Let system Siri use her actions (iOS 27)**
- **Idea:**
  - Expose her real actions (add reminder, plan errand, check today) as iOS 27 Siri tools.
  - Make her reminders and places IndexedEntity with property descriptions, and show results as snippet cards.
  - Tag her detail screens with appEntityIdentifier so "remind me about this" works on screen.
  - Check every model-filled entity in perform().
  - Ship one integration test per App Intent.
- **Sources:**
  - siri-ai-sample, https://github.com/artemnovichkov/siri-ai-sample, MIT.
  - Open Habit (above), MIT.
  - Home Assistant iOS (above), Apache-2.0.
- **Effort:** M
- **Why here:** Lets Siri pick and fill her actions from anywhere, beyond the fixed Siri phrases she has now. This is a sample app, and its tool choice against real Siri is "not tested".

**Just missed:**
- "Listen with her": a memory per song and callbacks to lyrics the user quoted. Duetto, https://github.com/avisforevelyn/Duetto, MIT.
- Her own voice live on the iPhone through Pocket TTS. https://github.com/kyutai-labs/pocket-tts, Code: MIT. Weights (HF kyutai/pocket-tts): cc-by-4.0, gated (agree to share HF info); each voice has its own license; the card prohibits cloning without explicit lawful consent. **Flag: gated weights, per-voice licenses.**
- "Play with her": CedarDuet, https://github.com/Zizuixixiang/cedarduet, PolyForm Noncommercial License 1.0.0. **Flag: non-commercial.**

## 2. Models to try for understanding requests

| Model | Params | License | GGUF | Tool-call numbers (as reported) |
|---|---|---|---|---|
| LFM3-1.7B (Liquid AI) https://huggingface.co/LiquidAI/LFM3-1.7B | 1.73B dense | LFM Open License v1.0 (tag: lfm1.0). **Flag: non-OSI; PhoneAgent's card says this license excludes commercial use by entities with USD 10M+ annual revenue** | Official Q4_0 1.05 GB, Q4_K_M 1.1 GB, Q8_0 1.85 GB. Needs llama.cpp b11960+; the phone runs b13004 (D-320/D-536), but loading it there is not tested | BFCL V4 71.39 (vendor-run; vs Qwen3.5-4B 55.12, Qwen3.5-9B 62.83, MiniCPM5-2B 62.65, Gemma 4 E4B 48.25). ToolSandbox 80.36, tau3-bench 68.01. Qwen's own card gives Qwen3.5-4B 50.3, so harnesses differ. iPhone speed not measured. |
| Granite 4.0 1B (IBM) https://huggingface.co/ibm-granite/granite-4.0-1b | "1B Dense" is 1.6B per the architecture table (metadata says 2B) | apache-2.0 | No official GGUF named; 49 quantizations listed | BFCL v3: 54.82 (1B Dense), 50.21 (H 1B), 43.32 (H 350M), 39.32 (350M). No phone memory or speed figures. |
| LFM2.5-1.2B-Instruct (Liquid AI) https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct | 1.17B | lfm1.0. **Flag: non-OSI** | Official GGUF (also MLX 8-bit, ONNX) | BFCLv3 49.12 (vs Qwen3-1.7B 46.30, Granite 4.0-1B 52.43, Llama 3.2 1B 21.44, Gemma 3 1B 16.64; custom Liquid handler). Galaxy S25 Ultra CPU, Q4_0: decode 70 tok/s, prefill 335 tok/s, 719 MB. |

**Why these three:**
- **LFM3-1.7B** has the strongest reported numbers. Its XML call format won't fit the phone's JSON grammar path (D-377) as-is and needs a parser. That is inferred from the format; not tested.
- **Granite 4.0 1B** has the cleanest license, and its JSON-in-`<tool_call>` output fits the JSON grammar.
- **LFM2.5-1.2B** is the cheapest and the only one with measured phone-class speed and RAM. It gives JSON calls when the system prompt asks.
- BFCL v3 and v4 aren't comparable, and vendor cards disagree (Granite 1B is 54.82 on IBM's card and 52.43 on Liquid's). Only the bench decides.

**Alternates:**
- BotPsy-0.8B, https://huggingface.co/qvac/BotPsy-0.8B, Apache 2.0 ('licensed by Tether Data, S.A. de C.V. under the Apache 2.0 license'). BFCL v4 44.0, multi-turn up from 7.5 to 46.1, Q4_K_M GGUF. Its card says not to use it for decisions about money, personal information or health, and it has no memory or speed figures.
- FunctionGemma 270M, as a later fine-tune target for a tiny first-stage router. Mobile Actions score went from 58% to 85% after fine-tuning. Its license is gated gemma.

**Test plan (Mac away, phone only):**
- **LFM3-1.7B:** load the Q4_K_M GGUF in the phone's llama.cpp b13004, pass the fixed errand list as tools, parse the XML calls, and run the 439-request bench.
- **Granite 4.0 1B:** quantize to Q4_K_M (no official GGUF), pass tools in `<tools>`, constrain the output with the JSON grammar, and run the 439-request bench.
- **LFM2.5-1.2B:** load the official Q4_0, ask for JSON calls in the system prompt, apply the JSON grammar, and run the 439-request bench.
- **Pass bar for all three:** beat 57% right with 0% ordinary talk taken as orders. Record peak RAM and time to first token on an iPhone-class device; none is measured yet.

## 3. For her 3D motion

1. **TalkingHead**, https://github.com/met4citizen/TalkingHead. MIT license (repo sidebar). README: example avatars have their own terms, e.g. brunette.glb is CC BY-NC 4.0, and no assets ship with the class releases. **Flag: don't use its example avatars.**
   - **Weight shift:** idle pose changes every 5 to 30 s between side, hip and straight stances, with weight on one foot, mirrored to shift it, and a 2 s eased change.
   - **Eye contact:** chance 0.2 when idle, 0.5 when speaking.
   - **Timers:** skewed random timers for blink, gaze and pose delays.
   - **Smoothing:** one rule for every face value, `value + diff*(1-exp(-v*dt))`, with a snap when within 0.005.
   - **Mouth timing:** each shape starts early and overlaps its neighbours. Peak is 0.9 for lip shapes and 0.6 for the rest, and each shape lasts at most 200 ms.
   - **Gestures:** an emoji-to-gesture table (handup, index, ok, thumbup, thumbdown, side, shrug). ChatdollKit, https://github.com/uezo/ChatdollKit (Apache-2.0), does the same with `[anim:]` and `[face:]` tags the model chooses from a fixed list. They are stripped before speech, unknown names are dropped, and the director's own limits still apply.
   - **Effort:** M
2. **HeadTTS**, https://github.com/met4citizen/HeadTTS. MIT license. README: 'MIT licensed, doesn't use eSpeak or any other GPL-licensed module'; Kokoro model and transformers.js are Apache 2.0.
   - It supplies the timing producer that LipSyncTimings.swift is missing. It walks Kokoro's per-token durations over the misaki phonemes and emits (mouth shape, start, length).
   - Rules: stress marks ˈ and ˌ don't move the start; ː stretches the previous shape; h, glottal stop and punctuation hold the previous shape; starts shift -10 ms and ends +10 ms.
   - Its misaki-to-15-Oculus-viseme table folds into VRM's five vowels.
   - **Effort:** S
3. **AIRI**, https://github.com/moeru-ai/airi. MIT license.
   - An emotion table where each emotion also nudges the mouth (happy 0.7 + aa 0.2; surprised 0.8 + oh 0.4), with strengths capped at 0.7 to 0.8.
   - Blend times per emotion: surprised 0.15 s, angry 0.3 s, happy 0.4 s, neutral 0.6 s. Blends ease from the current weights and return to neutral automatically.
   - Blinks pause while an expression is held.
   - Idle eye-jump gaps come from a 10-band table (800 to 4800 ms) with a ±0.25 target offset. As written the table sums to 1.715, so normalize it first.
   - **Effort:** S
4. **Live2D Cubism Native Framework**, https://github.com/Live2D/CubismNativeFramework. Live2D Open Software license (stated in each source file header). Page: 'Please check the license before using this framework.' Not an OSI license; numbers and structure only. **Flag: non-OSI.**
   - **Breathing:** sine waves whose periods never line up, so the loop doesn't visibly repeat. Head X ±15 at 6.5345 s, head Y ±8 at 3.5345 s, head Z ±10 at 5.5345 s, body X ±4 at 15.5345 s, breath 0.5±0.5 at 3.2345 s, each at weight 0.5.
   - **Blink:** uneven, closing 0.10 s, shut 0.05 s, opening 0.15 s.
   - **Gaze:** one target spread over body (10), head (30) and eyes (1.0), so they turn together.
   - **Effort:** S. Mapping these onto VRM spine, neck and head as additive rotations is our own step and is untested.
5. **VRMC_springBone-1.0 "center" space**, https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_springBone-1.0/README.md. Not stated on the spec page or the repo page; no LICENSE or LICENSE.md at the repo root (raw fetch 404). three-vrm is MIT. **Flag: spec license unclear.**
   - Run each hair and skirt chain in a center space tied to her body, so weight shifts and screen moves don't whip the hair. Gravity stays in world space.
   - Tune to MOTION_SPEC (swing period 1.2 to 1.6 s, tips lag 100 to 250 ms, 1 to 3 overshoots) and hold the tuning with a test. Whether VRMKit already exposes center is not checked.
   - **Effort:** S

VRMKit (MIT, commit Dec 19, 2026) is confirmed active. Build the clip library as .vrma files with its retargeting.

## 4. Skip

| Finding | Why skip (or not now) |
|---|---|
| NVIDIA PersonaPlex | 7B with no iPhone path. The Apple Silicon port needs an M-series chip and the attached Mac is x64. Keep only the backchannel idea ("mm-hm" at pauses Smart Turn calls unfinished). |
| Kyutai STT 1B / moshi-swift / unmute | About 1B is heavy next to her mind, the moshi-swift iOS app is "only a proof of concept", and unmute needs Linux plus CUDA. Quality reference only. |
| Scowld / LFM3-Audio-2B | Effort L, the lfm1.0 terms weren't read, and iPhone speed is not measured. Later. |
| NeuTTS-2E | Early alpha and gated, with no cloning, and its voices aren't hers. Listening reference at most. |
| Chatterbox (named in NeuTTS evidence) | Retired research since August 2026. |
| TEN Turn Detection (named in Smart Turn evidence) | 7B text-only; not usable on a phone. |
| openWakeWord (named in microWakeWord evidence) | Stale (v0.6.0, 2024-02-11), and its models are CC BY-NC-SA 4.0. **Non-commercial.** |
| microWakeWord | Effort L, no false-accept numbers, and the README warns output is likely unusable without substantial experimentation. Later. |
| KWS Zipformer 3M | 0.27 false positives per utterance and no watchOS. Only ever a first-stage gate; not now. |
| GestureLSM | Not for the phone. Offline Mac use needs a body-model license check (EMAGE was already ruled out on SMPL-X terms). |
| MaAI | Models are cc-by-nc-nd-4.0, so they can't ship. A rule-based nod layer could be rebuilt later. **Non-commercial.** |
| CMU BVH (cmubvh) | No LICENSE file and no visible commit history. **License unclear.** |
| HeadAudio | A fallback mouth for audio with no timings. Not needed once HeadTTS-style timings exist; compare later. |
| Arch-Router-1.5B | Research license not read, no benchmark numbers, 2025. **License unclear.** |
| TinyAgent-1.1B + ToolRAG | Old (May 2024). ToolRAG matters only if the action list outgrows a small router. |
| PhoneAgent-1.7B (model) | No alarm, weather or music tools, and its dataset returned 401. Copy the method (#1), not the weights. **Revenue-capped license.** |
| distil-home-assistant-qwen3 (model) | Only 6 smart-home functions. Take the recipe and fallback design (#1). |
| jarvis-router (model) | No accuracy, latency or tool list on the card. Design idea only. |
| Qwen3.5 0.8B/2B | 0.8B scores BFCL-V4 25.3, and the 2B card warns of thinking loops. Fine-tune base only. |
| HALO-8K data | No license shown. Use its label scheme (L0 to L3, timing, intensity) in our own blind sets only. **License unclear.** |
| ProactiveAgent HF weights | The card shows no license. Use the four outcome labels only (#4). **License unclear.** |
| thoughtful-agents | Last commit March 2025 and switched to a hosted model. Listening while the user talks with someone collides with the steal list's no-listening-without-consent rule. |
| GAIA | PolyForm Noncommercial. Mostly covered by leave-time nudges and #7; only the 10-minute join-link heads-up is new. **Non-commercial.** |
| WatchGPT | PolyForm Noncommercial and paid OpenAI models. Already read under D-17. **Non-commercial.** |
| ClawWatch | AGPL and a cloud LLM. Its Watch-local command router overlaps #1 and #10. **Copyleft.** |
| OpenGlasses | BSL 1.1, non-commercial. The "what she sent" inspector is a good trust idea for later. **Source-available, non-commercial.** |
| Yuralume | BSL 1.1. The proactive pipeline is covered by #4; the "lived day" is later persona work. **Source-available, non-commercial.** |
| Kin Mind | AGPL. Mood half-lives and time letters are later companion depth. **Copyleft.** |
| revive-companion, Persisto Mate | Overlap #4. revive doesn't explain how its 0.5 and 0.7 values interact, and Persisto has 5 stars. The learned body clock is a later tweak to quiet hours. |
| AICO | Archived 2026-06-29. |
| Omi "listen to this" mode | Effort L. The steal list allows explicit listening only. Later, opt-in. |
| xiaozhi-esp32 | ESP32 firmware. Speaker recognition is a later idea. |
| Home Assistant iOS (surface layout) | She already has Siri phrases, Action Button, Control Center, Live Activity, widgets and a complication. Only UpdateLocationAppIntent is kept (#2). |
| Coucou | She already has Live Activities and controls. The handoff only matters with the optional Mac, and its assets are "all rights reserved". |
| Vikunja Tasks | GPL-3.0, and she already has widgets. Siri reading a task back before saving could fold into #12. **Copyleft.** |
| MoMo Agent | AGPL. She already has EventKit writes and a memory screen; provenance is in #5. **Copyleft, non-commercial art.** |
| Letta | Its memory details come only from search snippets, not opened pages. The idea overlaps #9. |
| Mem0, EverOS, Nemori | They default to hosted models or remote embeddings, so fully local is not shown. The add-only idea overlaps #5. |
| Memobase, A-MEM | Server stack or research code, with activity slowed (2026-01-11, 2025-12-12). |
| Cognee | Effort L and adds models (app-size budget). Its extractor is labeled a demo. |
| HealthGPT's 8B on-device model | Larger than the 4B phone target. The prompt idea is kept in #7. |

## 5. All findings

"Flag" marks licenses that are non-commercial (NC), copyleft, non-OSI, gated, or unclear.

| Lane | Name | URL | License | Last activity | Flag |
|---|---|---|---|---|---|
| tool-models | LFM3-1.7B (Liquid AI) | https://huggingface.co/LiquidAI/LFM3-1.7B | LFM Open License v1.0 (tag: lfm1.0) | "Updated Oct 28" (no year); report ~2026-11-29 | non-OSI |
| tool-models | PhoneAgent-1.7B | https://huggingface.co/alexc09/PhoneAgent-1.7B | Tag 'lfm1.0'; the card calls it 'LFM Open License v1.0' and says commercial use by entities with USD 10M or more annual revenue is not licensed | ~2026-12-06 | non-OSI, revenue cap |
| tool-models | FunctionGemma 270M + google/mobile-actions | https://huggingface.co/google/functiongemma-270m-it | Model: 'gemma' (gated; you must accept Google's usage license). Dataset google/mobile-actions: 'cc-by-4.0' | not shown; dataset into 2026 | gated |
| tool-models | distil-home-assistant-qwen3 | https://huggingface.co/distil-labs/distil-home-assistant-qwen3 | Apache 2.0 | no date; citation 2025 | |
| tool-models | Qwen3.5 small (0.8B/2B/4B) | https://huggingface.co/Qwen/Qwen3.5-2B | apache-2.0 | Feb 2026; collection Mar 9 | |
| tool-models | LFM2.5-1.2B-Instruct | https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct | lfm1.0 | no date; LFM2 report Nov 28, 2025 | non-OSI |
| tool-models | BotPsy-0.8B | https://huggingface.co/qvac/BotPsy-0.8B | Apache 2.0 ('licensed by Tether Data, S.A. de C.V. under the Apache 2.0 license') | 2026-11-03; collection Nov 11 | |
| tool-models | Granite 4.0 1B and 350M | https://huggingface.co/ibm-granite/granite-4.0-1b | apache-2.0 | Oct 28, 2025 | |
| tool-models | jarvis-router | https://huggingface.co/Ratnesh123/jarvis-router | gemma (the card says the Gemma Terms of Use apply) | not seen | custom |
| tool-models | Arch-Router-1.5B | https://huggingface.co/katanemo/Arch-Router-1.5B | Tag 'katanemo-research'; the page links a 'Katanemo license' file, which I did not read | Jun 19, 2025 | unclear |
| tool-models | TinyAgent-1.1B + ToolRAG | https://huggingface.co/squeeze-ai-lab/TinyAgent-1.1B | MIT | May 29, 2024 | |
| companions | Yuralume | https://github.com/Yuralume/yuralume-core | Business Source License 1.1 (BSL 1.1). README: "Source-available under BUSL-1.1, not OSI open source"; free for non-commercial self-host, research and evaluation; each version converts to Apache 2.0 four years after first publication | 2026-08-28 | NC, source-available |
| companions | astrbot_plugin_private_companion | https://github.com/menglimi/astrbot_plugin_private_companion | 陪伴插件非商业源码共享许可协议 1.0 (LicenseRef-Private-Companion-NC-1.0): non-commercial, no paid use, modified versions must disclose source. The page says v7.6.5 remains under AGPL-3.0-only | 2026-12-18 | NC |
| companions | revive-companion | https://github.com/pearthink123/revive-companion | MIT | 2026-05-22 | |
| companions | MochiBot | https://github.com/shikidmsh-rgb/mochibot | MIT ("MochiBot 采用 MIT 许可证") | 2026-12-15 | |
| companions | Duetto | https://github.com/avisforevelyn/Duetto | MIT | 2026-07-04 | |
| companions | Kin Mind | https://github.com/mycyg/kin-mind | AGPL-3.0 license ("GNU Affero General Public License v3.0（AGPL-3.0-only）") | 2026-12-17 | copyleft |
| companions | CedarDuet | https://github.com/Zizuixixiang/cedarduet | PolyForm Noncommercial License 1.0.0 | 2026-11-14 | NC |
| companions | Miru | https://github.com/kiyotakali/Miru | Apache License 2.0 (third-party parts under their own licenses; the README asks commercial deployers to notify the author, no approval or fee) | 2026-10-13 | |
| companions | AICO | https://github.com/boeni-industries/aico | MIT ("Core (this repository): MIT") | archived 2026-06-29 | |
| companions | Persisto Mate | https://github.com/m-rui001/Persisto-Mate | MIT license (upstream pi code © Mario Zechner, MIT) | 2026-10-18 | |
| companions | Riverse (JKRiver) | https://github.com/wangjiake/jkriver | "AGPL-3.0 — free to use, modifications must be open-sourced" (commercial/closed-source use by separate contact) | 2026-05-21 | copyleft |
| companions | Scowld | https://github.com/apoorvdarshan/scowld | MIT (bundled avatar frontend also MIT) | 2026-12-16 | |
| ios-automation | Home Assistant iOS | https://github.com/home-assistant/iOS | Apache-2.0 | 2026-12-16 | |
| ios-automation | Coucou | https://github.com/Louis-CFM/coucou | Code MIT ('use it, fork it, learn from it, just keep the copyright notice'). The name, Mochi character, icon and sounds are not MIT: 'all rights reserved' per LICENSE-ASSETS.md. | 2026-12-19 | assets reserved |
| ios-automation | Larder siri-ai-sample | https://github.com/artemnovichkov/siri-ai-sample | MIT | 2026-11-04 | |
| ios-automation | OwnTracks iOS | https://github.com/owntracks/ios | MIT License (LICENSE file; it also lists ISC, BSD and MIT-style notices for libsodium, CocoaLumberJack and ABStaticTableViewController) | 2026-11-29 release; push 2026-12-15 | |
| ios-automation | Waytrace / 漫迹 | https://github.com/lxyeternal/PathTracker | PolyForm Noncommercial 1.0.0 (per README; GitHub shows NOASSERTION) | 2026-12-16 | NC |
| ios-automation | VivaDicta | https://github.com/n0an/VivaDicta | MIT | 2026-12-19 | |
| ios-automation | Vikunja Tasks / Veyrn | https://github.com/scottsapps/Vikunja-Tasks | GPL-3.0 | 2026-12-16 | copyleft |
| ios-automation | Chums | https://github.com/lcoutodemos/chums | Apache License 2.0, for the code and the character art | 2026-10-13 | |
| ios-automation | Open Habit | https://github.com/zamai/open-habit | MIT | 2026-11-29 | |
| ios-automation | HomeClaw | https://github.com/omarshahine/HomeClaw | MIT | 2026-12-19 | |
| ios-automation | MoMo Agent | https://github.com/Miri-Labs/MoMo-Agent | AGPL-3.0-only for the original application source; third-party components and model weights keep their own licenses; device illustrations carry separate noncommercial restrictions | 2026-12-19 | copyleft, NC art |
| ios-automation | Remder | https://github.com/IneshS0154/Remder-intelligent-Reminders | None shown on the page | 2026-10-17 | unclear |
| proactive | OpenClaw automations | https://github.com/openclaw/openclaw | MIT license | 2026-12-19 releases | |
| proactive | Omi (proactive gates) | https://github.com/BasedHardware/omi | MIT license (README: "MIT. See LICENSE.") | PR #11864 Oct 12, 2026; firmware 07 Dec (no year) | |
| proactive | Kai 9000 heartbeat | https://github.com/SimonSchubert/Kai | Apache-2.0 license | Dec 15, 2026 | |
| proactive | awesome-proactive-agents | https://github.com/tao-hpu/awesome-proactive-agents | License: CC0 | Oct 16, 2026 | |
| proactive | HALO / HALO-8K | https://huggingface.co/datasets/CedPei/HALO-8K | Not shown on the Hugging Face dataset page or on the GitHub repo page (github.com/CedricPei/HALO) | not seen | unclear |
| proactive | ProactiveAgent + ProactiveBench | https://github.com/thunlp/ProactiveAgent | Apache-2.0 (repo; the data is also Apache-2.0). The Hugging Face model card (YancyLee/ProactiveAgent) shows no license. | May 12, 2026 | weights unclear |
| proactive | AttentionAI | https://github.com/AbinAcharya/AttentionAI | None shown (README 'License / scope note' only says "This is a personal project"). Ideas only. | Sep 28, 2026 | unclear |
| proactive | Steward | https://github.com/sujallchaudhary/steward | Apache-2.0 ("Apache License 2.0") | Dec 18, 2026 | |
| proactive | OpenJarvis morning_digest | https://github.com/open-jarvis/openjarvis | Apache-2.0 license | Dec 17–19, 2026 (bot) | |
| proactive | GAIA | https://github.com/theexperiencecompany/gaia | PolyForm Noncommercial License 1.0.0 ("allows noncommercial use only") | 08 Dec 2026 releases | NC |
| proactive | thoughtful-agents | https://github.com/xybruceliu/thoughtful-agents | Apache-2.0 license | Mar 24, 2025 | |
| proactive | proactive-agent-loop | https://github.com/MarkLernReBar/proactive-agent-loop | MIT license | Dec 7, 2026 | |
| voice | LocalVQE | https://github.com/localai-org/LocalVQE | Apache-2.0 (weights trained on ICASSP 2023 DNS Challenge data, CC BY 4.0) | 2026-12-16 | |
| voice | speech-core VoicePipeline | https://github.com/soniqo/speech-core | Apache-2.0 | not seen; speech-swift 2026-12-13 | |
| voice | Smart Turn v3.2 | https://github.com/pipecat-ai/smart-turn | BSD-2-Clause (README: "a truly open model (BSD 2-clause license)"; HF cards: bsd-2-clause) | 2026-11-09 | |
| voice | Kyutai Pocket TTS | https://github.com/kyutai-labs/pocket-tts | Code: MIT. Weights (HF kyutai/pocket-tts): cc-by-4.0, gated (agree to share HF info); each voice has its own license; the card prohibits cloning without explicit lawful consent | 2026-12-18 | gated, per-voice |
| voice | Parakeet Realtime EOU 120M | https://huggingface.co/nvidia/parakeet_realtime_eou_120m-v1 | NVIDIA Open Model License (card: "ready for commercial/non-commercial use") | not seen | custom |
| voice | KWS Zipformer 3M Core ML | https://huggingface.co/aufklarer/KWS-Zipformer-3M-CoreML-INT8 | Apache-2.0 | not seen; speech-swift 2026-12-13 | |
| voice | microWakeWord | https://github.com/OHF-Voice/micro-wake-word | Apache-2.0 | 2026-07-06 | |
| voice | NeuTTS-2E | https://huggingface.co/neuphonic/neutts-2e | apache-2.0 (gated repo: log in and accept conditions); Perth watermark on every file by default | "Nov 16" (no year) | gated |
| voice | Kyutai STT 1B (delayed-streams-modeling) | https://github.com/kyutai-labs/delayed-streams-modeling | Code: "MIT license for the Python parts, and Apache license for the Rust backend"; STT weights CC-BY 4.0 (HF kyutai/stt-1b-en_fr: cc-by-4.0). moshi-swift: code MIT, weights CC-BY 4.0 | 2026-01-26 | |
| voice | NVIDIA PersonaPlex | https://github.com/NVIDIA/personaplex | Code: MIT; weights: "NVIDIA Open Model license" | not seen | custom weights |
| memory | Graphiti | https://github.com/getzep/graphiti | Apache-2.0 | 2026-12-17 | |
| memory | LightMem | https://github.com/zjunlp/LightMem | MIT | 2026-11-17 | |
| memory | supermemory | https://github.com/supermemoryai/supermemory | MIT | 2026-12-18 | |
| memory | LongMemory / OpenMemory | https://github.com/CaviraOSS/OpenMemory | Apache-2.0 (the separate n8n community node is MIT) | 2026-12-17 | |
| memory | EverOS | https://github.com/EverMind-AI/EverOS | Apache License 2.0 | 2026-12-18 | |
| memory | Letta | https://github.com/letta-ai/letta | Apache-2.0 | 2026-10-18 | |
| memory | Mem0 | https://github.com/mem0ai/mem0 | Apache 2.0 | 2026-12-16 | |
| memory | Nemori | https://github.com/nemori-ai/nemori | MIT | 2026-04-16 | |
| memory | Memobase | https://github.com/memodb-io/memobase | Apache 2.0 | 2026-01-11 | |
| memory | A-MEM | https://github.com/agiresearch/A-mem | MIT | 2025-12-12 | |
| memory | Cognee | https://github.com/topoteretes/cognee | Apache-2.0 | 2026-12-19 | |
| avatar-motion | TalkingHead | https://github.com/met4citizen/TalkingHead | MIT license (repo sidebar). README: example avatars have their own terms, e.g. brunette.glb is CC BY-NC 4.0, and no assets ship with the class releases. | Dec 15, 2026 | NC example assets |
| avatar-motion | VRMKit | https://github.com/tattn/VRMKit | MIT | Dec 19, 2026 | |
| avatar-motion | AIRI | https://github.com/moeru-ai/airi | MIT license | Dec 19, 2026 | |
| avatar-motion | HeadTTS | https://github.com/met4citizen/HeadTTS | MIT license. README: 'MIT licensed, doesn't use eSpeak or any other GPL-licensed module'; Kokoro model and transformers.js are Apache 2.0. | Dec 18, 2026 | |
| avatar-motion | Live2D Cubism Native Framework | https://github.com/Live2D/CubismNativeFramework | Live2D Open Software license (stated in each source file header). Page: 'Please check the license before using this framework.' Not an OSI license; numbers and structure only. | Jun 26, 2026 | non-OSI |
| avatar-motion | VRMC_springBone-1.0 spec | https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_springBone-1.0/README.md | Not stated on the spec page or the repo page; no LICENSE or LICENSE.md at the repo root (raw fetch 404). three-vrm is MIT. | spec not seen; three-vrm Dec 11, 2026 | unclear |
| avatar-motion | ChatdollKit | https://github.com/uezo/ChatdollKit | Apache-2.0 | Mar 11, 2026 | |
| avatar-motion | HeadAudio | https://github.com/met4citizen/HeadAudio | MIT license | Nov 16, 2026 | |
| avatar-motion | MaAI | https://github.com/MaAI-Kyoto/MaAI | Code: MIT. Trained models: per model card; maai-kyoto/vap_en states 'License: cc-by-nc-nd-4.0'. Mimi encoder: CC BY 4.0. | Nov 28, 2026 | NC models |
| avatar-motion | CMU BVH (cmubvh) | https://github.com/Shriinivas/cmubvh | No LICENSE file. README quotes 'CMU places no restrictions on the use of the original dataset', and the BVH converter adds none. | not seen | unclear |
| avatar-motion | GestureLSM | https://github.com/andypinxinliu/GestureLSM | MIT (LICENSE added Apr 8, 2026). Its training data, BEAT2 on Hugging Face, is labeled apache-2.0 but the card README is empty. | Apr 8, 2026 | data unclear |
| wearable | Bobby | https://github.com/pebble-dev/bobby-assistant | Apache 2.0 (README: "Apache 2.0; see LICENSE for details") | 2026-12-03 | |
| wearable | ClawWatch | https://github.com/ThinkOffApp/ClawWatch | AGPL-3.0 | 2026-11-27 | copyleft |
| wearable | Pebble mobile app (Index 01) | https://github.com/coredevices/mobileapp | GPL-3.0 (README: dual-licensed by Core Devices LLC under GPLv3 or a paid Core Devices Commercial License) | 2026-12-18 | copyleft |
| wearable | Omi (wearable, Watch recorder) | https://github.com/BasedHardware/omi | MIT ("MIT. See LICENSE.") | 2026-12-19 | |
| wearable | HealthGPT | https://github.com/StanfordBDHG/HealthGPT | MIT License | 2026-07-14 | |
| wearable | xiaozhi-esp32 | https://github.com/78/xiaozhi-esp32 | MIT license | 2026-12-15 | |
| wearable | OpenGlasses / Avenkin | https://github.com/straff2002/OpenGlasses | source-available under BSL 1.1; non-commercial use permitted; changes to Apache 2.0 on March 24, 2030 | 2026-12-19 | NC, source-available |
| wearable | claude-watch / Agent Watch | https://github.com/shobhit99/claude-watch | MIT | 2026-04-24 | |
| wearable | glasses-platform | https://github.com/100yenadmin/glasses-platform | MIT license | 2026-11-18 | |
| wearable | WatchGPT | https://github.com/TheMarco/WatchGPT | PolyForm Noncommercial License 1.0.0 | 2026-08-24 | NC |
| wearable | Open Wearables | https://github.com/the-momentum/open-wearables | MIT license | 2026-12-18 | |
| wearable | gemini-watch | https://github.com/cyroz1/gemini-watch | MIT License | 2026-11-06 | |

For the project's notes:
- Vendor BFCL numbers disagree across model cards. Granite 4.0-1B is 54.82 on IBM's card and 52.43 on Liquid's LFM2.5 card; Qwen3.5-4B is 50.3 on Qwen's card and 55.12 on Liquid's LFM3 card. Only the 439-request bench should decide (source: the tool-models lane of the findings).
- LFM3-1.7B emits XML tool calls, so the phone's JSON grammar (D-377) won't constrain it as-is. Granite 4.0 (JSON inside `<tool_call>`) and LFM2.5 (JSON on request) fit it. This is inferred from the formats; not tested.
- docs/STEAL_LIST.md caps speaking first at 2 a day with quiet hours, and bans always-on listening without consent. Omi epic #9352's default (2 a day, 90 min apart) matches the cap.
