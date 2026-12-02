# Brief: talk loop end to end (branch claude/v15-talkloop)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Prove that Amika actually communicates, end to end, with real speech, on every push: a real spoken conversation through the real Bridge in live mode, against an OpenAmika stand-in built from free models, measured.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-talkloop. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-talkloop&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own testkit/ (the OpenAmika stand-in), amika-watch-bridge/tests/test_talk_loop_*.py, a Swift integration test target or script that drives the running Bridge with AmikaCore's real BridgeClient, the CI job(s) you add at the end of ci.yml, and docs/TALK_LOOP.md. Do not change the Bridge's live client (bridge/openamika_live.py) except to fix a real bug your loop finds, with a test, and say so in your report.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Also merged: hourly (docs/HOURLY.md, HourlyRuntime), Always Listening (docs/ALWAYS_LISTENING.md), QR pairing, Amika Pet (PetState, PetFrame, AmikaAvatar, AmikaFace), Watch interaction (TalkModes, startTurnFromWake, Quick Ideas). Still to merge: perf. Running in parallel: alerts, heart, story, installer, red team. Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
1. The stand-in (testkit/openamika_standin/): speak OpenAmika's real protocols exactly as the Bridge's live client
uses them (read bridge/openamika_live.py, bridge/openamika_link.py, tests/fakes/*.py and docs/OPENAMIKA_API.md; the fakes
show the wire format, your stand-in must pass the same client unchanged): the brain (Socket.IO on :5202: message,
speech_done, inject, protect), the speech gateway (:53000 /api/v1/asr), the voice server (:8002), the vision model (:8014
/api/latest, a canned description is fine). Back them with free, local models: speech to text with faster-whisper
(tiny.en or base.en, MIT, weights from Hugging Face Systran/faster-whisper-*), the brain with a small free instruct model
on CPU (Qwen2.5-0.5B/1.5B-Instruct, Apache-2.0, via transformers or llama-cpp-python, or Ollama if it installs on the
runner), keeping per-session history and a short Amika persona, and her voice with Kokoro-82M (Apache-2.0, the `kokoro`
package; note: download.pytorch.org is blocked in these sandboxes, torch from PyPI works; kokoro >= 0.8 needs Python
< 3.13). Pin everything; cache models in CI.
2. Tests that are a real conversation (pytest, marked so the normal suite can skip them when models are absent):
(a) a user line synthesized with a second Kokoro voice ("Hi Amika, what time is it, and do I have any messages?") as
PCM16 24 kHz mono -> POST /audio to the Bridge (OPENAMIKA_MODE=live pointing at the stand-in) -> the transcript matches
the line (word error rate under 20%), the reply text is non-empty and in persona, the reply audio is valid and, run back
through the speech-to-text, matches the reply text (WER under 30%); (b) five turns of memory with a made-up name ("My
name is Sam" ... "What's my name?" must contain "Sam"); (c) Server-Timing stages present and the whole turn's latency
measured and printed (stt, brain, tts, total) - report the numbers, no pass/fail on CPU speed beyond a generous ceiling;
(d) barge-in: a second /audio while the first is speaking cancels cleanly (as the Bridge supports today); (e) the brain
down mid-conversation gives the documented fallback, then recovery.
3. Cross-language: after the Bridge is up in CI, a Swift executable or test using AmikaCore's real BridgeClient (Linux
Foundation + FoundationNetworking) performs /talk and /audio against it and decodes the real responses - proving the
Swift models match the live wire, not just the fixtures.
4. CI: a job `talk-loop` on ubuntu, cached models, that runs (1)-(3) on every push and prints a short scorecard (WER,
latencies, turns passed). docs/TALK_LOOP.md explains how to run it locally against the stand-in or against the user's
real OpenAmika (same tests, different URLs) - that second mode is what the user will run at home.
Never put real personal data in tests; made-up names and lines only.

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.
