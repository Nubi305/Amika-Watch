---
title: State
type: state
through: "2026-12-03T00:32:52.064Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The iPhone can now answer a turn as Amika when it is the faster mind, and it's pushed to `claude/v15-phone-brain`, but none of it has run on an iPhone. Apple's on-device model exists on no CI runner or simulator, so every test uses a fake model. And the macOS job that compiles the app code was skipped (by design, it doesn't run on worker branches), so the iPhone and Watch code has not been compiled. It compiles after the lead merges. The tested commit is `3d74b75`; your latest work (5b9e5fa) is merged in, and the report went to the lead. **Measured (on `3d74b75`):** - **Swift core tests…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-032 Lead: review or merge claude/v15-phone-brain at 3d74b75 (report sent, L972). Its apple job is skipped on this branch, so the iPhone and Watch app code is not compiled until the lead runs it.
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so the iPhone hook is not compiled or run yet.
- [ ] T-035 Lead: say whether presence will read amika.brainSpeed (the shared timing data); not answered yet (L972).

## Next
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-036 Fix the phone-brain gap: when a spoken turn on the iPhone turns out to need the Mac, its audio is sent to the Mac again and the iPhone's transcription is thrown away (L972).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-029 Still open, not re-checked this session: T-001 (commit and push M1 Bridge), T-002, T-003 and T-004 (need the user), T-005, T-006, T-008, T-010, T-011, T-012, T-013; T-007 waits on the usage reset (Dec 5 01:00 UTC).

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `memory/STATE.md`: restored the 6 Done lines the merge with the lead had dropped; committed and pushed as 4de2cbc ("Notes [skip ci]").
- `memory/`: merge conflicts with the lead's notes resolved by taking the lead's version (L876).
- `AmikaPhone/Services/PhoneBrain.swift` and `AmikaPhone/Views/PhoneBrainViews.swift`: the iPhone answers as her mind (Auto, Mac or iPhone); pushed on claude/v15-phone-brain at 3d74b75; not compiled yet.
- `amika_brain/phone_turns.py`: new in amika-brain, registered by one line in brain.py; phone turns are filed in her brain on the Mac.
- `docs/PHONE_BRAIN.md`: design of the iPhone mind; `docs/LAB.md` check 13 is the "her two minds" Lab entry.
- `AmikaCore/Tests/AmikaCoreTests/StreamCareTests.swift`: the source-count test now expects 4 uses of `crisisCard: settings.crisisCard` (was 3), because the iPhone-mind turn is a third streamed turn that hands over the switch (L801).
- `.github/scripts/check_guards.py`: PERSONA_PROMPT_FILES lists AmikaPhone/Services/PhoneBrain.swift as the second documented on-device model file, with a test (L836, L840).
- `amika-watch-bridge/bridge/phone_brain.py`: add_line's SQL f-strings are annotated (table is chat_history.TABLE, a module constant, every value a ? parameter) so bandit B608 is triaged; bandit exits 0 (L853, L857).
- Branch `claude/v15-phone-brain`: head 3d74b75, pushed; the iPhone answers as her mind (L869, L899).
- `amika-brain/amika_brain/ollama.py`: keep_warm runs in the background from start, retries until Ollama answers and the model is listed, reads her persona, warms again after Ollama restarts; loaded() checks GET /api/ps (e22191b).
- `amika-brain/amika_brain/honesty.py`: the D-65 rule, mirrored in AmikaCore/Sources/AmikaCore/Honesty.swift, generated by amika-brain/tools/gen_honesty_swift.py.
- `.github/workflows/amika-brain.yml`: Ubuntu job for amika-brain tests and the honesty-swift job (swift:6.2-noble). Last run 46987813464 on 991b55b: success.
- `.github/workflows/intel-mac.yml`: no push trigger; inputs models default gemma3:4b,gemma3:1b,llama3.2:3b and threads 6,4.
- `amika-brain/README.md`: Measured has the Intel run's numbers; the Intel model choice is labelled a reasoned default, not a measurement (f362224); live replies on Intel use Kokoro (D-69).

## Done (recent)
- [x] T-033 Read CI on 3d74b75: run 47003050046 (CI), 47003050048 (amika-brain), 47003050075 (Studio) and 47003050038 (Swift coverage) all success; the apple job was skipped. Report sent to the lead (L972).
- [x] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`, and the transcript shows none of them read.
- [x] Phone-brain pushed at 3d74b75 with the lead's 5b9e5fa merged. Local: AmikaCore 1238 tests pass; bridge 2719 passed, 19 skipped, coverage 95.64%; amika-brain 329 passed, 1 skipped; bandit exit 0 (L960, L976).
- [x] Persona read at start and keep-warm retry pushed as e22191b; Genie voice (D-63) as e5c9947; Intel voice order (D-69) after that.
- [x] (AmikaCore part): BrainChoice.swift compiled with Swift 6.2.4 and the full AmikaCore `swift test` passed: 1234 tests in 191 suites (L576). Commit 4bf4735.
- [x] Merged the lead (origin/claude/epic-brown-wgr4lg at 0acc9c6) into claude/v15-phone-brain as a6795e7, and adopted the lead's Honesty and MedicalRule instead of a copy (D-029).
- [x] Added POST /brain/probe in the Bridge and /api/build_f/probe in amika-brain, with tests (commit 4bf4735, local).
- [x] Fixed two Swift test compile errors (immutable $0 in #expect, a missing quiet-hours name) and a 8.0/8.1 s string mismatch in BrainLab test (L569, L575).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branches: claude/v15-phone-brain at 3d74b75 (notes at 4de2cbc); claude/v15-mac-brain at e22191b; lead is claude/epic-brown-wgr4lg at 5b9e5fa.
- Swift on this Linux PC: 6.2.4 toolchain unpacked in the session scratchpad (swift/tc/usr/bin). Run `swift test` from AmikaCore/ with that bin on PATH; last full run 1238 tests in 192 suites passed.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Repo-root test command: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q` (amika-brain and CI tools).
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is the recommendation for Intel (not applied).
- Honesty rule is English only. Lite hook location: AmikaPhone/Services/LiteAmika.swift in reply(to:).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the earlier green runs; CI 47003050046 on 3d74b75 is green.
- Data: `AMIKA_BRAIN_HOME` defaults to `~/Library/Application Support/AmikaBrain`; speech models cache in `~/.cache/huggingface` (HF_HOME moves it).
