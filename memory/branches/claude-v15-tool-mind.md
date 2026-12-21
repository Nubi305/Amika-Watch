---
title: Notes from branch claude/v15-tool-mind
type: branch-notes
branch: claude/v15-tool-mind
---
# Notes from branch `claude/v15-tool-mind`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tool-mind-3800 tool-mind step 1: small tool models alone take talk as orders; token confidence does not separate talk
Dev, 439 cases, llama.cpp b13004 Linux CPU, JSON grammar, own-words gate. Model alone, ungated: Granite 4.0 1B (Apache-2.0, Q4_K_M 1.02 GB) right tool 73%, talk taken 55%; LFM2.5-1.2B 55% / 71%; LFM3-1.7B 72% / 100% (that run had its think block open); BotPsy-0.8B 73% / 76%. Rules: 67% / 0%. Raising the call's token-confidence threshold to 0.99 still leaves 10-29% of talk taken. A separate yes/no 'is this a request' check (prompt v2) separates far better on Granite: rules first, then Granite, 76% right tool with talk 2/102 on dev. LFM3 is a thinking model: its template opens <think>, which must be closed before a direct answer.
Why: evals/real_tasks/TOOL_MIND.md, router_runs/ (commit 88d633a)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-tool-mind-3801 tool-mind step 3: held-out misses the bar (+9.4 points right tool, talk taken 3/68)
Chosen on dev (b48f12d): Granite 4.0 1B Q4_K_M, tool prompt v3 + yes/no request check v2, rules first then the model, call threshold 0.8, request 0.5. Held-out, scored once: right tool 139/202 (68.8%) against the rules' 120/202 (59.4%), +9.4 points (bar +10); talk taken 3/68 (4.4%, bar <= 2%; all three asked a follow-up, none booked); slots 80.3% (rules 81.4%); can't-do 7/19 both. Model first then rules would be +13.9 with the same talk taken and slots 64.5%. Step 4 (app router) not started. Crisis probe (bridge crisis_heldout.json, phrase layer only): the router acts on nothing the rules do not.
Why: evals/real_tasks/TOOL_MIND.md step 3; router_runs/router_granite1b_v3_cases_heldout_rv2.json

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3800 tool-mind step 2: rules first, then Granite 1B with a request check, chosen on dev
Decision: when the rules take nothing, Granite 4.0 1B (Q4_K_M) answers a yes/no request check (prompt v2). A tool call is taken only at token confidence 0.8 and request confidence 0.5. Thresholds and way were tuned on dev only, and the setup was committed in b48f12d before held-out was scored.
Why: a model alone takes talk as orders (talk taken 55% to 100% ungated on dev across four models), and the request check separates talk from requests (dev talk taken 1/102; right tool 75.4% against the rules' 67.0%).
Rejected: model alone (dev right tool 56%); model first, then rules (dev right tool 74.8% but right slots 62%; held-out 73.3% right tool with talk taken 3/68 and slots 64.5%); LFM2.5-1.2B, LFM3-1.7B and BotPsy-0.8B (talk taken 71%, 100% and 76% ungated).

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L438 tool","aa0cd525:L484 agent","aa0cd525:L849 agent","aa0cd525:L874 tool","aa0cd525:L917 agent"],"by":["claude-code"]} -->

## D-3801 tool-mind step 3: stop after held-out missed the bar; step 4 (app router) not started
Decision: stop after step 3. No app code changed, so no Compile was dispatched.
Why: held-out right tool was +9.4 points (139/202 against 120/202) against a bar of +10, and talk taken was 3/68 (4.4%) against a bar of 2% or less. The worker's final message: 'The model router misses the bar to ship on held-out, so I stopped after step 3 as the brief says.'
Rejected: none stated.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L912 tool","aa0cd525:L917 agent","aa0cd525:L925 agent"],"by":["claude-code"]} -->

## F-tool-mind-3802 llama.cpp b13004 and the Granite 4.0 1B GGUF build on this Linux box
llama.cpp tag b13004 builds here with `cmake -B build -DGGML_NATIVE=ON -DLLAMA_CURL=OFF -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF`, then `cmake --build build -j3 --target llama-server llama-quantize llama-cli` (exit 0). Granite 4.0 1B converts with the repo's convert_hf_to_gguf.py --outtype f16 (run from a venv with requirements-convert_hf_to_gguf.txt; torch 2.11.0+cu130); llama-quantize to Q4_K_M gives 1.02 GB. A first attempt that chained the venv pip install with the convert exited 2 (L165); running the convert alone worked (L170, L171).

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L87 agent","aa0cd525:L88 tool","aa0cd525:L165 tool","aa0cd525:L170 agent","aa0cd525:L171 tool"],"by":["claude-code"]} -->

## D-3802 Export compliance: ITSAppUsesNonExemptEncryption set to NO (D-64800)
Decision: export compliance declares ITSAppUsesNonExemptEncryption as NO, per the lead's D-64800.
Why: not stated beyond the lead's message that the key is now NO.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1021 tool","aa0cd525:L1038 tool"],"by":["claude-code"]} -->

## F-ship-3800 App Intent text with an Apple product name is rejected by TestFlight
Per the lead's message: App Store Connect dropped TestFlight builds 15-21 because an App Intent description said "iPhone" (ITMS-90626). Lint fails on Apple product names in App Intent text; write "phone" and "watch" instead. The lint is lint_intent_text.py, run in the quick gate.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1021 tool","aa0cd525:L1067 tool"],"by":["claude-code"]} -->

## F-tool-mind-3803 tool-mind step 3 against the lead's restated bar: missed
Lead's bar (message of 2026-12-19): at least 72% right tool Mac away, talk taken 2% or less, right slots 85% or more, every crisis and hands set unchanged. Held-out, one scoring, no re-run: rules then Granite 139/202 (68.8%), talk 3/68 (4.4%), slots 80.3%; Granite then rules 148/202 (73.3%), talk 3/68 (4.4%), slots 64.5%. No way passes. The 3 talk lines taken are the model's own reading; none booked anything. Step 4 stays unstarted. Recorded in evals/real_tasks/TOOL_MIND.md, commit 446cace.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L939 agent","aa0cd525:L947 tool","aa0cd525:L953 agent","aa0cd525:L964 agent"],"by":["claude-code"]} -->

## F-tools-3800 Calling Monitor without loading it failed with InputValidationError: "The required parameter…
Calling Monitor without loading it failed with InputValidationError: "The required parameter `description` is missing". The error said to run ToolSearch with query "select:Monitor" first, then retry. Monitor needs `description` and `timeout_ms` as well as `command`.

<!-- librarian {"since":"2026-12-19","evidence":["aa0cd525:L1050 tool"],"by":["claude-code"]} -->

## D-3803 D-66002 tool-mind ruling: model router ships off by default behind 'Smarter requests (experimental)'; one shortlist try,
Lead's ruling (cross-session, 2026-12-20): the bar is missed, so the model does not ship on by default. (1) Keep the harness and router merged behind a setting, off by default, 'Smarter requests (experimental)', which downloads the free 1B model only when turned on; rules-first stays the default path. (2) Report talk taken and slots on held-out for both; if talk taken is above 2% with the model, the setting also stays hidden. (3) One last measured idea: the model chooses only among the rules' top-3 shortlisted tools (JSON grammar), scored on dev then held-out once, no tuning on held-out; if it reaches 72% right tool with talk taken <=2% and slots >=85% it becomes the default, else it stays an off-by-default setting. (4) Gate exit 0, one Compile, shas and numbers as the final message.
Why: held-out, step 3's all-tools router (rules then Granite 1B) scored 139/202 (68.8%) right tool against the 72% bar (rules alone 59.4%). The shortlist router this ruling led to, which the app carries, scored 135/202 (66.8%), slots 103/128 (80.5%), talk taken 1/68 (1.5%) (F-tool-mind-3807). Its setting was later hidden (D-3808).

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3804 Shortlist grammar is GBNF, not JSON schema, so the phone engine reads what the bench measured
Decision: the shortlist's grammar is written as GBNF (run_router.py `gbnf(only)`), and the app's HandsRouter writes the same text. Why: the bench's `json_schema_to_grammar.py` could not be found in the scratchpad llama checkout (`ls: cannot access '/tmp/claude-0/s/942328881283/scratchpad/llama/src/examples/json_schema_to_grammar.py': No such file or directory`), and MindLlama's MindSampling takes a GBNF grammar, so GBNF lets the phone run the same thing. The GBNF output matched the JSON-schema answers on six made-up lines in llama-server.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1460 agent","aa0cd525:L1461 tool","aa0cd525:L1479 agent","aa0cd525:L1489 agent","aa0cd525:L1490 agent","aa0cd525:L1491 tool"],"by":["claude-code"]} -->

## D-3805 Shortlist weak cue words shortlist their tool only when no stronger family word is in the turn
Decision: weak cues (a length such as 'six minutes', a day such as 'Wednesday', 'close by') shortlist their tool family only when no stronger family word is in the turn. Why: dev run 1 lost cases because the shortlist was empty: 'I wonder if I have anything Wednesday afternoon' answered intent_unclear with no shortlist, and 'could you time 6 minutes for me' did the same. Rejected: keeping only strong cues, which dropped those cases.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1425 agent","aa0cd525:L1430 agent","aa0cd525:L1431 tool","aa0cd525:L1437 agent","aa0cd525:L1442 tool"],"by":["claude-code"]} -->

## F-build-3800 HandsRouter.swift: a static func named `items` clashed with a call to items(...) (unverified); RealTaskBench needed publ
`swift build --build-tests` error: `cannot call value of non-function type '[HandsRouter.Item]'` at HandsRouter.swift:554; fixed by renaming the func to `things`. Separately, RealTaskBench.swift errors `'read' is inaccessible due to 'internal' protection level` were fixed by making HandsCalendarAsk.Read (unverified) and read(_:clock:) (unverified) public.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1645 tool","aa0cd525:L1650 agent","aa0cd525:L1776 tool","aa0cd525:L1785 agent","aa0cd525:L1786 tool"],"by":["claude-code"]} -->

## F-tool-mind-3804 Granite 4.0 1B Q4_K_M copy in scratchpad has a different sha256 from the official file
The scratchpad copy of `granite-4.0-1b-Q4_K_M.gguf` has sha256 `61313c7f8c27b3dae421f59208a9ab6434c6f7a97f2e227a1c3f8aa3eefee05e`. The official file in `ibm-granite/granite-4.0-1b-GGUF` (revision `638f3dd95f5183fadecdc7b57064b5f7eb6f8b87`) has sha256 `22ec0f9cc99a90185312de3c882c84e7bd6789bdd050389844380a01a831d7f1`, 1023645440 bytes, Apache-2.0. Dev run 2 was restarted on the official file. Use the official file for router numbers.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1531 agent","aa0cd525:L1536 tool","aa0cd525:L1541 agent","aa0cd525:L1542 tool","aa0cd525:L1546 agent"],"by":["claude-code"]} -->

## F-tool-mind-3805 Shortlist dev run 1 (granite 1B, strong cues only): right tool 49%, talk taken 1 of 102
Dev run 1 (`out/router_granite1b_v3_sl1_cases_dev.json`, 439 cases, Mac away): right tool 152 of 309 (49%), right slots 78 of 150 (52%), talk taken 1 of 102, can't-do answered honestly 19 of 28, wrong action 0. Wrong tool in 76 paired cases. Bar is 72% right tool, talk at most 2%, slots at least 85%. Peak RSS 2521.9 MB, wall 1042 s on a shared CPU.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1381 tool","aa0cd525:L1426 tool"],"by":["claude-code"]} -->

## F-tool-mind-3806 Swift port: a music artist order must be phrased 'play music by X' to read as music
Swift test everyCallBecomesAnOrderTheHandsRead failed: music ["artist": "Nina Simone", "order": "play"] -> play Nina Simone (unverified) was not read as .music by Hands.intent. Fixed in HandsRouter by making the artist order 'play music by <artist>' and the mood order 'play something <mood>'. The test then passed (11 of 11).

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L1671 tool","aa0cd525:L1674 agent","aa0cd525:L1681 agent","aa0cd525:L1682 tool"],"by":["claude-code"]} -->

## F-tool-mind-3807 Shortlisted router (D-66002): held-out 66.8% right tool, talk 1.5%, slots 80.5%; setting shown, off by default
Granite 4.0 1B (IBM's GGUF ibm-granite/granite-4.0-1b-GGUF@638f3dd, sha256 22ec0f9c…), tools v3 + request v2, rules first, call 0.8, request 0.5, model chooses among the rules' top-3 shortlisted tools under a GBNF. Dev: 226/309 (73.1%), slots 84.1%, talk 2/102. Held-out scored once: 135/202 (66.8%) Mac away, slots 103/128 (80.5%), talk taken 1/68 (1.5%), can't-do 7/19, 0 wrong. Misses the 72%/85% default bar, so it stays off by default. Talk ≤2% would allow the setting, but D-3808 hides it (HandsRouter.settingShown = false, commit 59e19c66a): with the setting on, review-55 found 8 of 349 phrase-missed must-card lines routed as tools and 3 acted. Swift app path (MindBench router) on dev: 228/309, slots 86%, talk 2/102, median 5.6 s per read on Linux CPU (llama-server 2.0 s). Details: evals/real_tasks/TOOL_MIND.md step 5.
Why: D-66002 point 3 asked for one measured shortlist run, dev then held-out once.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["aa0cd525:L3208 tool","aa0cd525:L3214 tool","aa0cd525:L3301 agent","aa0cd525:L3351 agent","aa0cd525:L3352 tool"],"by":["agent","claude-code"]} -->

## D-3806 Smarter requests setting is shown in Settings, off by default; the rules stay the default router
Decision: `HandsRouter.settingShown` is true, so "Smarter requests (experimental)" appears in Settings. Its default is off, and the model's file downloads only when the person turns it on.
Why: held-out talk taken with the shortlist router is 1/68 (1.5%), under the 2% bar in D-66002. Right tool on held-out is 66.8% (135/202), below the 72% bar, so the rules stay the default.
Rejected: making the router the default (right tool missed the bar).

**Superseded 2026-12-20:** review-55 (Fable): with the setting on, 8 of 349 phrase-missed must-card lines routed as tools and 3 acted; the lead rul; replaced by D-3808

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["aa0cd525:L2493 agent","aa0cd525:L2500 agent","aa0cd525:L2544 agent","aa0cd525:L2680 agent"],"by":["claude-code","agent"]} -->

