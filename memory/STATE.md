---
title: State
type: state
through: "2026-12-03T00:01:58.305Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Background warm-up with retry is in and tested; running the Bridge suite on the merge before pushing. (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-02 23:11): [in progress] Waiting for Intel run 46977029603 to finish its Measure step (started 21:47:42Z), then sending the lead one report with the new table and what stays not measured. Pushed so far: the honesty rule and its Swift port, the Intel voice order (D-69), and the background warm-up retry (e22191b). The Swift macOS tests and the iPhone hook in LiteAmika.swift still need the lead's merge and a macOS run.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20. On the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit; the agent recommended 20, and the setting is the lead's or mac-setup's call.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on this branch, so the iPhone hook is not compiled or run yet.

## Next
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-029 Still open from earlier lists, not re-checked in this session: T-001 (commit and push M1 Bridge), T-002 (M2 Swift app code), T-005, T-006, T-008 (streaming), T-010 (SPEC_STATUS routing), T-011 (avatar), T-012 (round-3 reviews), T-013 (phone-wiring, onboarding, watch-screens, resilience). T-007 waits on the usage reset (Dec 5 01:00 UTC). T-003 and T-004 need the user.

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
- amika-brain/amika_brain/ollama.py (unverified): keep_warm runs in the background from start: retries until Ollama answers and the model is listed, reads her persona, warms again after Ollama restarts; loaded() checks GET /api/ps (e22191b).
- `amika_brain/voice.py`: choose_voice(wanted, voice_url, own_voice_live). Auto order: OpenAmika's voice server, then Genie, then Kokoro, then none. On Intel live replies take Kokoro before her own voice (D-69).
- `amika_brain/brain.py`: the honesty rule is applied to every Talk turn; the first sentence is held until the rule has seen the whole reply; counts honesty_fired (no text logged).
- `amika-brain/amika_brain/honesty.py`: new. The D-65 rule: asks() recognises a sincere 'are you an AI' question; repair() removes denying or dodging sentences and puts one fixed line first.
- `AmikaCore/Sources/AmikaCore/Honesty.swift`: generated Swift port of the honesty rule for Lite Amika, between the GENERATED markers. Regenerate with amika-brain/tools/gen_honesty_swift.py after changing patterns.
- `AmikaCore/Tests/AmikaCoreTests/HonestyTests.swift` and `AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`: Swift tests and the vector file shared with amika-brain's tests.
- `.github/workflows/amika-brain.yml`: new honesty-swift job on Ubuntu in swift:6.2-noble; its paths include Honesty.swift, honesty.json and AmikaPhone/Services/LiteAmika.swift. Last run 46987813464 on 991b55b: success.
- `.github/workflows/intel-mac.yml`: no push trigger any more (140403e); inputs models default gemma3:4b,gemma3:1b,llama3.2:3b and threads 6,4; memory folder is outside the checkout so the READY step can run.
- `amika-brain/amika_brain/measure.py`: --threads option; applies the honesty rule as the brain does; fails the run on a denial (D-65).
- `amika_brain/genie_voice.py`: her own voice through the studio's Genie worker (D-63), in a separate process; audio at Genie's 32 kHz (e5c9947).
- `amika-brain/README.md`: Measured has the Intel run's numbers; the Intel model choice is labelled a reasoned default, not a measurement (f362224); live replies on Intel use Kokoro (D-69).
- `amika-brain/amika_brain/hardware.py`: Intel tier: gemma3:4b, 4096 window, learn off, ear base.en; comment says the choice is a default, not measured.
- `tests/test_ollama.py`: written (L1747)
- `tests/test_brain_protocol.py`: written (L1605)
- `amika-brain/tests/test_bridge_live.py`: written (L1491)

## Done (recent)
- [x] (AmikaCore part): BrainChoice.swift compiled with Swift 6.2.4 and the full AmikaCore `swift test` passed: 1234 tests in 191 suites (L576). Commit 4bf4735.
- [x] Merged the lead (origin/claude/epic-brown-wgr4lg at 0acc9c6) into claude/v15-phone-brain as a6795e7, and adopted the lead's Honesty and MedicalRule instead of a copy (D-029).
- [x] Added POST /brain/probe in the Bridge and /api/build_f/probe in amika-brain, with tests (commit 4bf4735, local).
- [x] Fixed two Swift test compile errors (immutable $0 in #expect, a missing quiet-hours name) and a 8.0/8.1 s string mismatch in BrainLab test (L569, L575).
- [x] [as of 2026-12-02] phone-brain Python side: recall and filing in amika-brain, and Bridge /brain/recall, /brain/turns, /brain/screen, with tests (commit bed1ab1, local only).
- [x] [as of 2026-12-02] Swift 6.2.4 toolchain installed on this PC from download.swift.org, signature checked; `swift --version` reports 6.2.4.
- [x] T-028 CI and amika-brain are green on the review-fix head: CI run 46986692996 success on b67b7e6 (apple job skipped on this branch); amika-brain run 46987813464 success on 991b55b, including the honesty-swift job (6 Swift tests on the shared vectors).
- [x] Intel run 46958678644 (on 5ebc293) finished with numbers and was reported to the lead (L1385). First run 46954968178 failed at pip install; fixed in 5ebc293.
- [x] D-65 honesty rule built and pushed (3e51690 onward), with the Swift port in AmikaCore and the Lite hook left to phone-brain.
- [x] Genie voice (D-63) pushed as e5c9947; Intel voice order and own_voice_live (D-69) pushed after that.
- [x] Persona read at start and keep-warm retry pushed as e22191b.
- [x] Test totals at the last merge: Bridge 2623 passed, 19 skipped (`.venv/bin/python -m pytest -q` in amika-watch-bridge); amika-brain and CI tools 351 passed, 1 skipped.
- [x] amika-brain built and pushed on claude/v15-mac-brain (first code commit 0d88981). 127 tests passed at that point; the Bridge's live client runs against it unchanged.
- [x] Stand-in talk loop after the code move: 7 of 7 (local run, Qwen2.5-0.5B stand-in models).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branch claude/v15-mac-brain, head e22191b; the lead's branch is claude/epic-brown-wgr4lg. Lead merged into this branch at 3abf8ec.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is the recommendation for Intel (not applied).
- Test command from the repo root: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q` (amika-brain and CI tools).
- Dispatch command: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-mac-brain -f 'inputs[models]=gemma3:4b,gemma3:1b,llama3.2:3b' -f 'inputs[threads]=6,4'`
- Honesty rule is English only. Lite hook location: AmikaPhone/Services/LiteAmika.swift in reply(to:); phone-brain session is wiring it.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Ollama tags gemma3:4b, qwen3:8b, gemma3:12b are unverified from the sandbox: registry.ollama.ai returned 403 Forbidden.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Default ports: brain 5202, speech gateway 53000, voice 8002 (127.0.0.1 only). The Bridge needs OPENAMIKA_MODE=live, and VISION_PROVIDER=ollama if Look should work (amika-brain has no vision).
- Data: `AMIKA_BRAIN_HOME` defaults to `~/Library/Application Support/AmikaBrain`; speech models cache in `~/.cache/huggingface` (HF_HOME moves it).
