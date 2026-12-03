---
title: State
type: state
through: "2026-12-03T00:35:31.378Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session 984b05f9, 2026-12-03 00:05, branch `claude/v15-mac-brain`): Use opus
- **Last step**: I built the lead's D-72 Bridge change and pushed it (f6f51f6 on `claude/v15-mac-brain`). The slot measurement the lead asked for (item 2) hasn't run yet. All suites pass: Bridge 2699 passed / 19 skipped; brain 324 passed / 1 skipped with the Bridge's requirements and 308 passed / 4 skipped with its own pins. - **One helper for every Bridge call to Ollama** (`bridge/ollama_options.py`): mail sorting, journal, Look and the crisis guard all build their requests through it. - On B-lite, any call to her model sends keep_alive -1 and her 4096-token context. B-lite means a new Bridge setting,…
- **Next action** (the librarian's reading at 2026-12-03 00:35): [in progress] Waiting on Intel Mac run 46999575919, still in its Measure step, before starting the slot_check run; then send the lead report 2 with its numbers, start the OLLAMA_NUM_PARALLEL 1 and 2 slot run, and decide the slot count and fix from its output.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head f6f51f6, a merge of the lead's claude/epic-brown-wgr4lg; the D-72 commit 84762c0 is under it, with 26c52eb the notes commit below) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-02] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20. On the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit; the agent recommended 20, and the setting is the lead's or mac-setup's call.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Models/PhoneModel.swift (liteText, Honesty.said) and the warming relay on macOS; the macOS swift test job is skipped on this branch, so the iPhone hook is not compiled or run yet.
- [ ] T-032 Lead: read warm-up report 1 (sent L2372: Talks answered at once while she warms, /health 'warming', crash watch leaves warming alone) and say whether mac-setup should wait on mind_state before her first Talk.
- [ ] T-034 Mac-setup and lead: setup-mac.sh should write MAC_TIER=b-lite in the Bridge .env and OLLAMA_KEEP_ALIVE=-1 and OLLAMA_CONTEXT_LENGTH=4096 on the Intel Ollama server (values sent to mac-setup, delivered, L2812); OLLAMA_NUM_PARALLEL waits on the slot run (T-027). Until then her model may unload on the Bridge's calls (F-intel-keep-alive-01, not measured).