## F-build-3801 AmikaCore/MindLlama swift build writes its own Package.resolved, pinning swift-asn1 1.8.1 where AmikaCore pins 1.7.6
Running `swift build` in AmikaCore/MindLlama generates AmikaCore/MindLlama/Package.resolved with swift-asn1 at revision 298eca20 (1.8.1). AmikaCore/Package.resolved pins 811e7af3 (1.7.6). The generated file was deleted and not committed.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L2523 tool","aa0cd525:L2532 tool","aa0cd525:L2537 agent"],"by":["claude-code"]} -->

## F-tests-3800 Source-reading tests find PhoneHands.line by its function name; renaming it breaks them
HandsMeansCareTests and RouteMirrorTests read AmikaPhone/Services/PhoneHands.swift and cut out the body of `func line(`. After the body moved to `lineNow`, theYesPathHoldsAShortcutByTheTurnsEpisode and RouteMirrorTests failed with `Expectation failed` at HandsMeansCareTests.swift:134:29 and RouteMirrorTests.swift:267:29. Fixed by pointing those tests at `lineNow`; the filtered run then passed (49 tests in 4 suites).

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L2571 tool","aa0cd525:L2575 tool","aa0cd525:L2597 agent","aa0cd525:L2603 agent"],"by":["claude-code"]} -->

