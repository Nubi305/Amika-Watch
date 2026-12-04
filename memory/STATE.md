---
title: State
type: state
through: "2026-12-04T10:59:39.978Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I haven't changed any code for the thread split yet. My one edit attempt was blocked by the auto-mode permission check before it touched anything. It covered `hardware.py`, `config.py` and her-tone's `onnx_voice.py`. The lead approved the `onnx_voice.py` change, but that approval comes from another session, not from you. What the lead approved: - **Model threads:** on Intel macOS only, give the model the physical core count minus one, never below 1. - **Voice threads:** a default of 1 on Intel, kept in amika-brain's config. `onnx_voice.py` uses it when `AMIKA_BRAIN_VOICE_THREADS` is unset,…
- **Next action** (the librarian's reading at 2026-12-04 10:59): [in progress] First-word Intel split: confirmation run 47320800498 is still running (status in_progress; background watcher be3pxxm2y is waiting for it). Done: the four-setting run 47312254431 and notes commit c9bbe8b are pushed. Blocked: the config.py/hardware.py edit was denied, and the Bridge file bridge/ollama_options.py awaits the lead's answer. Next, when the run completes, ship only the part it proves (voice threads in onnx_voice.py if allowed, model threads only with the Bridge change), then merge the lead's 63a646f1, run check_all, push with [skip ci], and report the branch head.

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
- [ ] T-116 User: allow Bash file edits again (the auto-mode check denied the Python heredoc edit at L1024), or the Intel thread-split edits to amika_brain/hardware.py, amika_brain/config.py and amika_brain/onnx_voice.py cannot be made; this waits on the confirmation run result.
- [ ] T-117 Lead: may the Bridge file amika-watch-bridge/bridge/ollama_options.py change (physical cores minus one on Intel, same as her brain)? Not answered in the transcript; without it only the voice-thread half can ship, if the run shows it helps.

## Next
- [ ] T-118 [in progress] Wait for Intel confirmation run 47320800498 (on c9bbe8b: 3 model threads plus 1 voice thread, 3 threads alone, 1 voice thread alone). Background waiter be3pxxm2y writes to /tmp/claude-0/-home-user-Amika-Watch/fc50b39d-78b6-514b-afdf-f8224bb62ee7/tasks/be3pxxm2y.output. Then read its first-word table against run 47312254431 and record it in the notes.
- [ ] T-119 [blocked] Model-thread half (physical cores minus one, in amika_brain/hardware.py and amika_brain/config.py, minimum 1 on Intel): blocked on T-117 (the Bridge file must match, or her model reloads between calls) and on T-116 (edits permitted).
- [ ] T-120 [blocked] Voice-thread half: default 1 Kokoro ONNX thread on Intel in amika_brain/onnx_voice.py when AMIKA_BRAIN_VOICE_THREADS is unset (env var still wins), with a test; keep her-tone's tests passing. Only if run 47320800498 shows it helps; blocked on T-116.
- [ ] T-121 Say in docs/PERF.md that the user's 6-core Intel Mac would get 5 model threads plus 1 voice thread, not measured.
- [ ] T-122 Merge the lead (now at 63a646f1), run check_all, push with [skip ci], and send the lead the final report with the branch head.
- [ ] T-113 Keep the levers that win; 2 judged runs; PERF.md first-word lines; merge lead branch; final report to lead

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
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
- `memory/findings/mac.md`: F-mac-38 saved for Intel run 47312254431 (threads 3 plus voice threads 1 meets both bars; first clause and flash attention do not help).
- `memory/STATE.md`: checkpoint notes; local commits f2c6750 and 8ec7d17 are older; notes commit c9bbe8b is pushed.
- `amika-brain/amika_brain/config.py`: planned thread split for Intel (not edited yet; blocked on T-116 and T-117).
- `amika_brain/hardware.py`: planned intel_mac and voice_threads helpers (not edited; the Python heredoc edit was denied at L1024).
- `amika_brain/onnx_voice.py`: planned voice-thread default of 1 on Intel (not edited; blocked on T-116).
- `amika-watch-bridge/bridge/ollama_options.py`: planned physical cores minus one on Intel to match her brain (not edited; blocked on T-117).
- `.github/workflows/intel-mac.yml`: first-word job timeout raised from 105 to 165 min (step); the job from 120 to 180 min (lines 256 and 299); pushed in 8771166.
- `amika-brain/amika_brain/persona/now.md`: now-tail order (clock last in the moment block) shipped at 8771166 on the lead's terms (D-191).
- `amika-brain/amika_brain/ollama.py`: reading ahead of the whole moment block on by default (preread_whole), in 8771166 (D-193).

## Done (recent)
- [x] T-115 Read Intel run 47312254431 (on 8771166) and saved F-mac-38: pass 2 (--threads 3 --voice-threads 1) met all bars (before 4.68 s, none 10.72 s, during 9.77 s); first clause and flash attention did not help; --lead 6 helped the during case a little.
- [x] T-114 Local notes commit pushed to claude/v15-first-word as c9bbe8b (nothing left to push, per L982) (also R-010)
- [x] T-095 Read Intel run 47305470034: new before 8.2 s vs old 10.09 s; none 15.5 s vs 16.36 s; during 14.62 s vs 15.81 s (F-mac-36, F-mac-37).
- [x] T-096 Character held-out run 47305466156: now-tail 0.645/0.649 vs shipped 0.667/0.658, within 0.04 per seed (F-character-45).
- [x] Pushed 8771166 to claude/v15-first-word: now-tail block, whole-block reading ahead, test updates, Intel timeouts. check_all exit 0 (1430 tests in 231 suites passed). Intel run 47312254431 dispatched on it.
- [x] Sent the lead a progress message with the numbers and the four lever passes (delivered).
- [x] Raised the first-word Intel limits (job 120 to 180 min, step 105 to 165 min) because run 47284277246 ran out at 105 min.
- [x] T-099 Pushed c861fb8 to claude/v15-first-word (tail both, llama_log --first-sound join, clause handover, now-tail variant). check_all exit 0: 1430 tests in 231 suites passed.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- User: vision route V1 or V2 (D-06) for the Look feature? (T-003)
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.

## Key context
- Lead's terms for now-tail (L531): ship only if held-out character scores stay within 0.04 of shipped on each seed and first_sound --tail new beats old on the Intel runner. Both held; shipped at 8771166.
- Intel run 47305470034 (c861fb8, healthy runner): old/new medians: before 10.09/8.2 s, none 16.36/15.5 s, during 15.81/14.62 s. Bars: before <= 5.0 s missed; none <= 11.0 s missed. Her Talk reads: old before 55 tokens, new before 23 tokens (1.72 s); none about 244 tokens at about 44 ms per token.
- Intel run 47312254431 (8771166) passes: 1 --first clause 12.02/7.6/10.13; 2 threads 3 + voice threads 1 10.72/4.68/9.77; 3 flash attention 16.2/9.02/14.92 (dropped); 4 --lead 6 11.86/5.38/10.46. Columns are none/before/during. Persona read 50.5 ms/token in pass 2 (alone).
- Background waiter tasks: bpqtc2kge (done, run 47312254431); be3pxxm2y waits for run 47320800498.
- Stopping an Ollama Talk's reading ahead does not stop llama-server's prompt batch (F-mac-brain-03); reading ahead uses 16-token pieces (PREREAD_PIECE_TOKENS).
- Cancelling a character run in progress leaves no result (F-ci-50); a push does not cancel a running intel-mac.yml run (F-ci-27), but R-010 says no push during a macOS run.
- Other branches: claude/v15-design at af0b2bb0; lead branch claude/epic-brown-wgr4lg at 53eb4f0d; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-brain at 3d74b75.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "After run 47284277246 ends: in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and take its own exit code, then push c…" became "[next step] After run 47284277246 ended (failure, 09:04 UTC): in the worktree /tmp/claude-0/s/389057359786/scratchpad/fw, commit the clause split and the now-tail variant (they are uncommitted there), run the full check to a log file and t…" (self-check, L594, L600: "git push -q origin claude/v15-first-word 2>&1 | tail -1")
- 2026-12-04: "[blocked] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): blocked on the lead's OK (T-094). Then update PERF.md first-word section and report to the lead." became "[next step] Character held-out for shipped and now-tail, seeds 1 and 2, and then the judged runs (8 Talks per case, 2 runs): wait for Intel run 47284277246 to end (R-010); the lead said yes to now-tail on its stated terms. Then update PERF…" (self-check, L531: "The lead said yes to the `now-tail` variant, on terms.")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
