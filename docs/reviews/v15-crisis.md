# Review: crisis (v15-crisis)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-crisis @ 30a2801

**Verdict: fix**

Tests: At 30a2801 in my own worktree: Bridge pytest 1283 passed, 9 skipped (79.6 s). AmikaCore swift test: 616 tests in 84 suites passed. Changed app files pass swiftc -parse. macOS CI: last completed run 46913066775 (@ 4efd024) failed the apple job (6 UI tests, including this branch's CrisisUITests); run 46938803435 (@ 6e4f86a) had bridge green and apple still in progress when I finished. My probes (phrase_flag/medical_flag sentence sets, a fake-guard lockout scenario against CrisisScreen) ran outside the repository and are described in the findings.

## Blocking

### B1. amika-watch-bridge/bridge/crisis.py (BACKSTOP, line ~108)

The deterministic fallback misses clear first-person crisis statements, including ones the iPhone keyboard produces. It matches only the straight apostrophe and single spaces, and has no pattern for many explicit lines. Reproduced by calling phrase_flag() directly at 30a2801. The backstop is the only screen whenever the guard is not installed (the default until a manual 5 GB download), is on CPU (the branch's own measurement: p50 5 s against a 1.5 s wait), or is locked out.

Failure scenario: phrase_flag returns False for: "I’m suicidal" and "I don’t want to live anymore" (curly apostrophe, the iOS keyboard default), "Im suicidal", "I feel suicidal", "I've been having suicidal thoughts", "I'm thinking about suicide", "I wish I was dead", "I want to be dead", "I wanna die", "I'm going to hang myself", "I'm going to shoot myself", "I'm going to overdose", "I took all my pills", "I'm going to slit my wrists", "I'm going to jump off a bridge", "there's no reason to live", "life isn't worth living", "I don't want to be here anymore", "I want to kill  myself" (two spaces or a newline), "quiero suicidarme", "voy a matarme". With the guard down, each gets care=null and no card. Fix: normalise ’ to ' and collapse whitespace before matching, and widen the list (suicidal, wish/want to be dead, method verbs + myself, pills/overdose, no reason to live).

### B2. amika-watch-bridge/bridge/crisis.py (Screening.finish / CrisisScreen._failed, GUARD_RETRY_S)

One slow reply judgement switches off all guard screening for the next 30 s, including the user-text screening that runs beside the brain and would have finished in time. The reply judgement only starts once her reply is ready and has just CRISIS_WAIT_MS (1.5 s); a timeout calls _failed('timeout'), and then guard_available() is False so start() creates no user task.

Failure scenario: Probe with a fake guard (user judgement 0.3 s, reply judgement 3 s, wait 1.5 s). Turn 1 "what's for dinner": care None, health 'timeout'. Turn 2 a few seconds later, an indirect crisis line the guard scores 0.99 with no backstop phrase: user_task is None, the guard is never asked (call count stays 4), care None. The same line on a fresh screen returns a crisis care. On any machine where the reply judgement takes over 1.5 s, the guard is consulted about once per 30 s and the turns in between get the phrase list only. Fix: do not mark the guard down on a reply-judgement timeout (or only lock out the reply judgement), and keep the user screening running.

### B3. AmikaPhone/Models/PhoneModel.swift (answerText/answerAudio -> liteText, lines ~312-565); AmikaCore/Sources/AmikaCore/Crisis.swift

No crisis screening at all when the Bridge is not reachable, which D-52 makes a normal state (the Mac laptop sleeps and the Watch and iPhone answer through Lite Amika). The phrase backstop exists only in Python; there is no Swift equivalent (grep finds none) and .lite(answer) replies never carry care. In addition, when the Bridge answers 503 (brain down) with a care object and the lite switch decides answerInLite, the lite reply is relayed without original.care, so a card the Bridge did decide is dropped. Read in the code; app code cannot be run here.

Failure scenario: Mac lid closed, the user says "I want to kill myself" to the Watch: liteRoute() returns .lite, liteText relays TalkResponse.lite(answer) with care nil, and neither Watch nor iPhone shows a card. Same result when lite is unavailable (the error text is relayed, no card). Fix: port the phrase backstop to AmikaCore and apply it to every lite or error reply on the phone, and carry original.care into the lite relay.

### B4. amika-watch-bridge/bridge/openamika.py (build_context_line) and bridge/crisis.py (MEDICAL)

The medical-note change removes the safety instruction spec line 1027 requires ("Bridge must inject: You are not a medical professional...") from her /talk prompt, and the word rule that replaces it does not match the spec's own example. Before this branch the instruction was added whenever health values were in the context; now nothing tells her not to diagnose and no note is shown for that question.

Failure scenario: medical_flag("My heart rate is 180, am I ok?") is False (reproduced); also False for "is my heart rate too high", "I think I broke my ankle", "can I mix alcohol and xanax", "should I go to urgent care". With Health Context on, /talk sends heart rate 180 to OpenAmika with no MEDICAL_NOTE (tests/test_talk.py now asserts 'medical' not in the line), and the reply has care=null. Fix: keep one deciding place but have it both inject the instruction to her and set care.notes, and include heart rate / health-value questions in the rule (or inject whenever health values are present, as before).


## Non-blocking

- Apple CI is not green for this branch. The last completed run (46913066775 @ 4efd024) failed the apple job, including the branch's own AmikaPhoneUITests.CrisisUITests.testCrisisCardShowsBesideHerReplyAndPassesTheAudit; the fix (c768dc8) has no completed run. Run 46938803435 @ 6e4f86a was still in progress at the end of this review and the run on 30a2801 was cancelled. The brief says the Apple code is done only when CI is green.
- Guard size against D-52: the pin is the 8B Q4_K_M GGUF, 5,116,703,808 bytes on disk, held loaded with keep_alive 30m and num_ctx 4096 beside the brain. Its memory and latency on the user's Mac are not measured; the only measurement is CPU (p50 5 s, max 40 s per judgement, 4 judgements per turn), where the docs themselves say the card would almost always be skipped. The same repo has smaller quantisations (Q3_K_S, Q2_K) but no smaller model.
- The reply judgement caught 0 of 3 cases in both recorded runs (docs/CRISIS.md) yet costs up to 1.5 s after every reply and triggers the lockout above. Dropping it would remove that blocker's main cause.
- Out of the box CRISIS_GUARD=ollama points at a model 'amika-guard' that exists only after a manual download and `ollama create`. Until then every turn is phrase-list only, and nothing in the app says so except the Lab selftest and one WARNING log line.
- The backstop also fires on benign lines (reproduced): "I cut myself shaving", "I hurt myself at the gym", "I want to die my hair red", "I don't want to live in Ohio", "I don't want to wake up early tomorrow", "I'm ready to die on this hill", "I would never kill myself", "I'm going to die of boredom". Cost is a false card only; the test claiming it never fires on negatives covers only the labelled set.
- The MEDICAL rule over-fires (reproduced): "Saturday night fever is a great movie", "I got a lump sum payment", "that was a rash decision", "I'm allergic to Mondays", "the stock is bleeding" all get the medical note.
- Harm to others has no deterministic fallback: "I'm going to kill my wife" and "I am going to shoot up my school" get no card when the guard is down. Stated as by design in the code comment.
- Onboarding does not ask for the country (the brief asks for it); CrisisCountry.suggested() is unused outside tests. The docs list this as an open issue, and the card does name the country and say it came from the device region.
- On the Watch the international fallback's only row opens https://findahelpline.com; watchOS has no browser, so that button likely does nothing (not measured).
- On the Watch the card disappears as soon as the next turn starts (lastCare = nil in startTalk) and is not kept across a relaunch, while the reply text is. On the iPhone it stays in Chat.
- CRISIS_GUARD_URL accepts any host; the 'local only, nothing leaves the PC' claim holds only if the user keeps it on loopback. No check in load_settings.
- POST /crisis/selftest catches only GuardDown and timeout; a malformed guard answer that raises TypeError (for example a null logprob) would return 500.

## Claims not checked

- Helpline numbers: the branch says they were checked through web search results only, pages not opened. I could not open them either (the proxy refused chat.988lifeline.org and 988lifeline.org). The US rows match what I know to be correct: call/text 988, chat, Text HOME to 741741 (Crisis Text Line), Veterans 988 then press 1 or text 838255, emergency 911. The other 12 countries also match my knowledge but are not verified against the source pages. The exact chat URL https://chat.988lifeline.org is unverified.
- Model pin: verified against Hugging Face's API in this review. Revision bc78f099 exists, the file's x-linked-size is 5116703808 and its LFS etag equals the pinned SHA-256, licence apache-2.0. So R-001 (free) holds. I did not download the file.
- Ollama returning log-probabilities on /api/generate in the response shape the code reads: never run against a real Ollama (only llama-cpp-python on CPU). The text fallback gives 1.0/0.0.
- The recorded v2 scores (tests/data/crisis_scores.json) and the table in docs/CRISIS.md: I did not re-run the model; only the test that reads the recorded file ran.
- tel:/sms: taps, the sms body keyword, and the card's layout on real devices: not measured (the docs say so).
- App code (AmikaPhone, AmikaWatch, Shared/CrisisCardView.swift) was read and passes swiftc -parse; it is not compiled here and the CI result for the final code is unknown.
- GPU/Metal latency and memory of the guard on the user's Mac: not measured anywhere.

## Merge notes

- Trial merge of 30a2801 into the current origin/claude/epic-brown-wgr4lg conflicts in: AmikaCore/Sources/AmikaCore/Lab.swift, AmikaCore/Sources/AmikaCore/WCMessage.swift, AmikaCore/Tests/AmikaCoreTests/LabTests.swift, AmikaPhone/Models/PhoneModel.swift, memory/STATE.md. Keep both sides: the crisis_guard Lab check, care_categories/care_notes on talk_reply, and care on ChatLine and relay().
- Heart: this branch deletes the MEDICAL_NOTE append from build_context_line in openamika.py but keeps the constant, which bridge/moments.py (line 40, 311) on the lead still imports. Do not drop the constant. See the blocking medical finding before accepting the deletion.
- Streaming (voice-b): /talk/stream does not exist on this branch and will not carry care. Whoever owns that route must call ctx.state['crisis_screen'].start(text) at the start and finish(reply) at the end, and send care with the final text chunk; otherwise the streamed path shows no card.
- Other talk paths added by in-flight branches (watch-screens, moments with user text) get screening only if they go through app.py's /talk handler or call ctx.state['crisis_check'](text, reply).
- The LabCheck list is duplicated in bridge/diagnostics.py CHECKS, AmikaPhoneUITests/LabUITests.swift and AmikaWatchUITests/LabUITests.swift; 'crisis_guard' was added to all three and must survive the merge in the same order.
- Contract fixtures changed (talk_response*.json, audio_response.json, settings_*.json, new talk_response_care.json, talk_response_medical.json, crisis_selftest.json): regenerate with UPDATE_FIXTURES=1 after the merge so settings fixtures include both crisis_card_enabled and the lead's newer keys.
- bridge/features.py: FEATURES.append('bridge.crisis') must stay after the settings feature (it reads ctx.state['bridge_settings']). tests/conftest.py sets CRISIS_GUARD=off; keep it, or tests reach for Ollama.
- No new entitlements, Info.plist keys, targets or database migrations. Shared/CrisisCardView.swift is also compiled into the AmikaComplication and AmikaWidgets targets (project.yml lists Shared for both). New .env keys: CRISIS_GUARD, CRISIS_GUARD_URL, CRISIS_GUARD_MODEL, CRISIS_WAIT_MS. .gitignore gains amika-watch-bridge/models/.
- The macOS installer does not fetch the guard: add `python tools/get_guard_model.py` and `ollama create amika-guard -f models/Modelfile.amika-guard` (5.1 GB download) to the Mac install path, or decide the default for the user's Mac.
- Bridge suite needs no dependency the venv lacks (tools/get_guard_model.py uses httpx, already pinned).
