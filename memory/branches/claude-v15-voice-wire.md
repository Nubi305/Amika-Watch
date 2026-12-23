---
title: Notes from branch claude/v15-voice-wire
type: branch-notes
branch: claude/v15-voice-wire
---
# Notes from branch `claude/v15-voice-wire`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-42200 Head dips on a few stressed words, not on every stress (voice-motion)
Decision: her head dips on a few stressed words (24 a minute, 25% of stresses, 28% of phrases with no dip). The talking clips (shrug, chin, wave and chest, hair, hips, clasped) play only on cue or when she is quiet, and resting clips wait up to 12 s for her line to end.
Why: a dip on every stress gave 68 a minute, 69% of stresses and runs of 12, which read as a bobblehead (L1767); the earlier build gave 20 a minute with 1% of stresses.
Rejected: a dip on every stress (68 a minute, 3% of phrases with no dip).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1759 agent","1063e2fc:L1767 agent"],"by":["claude-code"]} -->

## D-42201 Voice-motion app wiring goes on its own branch, not compiled until the lead says so
Decision: the wiring is prepared on `claude/v15-voice-wire`, made from `origin/claude/v15-one-look` with `claude/v15-voice-motion` merged in (merge 38e4af22a; the memory file conflict was resolved by keeping both sides). No Compile is requested until the lead says one-look is on the lead.
Why: the lead's cross-session message asked for the app wiring on its own branch, with 'no Compile until I say one-look is on the lead'.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1773 agent","1063e2fc:L1779 agent","1063e2fc:L1827 agent"],"by":["claude-code"]} -->

## F-voice-42200 Blink and dip rates need 40 seeds; 4 seeds misled
The 30.0 blinks a minute reported from four seeds became 25.2 to 25.9 a minute over 40 seeds on three lines. A real fault was also found: moving a blink to a pause made the next blink come sooner; fixed. Before the fix the 40-seed rate was about 27. These are Linux motion-model numbers, not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1767 agent"],"by":["claude-code"]} -->

## D-42202 The iPhone's voice players call AliveVoice.shared (Shared/AliveVoice.swift) at each point (waits,…
Decision: the iPhone's voice players call AliveVoice.shared (Shared/AliveVoice.swift) at each point (waits, starts, is over, Stop), and every face reads it once a frame through AliveDirectorBox; the rules are AmikaCore's VoiceLines and LineFollower. Not covered: the opening greeting, a line of the floating window's own voice, a finished job's line and the presence clip; she moves with their loudness as before.
Why: not stated (the worker's brief docs/briefs/voice-motion.md wiring; the exclusions are written in docs/ALIVE.md).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L1986 agent","1063e2fc:L2048 agent","1063e2fc:L2062 agent"],"by":["claude-code"]} -->

## F-general-42200 Merging claude/v15-voice-wire with origin/claude/v15-crash-hunt in a scratch worktree
Tried: merging claude/v15-voice-wire with origin/claude/v15-crash-hunt in a scratch worktree. `AliveVoice.shared.stopped(owner: self)` in AmikaPhone/Services/StreamingRelay.swift stop() sat next to crash-hunt's `watch.ended()`, `_ = reads.begin()` and `numbers.reset()`, so the merge conflicted. Worked: the call was moved after `waiting.removeAll()`; the wiring tests then passed on both the crash-hunt and bar-fix trials (96 tests in 15 suites, then 114 tests in 15 suites). Side effect: VoiceBoundTests requires releaseWaiters() within 500 chars of `func stop() {`, which the new line did not break after the comment was removed.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2025 agent","1063e2fc:L2026 agent","1063e2fc:L2027 tool","1063e2fc:L2035 agent","1063e2fc:L2036 tool","1063e2fc:L2012 tool"],"by":["claude-code"]} -->

## D-42203 Clip seam check: the clip's first and last frames must match the living figure within 1% of figure height
Decision: before the voice-wire branch, check the seam between the living figure and each motion clip. Outline mismatch between the last living frame and the clip's first frame (and the clip's last frame against the next living one) must be within 1% of the figure's height at the shoulders, hips and feet. Switch between living and clip without a fade, or with one no longer than 2 frames, on the way in and out. Test it with the v8 clips' timings, since the person's own figure has the same seam today. Push with [skip ci]; re-render A to D only if motion-audit asks for it.
Why: the lead's cross-session message asked for this seam check before the wiring branch (the message is partly cut in the transcript).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2088 agent"],"by":["claude-code"]} -->