## Next
- [ ] T-027 [in progress] Intel run 46999575919 (dispatched on 1ed5f57 with models gemma3:4b,gemma3:1b,llama3.2:3b, threads 6,4, per-model budget 900 s, so keep_alive was still 30m in that run) was still in its Measure step at 00:35 UTC. When it ends: read the first-evening replay (slow_while_warming), the persona read, cold and per-turn prefill and the honesty check; put them in amika-brain/README.md under Measured, mark what is still not measured, and send lead report 2 (promised at L2821).
- [ ] T-035 [blocked] Slot run: dispatch .github/workflows/intel-mac.yml on claude/v15-mac-brain only after run 46999575919 ends, because same-branch runs cancel each other. Its new step runs tools/slot_check.py with OLLAMA_NUM_PARALLEL 1 and 2 and records memory; then decide NUM_PARALLEL and whether the Bridge needs a fix, and tell the lead and mac-setup, saying measured and not measured.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-029 Still open, not re-checked in this session: T-001 (commit and push M1 Bridge, fast-forward main once tests pass), T-002 (M2 Swift app on the mock Bridge, XCTest, Mac only), T-003 (ask user vision route V1 or V2, D-06), T-004 (user runs docs/BUILD_ON_MAC.md, then fast-forward main), T-005 (M2b Look from Watch when iPhone locked), T-006 (M3 WidgetKit complication and hourly notifications),…

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 [as of 2026-12-02] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-02] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-02] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-02] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-02] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-02] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-02] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-02] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 [as of 2026-12-02] Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 [as of 2026-12-02] Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 [as of 2026-12-02] After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 [as of 2026-12-02] Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `amika-watch-bridge/bridge/ollama_options.py`: new in 84762c0 (D-72). Builds the body of every Bridge request to Ollama. With MAC_TIER=b-lite, calls to her model send keep_alive -1 and num_ctx 4096; the crisis guard's 30m goes through it too.
- `amika-watch-bridge/tests/test_ollama_options.py`: new. Fails if any Bridge module posts to Ollama without ollama_body; checked by reverting Look's request in `bridge/vision.py`, which failed at vision.py:107.
- Bridge call sites edited by script in 84762c0: `bridge/triage_llm.py`, `bridge/journal.py`, `bridge/vision.py`, `bridge/crisis.py`, `bridge/messages.py`, `bridge/app.py` now pass OllamaCalls; `bridge/config.py` adds MAC_TIER (an invalid value is a config error); `.env.example` has MAC_TIER= (empty).
- `amika-brain/amika_brain/ollama.py`: the warm-up load sends her num_ctx too, so Ollama does not load with its default and then again with hers (D-72).
- `amika-brain/tools/slot_check.py`: new, not run. Warms her, then a Talk, the Bridge's mail-sorting call, a Talk, the journal call, a Talk; reads Ollama /api/ps and records prompt tokens re-read per turn.
- `tests/test_slot_check.py` (in amika-brain/): new, 1 passed.
- `.github/workflows/intel-mac.yml`: new step before 'Numbers and logs' runs the slot check with OLLAMA_NUM_PARALLEL 1 and 2 (timeout 40 min), not run yet. `.github/scripts/test_intel_mac_workflow.py`: 3 passed.
- `tests/test_bridge_live.py` (in amika-brain/): new test that the Bridge's B_LITE_KEEP_ALIVE and B_LITE_NUM_CTX equal `amika_brain/hardware.py` INTEL (9 passed).
- `amika-brain/README.md`: paragraph on the B-lite Bridge calls (D-72) and the slot check, which has not run yet.
- `amika_brain/hardware.py` (in amika-brain/): the Intel tier keep_alive -1 (D-71), unchanged this session; the Bridge's B-lite values must match it.

## Done (recent)
- [x] T-033 D-71 done: on Intel her model stays loaded (keep_alive -1); config.py takes it from the tier, config.json and AMIKA_BRAIN_KEEP_ALIVE still override; pushed as 6d2419c on claude/v15-mac-brain. Tests: Bridge requirements 322 passed, 1 skipped; brain's own pins 308 passed, 3 skipped. Told mac-setup and the lead (L2536, L2558). Not measured on Intel.
- [x] D-72 Bridge side pushed (f6f51f6): one helper for every Bridge Ollama call; B-lite keep_alive -1 and num_ctx 4096. Tests: Bridge 2699 passed, 19 skipped; brain 324 passed, 1 skipped with the Bridge's requirements and 308 passed, 4 skipped with its own pins; workflow test 3 passed. Not measured. Sent to mac-setup (L2812) and lead (L2821).
- [x] Talks during warm-up are answered at once: her brain emits 'warming' or 'not ready', the Bridge gives the waking-up line, /health says 'warming', the crash watch leaves it alone (1ed5f57, ecf0b95).
- [x] amika-brain CI run 46999983638 success on ecf0b95 (Swift SeamHonestyTests and WarmingStatusTests on Ubuntu); the earlier run 46999558188 on 1ed5f57 failed on a mutating call inside #expect, now fixed.
- [x] Lead's Swift honesty port merged with ours (04c4bb3): one Honesty.swift, one shared honesty.json; the lead's PhoneModel hook kept.
- [x] T-028 CI and amika-brain green on the review-fix head: CI run 46986692996 success on b67b7e6 (apple job skipped on this branch); amika-brain run 46987813464 success on 991b55b.
- [x] D-65 honesty rule built and pushed (3e51690 onward), with the Swift port in AmikaCore.
- [x] Merged the lead's branch claude/epic-brown-wgr4lg into claude/v15-mac-brain again (L2390; the merge result is not shown in the transcript)