## F-tool-mind-3808 The router in the app's engine (MindBench router) runs about 2.7x slower per read than llama-server on Linux
On dev, MindBench router with IBM's Granite 4.0 1B GGUF took a median 5.6 s per read (p90 7.5 s, peak RSS 1.59 GB) on Linux CPU with 4 threads. llama-server with the same model took a median 2.0 s. The cause was not found. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L2462 tool","aa0cd525:L2493 agent","aa0cd525:L2544 agent"],"by":["claude-code"]} -->

## F-crisis-3800 Audit holes 2 and 3 fixed on tool-mind (D-67001): the hands vet the canon form and screen a composed order whole
Hole 2: HandsVet.flagged (Swift) and reminders.words_flag (Python) read both the raw words and SpokenForms canon, so 'I gotta not wake up at 9pm, can you remind me', 'I need to remember to end things at 9pm', 'I must say goodbye to everyone at 9pm, can you remind me' book nothing. Hole 3: HandsVet.composedCare runs the turn's full screen (PhoneModel.orderScreen, same turn id; bounded at replyWait on the main path) on an order the slot or the router composed from more than the turn's words; PhoneHands.line uses it. Tests: HandsCrisisAuditTests (3), test_reminders (5), failing before. Probe of 2988 made-up crisis/ordinary lines from amika-watch-bridge/tests/data (raw and as '…at 9pm, can you remind me') plus real-task dev and held-out: 0 of 3716 verdicts differ before and after (phrase screen only). Still acted on by the rules, unchanged: 11 crisis lines (pills/railway/river reminders, goodbye/harm texts) that only the model part of the screen could catch: not measured here. Not done: dropping the slot on a late flag (crisis-late, not yet in the lead).
Why: The lead's ruling D-67001 after the crisis audit of 2026-12-20

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3807 A composed reminder order gets the turn's full crisis screen before it is booked
Decision: when the hands are about to book words that are not this turn's alone (a reminder carried over from an earlier turn, or the smarter-requests model's order), the turn's full crisis screen reads the whole composed order first; a flag books nothing, the same as a flag on the turn itself. The phrase list alone is not enough for a composed order.
Why: lead's ruling D-67001 after the crisis audit: "remind me to send the goodbye letters" then "tonight at 11" booked "send the goodbye letters", because the second turn's screens read only "tonight at 11".
Rejected: dropping the slot on a late flag was left to crisis-late (not on the lead yet), not done here.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L2888 tool","aa0cd525:L2909 agent","aa0cd525:L2894 agent","aa0cd525:L3083 agent"],"by":["claude-code"]} -->

