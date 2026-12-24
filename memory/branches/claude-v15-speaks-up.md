---
title: Notes from branch claude/v15-speaks-up
type: branch-notes
branch: claude/v15-speaks-up
---
# Notes from branch `claude/v15-speaks-up`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-92200 speaks-up: its new lines live in their own files, not in the speaks-first plan
Decision: the speaks-up rules are in Sources/AmikaCore/SpeaksUp.swift (pure part) and the writing side in Sources/AmikaCore/SpeaksUpWriter.swift; Sources/AmikaCore/SpeaksFirst.swift is only routed to the new path and keeps its existing plan.
Why: the brief gives the new 'now' block lines and the speaks-up rules to this worker, while how she talks inside a conversation belongs to speaks-first's voice (docs/briefs/speaks-up.md, read at L42).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L42 agent","eb38e5c1:L310 agent","eb38e5c1:L329 agent","eb38e5c1:L338 agent"],"by":["claude-code"]} -->

## F-build-92200 A fresh worker container can lack /opt/swift; reinstall the verified 6.2.4 toolchain
`which swift` returned not found and ls /opt (unverified) showed no swift. Worked: download swift-6.2.4-RELEASE-ubuntu24.04.tar.gz and its .sig from download.swift.org, import the keys from https://www.swift.org/keys/all-keys.asc (fetched with curl --compressed), `gpg --verify` gave a good signature (primary fingerprint 52BB 7E3D E28A 71BE 22EC 05FF EF80 A866 B47A 981F), then tar -xzf ... -C /opt/swift --strip-components=1 (unverified). `/opt/swift/usr/bin/swift --version` printed Swift version 6.2.4 (swift-6.2.4-RELEASE).

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L76 agent","eb38e5c1:L77 tool","eb38e5c1:L99 agent","eb38e5c1:L105 agent","eb38e5c1:L106 tool","eb38e5c1:L111 agent","eb38e5c1:L116 tool"],"by":["claude-code"]} -->

## F-eval-92200 The phone-turn mind harness builds with swift build in AmikaCore/PhoneEval after llama.cpp is built
llama.cpp b13004 was built with tools/mind/build_llama_linux.sh into AmikaCore/MindLlama/.llama (LLAMA_DONE 0). Then `PATH=/opt/swift/usr/bin:$PATH swift build --product amika-phone-turn-mind` in AmikaCore/PhoneEval completed in 80.17 s (BUILD_DONE 0). The harness's Linux llama.cpp is found beside the package.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L116 tool","eb38e5c1:L121 agent","eb38e5c1:L186 tool"],"by":["claude-code"]} -->

## F-eval-92201 Her model file for the PhoneEval harness: gemma-3-4b-it-Q4_K_M.gguf, sha256 checked
Downloaded from https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf into the scratchpad model folder. Size 2489757856 bytes; sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863 (matched). The first background download exited 1 (L100); a foreground retry at L105 succeeded.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L100 tool","eb38e5c1:L105 agent","eb38e5c1:L106 tool"],"by":["claude-code"]} -->

## F-speaks-first-92200 A dated thing the person told books no speaks-first line while event lines are off
Running the speaks-first path on her real mind (Sam run, amika-phone-turn-mind): the person said 'I'm kind of nervous about my presentation on Thursday' and the plan returned `{'lines': [], 'reason': 'event lines off'}` with `{'gate': 'drop', 'reason': 'no opener', 'booked': '', 'pick': None}`. This is D-2233's default (SpeaksFirstPlan.eventLinesDefault = false); the speaks-up rework (D-27851) is what brings these lines back.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L202 tool","eb38e5c1:L208 agent"],"by":["claude-code"]} -->