## Open questions
- [as of 2026-12-02] Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, macOS Sequoia 15.4; Xcode 26.3 at most.
- Bridge turn limit is TALK_TIMEOUT_S, 10 s by default; 20 is the recommendation for Intel (not applied).
- Branch claude/v15-mac-brain: head f6f51f6 (merge of the lead's claude/epic-brown-wgr4lg), pushed and up to date with origin. D-72 is 84762c0 under it; D-71 is 6d2419c; the notes commit 26c52eb is under D-72.
- Tests from the repo root: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q`. That venv is not in this sandbox: a scratch venv with `uv venv` and uv pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 (unverified) works. Bridge: `cd amika-watch-bridge && .venv/bin/python -m pytest -q -p no:cacheprovider`.
- Scratch venvs this session (in the scratchpad, not the repo): wv (Bridge requirements, Python 3.13) and bv (amika-brain's pins; importing bridge.triage_llm and bridge.journal there needs fastapi and cryptography added).
- Dispatch: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-mac-brain -f 'inputs[models]=gemma3:4b,gemma3:1b,llama3.2:3b' -f 'inputs[threads]=6,4'`. The workflow's concurrency group cancels a running run on the same branch.
- The sandbox cannot run Swift: `docker pull -q swift:6.2-noble` failed (Docker Hub 429 Too Many Requests). Swift is checked in CI only.
- Ports: brain 5202, speech gateway 53000, voice 8002 (127.0.0.1 only). The Bridge needs OPENAMIKA_MODE=live; VISION_PROVIDER=ollama if Look should work (amika-brain has no vision).
- On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model. Since D-72 (84762c0), every Bridge call to Ollama builds its body in bridge/ollama_options.py, so on B-lite (MAC_TIER=b-lite) calls to her model send keep_alive -1 and num_ctx 4096 (F-intel-keep-alive-01, not measured).
- Honesty rule is English only. AmikaCore/Sources/AmikaCore/Honesty.swift is generated by amika-brain/tools/gen_honesty_swift.py.
- Branch claude/v15-mac-brain: D-71 at 6d2419c on top of the lead's 5b9e5fa; a notes commit ("Notes [skip ci]") was pushed after it; working tree clean at L2555.

## Changed by the checks
- 2026-12-03: "On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model; the Bridge's triage_llm.py and journal.py send no keep_alive and no num_ctx (F-intel-keep-alive-01)." became "On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model. Since D-72 (84762c0), every Bridge call to Ollama builds its body in bridge/ollama_options.py, so on B-lite (MAC_TIER=b-lite) calls to her model send keep_alive -1 and num…" (self-check, L2797, L2821: "the Bridge's triage_llm.py and journal.py send no keep_alive and no num_ctx")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 0acc9c6 is already merged in at 04c4bb3, and a later lead head at 1ed5f57) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-m…" became "Lead: merge claude/v15-mac-brain (head is the notes commit pushed after 6d2419c, which is on top of the lead's 5b9e5fa; the lead's 0acc9c6 is already merged in at 04c4bb3, and a later lead head at 1ed5f57) and give amika-brain's decision a…" (self-check, L2508, L2552: "Lead: merge claude/v15-mac-brain (head ecf0b95")
- 2026-12-03: "Branch claude/v15-mac-brain, head ecf0b95, up to date with origin. The lead's branch is claude/epic-brown-wgr4lg; its head 51f23e9 is merged in (04c4bb3, 1ed5f57)." became "Branch claude/v15-mac-brain, head is the notes commit pushed after 6d2419c, up to date with origin." (self-check, L2508, L2552: "6d2419c D-71: on an Intel Mac her brain asks Ollama to keep her model loaded (keep_alive -1)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 51f23e9 is already merged in) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 0acc9c6 is already merged in at 04c4bb3, and a later lead head at 1ed5f57) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-m…" (self-check, L2166: "Git: 04c4bb3 Merge the lead (0acc9c6): one honesty rule on the iPhone, not two")