## D-42204 Clip seam: she eases upright and back; fades played as 2 frames
Decision: a clip is drawn upright with her arms hanging at both ends. She eases to that stance over 0.25 s before a clip and back over 0.25 s after it, so one body shows where they meet. A clip's fade is played as 2 frames whatever the pack asks for; fade values of 2 to 4 are still accepted.
Why: the worst shoulder or hip mismatch was 1.77% of her height before the fix (bar 1%) and 0.02% after. The test comment says a fade over two frames shows two bodies.
Rejected: the 3-frame default crossfade over the idle body, as docs/ALIVE.md described it before this change.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2262 tool","1063e2fc:L2267 agent","1063e2fc:L2277 agent","1063e2fc:L2496 agent"],"by":["claude-code"]} -->

## D-42205 Stop takes a clip back at four times its speed
Decision: Stop takes a clip she is in back at four times its speed, to its start before its stroke and to its end after it (a video always to its end), so it is over within half a second and nothing fades. A care turn still cuts a clip at once.
Why: a fade on Stop would also show two bodies.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2357 agent","1063e2fc:L2496 agent"],"by":["claude-code"]} -->

## D-42206 batch67 merge rule for MotionTypes.swift and the batch52 notes
Decision: in the trial merge of origin/claude/v15-batch67 (c0f9843cd) into the voice branches, MotionTypes.swift takes batch67's side only for the conflicting `mirror` lines and keeps the rest as the branch has it. memory/branches/claude-v15-batch52.md keeps both sides. The trial was not pushed, so batch67 is not in either voice branch.
Why: taking batch67's whole file failed the build: `MotionDirector.swift:306:46: error: extra arguments at positions #9, #10 in call`.
Rejected: `git checkout --theirs` on the whole MotionTypes.swift file.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2411 tool","1063e2fc:L2432 tool","1063e2fc:L2440 agent","1063e2fc:L2496 agent"],"by":["claude-code"]} -->

## F-art-42200 Clip seam measured on Linux: 1.77% before, 0.02% after
On Linux, with a made-up figure and the v8 clip lengths (not the phone), the worst shoulder or hip mismatch between a clip's first or last frame and her idle body was 1.77% of her height before the seam fix and 0.02% after (bar 1%). The drawn-outline check went from 1.40% to 0.14%. Measured by a scratch script comparing the rig's joints, with the old and new builds dumped to seamOld.json and seamNew.json.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2262 tool"],"by":["claude-code"]} -->

## F-art-42201 Hand steps between clip frames on made-up clips
On the made-up clips the biggest hand step between frames is 4.8% of her height (talk_both_hands at frame 34; talk_left_lifts 3.2%; shrug 3.3%). A one-step jump from hanging to raised was not reproduced; arms rise over several frames. Not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2269 tool","1063e2fc:L2496 agent"],"by":["claude-code"]} -->

## F-merge-42200 git checkout --theirs replaces the whole conflicted file and breaks the build
Tried: `git checkout --theirs AmikaCore/Sources/AmikaCore/Motion/MotionTypes.swift` to take batch67's side of a merge conflict. It replaced the whole file, not the conflict hunk, and the build failed: `MotionDirector.swift:306:46: error: extra arguments at positions #9, #10 in call` and `error: fatalError`. What worked: git checkout -m <file> (unverified) to recreate the conflict markers, then a regex that keeps only the second side of each `<<<<<<<` to `>>>>>>>` hunk. The result built, lint_reflection_names reported 0 problems, and 297 focused tests passed.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2432 tool","1063e2fc:L2433 tool","1063e2fc:L2440 agent","1063e2fc:L2445 tool","1063e2fc:L2451 tool"],"by":["claude-code"]} -->

## F-process-42200 git add -A in the shared worktree commits unrelated modified files
`git add -A && git commit` in /home/user/Amika-Watch committed every modified file in the tree, including AmikaPhone/Float/FloatRenderer.swift, AmikaPhone/Services/PhoneAlwaysListening.swift, AmikaPhone/Views/HomeWanderViews.swift and Shared/AliveAvatar.swift, which were in the status list before the commit. Whether they belong to the voice work was not checked. Stage the paths you changed with git add <paths> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2315 agent","1063e2fc:L2319 tool"],"by":["claude-code"]} -->

