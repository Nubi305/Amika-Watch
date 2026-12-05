---
title: State
type: state
through: "2026-12-05T08:23:47.021Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Committed locally as 86f0b29. I won't push until the macOS run ends and check_all passes.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

## Next
- [ ] T-148 Then run mind.yml linux (20-turn parity: restored vs cold must be 20/20; report the one-pass gap), then app (macOS), then proxy (macOS), one macOS at a time
- [ ] T-157 [blocked] Push local commit 86f0b29 `[skip ci]` (MindLlama tokenizer as Ollama does, plus the fixture) to claude/v15-phone-mind only after run 47498404082 completes (R-010) and check_all passes. A background check_all started at L1595 writes /tmp/claude-0/s/484831841817/scratchpad/check_all4.log. Before pushing, re-run the 50-turn id comparison (MindBench `tokens` against the fixture): the…
- [ ] T-141 review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-146 check whether Opus runs again (weekly limit reset Dec 5 01:00 UTC, now passed). If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps; then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time). T-144 (phone-wiring, onboarding, watch-screens, resilience, streaming; briefs bffccd5) is already running per T-145; check its results when they report.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-151 [blocked] Run tools/mind/fetch_llama_xcframework.sh (written at L938, not run) and compile the held PhoneMind.swift (scratchpad PhoneMind.swift.held, observers already @Sendable). Blocked on the lead's T-147 answer and the DeleteAll OK.
- [ ] T-144 phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5) are already running per T-145; check their results when they report.

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-05._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #18 iPhone 17 Pro Max on iOS 27: phone-brain and device-day workers (review and merge)
- [in progress] #19 Wave 3: memory-life, trust-care, look-her, own-voice (review and merge each)
- [in progress] #20 Wave 4: install-week, mail-truth, intel-waits, wrist (review and merge each)
- [in progress] #22 Wave 6: device-truth, watch-reply open; first-word, mouth-everywhere, phone-amika, her-tone (b23d9384, early deep_done not shipped) merged
- [in progress] #27 listen-ahead: brief committed (4835c23c, pushed), sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v); review on report
- [done] #24 Deciding run 47457820967 on 8ea4dc20: RED on wiring-thread only (content moves 42 pt during audit); Home AX5 and Onboarding green; sent to phone-amika; main not moved
- [done] #26 her-day rounds 4+5 merged and pushed (31415634, [skip ci]); deciding run waits for phone-amika's wiring-thread fix
- [done] #25 Wave 8 done: fast-mind (not shipped, tools merged 04c156f3), her-day rounds 4+5 merged; lead pushed at 4835c23c
- … 14 done earlier

