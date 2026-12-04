---
title: State
type: state
through: "2026-12-04T12:10:19.285Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The tool change and its test pass; check_all is running. Once it's green I'll push and dispatch one Intel run that compares reading ahead from reply-written against today's start, round by round.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-130 Lead: say when deciding run 47329011475 ends and merge claude/v15-first-word (merged locally at f2c4d93b); the push and the next Intel run wait on it.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.

## Next
- [ ] T-131 [in progress] Background check_all (task b8cnj91ir, started at L1216) runs on claude/v15-first-word with the new `--ways next` tool; its output is /tmp/claude-0/s/389057359786/scratchpad/check6.log and ends with rc=. Do not start a second copy. Gate on its own rc, not a pipe (F-tools-16). Commit amika-brain/tools/first_sound.py, amika-brain/tools/llama_log.py and amika-brain/tests/test_first_sound.py only on rc=0.
- [ ] T-132 [blocked] Push claude/v15-first-word, then dispatch one Intel first-word run that compares reading ahead from when her reply is written (`next`) with today's start, old and new in turn, one run at a time. Blocked until run 47329011475 ends (R-010) and the lead says go.
- [ ] T-133 Judge the change by her voice too: measure the time her first sentence takes to speak while the model writes on, and any gap between sentences. The lead's rule: if her voice gets choppy, that is a fail, whatever the first-word numbers say.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-128 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-121 Say in docs/PERF.md that the user's 6-core Intel Mac would get 5 model threads plus 1 voice thread, not measured.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-127 [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-125 Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-129 Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-124 Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 [as of 2026-12-03] watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass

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
- amika-brain/tools/first_sound.py: added `--ways next` (reading ahead from when her last reply is written) and --start (unverified); `next` joins none, before and during in the rounds. Uncommitted; check_all running (L1196 to L1202).
- amika-brain/tools/llama_log.py: `_label` shows the way and the start of a `next` Talk in its tables. Uncommitted (L1208).
- amika-brain/tests/test_first_sound.py: new test for `next` with both starts, and an unknown start is refused; 6 passed in 30.16s (L1212). Uncommitted.
- memory/STATE.md: notes commit 208010d pushed on claude/v15-first-word; closed T-113, T-116, T-117, T-119, T-120; config.py and onnx_voice.py recorded as unchanged (L1162 to L1166).
- docs/PERF.md: first-word section with the Intel run numbers and the not-shipped thread split; committed in 333f371.
- memory/findings/mac.md: F-mac-38 (run 47312254431) and F-mac-39 (run 47320800498) saved.
- .github/workflows/intel-mac.yml: merged lead 850715c; main job skips when first_word, her_tone or barge_in is asked; first-word job and step limits 180 and 165 min (8771166).
- .github/scripts/test_intel_mac_workflow.py: merge conflict resolved in 850715c; pins all five jobs.
- amika-brain/amika_brain/persona/now.md: clock last in the moment block (D-191), shipped in 8771166.
- amika-brain/amika_brain/ollama.py: reading ahead of the whole moment block on by default (preread_whole), in 8771166 (D-193).
- amika-watch-bridge/bridge/ollama_options.py, amika-brain/amika_brain/config.py, hardware.py, onnx_voice.py: thread split never made; unchanged.

## Done (recent)
- [x] T-113 First-word work finished: lead 850715c merged into claude/v15-first-word, check_all exit 0, pushed 333f371; final report sent to the lead; notes pushed c225bed.
- [x] T-118 Thread split not shipped: confirmation run 47320800498 gave before 6.91, none 16.19, during 17.12 (F-mac-39). T-116, T-117, T-119, T-120 closed on that.
- [x] Notes commit 208010d pushed on claude/v15-first-word with the stale tasks removed.
- [x] Now-tail and first-sentence handover shipped at 333f371 (D-219). Bars still missed: before 8.2 s (bar 5.0), none 15.5 s (bar 11.0).
- [x] Lead accepted the first-word work and assigned the next lever: reading ahead from when her reply is written (L1172).
- [x] `--ways next` added to amika-brain/tools/first_sound.py with a passing test (6 of 6 in tests/test_first_sound.py), not yet committed (L1212).
- [x] T-119 Model-thread half (physical cores minus one, in amika_brain/hardware.py and amika_brain/config.py, minimum 1 on Intel): blocked on T-117 (the Bridge file must match, or her model reloads between calls) and on T-116 (edits permitted). (closed: the thread split did not hold in run 47320800498 and was not shipped; final report sent at 333f371)
- [x] T-120 Voice-thread half: default 1 Kokoro ONNX thread on Intel in amika_brain/onnx_voice.py when AMIKA_BRAIN_VOICE_THREADS is unset (env var still wins), with a test; keep her-tone's tests passing. Only if run 47320800498 shows it helps; blocked on T-116. (closed: the thread split did not hold in run 47320800498 and was not shipped; final report sent at 333f371)

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057).
- User: vision route V1 or V2 (D-06) for the Look feature? (T-003)
- Lead: should the reading ahead start 6 s before he speaks? Measured once in run 47305470034 (none 11.86 s, before 5.38 s); needs its own measurement since it competes with her voice for CPU.

## Key context
- Branch claude/v15-first-word: notes head 208010d (pushed); code at 333f371 with lead 850715c. The lead's branch is merged locally at f2c4d93b and goes up only after deciding run 47329011475 ends (R-010).
- First-word bars (Intel runner, medians of ears + first sound): before at most 5.0 s, none at most 11.0 s, during not above none. Run 47305470034 (c861fb8, old and new tails in turn): new before 8.2, none 15.5, during 14.62.
- Measure with amika-brain/tools/first_sound.py; llama_log.py --first-sound joins each Talk to its own llama-server read. On the Intel runner Ollama's prompt_eval_count counts the whole prompt (F-mac-40).
- Reading ahead: OllamaMind.preread in amika-brain/amika_brain/ollama.py (pieces of 16 tokens); brain.py starts it once her voice and ears have been quiet for preread_idle_s.
- Intel first-word runs: `.github/workflows/intel-mac.yml`, first_word input runs only the first-word job. Judge runs by the medians in the table above, one run at a time.
- R-010: no push during a macOS run, since a push cancels the running job (F-ci-27). R-011: while the runner jam lasts, `[skip ci]` on intermediate pushes.
- Check: `.github/scripts/check_all.sh` gives ALL PASSED and rc=0 when clean. It runs past the Bash 600 s limit, so run it in the background (F-tools-31) and gate on its own exit code (F-tools-16).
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
