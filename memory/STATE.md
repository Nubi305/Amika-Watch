---
title: State
type: state
through: "2026-12-03T02:13:52.842Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session 61181598, 2026-12-03 02:06, branch `claude/v15-motion`): Use opus (after: "`art/.gitignore` is an allow-list; adding my new test file to it so it gets committed.")
- **Last step**: motion (claude/v15-motion, aa77c99 pushed): grouped format + art/alive.py group command, AliveManifest groups, HeadMotion (idle drift, listening tilt, nod, speech emphasis, gaze lag, calm stills), AliveCue.nod(), MouthBlend, timings lip-sync fixes (16.5->5.5% open in silence, 44.8->86.5% m/b/p closed), grouped player and drawn-face head; AmikaCore 1187 tests, art 229, Bridge 2549 pass. Format sent to the lead. Next steps: - Read CI run 47000126875 (apple job: compile + AliveBlink/AliveHead UI tests); fix any compile error; final report to the lead

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-041 Lead: review and merge claude/v15-motion (head 8cc50ae) once the apple job of run 47016930764 passes (T-043). The lead agreed to keep the flat base and not to use `--quantize-watch` on her art.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-045 User: decide whether the 200 KB Watch budget (spec 4.5) applies to grouped art packs. Stand-in grouped Watch packs are 208–337 KB against 83–138 KB flat; the lead handed this question to the user (L1273).

## Next
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-043 [in progress] Read CI run 47016930764 (dispatched on 8cc50ae; apple job pending at the last check). Its watcher output is at /tmp/claude-0/-home-user-Amika-Watch/61181598-7c9f-5d8c-846d-beb3565d7766/tasks/bu5ko3xfs.output. Fix any compile error in the app or UI-test code, and read the ALIVE-HEAD and ALIVE-BLINK checks.
- [ ] T-044 Send the lead the apple result for 8cc50ae (compile, ALIVE-HEAD, ALIVE-BLINK) as soon as run 47016930764 lands. The art fixes and the lip-sync numbers were already sent (L1245, L1350).
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-037 Check background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x after merging the lead into claude/v15-design); its result was not read yet. Then push claude/v15-design under R-003.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion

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
- `memory/` (decisions.md, findings/art.md): the merge of the lead into claude/v15-motion (8cc50ae). Notes conflicts were resolved by keeping the lead's versions; the motion decision saved as D-028 is renumbered D-042, because the lead's branch also has a D-028.
- `art/alive.py`: cc73250 hair bands are off by default (`--hair-bands N` needed with `--hair-mask`), the picture is kept under the bands, and the tool prints a check note. 49da45b: alpha >= 250 counts as solid, the group command exits 1 on lost eyes.closed or mouth.a or more than 2% lost per patch, and `head.max_turn_deg` is written.
- `art/test_groups.py`: dropped-patch assertions fixed (49da45b); bare-shoulder outline test, doubling test and CLI band test added (cc73250). 243 art tests pass.
- `art/MANIFEST.md`: Groups section: bands off by default, `head.max_turn_deg`, the flat base kept because apps from before groups need it (cc73250).
- `docs/ALIVE.md`: the turn cap sentence (`head.max_turn_deg`, 1.8 default; the shifts stay) (49da45b).
- `AmikaCore/Sources/AmikaCore/AliveDirector.swift` and `AliveManifest.swift`, `AmikaCore/Tests/AmikaCoreTests/AliveHeadTests.swift`: the turn cap (headTurnLimit) and the HeadTurnCap tests (49da45b).
- `Shared/AliveAvatar.swift`: the director's turn limit is set from the manifest (49da45b).
- `AmikaWatch/Services/WatchResilience.swift`: not changed here. The base had optional chaining at line 42 that broke the Apple build; the lead's branch has the fix and the merge (8cc50ae) takes it.

## Done (recent)
- [x] T-042 art group tests fixed and passing (dropped-patch test corrected). Committed and pushed 49da45b: soft mattes, drop exit, turn cap. art 240, AmikaCore 1192 passed (also R-003)
- [x] Hair bands reworked and pushed as cc73250: the picture is kept under the bands, bands are off by default, and the bare-shoulder test passes. Doubling on the stand-in at phone 1024 px: 11.6 px at 1.8 degrees, 34 px at 5.
- [x] Merged the lead into claude/v15-motion as 8cc50ae: run 47008257036 (cc73250) failed the apple and wc-pair jobs on the WatchResilience.swift:42 compile error from the base. Tests on the merged tree: AmikaCore 1272 (199 suites), Bridge 2733 passed with 19 skipped, art 243, .github/scripts 137; the lint and guard scripts exit 0.
- [x] The lead answered (L1273): keep the flat base in grouped packs; do not use `--quantize-watch` on her art (it bands her cheeks).
- [x] Lip-sync on recorded Kokoro speech pushed as 8984690: open in silence 16.5% to 5.5%, m/b/p closed 44.8% to 86.5%, closed in a vowel 0% to 4.1%; audio-only path unchanged (5.4%, 5.9%, 0%).
- [x] Head on her shoulders and the nod cue pushed as aa77c99 (compiled only by CI).
- [x] CI push run 46998306299 on c57c3da passed, with apple skipped; manual run 47000126875 on aa77c99 was dispatched and is pending.
- [x] Tests at c57c3da: Bridge 2549 passed; art 229 passed (before the latest art fixes); AmikaCore 1187 tests passed. .github/scripts 51 passed; lint_isolation clean at aa77c99.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 51782b4 (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b (also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.

## Changed by the checks
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 51782b4 (inclu…" (self-check, L1396: "51782b4 check_all.sh stops at once, with the install command, when the Bridge venv is half filled [skip ci]")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