## F-tests-42200 Scratch-copy gate exits 2 without the Bridge venv
A check_all.sh run in a scratch copy of the repo exited with GATE EXIT 2 and printed `The Bridge venv lacks packages. Run: cd amika-watch-bridge && .venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt`. Fix used: `ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv amika-watch-bridge/.venv` in the scratch copy, then the gate ran to ALL PASSED. Remove the link before committing (`rm amika-watch-bridge/.venv`).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2319 tool","1063e2fc:L2324 tool","1063e2fc:L2329 agent","1063e2fc:L2380 agent"],"by":["claude-code"]} -->

## F-tools-42200 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A chained sleep is blocked only when it is long. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Short chains ran in the foreground: sleep 20; for i in $(seq 112); do ...; done; grep ... (unverified) returned normally (L2442), and a loop of `sleep 5` for about 580 s with timeout 600000 returned normally (L2306). For longer waits use a foreground until-loop kept under 600 s, or a background until-loop (`until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done`, run_in_background: true), or read the output file with Read.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2306 tool","1063e2fc:L2442 agent"],"by":["claude-code"]} -->

## D-42207 Voice-motion worker parked until the lead writes its next order
Decision: the voice-wire worker (session 1063e2fc, claude/v15-voice-wire) stays parked; the lead's two notes are written into docs/briefs/voice-motion.md as next steps, with no code begun.
Why: Not stated in the transcript; the two notes were queued before the park order.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2502 tool","1063e2fc:L2506 agent","1063e2fc:L2507 agent","1063e2fc:L2516 agent"],"by":["claude-code"]} -->

## F-art-42202 Motion audit of voice-motion versions (blind, 47a07a7e2): D 7, B 6, A 5, C 3 of 10
Blind motion audit on 47a07a7e2 scored D 7, B 6, A 5, C 3 of 10. 'A few dips' ships. B lost to D only by how a clip takes over.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2507 agent"],"by":["claude-code"]} -->

