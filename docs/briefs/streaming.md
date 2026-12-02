# Brief: streaming (branch claude/v15-streaming)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Streaming replies + interruptible live voice — docs/V15_DESIGN.md section(s) 0 (the /ws/dialog note), 1 is your contract; docs/STEAL_LIST.md items #2, #4, #25 (stop/steer from the Watch), #31 (status bar + queued messages on the iPhone).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-streaming. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-streaming&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own bridge/streaming.py (POST /talk/stream, SSE), bridge/live_dialog.py (WS /live relaying OpenAmika's /ws/dialog), their tests and fakes; AmikaCore StreamEvents.swift (SSE parser + event model) + tests; iPhone StreamingRelay.swift (SSE -> talk_reply chunks to the Watch), ChatStatusBar.swift; Watch LiveVoice.swift (voiceChat with barge-in: mic level while she plays stops playback and starts a turn; AVAudioSession .voiceChat for echo cancellation). Shared files (bridge/app.py (only to reuse the talk path), bridge/openamika.py / the live client from M4 (add streaming callbacks additively), bridge/features.py, tests/test_contract.py, AmikaCore BridgeClient.swift (a streaming method), WCMessage.swift, PhoneModel.swift, WatchViewModel.swift) only additively, appended at the end of the relevant section/file, because other sessions edit them at the same time. Never rename or remove existing fields, files or tests.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
Musts: (1) Read OpenAmika's /ws/dialog protocol in /tmp/openamika/speech/api.py (ws_dialog, DialogSession) and its browser client under ui/ before writing the relay; document the message types you use in docs/OPENAMIKA_API.md. (2) /ws/dialog admits one client: /live must say so to the iPhone (a clear error when the PC page holds it), and release it the moment the Watch session ends. (3) SSE events exactly as V15_DESIGN section 1; never send her private reasoning, only status lines. (4) Stop from the Watch cancels within 500 ms on the Bridge side (test with a fake brain + clock). (5) Time to first sentence audio is measured in tests against the fakes and reported as a number, labelled 'fake services, not measured on real OpenAmika'. (6) The iPhone shows a status bar (thinking / tool / speaking / N queued) and queues a typed message sent while she is busy. (7) UI tests: streamed text appears in parts with a cursor on the Watch Talk screen (seeded stream in -AmikaUITest mode).

ADDED FROM THE SPEC AUDIT (you own these too): (a) iPhone Chat gets an input field (type to Amika) and the Phone gets its own Talk button (Phone is primary speaker when the Watch isn't worn, spec 4.2); (b) audio interruptions in Talk on both devices: observe AVAudioSession interruption notifications, pause playback and recording, show 'Call interrupted Amika' with Resume (spec 16.4, 22.4); (c) the Watch must never stall on a missing voice chunk (coordinate with the perf session's fix once merged).

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.

ADDED FROM THE REUSE SURVEY (docs/REUSE.md, read it first; these override anything above that conflicts):
- End of turn from your voice, not from silence: Smart Turn v3.2 (pipecat-ai/smart-turn, BSD-2 code and weights, an
  8 MB int8 ONNX on a Whisper-tiny base). Build it into the Bridge's live relay: on OpenAmika's `partial` event (32 ms
  into a pause) run predict_endpoint on the buffered 16 kHz PCM; when the model says complete, send OpenAmika's
  {"type":"stop"}; fake-clock tests first, including "you keep talking after an early stop" (stop resets the utterance,
  so that speech becomes a new turn). Download the ONNX at install time pinned by hash; copy a small feature extractor
  (BSD-2, keep the notice) instead of adding transformers to the Bridge. CPU latency on the user's PC: not measured.
- OpenAmika's pinned GPT-SoVITS already includes semantic streaming, but main.py has streaming_mode False; do not start a
  second stock api_v2 process (it would break her reference clips and emotion routing). Offer upstream changes to
  OpenAmika (MIT) rather than building beside it, and say which in your report.
- The Watch voice loop details from Home Assistant's iOS app (Apache-2.0) are being ported by the interaction piece
  (stop tail, interruption handling, end-of-speech message): use them, don't duplicate.
- The perf piece's relay fixes (finished-id set, final-chunk gap, takePlayable(at:)) land before you start; build on
  them. Barge-in on the iPhone side: the lite piece is adding FluidAudio's streaming Silero VAD on the iPhone mic.
