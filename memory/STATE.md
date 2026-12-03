---
title: State
type: state
through: "2026-12-03T01:05:45.463Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: On Intel, her brain now uses the Mac's physical core count for Ollama's threads, never the logical count. That's 4 on the test runner and would be 6 on the user's Mac. That is pushed (01a6795), but nothing has been measured on 6 cores. **Threads (lead follow-up 1):** - The runner reports 4 physical cores. Its faster "4 threads" row, against Ollama's default, was this setting: first word 6.8 vs 8.7 s, and her persona read in 60 vs 141 s. - 6 threads on its 4 CPUs never finished within the 900 s budget. - Her brain sends the thread count when it loads the model, at the warm-up and in every…
- **Next action** (the librarian's reading at 2026-12-03 01:05): [in progress] Waiting on the D-72 slot run 47005251901 (gemma3:4b, 4 threads) via the background poll bm3s7fz6a. The tree is clean and pushed at 01a6795. Next: read its numbers, send them to the lead, who merges the branch after that report.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 01a6795) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so the iPhone hook is not compiled or run yet.
- [ ] T-037 Lead: make test_no_unpinned_xcodegen_install (tests/test_ci_tooling.py) expect 3 uses of .github/scripts/install_xcodegen.sh in .github/workflows/ci.yml, or change ci.yml; the Bridge suite on the merged tree fails until then.

## Next
- [ ] T-035 [in progress] Read the D-72 slot run 47005251901 (Intel, gemma3:4b, OLLAMA_NUM_PARALLEL 1 and 2; dispatched on 3db7e52, before the num_thread change, so it sends no thread count on either side). Background task bm3s7fz6a waits for it. When it ends: put its numbers under Measured in amika-brain/README.md, then send the lead one report; the lead merges claude/v15-mac-brain after that report.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck waits for them): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead, since the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`, and the transcript shows none of them read.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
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
- `amika_brain/hardware.py` (amika-brain/): new physical_cores() (sysctl -n hw.physicalcpu on a Mac, /proc/cpuinfo core ids on Linux); the Intel tier's num_thread comes from it, never the logical count (269559e, 01a6795).
- `amika_brain/config.py` (amika-brain/): Intel tier sets num_thread from physical cores; AMIKA_BRAIN_NUM_THREAD overrides it (269559e).
- `amika_brain/ollama.py` (amika-brain/): num_thread is sent in the warm-up load and in every chat body when set (269559e).
- `tests/test_main.py` (amika-brain/): new test that on an Intel Mac the thread count is the physical cores, never the logical (269559e).
- `bridge/ollama_options.py` (amika-watch-bridge/): on B-lite the Bridge's calls to her model send num_thread equal to the physical cores; OLLAMA_NUM_THREAD overrides it; a different value would make Ollama reload her model (269559e).
- `tests/test_ollama_options.py` (amika-watch-bridge/): tests for the B-lite thread count and the override (269559e).
- `tools/slot_check.py` (amika-brain/): sends the same physical-core count as the shipped Bridge and brain (269559e).
- `tests/test_slot_check.py` (amika-brain/): expects the physical-core thread count in the load and chat options (269559e).
- `amika_brain/measure.py` (amika-brain/): per-turn prefill now reports read seconds and an estimate of tokens re-read, because Ollama 0.40 counts cached tokens in its prompt count (c873506).
- `amika-brain/README.md`: Measured gets the table for Intel run 46999575919 at 1ed5f57 (c873506).
- `docs/OPENAMIKA_ON_MAC.md`: run 46999575919 numbers added (c873506).
- Branch `claude/v15-mac-brain`: head 01a6795 (merge of the lead, with 269559e and 7e50169 [skip ci] notes under it), pushed.
- `memory/`: lead merge conflicts resolved (theirs for STATE.md, union for the other files); after any memory/ merge, check the Done (recent) section of memory/STATE.md (see E83).

## Done (recent)
- [x] T-032 The lead's commit 191720c merged phone-brain (claude/v15-phone-brain) into their branch, so the lead's review of it is complete. The macOS run for 3d74b75 is still tracked separately under T8. (L2993)
- [x] Intel run 46999575919 (on 1ed5f57, green, 00:00 to 00:40Z) read; its numbers are in amika-brain/README.md under Measured, and the lead got report 2 (L2947).
- [x] Intel threads: num_thread is the physical core count (never logical) in the brain and in the Bridge's B-lite calls; pushed as 01a6795; the lead's merge was taken in (L3042, L3050, L3062).
- [x] Tests on 01a6795: amika-brain 345 passed, 1 skipped (with the Bridge's requirements); amika-brain 325 passed, 5 skipped (own pins); guard checks and Intel workflow tests 57 passed; Bridge 2731 passed, 19 skipped, 1 failed (the lead's test_ci_tooling count) (L3022, L3037, L3053, L3059).
- [x] Prefill measurement corrected: Ollama 0.40 counts cached prompt tokens, so per-turn tokens re-read are now estimated from read seconds (c873506, L2861).
- [x] Phone-brain: pushed claude/v15-phone-brain at 3d74b75, merged the lead (5b9e5fa, which includes ecf0b95 and D-71). After the merge: AmikaCore 1238 tests in 192 suites pass; bridge 2719 passed, 19 skipped; amika-brain 329 passed, 1 skipped; CI scripts 123 passed; bandit exit 0; check_guards and lint scripts exit 0. The Swift app files only parse (swiftc -parse); they are not compiled.
- [x] Persona read at start and keep-warm retry pushed as e22191b; Genie voice (D-63) as e5c9947; Intel voice order (D-69) after that.
- [x] (AmikaCore part): BrainChoice.swift compiled with Swift 6.2.4 and the full AmikaCore `swift test` passed: 1234 tests in 191 suites (L576). Commit 4bf4735.
- [x] Merged the lead (origin/claude/epic-brown-wgr4lg at 0acc9c6) into claude/v15-phone-brain as a6795e7, and adopted the lead's Honesty and MedicalRule instead of a copy (D-029).

## Open questions
- [as of 2026-12-02] Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branches: claude/v15-phone-brain at 3d74b75 (phone-brain); claude/v15-mac-brain at 01a6795 (mac-brain, lead merged in); lead is claude/epic-brown-wgr4lg at 5b9e5fa or later.
- Intel runner numbers (run 46999575919, 1ed5f57): gemma3:4b load 51.8 s; persona read cold 140.9 s at Ollama's default threads (1748 tokens, 12 tokens/s, 80.4 ms per persona token); with 4 threads 60.1 s (34.3 ms per token), first word 6.8 s vs 8.7 s; 6 threads on its 4 CPUs did not finish within 900 s. The runner reports 4 physical cores (`sysctl -n hw.physicalcpu`).
- Ollama reload rule (server/sched.go, reloadReason): a loaded runner is reloaded when a request's options differ ("runner options changed"); num_thread is part of those options. Source read from a scratchpad clone, not run on a Mac.
- Swift on this Linux PC: 6.2.4 toolchain unpacked in the session scratchpad (swift/tc/usr/bin). Run `swift test` from AmikaCore/ with that bin on PATH; last full run 1238 tests in 192 suites passed.
- Bridge tests from amika-watch-bridge/: python -m pytest tests -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80 (unverified) (80% gate). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Repo-root test command: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q` (amika-brain and CI tools). Sandbox runs use a scratch venv (wv) for amika-brain.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is the recommendation for Intel (not applied).
- Data: `AMIKA_BRAIN_HOME` defaults to `~/Library/Application Support/AmikaBrain`; speech models cache in `~/.cache/huggingface` (HF_HOME moves it).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 01a6795) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3062: "Branch claude/v15-mac-brain 01a6795 (your latest merged in).")