## F-art-42203 Talking clips hold her still: BodyPose.stand(1) zeroes movement for the whole clip
BodyPose.stand(1) holds breath, hips, weight, hair and skirt at 0 for the whole clip, so she stays frozen during a clip (lead's critique, 2026-12-22). Wanted: at the drawn stance she moves again between the clip's two ends, with at least 80% of her usual movement; a clip's warp of the frame may be dropped if it costs too much per frame (breath alone then). Movement to be measured 30 s with clips on and off.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2507 agent"],"by":["claude-code"]} -->

## F-merge-42201 Merging origin/claude/v15-batch67 into claude/v15-voice-wire conflicts in MotionTypes.swift and claude-v15-batch52.md
git merge of origin/claude/v15-batch67 (head ea0b53730) into claude/v15-voice-wire conflicted in AmikaCore/Sources/AmikaCore/Motion/MotionTypes.swift and memory/branches/claude-v15-batch52.md. MotionTypes.swift was resolved with a Python regex keeping the incoming side (the lead said ci-green's MotionTypes.swift wins). The batch52 notes conflict is unresolved, and the merge is uncommitted at the end of the session.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2541 agent","1063e2fc:L2543 tool"],"by":["claude-code"]} -->

## D-42208 Her clips no longer freeze her body
Decision: with clips on, she keeps 82–111% of her usual movement over 30 s (Linux, made-up line; phone not measured).
Why: talking clips held her still because BodyPose.stand(1) zeroes movement for the whole clip (F-art-42203).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2645 agent","1063e2fc:L2823 agent"],"by":["claude-code"]} -->

## D-42209 Her weight shifts to the other leg every 20–60 s
Decision: her weight moves to the other leg every 20–60 s, each time a different share (0.55–1), never back to both feet.
Why: MOTION_SPEC, step 7; it was every 2–4 s before (docs/ALIVE.md).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2846 tool"],"by":["claude-code"]} -->

## F-build-42200 A second swift test run waits on the first run's .build lock
Two `swift test` runs in AmikaCore/ at once: the second prints "Another instance of SwiftPM (PID: 5193) is already running using '/home/user/Amika-Watch/AmikaCore/.build', waiting until that process has finished execution..." and waits, so a focused run looks hung. Check with ps -eo pid,etimes,args | grep swift-test (unverified), stop the old run (pkill -f swift-test (unverified), `pkill -f AmikaCorePackageTests.xctest`), then start the new one.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2754 tool","1063e2fc:L2755 tool","1063e2fc:L2761 tool","1063e2fc:L2765 agent"],"by":["claude-code"]} -->

## F-alive-body-42200 A loop that puts a time off by a gap must compare with last + gap, not next - last < gap
BodyLife.pose hung for ever in tests: (last + 8) - last < 8 can stay true through rounding at small times. At the app's clock (seconds since 2001, about 8e8) 200,000 random tries never hit it, so builds before 2026-12-22 have it only on small clocks. Fixed by BodyLife.tooSoon; test aShiftPutOffOnceIsAllowedThen.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-alive-body-42201 A clip is one flat picture: moving its hem with the skirt broke her legs
Number tests all passed; one rendered strip showed it (shrug, 25 px at the hem, 2 px at the knee). Skirt gain 2.6 to 1.5 and limit 10 to 6 degrees, the hem's swing spread down to her ankles, none for a rig without a skirt; test herLegsNeverKinkInAMovedClip.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-42210 Clip skirt swing: gain 1.5 and limit 6 degrees; the hem's swing spreads down to the ankles
Decision: in a clip, her skirt swings 1.5 degrees per unit of her hips' path (was 2.6) and at most 6 degrees (was 10). The hem's swing is spread down to her ankles; a rig with no skirt gets none. Test herLegsNeverKinkInAMovedClip.
Why: a drawn strip of the shrug clip at 12.4 s showed her legs kinking sharply, because the hem band dragged the legs sideways with the skirt. The seam test measured a hem bend of 25.8 against a bar of 15 before the change, and 16.6 with knee 1.1 after it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3049 agent","1063e2fc:L3103 agent","1063e2fc:L3114 agent","1063e2fc:L3154 agent"],"by":["claude-code"]} -->

## F-build-42201 Drawn-figure render tool takes about 370 to 380 s to build on this Linux box
`swift build -c release --scratch-path .rel --product dump` in the scratchpad w/drawn folder built in 378 s and then 370 s on this Linux box; rebuild only when the Swift sources change, then run the dump binary to write the clip timeline and frames.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3030 tool","1063e2fc:L3122 tool"],"by":["claude-code"]} -->

## F-tests-42201 A Swift test that never returns: find it with lldb backtrace; the filtered run hung about 25 minutes
Tried: a filtered swift test --filter "Living|ClipSeam|..." (unverified) in AmikaCore/ ran for 25+ minutes at 200% CPU with no further test output. Found by lldb -p <pid> --batch -o "thread backtrace all" (unverified) on AmikaCorePackageTests.xctest: two tests stopped at the same instant inside BodyLife.pose (AliveBody.swift) and AliveRandom.unit. Cause: the weight planner loop `while t >= nextWeightAt` could not advance (rounding with next - last < gap). Worked: compare as the time it is set to (`tooSoon`); the filtered 235 tests then pass in about 13 s. The rule is already F-alive-body-42200.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L2966 agent","1063e2fc:L2973 tool","1063e2fc:L2977 agent","1063e2fc:L3001 agent","1063e2fc:L3014 tool"],"by":["claude-code"]} -->

## D-42211 Unknown art clip names are skipped and logged, not refused
Decision: an art pack's clip name this build does not know is left out and logged (AmikaLog.art notice), and the rest of the pack is kept. A video no clip plays is still refused.
Why: One clip name this build did not know refused the whole pack, and so did its video, so the next art pack would fail on `listen_nod`.
Rejected: refusing the whole pack on an unknown clip name.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3209 agent","1063e2fc:L3240 agent","1063e2fc:L3252 agent","1063e2fc:L3279 tool"],"by":["claude-code"]} -->

## F-art-42204 An art pack zip that lists a clip's file twice is refused as unsafeEntry
`pack()` in AmikaCore/Tests/AmikaCoreTests/ArtPackImportTests.swift already adds every file a clip names. Adding the same file again as an extra entry makes the import refuse the zip with `unsafeEntry` (test `clipsWithAnUnknownNameAreLeftOutAndThePackIsKept` failed with `Caught error: unsafeEntry`). Fix: leave the extra entries out and let `pack()` add the files.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3257 agent","1063e2fc:L3262 tool","1063e2fc:L3266 agent","1063e2fc:L3267 agent","1063e2fc:L3268 tool"],"by":["claude-code"]} -->

## D-42212 Torso spring 6.5 and skirt gain 1.5 / limit 6 degrees on voice-wire
Decision: torso spring set to 6.5 instead of 2.2; skirt swing gain 2.6 to 1.5 and limit 10 to 6 degrees; clip start and end no longer straighten her first. Why: at 2.2 her shoulders trailed her hips by 0.6 s, and the bigger shifts pinned the skirt at its stop.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3371 agent"],"by":["claude-code"]} -->

## D-42213 Head turn moves to live-bend; Feeling.swift goes to face-life; voice-wire stays parked until the lead says start
Decision: the head turn goes to the new worker claude/v15-live-bend (a field over the finished picture, Swift and Metal), and the movement-during-a-clip step is kept in the voice-wire branch as already built. face-life (claude/v15-face-life) owns Feeling.swift. The voice-wire worker was parked until the lead wrote "start" (L3399), and it has now started. Why: not stated.
Corrected 2026-12-23 by the self-check (L3399); it said: "Decision: the head turn goes to the new worker claude/v15-live-bend (a field over the finished picture, Swift and Metal), and the movement-during-a-clip step is kept in the voice-wire branch as already built. face-life (claude/v15-face-lif…"

<!-- librarian {"since":"2026-12-22","updated":"2026-12-23","evidence":["1063e2fc:L3340 tool","1063e2fc:L3343 agent","1063e2fc:L3399 agent"],"by":["claude-code"]} -->

## F-alive-body-42202 voice-wire motion numbers on the Linux rig (not phone)
claude/v15-voice-wire at de8b33025 on the seven-clip pack, Linux test rig only: longest stretch without a 6-point body move in a plain 16 to 18 s reply 1.7 to 3.4 s (bar 6 s); movement during a clip vs no clip: neck 1.11, shoulders 0.96 and 0.94, waist 0.96, hips 0.82, hem 0.84 (bar 0.8); jump at a clip start or end at most 1.6 units (0.4% of height), feet under 1 unit; shoulders follow hips in about 0.2 s, head follows shoulders in about 0.14 s. Phone, Mac and her own art not measured. Hair inside a clip moves only with head and shoulders.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3371 agent"],"by":["claude-code"]} -->

## F-alive-body-42203 weight-shift planner could loop forever on rounding
The weight-shift planner could loop forever because of rounding; the line predates the voice-wire change. It hung the tests, but 200,000 random tries at the app's clock size never hit it. Fixed and tested on claude/v15-voice-wire.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3371 agent"],"by":["claude-code"]} -->

## F-ci-42200 scripts pytest fails when a Shared file used by the Mac app is not listed in the AmikaMac target
The gate step `scripts pytest` (test_mac_app_workflow.py::test_the_mac_target_lists_every_shared_file_its_shared_files_use) fails with `AssertionError: AmikaMac uses Shared types from files project.yml does not list for it: {'AmikaLog': ['Shared/AmikaLog.swift']}` when AmikaMac code uses a Shared file that project.yml does not list for that target. Fix: add `- Shared/AmikaLog.swift` to the AmikaMac target in project.yml (commit 561303bbf); the scripts tests then passed (1121 passed, 1 skipped). Related: F-build-2801.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L3297 tool","1063e2fc:L3308 tool","1063e2fc:L3311 agent","1063e2fc:L3329 agent"],"by":["claude-code"]} -->

## D-42214 Voice-wire builds her head turn on live-bend's field
Decision: merge origin/claude/v15-live-bend b8c1f8545 (live-bend step 1, the BodyBend field) into claude/v15-voice-wire and build her head turn on it.
Why: The agent's stated reason: 'The live-bend field is solid, so I'll build the head turn on it.'

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L3548 agent","1063e2fc:L3629 agent","1063e2fc:L3743 agent"],"by":["claude-code"]} -->

## F-build-42202 A Swift regex literal in SpeaksFirstDeliveryTests does not parse
AmikaCore/Tests/AmikaCoreTests/SpeaksFirstDeliveryTests.swift:375 has a regex literal inside matches(of:) that swiftc -frontend -parse rejects with 'error: expected ',' separator'. Fix that line before the test target builds.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L3737 tool","1063e2fc:L3749 tool"],"by":["claude-code"]} -->

## F-ci-42201 lint_one_look refuses an unlisted new shader
lint_one_look (.github/scripts/lint_one_look.py) fails any new file not in its FILES list: 'AmikaPhone/Pet/BodyBend.metal: a file nobody listed in a shipping target; nothing of hers is bundled (D-009). If it is no picture or model of a character, list it in FILES with what it is'. Fix: add it to FILES with what it is.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L3707 agent"],"by":["claude-code"]} -->

## F-tests-42202 AMIKA_BODY_RIG_FRAMES writes the body-rig fixture
Running swift test in AmikaCore with AMIKA_BODY_RIG_FRAMES=<file> makes the body-rig test write its frames to that file. The fixture AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json was then copied from it, and art/test_bodyrig.py compares against it (27 passed in 33.02s).

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L3547 agent","1063e2fc:L3707 agent"],"by":["claude-code"]} -->

## D-42215 Head turn borrows woora's volume idea, written from scratch and credited
Decision: Her head turn uses the idea of woora (MIT, https://github.com/zaffre001/woora): a head in one drawing treated as a rounded volume, so it turns without a drawing for each angle. The code is ours, written from scratch (AmikaCore/Sources/AmikaCore/BodyBend.swift); docs/THIRD_PARTY.md has an 'Ideas taken, no code' section that credits it.
Why: R-017 says steal the idea and rebuild it, do not copy code; the web search found woora as the closest match for a single anime drawing with head turns.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4009 tool","1063e2fc:L4014 agent","1063e2fc:L4015 agent"],"by":["claude-code"]} -->

## F-build-42203 AmikaCore swift build --build-tests takes about 342 s on this Linux PC
`swift build --build-tests` in AmikaCore/ took 341.83 s (4 cores) after a head-turn change. Run it in the background (a foreground call over 120 s is moved there), with `export PATH=/opt/swift/usr/bin:$PATH` first; do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L3919 tool","1063e2fc:L3976 tool"],"by":["claude-code"]} -->

## D-42216 At a shut pose limit the head nudge turns aside
Decision: when a pose limit is shut, the nudge turns aside instead of pushing into it; the per-frame sideways push is capped at `pushMost` = 1.1 (0.8 tried).
Why: the trace showed her pinned at lean 24.0 and sink 12.0 (limits), with shoulders held 1050 ms against the 200 ms bar; after the fix standing still is 183 ms on every seed, and the cap removed the 0.002 px excess in one frame from the sideways push.
Rejected: pushing harder into the limit (it held her there).

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4246 agent","1063e2fc:L4247 agent","1063e2fc:L4265 agent","1063e2fc:L4266 agent","1063e2fc:L4325 agent","1063e2fc:L4330 tool"],"by":["claude-code"]} -->

## F-alive-body-42204 The head-nudge pinned her at two pose limits
Before the fix, a made-up-figure trace showed her lean at 24.0 and sink at 12.0 (both at their limits) for seconds, with shoulders held 1050 ms against the 200 ms bar. Cause: the 'never held' nudge kept pushing into a limit that was already shut. The fix turns the nudge aside at a shut limit (in BodyBend.swift Driver).

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4237 tool","1063e2fc:L4246 agent","1063e2fc:L4247 agent","1063e2fc:L4330 tool"],"by":["claude-code"]} -->

## F-alive-body-42205 Head-turn bars on the made-up figure (Linux, not phone)
Bars on a made-up figure (900 x 1800, no art, D-009), AmikaBendTests, Linux: fold least determinant 0.429 (bar 0.35); 10-minute conversation least 0.60; continuity most 2.1 px, 3.9 px in a turn (bar 4); feet 0.0000 px; idle 30 s longest hold 183 ms (bar 200 ms), shoulder and head travel 19.7 to 36% (bar 1.2%; before the change 10.1 to 15.3%). Not measured: phone frame time, battery, the Metal shader on a device, the Mac.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4351 agent","1063e2fc:L4377 tool","1063e2fc:L4387 agent","1063e2fc:L4388 agent"],"by":["claude-code"]} -->

## F-build-42204 Editing a test file while swift build runs stops the build
A Python edit to AmikaCore/Tests/AmikaCoreTests/DrawnSpeechTests.swift during `swift test` made the build fail with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/DrawnSpeechTests.swift' was modified during the build`. Wait until the build ends before editing files.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4443 tool","1063e2fc:L4446 tool","1063e2fc:L4459 agent"],"by":["claude-code"]} -->

## F-build-42205 Nested #require fails to compile in a Swift test
`let measures = try #require(BodyBend.Measures(manifest: try #require(BendFigure.manifest())))` gave `macro expansion #require:1:54: error: recursive expansion of macro 'require(_:_:sourceLocation:)'`. Fix: bind the manifest with its own let manifest = try #require(...) (unverified) first, then pass it in.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4525 tool","1063e2fc:L4531 agent"],"by":["claude-code"]} -->

## D-42217 Her head turns, nods and tilts only for a reason
Decision: every head turn, nod or tilt bigger than breathing is asked for by a MoveReason (HeadLook), kept with its time in a log, and is over when that is over. A test (noTurnWithoutAReason) fails any turn over 3 degrees without a reason.
Why: the design rule in docs/ALIVE.md 'Every move has a reason', recorded as brief item 4 in docs/briefs/voice-motion.md on 2026-12-23.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4595 tool","1063e2fc:L4632 tool","1063e2fc:L4641 agent"],"by":["claude-code"]} -->

## D-42218 Each thought of hers picks its own side, never one side three thoughts running
Decision: a thought (look away while she thinks) picks its side fresh; it never goes to the same side three thoughts running. The side is no longer fixed for each her.
Why: reading the 60 s script showed she thought to the same side every time, for good (SCRIPT thinking turn=11.0 then turn=-11.0 only after the fix).
Rejected: keeping one side fixed per her (the first version).

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4752 tool","1063e2fc:L4759 agent","1063e2fc:L4772 agent","1063e2fc:L4779 tool"],"by":["claude-code"]} -->

## D-42219 Turn, nod and roll share one speed limit of 56 degrees a second
Decision: HeadLook.fastestShown is 56 degrees a second for turn, nod and roll together, so a shake out of a tilt does not jerk.
Why: herWordsMoveHerSmoothly failed at 70 and at 62 degrees a second (max step 4.26 px, then 4.32 px against the 4 px bar); at 56 it passes at 3.98 px.
Rejected: 70 (first value) and 62.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4779 tool","1063e2fc:L4788 agent","1063e2fc:L4789 tool","1063e2fc:L4793 agent","1063e2fc:L4794 tool"],"by":["claude-code"]} -->

## F-general-42201 noTurnWithoutAReason fails on a turn whose reason was cleared by an eyes-only move
Tried: the noTurnWithoutAReason(seed:) test (every turn over 3 degrees has a reason). Error: `Expectation failed: (unexplained → 1) == 0` at HeadReasonTests.swift:221; the debug print read UNEXPLAINED seed=3 t=95.11666666666666 turn=-3.42 (unverified), with lookReason nil and the head still turning. Cause: a newer reason that moved only her eyes cleared the reason for the head's aim. Worked: HeadLook keeps `aimedFor` (the reason that asked for `aimed`) until a newer reason moves the head; 0 turns without a reason over 3 seeds.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4645 agent","1063e2fc:L4647 tool","1063e2fc:L4654 agent","1063e2fc:L4659 tool","1063e2fc:L4664 agent","1063e2fc:L4665 tool","1063e2fc:L4673 agent","1063e2fc:L4684 tool"],"by":["claude-code"]} -->

## F-general-42202 herWordsMoveHerSmoothly is seed-sensitive: 3 or 8 seeds miss the 4 px bar
Tried: herWordsMoveHerSmoothly over seeds 1 to 3 gave max step 4.26 px, then over 1 to 8 gave 4.32 px at 62 degrees a second, against the 4 px bar. Worked: 56 degrees a second over 16 seeds gave 3.98 px (at face, 'No, it closes at five.'). Linux figure, not phone; a few seeds can pass while the bar fails.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4715 tool","1063e2fc:L4716 tool","1063e2fc:L4779 tool","1063e2fc:L4789 tool","1063e2fc:L4794 tool"],"by":["claude-code"]} -->

## F-general-42203 Breaking the care-word guard left every head test green
Mutation check: each guard in turn was broken and the focused run recorded which tests went red. The `care-word` mutation exited 0 with no failing test; sad, held, reason-kept, answer, fast, three, sides, eyes-first and (later) care-both and stiff-shoulders each turned at least one test red. So the care-word guard has no test that reads it. Linux, focused run.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4715 tool","1063e2fc:L4716 tool","1063e2fc:L4734 tool"],"by":["claude-code"]} -->

## F-tests-42203 test_reading_ahead_waits_while_her_voice_speaks failed once in a full gate run, not on its own
In a full `bash .github/scripts/check_all.sh` run on claude/v15-voice-wire, amika-brain/tests/test_brain_protocol.py::test_reading_ahead_waits_while_her_voice_speaks_and_stops_for_his_voice_and_his_talk (unverified) failed once (`FAILED: amika-brain pytest`). Run alone it passed 6 of 6 times, and the whole file passed 127 in 23.21 s. The test uses preread_idle_s=0.2 timing, so it is timing-sensitive; the same class of flake as F-build-25. Not yet fixed; treat a single red here as a possible timing flake and rerun before changing code.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4826 agent","1063e2fc:L4833 tool","1063e2fc:L4840 agent","1063e2fc:L4854 tool","1063e2fc:L4860 tool","1063e2fc:L4872 agent"],"by":["claude-code"]} -->

## D-42220 Raise the two timed test waits to the bounds the rule allows; test-only change
Decision: CheckupTests' sealed-learner idle timer goes from 60 s to 3600 s (e1ad392f2), and HerMessagesSlowScreenTests' wait goes from 300 s to 600 s with its sleep to 3600 s (2dad5fa2c). Her code is unchanged in both.
Why: the full gate on this busy box took 411.875 s and 465.165 s, past the 60 s and 300 s bounds, and R-97200 bounds waits at 600 s (poll for the event, never a fixed short wait).
Rejected: not stated. The other ~10 long idle timers were listed for the lead rather than changed.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4911 agent","1063e2fc:L4917 agent","1063e2fc:L4979 agent","1063e2fc:L4985 tool","1063e2fc:L4989 agent"],"by":["claude-code"]} -->

## F-build-42206 Full AmikaCore swift test on this 4-CPU box is 5862 tests and runs past 500 s under load
On this 4-CPU Linux box, the full `check_all.sh` on claude/v15-voice-wire ran the AmikaCore step as 5862 tests in 923 suites, taking 516.574 to 575.512 s per run. Three full runs in this session each failed on a different timed test rather than a real bug (see the sealed-learner and slow-screen findings). Per-suite timing: AmikaBendTests 50 tests in 33.6 s when run alone; its slowest test `leftAndRightAboutEquallyAndNeverOneWayThreeTimes()` took 8.999 s. The worker measured the tests' share of the Swift step's processor time at about 9%, so they are not the main slowdown. Read the result from the log's FAILED: or ALL PASSED line, not from a pipe's exit code.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4887 tool","1063e2fc:L4939 tool","1063e2fc:L4956 tool","1063e2fc:L4966 tool","1063e2fc:L4989 agent"],"by":["claude-code"]} -->

## F-tests-42204 A 60 s idle timer in the sealed-learner test races a slow full gate
In AmikaCore's CheckupTests, the sealed-learner test built its learner with `idle: .seconds(60)` (via LearnQueueFileTests.learner). On the full `check_all.sh` run on this 4-CPU Linux box the test took 411.875 s and failed with `Expectation failed: await again.queued == 2 && file.load().count == 2`, so the idle timer fired mid-test. The focused suite `CheckupTests` passed in 3.19 s (31 tests in 2 suites). Fixed in e1ad392f2 by raising idle to `.seconds(3600)`. About ten other AmikaCore tests use 30 s or 60 s idle timers and could fail the same way on a slow run (BrainLearnTests.swift:168, 271; LearnQueueFileTests.swift:42, 103, 116, 130; CareAfterTests.swift:492, 496).

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4893 agent","1063e2fc:L4905 tool","1063e2fc:L4911 agent","1063e2fc:L4917 agent","1063e2fc:L4923 tool"],"by":["claude-code"]} -->

## F-tests-42205 HerMessagesSlowScreenTests waited 300 s and failed on the full gate
HerMessagesSlowScreenTests (crisis text while the screen's model is not there yet) used `Deadline.value(within: 300)`. On the full gate it failed after 465.165 seconds with 1 issue, and aQuestionNoOneAnswersNeverKeepsTheNextTextUnread failed after 447.657 seconds with Expectation failed: (state?.setti... (unverified). Fixed in 2dad5fa2c: the wait is `Deadline.value(within: 600)` (the project's 600 s bound, R-97200) and the made-up sleep that stands in for a never-answered reply is `.seconds(3600)`. Focused run: 5 tests in 1 suite passed.

<!-- librarian {"since":"2026-12-23","evidence":["1063e2fc:L4939 tool","1063e2fc:L4973 tool","1063e2fc:L4979 agent","1063e2fc:L4985 tool"],"by":["claude-code"]} -->
