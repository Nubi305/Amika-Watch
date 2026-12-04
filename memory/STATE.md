---
title: State
type: state
through: "2026-12-04T09:20:20.590Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed the notes changes locally as 6a8f3b0 but haven't pushed them. Rule R-010 says not to push while my own Intel run is in progress, because a push would cancel run 47305470034. I'll push once that run has finished, then read both runs when they complete.
- **Next action** (the librarian's reading at 2026-12-04 09:20): [in progress] First-word tail comparison: Intel run 47305470034 (`--tail both --rounds 8`) and character held-out run 47305466156 (`shipped,now-tail`, seeds 1,2) are both running on `claude/v15-first-word` at c861fb8. Waiting for both to complete (background waiters are already set up), then push the local notes commit 6a8f3b0, read the Intel run's joined llama-server reads and the character scores, and only flip `now.md` on the lead's terms. Then the CPU split (`--threads 3 --voice-threads 1`) and `--first clause` passes, the judged runs, the PERF.md first-word lines, merging the lead branch…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-115 Read Intel run 47312254431 (passes: --first clause; --threads 3 --voice-threads 1; OLLAMA_FLASH_ATTENTION=1; --lead 6) against run 47305470034's new: before 8.2, none 15.5, during 14.62
- [ ] T-113 Keep the levers that win; 2 judged runs; PERF.md first-word lines; merge lead branch; final report to lead

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-095 Read Intel run 47305470034 (--tail both --rounds 8: old vs new in turn, 8 Talks per tail and way) and its joined llama-server reads
- [ ] T-114 [blocked] Push the local notes commit 6a8f3b0 to claude/v15-first-word; blocked until Intel run 47305470034 completes (R-010: no push during a macOS run).
- [ ] T-096 Read character held-out run 47305466156 (shipped,now-tail; seeds 1,2); flip now.md only on the lead's terms
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-03] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-03] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 [as of 2026-12-03] Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 [as of 2026-12-03] Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-02._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #16 New wave: art-proof, seams, character, presence, motion (review and merge each)
- [in progress] #17 Her real art: rebuild the private pack with the fixed exporter and show one preview
- [done] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES
- [done] #14 Start the app-screen pieces after design/pairing/redteam/perf merge
- [done] #11 Launch dependent sessions after merges: streaming, alerts, installer, moments, red team
- … 7 done earlier

## Files
- `amika-brain/tools/first_sound.py`: --tail both runs old and new tails in turn per round (--rounds 8 in CI); --first clause|sentence|quote; report rows tagged by tail. Pushed in c861fb8.
- `tools/llama_log.py`: --first-sound joins each Talk to its own llama-server task (join_calls, report_first_sound), replacing the Ollama prompt count for tokens read. Pushed in c861fb8.
- `.github/workflows/intel-mac.yml`: first-word pass also writes the llama_log --first-sound join to the step summary. Pushed in c861fb8.
- `amika-brain/amika_brain/persona.py`: first-clause handover (split_first accepts clause); the now-tail order is in the character variant. Pushed in c861fb8.
- `amika-brain/tests/test_first_sound.py`: tests for --tail both, the per-Talk log join and the clause handover; test_first_sound and test_persona: 85 passed, 1 skipped.
- `testkit/evals/character/variants/now-tail/`: now-tail variant (now-settled moved context before the clock line); README states the ship terms. Pushed in c861fb8; shipped now.md unchanged.
- `memory/STATE.md` and `memory/findings/mac.md`: local notes commit 6a8f3b0, not pushed (waits on R-010). F-mac-35 saved at L741.
- `amika-brain/amika_brain/brain.py`, `amika-brain/amika_brain/ollama.py`: first-sentence handover and reading ahead of the whole block (OllamaMind.preread_whole, default False); pushed in 288f39e.
- `.github/workflows/intel-mac.yml` earlier: first_word input runs only the first-word job; pushed in 288f39e.
- `../fw.patch`: written (L670)

## Done (recent)
- [x] T-099 Pushed c861fb8 to claude/v15-first-word (tail both, llama_log --first-sound join, clause handover, now-tail variant). check_all exit 0: 1430 tests in 231 suites passed.
- [x] T-098 Dispatched Intel run 47305470034 (--tail both --rounds 8) and character run 47305466156 (held-out shipped,now-tail, seeds 1,2) on c861fb8 (also R-011, T-087)
- [x] Intel run 47284277246 failed at the 105-minute limit after 2 of 5 passes; its old vs new numbers are not comparable (F-mac-35).
- [x] Ship decision D-100 (now-settled order and idle reading ahead, 343c0f03) stands; reading-ahead question answered (D-087 mac-brain, reported to the lead) (also T-085, D-081).
- [x] T-097 Pushed the first-word work to origin after run 47284277246 ended: c861fb8 (tail both, llama_log --first-sound join, clause handover, now-tail variant), with notes commits 398b165 and 94216aa.
- [x] T-001 Committed and pushed M1 Bridge; main fast-forward after tests pass was in the earlier plan (not confirmed in this transcript).
- [x] Notes commit 94216aa added on top of 398b165 (local) at L591.
- [x] Push of claude/v15-first-word attempted after the run ended (L600); its output was not shown, so verify that origin has 288f39e, 398b165 and 94216aa.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- User: vision route V1 or V2 (D-06) for the Look feature? (T-003)
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.

## Key context
- Lead's terms for now-tail (2026-12-04): ships only within 0.04 of shipped on each seed and only when first_sound --tail new beats the old order on the Intel runner. The lead said yes to now-tail on these terms.
- Baseline (run 47251226029, i7-8700B 4 vCPU, gemma3:4b, base.en, Kokoro ONNX; F-mac-34): after a finished reading ahead the Talk still reads about 55 tokens; first token about 3.45 s; about 2.3 s more to her first segment; voice about 1.25 s. With no reading ahead the Talk reads 192 to 254 tokens.
- Run 47284277246 was too noisy to compare old vs new (F-mac-35): the runner slowed between passes, so --tail both alternates old and new rounds in one pass.
- Intel runner: one pass per dispatch with rounds 4 was the earlier advice; the current job uses --tail both --rounds 8 (run 47305470034).
- Ollama speculative decoding: the only built-in form is multi-token prediction on Apple's MLX backend. A draft model needs llama.cpp's own server beside Ollama. Not used; held until the numbers show it is needed.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Stopping an Ollama Talk's reading ahead does not stop llama-server's prompt batch (F-mac-brain-03); the reading ahead uses pieces of 16 tokens (PREREAD_PIECE_TOKENS).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "After run 47284277246 ends: in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and take its own exit code, then push c…" became "[next step] After run 47284277246 ended (failure, 09:04 UTC): in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and t…" (self-check, L594, L600: "git push -q origin claude/v15-first-word 2>&1 | tail -1")
- 2026-12-04: "[blocked] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): blocked on the lead's OK (T-094). Then update PERF.md first-word section and report to the lead." became "[next step] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): wait for Intel run 47284277246 to end (R-010); the lead said yes to now-tail on its stated terms. Then update PERF…" (self-check, L531: "The lead said yes to the `now-tail` variant, on terms.")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