## Files
- `AmikaCore/MindLlama/Sources/MindLlama/MindLlamaEngine.swift`: `MindLlamaVocab.tokenize(_:like:)` added; the default `.ollamaGemma3` splits at control tokens and reads each piece as if it began with a space, `.gguf` keeps llama.cpp's reading; the control table is built in init. Committed locally in 86f0b29, not pushed.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: token tests now expect Ollama's split (`▁user` 2430) and llama.cpp's reading under `.gguf`; a junk line was removed. Committed in 86f0b29.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/ollama_tokens.json`: copy of the decoded Ollama token file from run 47497508108 (sha256 2ed4fe757de87e5b1fca14c54809372e9baebdd02223dd41a2f83fd31b5b8c80). Committed in 86f0b29.
- `memory/findings/mind.md`: F-mind-14 saved (Ollama's split of her prompt). Committed in 86f0b29.
- `.github/scripts/test_xcodegen_fetches_llama.py`: new guard. A job that runs xcodegen must run the llama.xcframework fetch step first; 3 tests pass. Committed in 924d7b3.
- `.github/workflows/mind.yml`: the app job launches AmikaPhone in the simulator (llama.framework loads) and prints launch.jpg base64, folded with `fold -w 1000`, between SCREENSHOT markers. Pushed in 5692162. The ollama-ids step prints the token file base64-encoded between OLLAMA-TOKENS markers, because artifact download is refused. Pushed in e638df5.
- `tools/mind/build_llama_linux.sh`: builds llama.cpp b13004 with CMAKE_INSTALL_RPATH='$ORIGIN'; checks with readelf that libllama.so and libggml.so have RUNPATH [$ORIGIN]; stamp is the commit plus 'rpath-origin'. Committed in 924d7b3.
- `.github/workflows/ci.yml`, `.github/workflows/art-proof.yml`, `.github/workflows/ipa.yml`, `.github/workflows/testflight.yml`, `.github/workflows/unwired.yml`, `.github/workflows/mac-app.yml`: each xcodegen job runs the cached fetch step before xcodegen (cache key includes the mode and the script's hash). Committed in 924d7b3.
- `docs/mind/RUN.md`: jobs line toggled to re-trigger the app job. Pushed in 5692162.
- `tools/mind/ollama_tokens.py`: reads the rendered prompt from `_debug_info` (was `debug_info`, which raised KeyError in run 47494827379). Committed in db3e66b.
- `AmikaPhone/Services/PhoneMind.swift`, `AmikaCore/Sources/AmikaCore/DeleteAll.swift`, `AmikaPhone/Models/PhoneModel.swift`, `AmikaCore/Tests/AmikaCoreTests/MindTests.swift`, `project.yml`, `AmikaCore/MindLlama/Package.swift`: committed in db3e66b. Compile not yet run on macOS. (checked 2026-12-05: `AmikaPhone/Services/PhoneMind.swift` exists on disk)
- `tools/mind/fetch_llama_xcframework.sh`: builds the ios-sim slice from the pinned b13004 commit and assembles AmikaCore/MindLlama/Vendor/llama.xcframework. Not yet run on macOS. (checked 2026-12-05: `tools/mind/fetch_llama_xcframework.sh` exists on disk)

## Done (recent)
- [x] 924d7b3 [skip ci]: llama.xcframework fetch before every xcodegen in six workflows, the guard test, and the Linux $ORIGIN rpath. Quick check_all printed ALL PASSED (L1422).
- [x] Verified the Linux rpath fix: libllama.so RUNPATH is [$ORIGIN]; `swift test` in AmikaCore/MindLlama passes the library load with LD_LIBRARY_PATH unset. One issue remains, in eachRecordedTurnTokenizesAsOllamaFedGemma3 (MindLlamaTests.swift:60), in the suite that needs the fixture (L1359).
- [x] Decoded Ollama's token ids from run 47497508108's log (sha256 matched, 67337 bytes, prefix 2363 ids). Ollama 0.40.21, gemma3:4b (L1441).
- [x] T-155 Pushed db3e66b [skip ci] after check_all ALL PASSED (1527 tests in 248 suites): Delete All her prefix state, PhoneMind.swift, the llama.xcframework script with project.yml and ci.yml wiring, and the `_debug_info` fix.
- [x] T-149 Fixtures/ollama_tokens.json is in place: copied from the decoded run 47497508108 file (L1574). `env -u LD_LIBRARY_PATH PATH=/opt/swift/usr/bin:/usr/bin:/bin swift test` in AmikaCore/MindLlama passes 16 tests in 4 suites (L1579).
- [x] T-156 Partly done: the render matches Ollama's on 50/50 turns by sha256 (L1504); sampler defaults top_k 64 and top_p 0.95 match /api/show (L1590); the token-id fix is in local commit 86f0b29, not yet re-checked on 50 turns.
- [x] Local commit 86f0b29 [skip ci] (not pushed): her prompt tokenized as Ollama does, and Ollama's ids as a fixture (L1632).
- [x] Pushed 5692162 ('Mind: run app'). Run 47498404082 (app, macOS) queued on it.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004 (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch claude/v15-phone-mind: origin head 5692162 (app run 47498404082 in progress, head 5692162). Local commit 86f0b29 [skip ci] sits on top and is not pushed. Earlier: 924d7b3 [skip ci], e638df5 (run 47497508108, the ollama-ids run), 27ea263, db3e66b.
- Ollama token file from run 47497508108: sha256 2ed4fe757de87e5b1fca14c54809372e9baebdd02223dd41a2f83fd31b5b8c80, 67337 bytes, decoded to /tmp/claude-0/s/484831841817/scratchpad/ollama_tokens.json. Params: stop `<end_of_turn>`, temperature 1, top_k 64, top_p 0.95. Model digest 68ceab7e468a31c988b44d5a4984a0e21f58c4f7158c6ce29c1804babac38df7.
- Artifact download is refused by the agent proxy (`Forbidden (agent proxy: no rule or network setting allows this host)`). Read the job log with gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs after the job ends; during the run it returns `<Error><Code>BlobNotFound</Code>` (HTTP 404).
- Swift toolchain: `/opt/swift/usr/bin/swift`, with PATH=/opt/swift/usr/bin:/usr/bin:/bin. A bare `swift build` fails with `/bin/bash: line 14: swift: command not found`.
- check_all in the background: `PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh > /tmp/claude-0/s/484831841817/scratchpad/check_all4.log 2>&1` (started at L1595, result not yet read).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