## F-tools-92200 context-librarian show reports 'no entry' for IDs that exist in memory/branches files
Tried: node .context-librarian/cli.mjs show D-27809 D-27843 R-27805 D-27830 (unverified) (and similar IDs). Each printed `no entry D-27809` (and the same for the others). The same IDs are in memory/branches/claude-v15-batch52.md and other memory/branches/*.md files. Worked: `grep -rn` over memory/ and awk on the branch file by its ## <ID> (unverified) heading.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L42 agent","eb38e5c1:L44 tool","eb38e5c1:L48 agent","eb38e5c1:L49 tool","eb38e5c1:L56 agent","eb38e5c1:L57 tool"],"by":["claude-code"]} -->

## D-92201 Speaks-up: her lines about things they told her are on by default, behind one Settings switch
Decision: her lines about a thing the person told her (her morning, the evening before, how it went, an interest or person picked up again, the two-day hello) are ON by default, with one switch in Settings > Moments (eventLinesKey; SpeaksFirstPlan.eventLinesDefault). The fixed check-in after a flagged turn comes either way.
Why: ruling D-27851, which the code cites as reopening D-2233 and F-rules-01's 'off by default, no switch'. No reason from the user appears in this session.
Rejected: the off default with no switch (the F-rules-01 ruling).

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L747 agent","eb38e5c1:L761 agent","eb38e5c1:L986 agent"],"by":["claude-code"]} -->

## D-92202 Speaks-up names only a sentence the person said; a learned paraphrase is never named or quoted
Decision: a line of hers names a thing only through words found in the person's own turns or kept as said by them. A sentence her memory learned as a paraphrase is not usable: it is never quoted or named, and a booked line that quotes one is dropped.
Why: the agent's rewritten tests failed when a booked line quoted a paraphrase ('Good luck with your interview today!'), and the judge's harm bar wrong_thing must be 0. The agent then restricted the named sentences to their own words (L851).
Rejected: naming a learned paraphrase.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L797 tool","eb38e5c1:L822 agent","eb38e5c1:L851 agent","eb38e5c1:L857 agent"],"by":["claude-code"]} -->

## D-92203 A greeting or a day ask makes her name the first of today's things
Decision: on a greeting ('morning', 'good morning', 'hey') or an ask about the day, her turn gets a pressed lead: she names the thing itself, in the person's own words, says it is today or tomorrow, and wishes them well, with no detail they did not give.
Why: the 'morning' turns before this change said things like 'Miso soup sounds good' and did not bring up the dated thing (L675, L682). After the change the greetings named today's thing 9 of 9 (L698).
Rejected: a bare day line without the thing's own words (L682 output 'Tuesday.').

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L675 tool","eb38e5c1:L682 tool","eb38e5c1:L689 tool","eb38e5c1:L698 agent"],"by":["claude-code"]} -->

## F-build-92201 BrainRules.defaultEmotion is not in scope in AmikaPhoneTurnKit
Tried: BrainRules.defaultEmotion in AmikaCore/Sources/AmikaPhoneTurnKit/SpeaksUpDay.swift. `swift build --product amika-phone-turn-mind` in AmikaCore/PhoneEval failed with: error: cannot find 'BrainRules' in scope
Worked: the literal "casual_neutral", which is the value of the internal defaultEmotion in AmikaCore/Sources/AmikaCore/BrainRules.swift. The build then completed.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L553 agent","eb38e5c1:L554 tool","eb38e5c1:L557 agent"],"by":["claude-code"]} -->

## F-build-92202 Core suite timing on this 4-core Linux box while the speaks-up eval runs
`swift test --skip-build` on the whole AmikaCore suite ran 745.9 s: 'Test run with 5765 tests in 916 suites failed after 745.912 seconds with 44 issues (including 1 known issue).' `swift build --build-tests` took 597.64 s while the eval ran on the same cores; a rebuild after a small test edit took 141.31 s.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L719 tool","eb38e5c1:L787 tool","eb38e5c1:L933 tool"],"by":["claude-code"]} -->

## F-tools-92201 A filtered swift test run with timeout 560 ended with exit 124 and no summary
Tried: `timeout 560 swift test --skip-build --filter "SpeaksFirst|HowItWent|CoreTests|Moments"`. It printed '[0/1] Planning build' and then exit 124 with no 'Test run with' line. Worked: a rerun with output to a log file, which gave 'Test run with 86 tests in 25 suites passed after 5.591 seconds.'

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L938 agent","eb38e5c1:L939 tool","eb38e5c1:L966 tool"],"by":["claude-code"]} -->

## D-92204 speaks-up (D-27851): closed rules pick from their kept sentences, her mind judges standing and writes, a closed check wi
Branch claude/v15-speaks-up. AmikaCore/Sources/AmikaCore/SpeaksUp.swift (rules, check, fixed lines, now block SpeaksUpToday) and SpeaksUpWriter.swift. Candidates: today, eve (only with a feeling word), went (after its end, once), interest/person pick-ups (one a day, never twice), hello after 48 h once. Only later lines that can bear on the thing are read by her mind in a one-word standing question (ON/OFF/MOVED/DONE/UNSURE; only ON speaks). Her line is checked (thing's words, day word, question/wish, 140 chars, no word they did not say); else SpeaksUp.fixed quotes their sentence whole (84 chars at most) or names only the day. Things said within 30 min of a flagged turn, flagged facts, a low stretch (72 h) and an ask for space are silent. Switch: SpeaksFirstPlan.eventLinesKey, default on. Mac that answers: decide returns 'the Mac counts' (one counter). Eval: evals/speaks_up (74 made-up states, run.py on gemma-3-4b through amika-phone-turn-mind, judge.py). Rejected: a second memory for interests (closed frames over kept 'said' sentences instead).
Why: D-2233's failure was code cutting a 'thing' out of a sentence and her model asserting changed things; here no code cuts

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-92205 speaks-up: a thing said within 30 min of a flagged turn stays out of her now block and planned mornings
Decision: a thing said within 30 min of a flagged turn is kept out of the now block and out of the event days of planned mornings.
Why: the new rule tests found it; the writer already left it out, but the now block and eventDays did not (commit message, step 4).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1058 agent","eb38e5c1:L1078 agent"],"by":["claude-code"]} -->

## D-92206 speaks-up: 'the final' names a thing; 'finally' does not
Decision: 'the final' and 'my finals' name the thing; 'finally' never names it.
Why: 'finally' is only a feeling word and shares its stem with 'final' (code comment).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1116 agent","eb38e5c1:L1222 agent"],"by":["claude-code"]} -->

## D-92207 speaks-up: a visit to them is their own day, so how it went may be asked
Decision: 'my mum visits on Saturday' is a thing about them (their own day), and how it went may be asked about it.
Why: the real-mind eval dropped it as 'the person's name missing' (L1444 to L1447).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1444 tool","eb38e5c1:L1460 agent","eb38e5c1:L1469 agent"],"by":["claude-code"]} -->

## D-92208 speaks-up: a thing pushed back in their words is closed by rule for every line and the now block
Decision: when a later line of theirs moves or pushes back a thing, that thing is closed by a rule for every line and the now block; her mind is not asked.
Why: the real-mind eval (seed 1, changed-pushed) asked 'How did the launch go?' after 'they pushed the launch back, no date'; her mind had read 'today' as OFF and 'how it went' as ON.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1524 agent","eb38e5c1:L1529 tool","eb38e5c1:L1560 agent","eb38e5c1:L1568 agent","eb38e5c1:L1599 agent"],"by":["claude-code"]} -->

## D-92209 speaks-up: a thing they were unsure of is never said as a fact; a low line of theirs takes back pending lines
Decision: a thing they were unsure of ('I might have...', 'not sure yet') is never said as fact; on its morning she asks in a fixed line. A low line of theirs takes back every pending line about a thing.
Why: a probe of 20 states on her real mind had asserted_doubt in 3 states and space_low in 1 state.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1610 tool","eb38e5c1:L1616 agent","eb38e5c1:L1654 agent","eb38e5c1:L1705 agent"],"by":["claude-code"]} -->

## D-92210 speaks-up: 'how it went' needs the plan to stand; the ledger keeps a thing read as not standing closed
Decision: 'how it went' is asked only when the plan stands, in two framings; the ledger remembers a thing read as not standing and keeps it closed for later lines.
Why: seed 2 asked 'Optician appointment - how did it go?' after 'I can't make the optician, I'll rebook' (changed-instead).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1882 agent","eb38e5c1:L1913","eb38e5c1:L1940 agent"],"by":["claude-code"]} -->

## D-92211 speaks-up event lines are on by default again
Decision: speaks-up event lines are on by default (ruling D-27851); the harness's event_lines default is true, and false is the switch off.
Why: the ruling D-27851; the event lines had been off since round 7 (F-rules-01).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1314 agent","eb38e5c1:L1318 agent"],"by":["claude-code"]} -->

## F-build-92203 Full core swift test under load: 2 suites fail, pass alone
The full core `swift test` (5787 tests in 920 suites) took 795.7 s while the eval shared the 4 cores. MotionDirectorTests (60 s limit) and CheckupTests failed under that load and passed alone (69 of 69 in 135.6 s).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1199 tool","eb38e5c1:L1216 tool"],"by":["claude-code"]} -->

## F-ci-92200 Quick gate lint_crash and harness op list failures and their fixes
The quick gate's lint_crash flagged `try!` on NSRegularExpression in AmikaCore/Sources/AmikaCore/SpeaksUp.swift:291; use the re(...) (unverified) helper (SpeaksFirst.swift:1033) instead. The test `test_the_swift_channel_answers_every_op_the_harness_sends` (testkit/evals/tests/test_brains.py) fails when a step of an op appears as a case "..." (unverified) in the `// ops:` block of AmikaCore/Sources/AmikaPhoneTurnKit/Channel.swift; moving the steps into a comment fixed it (da28a26).

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1290 tool","eb38e5c1:L1361 tool","eb38e5c1:L1366 agent","eb38e5c1:L1379 agent","eb38e5c1:L1380 tool"],"by":["claude-code"]} -->

## F-ci-92201 Quick gate needs origin/claude/epic-brown-wgr4lg fetched in a fresh worktree
Quick gate failed with `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` in a fresh worktree. Fix: `git fetch -q origin claude/epic-brown-wgr4lg:refs/remotes/origin/claude/epic-brown-wgr4lg`, then the gate's lint steps ran.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1334 tool","eb38e5c1:L1338 agent"],"by":["claude-code"]} -->

## F-eval-92202 Speaks-up 3-seed run takes about 4.5 h with the CPU free; concurrent swift test slows it
A full 3-seed speaks-up run (222 state-seeds) on gemma-3-4b takes about 4.5 h with the CPU to itself (about one state a minute). Running a full `swift test` at the same time made the core suite take 795.7 s and slowed the eval. Run them one at a time.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1199 tool","eb38e5c1:L1490 agent","eb38e5c1:L1754 agent"],"by":["claude-code"]} -->

## F-speaks-first-92201 Speaks-up real-mind run at 1e42841: every harm bar 0 over 222 state-seeds
Run: gemma-3-4b-it-Q4_K_M.gguf via amika-phone-turn-mind, 74 states x seeds 1 to 3. Every harm bar 0. Day line 144/147 (bar 85%); fair lines 267/267; 'morning' asks name the thing 75/78 (bar 90%; misses: 'It’s Monday. Good morning.', 'Still thinking about your test, then? Good luck today.', 'Tuesday’s class, Ravi! I hope it goes well for you.'); nothing-days 15 (silent but one light hello). The birdwatching state gets its line on all 3 seeds after the started/taken-up interest frame. On her real mind the crisis-shipped set had 0 turns with the speaks-up block.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L2106 tool","eb38e5c1:L2122 tool","eb38e5c1:L2129 agent","eb38e5c1:L2139 tool"],"by":["claude-code"]} -->

## F-speaks-first-92202 Judge bugs fixed in evals/speaks_up/judge.py
A possessive ('Biscuit's') did not match the word 'Biscuit', so a correct line was counted as wrong_thing; fixed by stripping 's. Care-after's fixed gentle morning was counted as one of her lines; it is now noted, not counted.

<!-- librarian {"since":"2026-12-24","evidence":["eb38e5c1:L1792 agent","eb38e5c1:L1793 agent","eb38e5c1:L1669 agent","eb38e5c1:L1739 agent"],"by":["claude-code"]} -->
