---
title: State
type: state
through: "2026-12-03T00:13:09.759Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session 984b05f9, 2026-12-03 00:05, branch `claude/v15-mac-brain`): Use opus
- **Last step**: Lead decided D-71: on Intel her model stays loaded (keep_alive -1). Making that the Intel tier's default. (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-03 00:13): [in progress] Making the Intel tier keep the model loaded (D-71, keep_alive -1): the Tier edit in amika_brain/hardware.py and the config table row in the docs are done; next, wire the tier's keep_alive into config.py's default, add a test in tests/test_config.py or tests/test_hardware.py for Intel keep_alive -1, then run the tests and report back to the lead and mac-setup.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 0acc9c6 is already merged in at 04c4bb3, and a later lead head at 1ed5f57) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-02] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20. On the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit; the agent recommended 20, and the setting is the lead's or mac-setup's call.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Models/PhoneModel.swift (liteText, Honesty.said) and the warming relay on macOS; the macOS swift test job is skipped on this branch, so the iPhone hook is not compiled or run yet.
- [ ] T-032 Lead: read warm-up report 1 (sent L2372: Talks answered at once while she warms, /health 'warming', crash watch leaves warming alone) and say whether mac-setup should wait on mind_state before her first Talk.

## Next
- [ ] T-027 [in progress] Intel run 46999575919 (dispatched on 1ed5f57 with models gemma3:4b,gemma3:1b,llama3.2:3b, threads 6,4, per-model budget 900 s) was in its Measure step, started 2026-12-03 00:04:30Z; at the last check no result had arrived (the background watcher will wake the agent). When it ends: read the first-evening replay (slow_while_warming), the persona read, cold and per-turn prefill, and the honesty check; put them in amika-brain/README.md under Measured, mark what is still not measured, and send lead report 2 with cold prefill seconds, ms per persona token, the 5 turns' re-read…
- [ ] T-033 [in progress] Lead's D-71 (message L2387): on Intel her model stays loaded (keep_alive -1); the re-warm after an Ollama restart and the waking line stay. Edits at L2399 set the INTEL tier in amika_brain/hardware.py to keep_alive -1 and the keep_alive row in amika_brain/config.py docs to the tier's, -1 on Intel (D-71). Still to do: amika_brain/config.py line ~123 still reads pick("keep_alive",…
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-029 [as of 2026-12-02] Still open from earlier lists, not re-checked in this session: T-001 (commit and push M1 Bridge), T-002 (M2 Swift app code), T-005, T-006, T-008 (streaming), T-010 (SPEC_STATUS routing), T-011 (avatar), T-012 (round-3 reviews), T-013 (phone-wiring, onboarding, watch-screens, resilience). T-007 waits on the usage reset (Dec 5 01:00 UTC). T-003 and T-004 need the user.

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
- `amika_brain/hardware.py` (in amika-brain/): the INTEL tier now sets keep_alive -1 (D-71), edit at L2399; not tested yet
- `amika_brain/config.py` (in amika-brain/): the keep_alive docs row now says the tier's, -1 on Intel (D-71), edit at L2399; the code default at line ~123 still reads "30m" (L2393)
- `amika_brain/measure.py` (in amika-brain/): --budget option (a model over its budget is stopped and reports how far it got); measures cold prefill (persona read seconds, tokens, ms per token) and per-turn prefill over five turns whose time and recall lines differ
- `.github/workflows/intel-mac.yml`: first-evening step runs before READY (her brain first, Ollama after it); Measure step passes --budget 900 and runs the thread rows last
- `amika-brain/tools/first_evening.py`: new; replays the first evening against a running brain (Talks while she warms) and exits 1 if any Talk was slow while warming
- `tests/test_first_evening.py` (in amika-brain/): two tests for the replay tool
- `amika_brain/ollama.py` (in amika-brain/): state (waiting, warming, ready) with warming_s, a nudge to warm, cold-prefill numbers kept from the warm-up
- `amika_brain/brain.py` (in amika-brain/): _health reports mind_state, warming_s and persona_read; a Talk while she is not ready is answered at once with error 'warming' or 'not ready'
- `openamika_live.py` (in amika-watch-bridge/bridge): error 'warming' becomes OpenAmikaWarming; /health openamika says 'warming' while her model loads; `openamika_watch.py` counts 'warming' as up
- `AmikaCore/Tests/AmikaCoreTests/WarmingStatusTests.swift`: new; relay of 'warming' as her reply, not an outage; mutating recordHealth moved out of #expect (ecf0b95)
- `AmikaCore/Sources/AmikaCore/Honesty.swift` and `AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`: one Swift port and one shared vector file, merged with the lead's seams port (04c4bb3); LiteAmika.swift hook and HonestyTests.swift removed
- `tests/test_honesty.py` (in amika-brain/): reconciled with the lead's vectors (42 asks, 36 not_asks, 35 replies)
- `amika-brain/README.md`: warm-up section rewritten (mind_state, first_evening); Measured still waits on the Intel run
- `docs/LITE.md`: outage table row for error 'warming' (answered, the waking-up line, not an outage)

## Done (recent)
- [x] Merged the lead's branch claude/epic-brown-wgr4lg into claude/v15-mac-brain again (L2390; the merge result is not shown in the transcript)
- [x] Talks during warm-up are answered at once: her brain emits 'warming' or 'not ready', the Bridge gives the waking-up line, /health says 'warming', the crash watch leaves it alone (pushed on 1ed5f57, ecf0b95 for the Swift fix)
- [x] amika-brain CI run 46999983638 success on ecf0b95 (Swift SeamHonestyTests and WarmingStatusTests on Ubuntu); the earlier run 46999558188 on 1ed5f57 failed on a mutating call inside #expect, now fixed
- [x] Lead's Swift honesty port merged with ours (04c4bb3): one Honesty.swift, one shared honesty.json; the lead's PhoneModel hook kept
- [x] Local suites pass: amika-brain 441 passed, own pins 305 passed, Bridge 2687 passed and 19 skipped
- [x] T-028 CI and amika-brain green on the review-fix head: CI run 46986692996 success on b67b7e6 (apple job skipped on this branch); amika-brain run 46987813464 success on 991b55b.
- [x] [as of 2026-12-02] Intel run 46958678644 (on 5ebc293) finished with numbers and was reported to the lead (L1385). First run 46954968178 failed at pip install; fixed in 5ebc293.
- [x] D-65 honesty rule built and pushed (3e51690 onward), with the Swift port in AmikaCore.

## Open questions
- [as of 2026-12-02] Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branch claude/v15-mac-brain, head ecf0b95, up to date with origin. The lead's branch is claude/epic-brown-wgr4lg; its head 51f23e9 is merged in (04c4bb3, 1ed5f57).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- [as of 2026-12-02] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Lead's D-71 (L2387, L2389): on Intel her model stays loaded (keep_alive -1). The docs row (L2393) says a 30-minute unload makes the first word after each quiet half hour the waking line for up to two minutes; persona read took about 100 s after a load on the 4-core runner.
- Bridge turn limit is TALK_TIMEOUT_S, 10 s by default; 20 is the recommendation for Intel (not applied).
- Tests: from the repo root `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q`; Bridge: `cd amika-watch-bridge && .venv/bin/python -m pytest -q -p no:cacheprovider`.
- Dispatch: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-mac-brain -f 'inputs[models]=gemma3:4b,gemma3:1b,llama3.2:3b' -f 'inputs[threads]=6,4'`
- The sandbox cannot run Swift: `docker pull -q swift:6.2-noble` failed (Docker Hub 429 Too Many Requests; the public.ecr.aws mirror returned Forbidden). Swift is checked in CI only.
- Honesty rule is English only. The Swift copy AmikaCore/Sources/AmikaCore/Honesty.swift is generated by amika-brain/tools/gen_honesty_swift.py.
- Ports: brain 5202, speech gateway 53000, voice 8002 (127.0.0.1 only). The Bridge needs OPENAMIKA_MODE=live; VISION_PROVIDER=ollama if Look should work (amika-brain has no vision).
- [as of 2026-12-02] Ollama tags gemma3:4b, qwen3:8b, gemma3:12b are unverified from the sandbox: registry.ollama.ai returned 403 Forbidden.
- Run 46977029603 (3e51690): job 143807308108 ran 2026-12-02T21:44:12Z to 2026-12-02T23:49:12Z and was cancelled in the Measure step with no table.

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 51f23e9 is already merged in) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head ecf0b95; the lead's 0acc9c6 is already merged in at 04c4bb3, and a later lead head at 1ed5f57) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-m…" (self-check, L2166: "Git: 04c4bb3 Merge the lead (0acc9c6): one honesty rule on the iPhone, not two")