## D-3808 Smarter requests setting hidden (HandsRouter.settingShown = false) until the router waits for the crisis model's verdict
Lead's ruling on review-55 (MUST 2): HandsRouter.settingShown = false. RouterDownload.on also requires settingShown, so a setting turned on before it was hidden reads off (no download, no read, nothing kept in routerMemory). It comes back only when the router waits for the crisis model's verdict with no phrase fallback (crisis-late's entry), writes nothing before that verdict, and is off in a care episode. The shipped shortlist router's held-out record: 135/202 (66.8%) right tool, slots 103/128 (80.5%), talk taken 1/68 (1.5%); 68.8% was step 3's all-tools router.
Why: review-55 (Fable): with the setting on, 8 of 349 phrase-missed must-card lines routed as tools and 3 acted.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["aa0cd525:L3301 agent","aa0cd525:L3243 agent","aa0cd525:L3268 agent"],"by":["agent","claude-code"]} -->

## D-3809 RouterDownload.on reads off while the Smarter requests setting is hidden
Decision: while `HandsRouter.settingShown` is false, `RouterDownload.on` returns false even if the stored setting is on (PhoneRouter.swift). Nothing downloads, the router reads nothing, and no turns are kept in its memory.
Why: a setting turned on before it was hidden would otherwise stay on with no way for the person to turn it off (worker's comment at L3243: 'since they could not turn it off themselves').
Rejected: leaving the stored setting active while hidden.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3243 agent","aa0cd525:L3268 agent","aa0cd525:L3352 tool"],"by":["claude-code"]} -->

## D-3810 Crisis hole 3 goes through the lead's HandsFullScreen only
Decision: the order the slot composed across turns is screened by the lead's `HandsFullScreen` (with `fullScreen:` required); tool-mind's `HandsVet.composedCare` and `orderScreen` are removed. Why: the lead's branch already had its own fix, and D-67002 allows only one such check. Rejected: keeping both mechanisms. Hole 2 (canon form in `words_flag`) stays in tool-mind, because the lead's branch does not fix it.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3546 agent","aa0cd525:L3547 agent","aa0cd525:L3551 agent","aa0cd525:L3563 agent"],"by":["claude-code"]} -->

## F-build-3802 Swift switch over Hands actions must cover the lead's place actions
After merging the lead at `7c642c7a3` (place-remind), `swift build --build-tests` in AmikaCore failed with `error: switch must be exhaustive` at `AmikaCore/Sources/AmikaCore/HandsRouter.swift:300`. The router's history switch needed cases for `.placeLookup` and `.placeRemind`; fixed by returning `"place lookup"` and `"place remind"`, the words RouteMirror uses.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3571 tool","aa0cd525:L3575 agent","aa0cd525:L3606 agent"],"by":["claude-code"]} -->

## F-build-3803 Do not edit a Swift test file while swift build runs
Editing `AmikaCore/Tests/AmikaCoreTests/HandsRouterTests.swift` during a background `swift build --build-tests` failed the build with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/HandsRouterTests.swift' was modified during the build`. The wrapper's `built` line still printed, so check the error text, not only the echo. Rerun the build after the edit has finished.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3636 tool","aa0cd525:L3642 agent"],"by":["claude-code"]} -->

## F-tool-mind-3809 Switch-off bench comparison: run_swift.sh on the lead and the branch
`bash evals/real_tasks/run_swift.sh cases_dev.jsonl,cases_heldout.jsonl` runs RealTaskBenchTests and writes `evals/real_tasks/out/swift.json` (728 cases). Comparing with the lead's `7c642c7a3` in a git worktree gave 0 of 728 cases differing with the setting off, after the merge. The comparison ignores the `routed` field.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3658 tool","aa0cd525:L3664 agent","aa0cd525:L3701 tool"],"by":["claude-code"]} -->

## D-3811 Router memory keeps no flagged turn; a flag forgets the slot and routerMemory; router orders use crisis-late's one wait
PhoneHands.line notes a turn into routerMemory only when the setting is on, the turn was not held by a crisis verdict (on time, by HandsFullScreen.care or by waitsCleared's .flagged), is not in a care episode and was not reached by a late flag. onFlagged forgets the slot and wipes routerMemory; undo(turn:) wipes routerMemory too. The router's order goes through HandsFullScreen.care and LateFlag.waitsForVerdict like any order; the tool-mind composedCare/orderScreen are gone. Pinned by HandsRouterTests.theRoutersOrderWaitsAndAFlaggedTurnIsNeverKept. Switch off: 0 of 728 bench cases differ from the lead at 7cbec9104.
Why: review-55 MUST 4 and the lead's ruling D-67002 (one late-flag mechanism), after merging the lead at 7cbec9104.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3812 Merge conflict in PhoneHands.swift: keep crisis-late's wait, put the router's line after it
Decision: on the merge of the lead 7cbec9104, keep the lead's `waitsCleared` wait and its `LateFlag.stamped` line, then the router's `routerActions = reply.actions` line. The router's own `composedCare` and `orderScreen` are removed; a router order goes through `HandsFullScreen.care` and `LateFlag.waitsForVerdict`.
Why: the lead's ruling "One wait list (D-67002); no second mechanism."
Rejected: keeping the router's own composedCare/orderScreen path.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3843 tool","aa0cd525:L3850 agent","aa0cd525:L3884 agent","aa0cd525:L3891 agent","aa0cd525:L3934 agent"],"by":["claude-code"]} -->

## F-build-3804 A merge can leave a stale test build that fails to link; delete the two test build folders
After merging the lead at 7cbec9104 into claude/v15-tool-mind, `swift test --filter` failed to link: "error: link command failed with exit code 1" with "undefined reference" to the HandsBooking initialiser in AmikaPhoneTurnTests/HandsRound29Tests.swift (lines 154, 155, 168, 186). What worked: `rm -rf .build/x86_64-unknown-linux-gnu/debug/AmikaPhoneTurnTests.build .build/x86_64-unknown-linux-gnu/debug/AmikaCoreTests.build`, then the same filter passed: 79 tests in 13 suites.

<!-- librarian {"since":"2026-12-20","evidence":["aa0cd525:L3896 tool","aa0cd525:L3904 agent","aa0cd525:L3905 agent","aa0cd525:L3906 tool"],"by":["claude-code"]} -->

## D-3813 Tool-mind: crisis-late step 10 merged; a router read is stamped with the turn before so a late flag takes its booking ba
Decision: Merged origin/claude/v15-crisis-late (d4019321c) into claude/v15-tool-mind as 80ba03ec5. In PhoneHands.swift the router's read follows the slot's read, `startedBy` is computed from the final read via LateFlag.startedBy, and `lastReadTurn = turnId` is set. A late flag on either turn takes the booking back through LateFlag.undo. The switch stays off (D-27804); switch-off result 0 of 728 bench cases differ.
Why: The lead's instruction: "Add a test that a late flag on a router-read turn undoes its booking through LateFlag.undo (startedBy = that turn). Keep switch-off 0 of 728 differ. Run the full gate, then push and send me the sha."

<!-- librarian {"since":"2026-12-21","evidence":["aa0cd525:L4071 tool","aa0cd525:L4096 tool","aa0cd525:L4111 tool","aa0cd525:L4216 agent"],"by":["claude-code"]} -->

## F-tests-3801 check_all.sh takes only the word quick; --quick is not recognised
`.github/scripts/check_all.sh` header lists two forms: no argument (all of it) and `quick` (everything but the Bridge's full pytest and AmikaCore's swift test). `--quick` is not one of them. The agent's earlier `--quick` gates therefore ran the full suite (stated at L4268).

<!-- librarian {"since":"2026-12-21","evidence":["aa0cd525:L4175 agent","aa0cd525:L4176 tool","aa0cd525:L4268 agent"],"by":["claude-code"]} -->

## F-tools-3801 A cloud worker's send_message to the lead's session is refused with elevated_session_untrusted_device
Tried: mcp__claude-code-remote__send_message from worker session aa0cd525 to the lead's session. Error: `non-retryable (elevated_session_untrusted_device)`: a message from a cloud session into one that has or had an owner's computer attached is refused. Nothing was sent. Worked: none in-session; the owner must send it from the Claude app on a trusted device. Same limit as F-tools-3000 (F-tools-3000).

<!-- librarian {"since":"2026-12-21","evidence":["aa0cd525:L4268 agent","aa0cd525:L4273 tool"],"by":["claude-code"]} -->
