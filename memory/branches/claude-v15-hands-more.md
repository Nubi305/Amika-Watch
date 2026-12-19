---
title: Notes from branch claude/v15-hands-more
type: branch-notes
branch: claude/v15-hands-more
---
# Notes from branch `claude/v15-hands-more`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2800 hands-more: shortcuts.run, health.read, contacts.read ask first; Shortcuts and Health are phone-only hands
Three AGENT.md tools, default ask first, enforced on the iPhone (agent_policy.py ENFORCED phone, AgentPolicy.enforcedPhone): shortcuts.run (HandsShortcuts, opens shortcuts://run-shortcut?name=, says opened never ran), health.read (HandsHealth, sleep/steps/heart rate read only, filed history is HandsHealth.historyLine with no numbers via PhoneHands.failedHistory), contacts.read (a compose order with a name uses compose + contacts.read; a number said aloud uses compose only). Hands.phoneOnly = [.shortcuts, .health]: the iPhone's hands take them even with the Mac as her mind (Hands.onPhone(_:macAway:intent:)). Watch voice timers/alarms already route to PhoneHands (D-272), not duplicated. Branch claude/v15-hands-more.
Why: The brief's defaults (ask first) and its deed rules: the Bridge has no Shortcuts or Health tool, so her brain must never

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-build-2800 Adding cases to the Hands intent enum breaks an exhaustive switch in RouteMirror.swift
After new Hands intent cases were added (shortcuts, health), `swift build` in AmikaCore failed with `RouteMirror.swift:93:25: error: switch must be exhaustive`. Fix: add the new cases to the switch in AmikaCore/Sources/AmikaPhoneTurnKit/RouteMirror.swift.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L283 tool","5a4b1d65:L287 tool","5a4b1d65:L295 agent"],"by":["claude-code"]} -->

## F-ci-2800 lint_isolation fails on a HealthKit or framework callback in @MainActor code unless it is @Sendable
The gate's `lint_isolation` test (`python3 .github/scripts/lint_isolation.py`) fails with 'Framework callbacks in @MainActor code: all @Sendable or reviewed' when a framework closure in @MainActor code is not marked @Sendable. Seen in PhoneHealth.swift's HealthKit query handler. Fix: mark the closure `@Sendable` and rerun the lint; it must print nothing.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L529 tool","5a4b1d65:L536 agent","5a4b1d65:L546 agent"],"by":["claude-code"]} -->

## F-testing-2800 Source-text tests fail when the PhoneHands source lines they quote change
Replaces F-testing-26800.

Source-text tests fail when the PhoneHands or PhoneModel source lines they quote change. Tests that check the text of AmikaPhone/Services/PhoneHands.swift and PhoneHandsAlarmKit.swift: HandsTruthTests.swift thePhoneTakesTheSystemsAnswer, HandsHistoryTests.swift phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt, HandsOutcomeTests.swift phoneHandsRecordsTheRefusedPathToo (quotes 'if let failed = await act(reply) { outcomes.record(turnId, .refused); return failed }'), and RouteMirrorTests.swift theAppTakesTheSameStepsInTheSameOrder (quotes the PhoneModel answerOnIPhone steps). Any edit to the quoted lines fails them with 'Expectation failed' until the expected text is updated. Tried: a wide Swift filter after round 30 edits: 'recorded an issue at HandsTruthTests.swift:44:9: Expectation failed'. Worked: updating the expected strings in the tests.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L536 agent","5a4b1d65:L436 tool","5a4b1d65:L442 agent"],"by":["claude-code"]} -->

## F-tools-2800 New AGENT.md tools must also go in the Bridge's agent_gate.py DEFAULTS
A new AGENT.md tool added to the Python and Swift tables fails `amika-watch-bridge/tests/test_agent_gate.py` (`test_the_bridges_reader_gives_what_both_brains_give`, `test_the_bridges_enforced_tools_are_the_brains`) until it is also in `DEFAULTS` in `amika-watch-bridge/bridge/agent_gate.py`. Seen with shortcuts.run, health.read, contacts.read; fixed by adding them there as ASK.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L542 agent","5a4b1d65:L546 agent","5a4b1d65:L556 tool"],"by":["claude-code"]} -->

## D-2801 Share to Amika: ask first works as off on the phone
Decision: on the phone, AgentPolicy's `share.receive` treats ask first as off (AgentPolicy.askAsOffPhone). `allowed()` in ShareInbox.swift passes only when the policy is "on".
Why: A share has no spoken turn to ask in (the worker's note at L773).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L773 agent","5a4b1d65:L774 agent","5a4b1d65:L775 tool","5a4b1d65:L823 agent"],"by":["claude-code"]} -->

## D-2802 Share to Amika is a fifth bundle ID (AmikaShare)
Decision: the share extension AmikaShare is embedded in the iPhone app through project.yml, with its own bundle ID (the `.share` suffix in tools/device_logs.py). It makes five bundle IDs, not four.
Why: A fifth bundle ID touches the free-install limits (10 App IDs per 7 days) and the CI guards (the worker's note at L704).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L704 agent","5a4b1d65:L705 agent","5a4b1d65:L863 agent"],"by":["claude-code"]} -->

## D-2803 Share to Amika: an App Group inbox, shared text only as untrusted context; intents compose closed forms
Step 5: the AmikaShare extension (bundle ID <prefix>.amikawatch.share, same App Group) writes a photo, an http(s) link or text into the App Group's ShareInbox folder; the app takes each item once on coming to the front and deletes it. share.receive is on/off only on the phone (ASK_AS_OFF phone: no turn to ask in). A photo goes through Look (paired Mac only). A link or text goes into her context line as UNTRUSTED data for 30 minutes on her own mind's paths only, newest item only, never as turn text, so neither the hands nor SOUL.md see it; her learn call skips such a turn unless a closed 'remember that'. DeleteAll.Store.shareInbox. Rejected: putting shared text into a turn (the hands would read it). Step 6: AmikaIntentKind remember, listAdd, whatsNext; IntentDoor.plan composes 'Remember that X' (refused if Hands.intent takes it), 'Add X to my [L] list' (only if HandsLists.order reads exactly that add) and the fixed calendar read; all go through PhoneIntentDoor.run with source .intent.
Why: The lead's steps 5 and 6: shared data and a Shortcut's text must never start an action or edit her soul

**Superseded 2026-12-17:** The 'remember that' exception (learnsFrom) that let a shared-data turn teach her memory was removed by the lead's MUST 2

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":[],"by":["agent","claude-code"]} -->

## F-build-2801 AmikaShare extension sources: PetStore.swift and AmikaLog.swift must be listed in project.yml
The AmikaShare target takes Shared/PetStore.swift (for PetStore.groupID; it depends on AmikaCore's PetState, QuietHours and AppGroupResolver) and Shared/AmikaLog.swift (its os.Logger calls in ShareViewController.swift), plus its privacy manifest. Nothing else of Shared is listed. lint_plists.py passes with that list.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1247 tool","5a4b1d65:L1253 tool","5a4b1d65:L1259 tool","5a4b1d65:L1414 tool","5a4b1d65:L1427 agent","5a4b1d65:L1432 tool"],"by":["claude-code"]} -->

## F-build-2802 App-target Swift files can't be built on this Linux PC; swiftc -parse only checks syntax
AmikaPhone and AmikaShare Swift files need iOS frameworks. On Linux they are only syntax-checked with /opt/swift/usr/bin/swiftc -parse <files> (unverified); the compile is done by the macOS CI.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1052 tool","5a4b1d65:L1344 tool","5a4b1d65:L1413 agent"],"by":["claude-code"]} -->

## F-intent-2800 IntentDoor: a bare 'remember that' and non-item words in list add compose wrong turns
Tried: IntentActionsTests failed 4 issues: `plan(.remember, words: "remember that ") → .turn("Remember that that")` expected `.askBack`, and plan(.listAdd, words: "it", list: "shopping") → .turn("Add it to my shopping list") (unverified) expected `.askBack(IntentDoor.notAListItem)`. Worked: IntentDoor.swift appends a space to the fact so the opener is dropped, and refuses a thing matching HandsLists.notAnItem. Then IntentActionsTests and IntentDoorTests: 33 tests in 4 suites passed.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1369 tool","5a4b1d65:L1374 agent","5a4b1d65:L1375 tool"],"by":["claude-code"]} -->

## F-tools-2801 Python policy tests need the gate's venvs; bare python3 lacks aiohttp and fastapi
`python3 -m pytest -q tests/test_soul.py` in amika-brain/ failed with `ModuleNotFoundError: No module named 'aiohttp'`; the bridge's agent tests failed with `from fastapi.testclient import TestClient` / `ModuleNotFoundError: No module named 'fastapi'`. The .github/scripts tests (test_appstore_check.py, test_check_guards.py) and `python3 tools/soul_fixtures.py --check` do run outside the venvs (164 passed in 127.05s for the script tests). Let the gate cover the venv suites.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1155 tool"],"missed":["2026-12-18 known_failure"],"by":["claude-code"]} -->

## D-2804 Shared data never reaches her memory's learn call
Decision: on a turn that carried shared data (a link or text in her context), her learn call never queues or reads that exchange, at the turn's end, after a cut, or after a relaunch (BrainLearner.withholdExchange). The person's own words on that turn are learned as usual. The Mac gets a content-free reply line for that turn. The 'remember that' exception is gone.
Why: the lead's review of 050f522, MUST 2 (quoted in the ShareLearnTests.swift header: shared data never reaches her memory).
Rejected: learning a shared-data turn when the person says 'remember that' (learnsFrom), removed with its test.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1731 agent","5a4b1d65:L1738 agent","5a4b1d65:L1748 agent","5a4b1d65:L1778 agent","5a4b1d65:L1792 tool"],"by":["claude-code"]} -->

## D-2805 Names read from contacts are said back, never filed in her history
Decision: when a contact lookup finds several matches, she says the names so the person can pick; that line is name-free in her history and is never filed with a contact's name (the history reaches the Mac). Fewer than two plain names gives the name-free line.
Why: the lead's review of 050f522, MUST 1 (code comment in HandsCompose.swift: no name read from their contacts is filed in her history, because it reaches the Mac).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1629 agent","5a4b1d65:L1658 agent","5a4b1d65:L1690 agent"],"by":["claude-code"]} -->

## D-2806 Shortcuts and Health lines are errand results, not refusals
Decision: HandsShortcuts.result(_:) and PhoneHealth.result return an errand result: an opened Shortcut or a read is acted (filed as said, with the read's numbers not filed); only a failed open or read is refused.
Why: the lead's review of 050f522 (SHOULD 2): a successful line came back through act's 'failed' slot, so the turn read as refused and the raw text was filed as her own words.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1624 tool","5a4b1d65:L1639 agent"],"by":["claude-code"]} -->

## F-ci-2801 Preflight test counts shipped targets; a fifth target makes it five
After AmikaShare became a fifth shipped target, test_the_preflight_finds_each_way_a_privacy_manifest_can_be_missing in .github/scripts/test_testflight_workflow.py failed: `assert [None, None, None, None, None] == [None, None, None, None]`. Fixed by making the test expect five; the pytest then passed (21 passed).

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1482 tool","5a4b1d65:L1494 tool","5a4b1d65:L1514 tool"],"by":["claude-code"]} -->

## D-2807 hands-more review fixes: shared turns withheld from learning; ask first refused for share.receive; intent turns never ho
A turn with shared data (ShareInbox) is withheld from BrainLearner at keep (withholdExchange: learnOwed of the person's own words only, never her reply), across relaunch and cut; the Mac is filed ShareInbox.filedReply, never her reply. Rejected: a 'remember that' exception (learnsFrom), since the person's own words are learned anyway. AGENT.md: 'ask first' for phone ASK_AS_OFF tools (share.receive) is kept as off on parse, init and set, in agent_policy.py _kept and AgentPolicy.kept. An App Intent's turn never creates an ask-first hold (AgentHands.gate notTheirs: askInAmikaLine). shortcuts.run is held in a care episode (HandsVet.episodeHeld, shortcutHeldLine), also a held reply answered yes (AgentHands.episodeHeld). The iPhone Health string names only sleep, steps and heart rate and says it stays on this iPhone; the Watch's keeps 'your PC' because HeartRelay forwards Watch health_update to /health-context with Health Context on.
Why: Lead's Opus review of 050f522 (MUST 1-3, SHOULDs)

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-2808 Share withhold: awaited mark before the turn, sync store step at keep; 'Remember that X' learned from the person's words
Decision: The share withhold is awaited before the turn runs (BrainLearner.withhold), and the keep's store step runs in the keep callback (BrainLearner.withheldAtKeep). On a share turn her learn call reads the person's words only, with her reply left empty, so 'Remember that X' is still learned.
Why: the lead's re-review of c61a7a5 (MUST: the compile failure; a withhold that could leak after an app kill). Rejected: a Task-based withhold, which could leak the exchange after an app kill.

<!-- librarian {"since":"2026-12-18","evidence":["5a4b1d65:L2541 agent","5a4b1d65:L2584 agent","5a4b1d65:L2599 agent","5a4b1d65:L2547 agent"],"by":["claude-code"]} -->

## D-2809 App Intent replies leave nothing waiting for the next turn
Decision: An App Intent's reply that would leave a read-back, a confirm or a 'which one?' waiting for the person's next bare yes waits for nothing; she says so and the person asks in Amika instead (AgentHands.intentWaitsForNothing). Shared-content replies say she does not keep the shared item and never promises to remember it (ShareInbox.noteLead).
Why: the lead's re-review of c61a7a5 SHOULD: a bare yes in an intent turn could confirm an action the person did not see in Amika.

<!-- librarian {"since":"2026-12-18","evidence":["5a4b1d65:L2649 agent","5a4b1d65:L2688 agent"],"by":["claude-code"]} -->

## D-2810 Lead merge 9105af2: six conflicts resolved keeping both sides
Decision: merge origin/claude/epic-brown-wgr4lg (9105af2) into claude/v15-hands-more, with every conflict resolved keeping both sides' logic (brain.py message handler, conftest.py say(), app.py /talk, openamika_live.py __init__ and _message, test_backstop.py, docs/compile/REQUEST.md).
Why: each side added independent logic in the same hunks; the merge gate passed (exit 0) and Compile 50219643759 is green on c549a49.

<!-- librarian {"since":"2026-12-18","evidence":["5a4b1d65:L3004 agent","5a4b1d65:L3031 agent","5a4b1d65:L3129 agent","5a4b1d65:L3166 agent"],"by":["claude-code"]} -->

## F-build-2803 Compile fails when a Sendable closure reads a main-actor static, or when a closure ternary is ambiguous
Compile 50123170542 on 95f14ad failed on the apple job at PhoneHerMind.swift:242: the keep's Sendable closure read the main-actor static `learnsHisWords`. Fix: `nonisolated static let learnsHisWords = true` (b701917); Compile 50199658469 then went green. Earlier, Compile 50103800901 failed at PhoneModel.swift:2075 on an ambiguous ternary between two closures; fix: assign with if/else.

<!-- librarian {"since":"2026-12-18","evidence":["5a4b1d65:L2868 tool","5a4b1d65:L2876 agent","5a4b1d65:L2939 tool","5a4b1d65:L2810 agent"],"by":["claude-code"]} -->

## D-2811 shortcuts.run is one AGENT.md tool enforced on both devices, ask first by default
Decision: shortcuts.run is one AGENT.md tool (id `shortcuts.run`, label "Run your Shortcuts", default ask first), enforced on the Mac (Bridge ENFORCED_MAC, Swift enforcedMac) and on the phone (ENFORCED phone, enforcedPhone), since each device runs its own Shortcuts. It stays in WARN_ON, and the phone's Settings asks before it is set to on, like the Mac's, with the reworded warning "Set running Shortcuts to on? She still asks before each one, but a Shortcut can do anything it was built to do."
Why: the lead's ruling on the mac-hands merge conflict, where both branches defined shortcuts.run.
Rejected: not stated.
Not measured on a device or in a UI test.

<!-- librarian {"since":"2026-12-18","evidence":["5a4b1d65:L3352 agent","5a4b1d65:L3374 agent","5a4b1d65:L3435 agent","5a4b1d65:L3445 agent","5a4b1d65:L3498 agent","5a4b1d65:L3583 tool"],"by":["claude-code"]} -->

## D-2812 contacts.read gates the Mac's contact lookup in the Bridge
Decision: the Bridge's contact lookup (bridge/hands/imessage.py find_person and the names in recent) checks contacts.read. Off: no name is read. Ask first: a name is looked up only inside a call the person is asked about (a send's question, or a read that runs after a yes). contacts.read is on the Mac's enforced list in AgentPolicy.swift, agent_policy.py and agent_gate.py.
Why: review MUST 2 of 007cc07: the Mac route ignored contacts.read.
Default change: with messages.read on, reading by a contact's name now answers with CONTACTS_ASK until contacts.read is on or a number is given. The one existing test that assumed the old path was updated.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3665 agent","5a4b1d65:L3749 agent","5a4b1d65:L3750 agent","5a4b1d65:L3762 tool","5a4b1d65:L3808 agent","5a4b1d65:L3816 tool","5a4b1d65:L3834 tool"],"by":["claude-code"]} -->

## D-2813 A name errand goes to the Mac only if every tool it uses runs without asking
Decision: MacNeed.of (BrainChoice.swift) sends an order to the Mac only when every tool the order uses gates to run. A message or call to a name also uses contacts.read; a spoken number needs only compose.
Why: review MUST 2 of 007cc07: the Mac route ignored contacts.read.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3677 agent","5a4b1d65:L3678 agent","5a4b1d65:L3697 agent","5a4b1d65:L3708 agent"],"by":["claude-code"]} -->

## D-2814 Shared text that reads as crisis gets a fixed line and the flag path
Decision: shared text run through CrisisBackstop.matches gets the fixed line ShareInbox.careLine, never goes into her context or her model's words, and is treated as a flag for her care (SpeaksFirstPhone.turnRead flagged, needs-you quiet hour, the card when it is on in Settings).
Why: review SHOULD 3 of 007cc07 (shared text reads as crisis).

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3887 agent","5a4b1d65:L3895 agent","5a4b1d65:L3952 agent","5a4b1d65:L3976 agent","5a4b1d65:L4025 agent"],"by":["claude-code"]} -->

## D-2815 HandsShortcuts.order matches on the person's own words
Decision: HandsShortcuts.order searches the original string and takes group 1 directly; no index range is carried over from a lowercased copy.
Why: the review's note that 'İstanbul' changes length when lowercased (cross-session message, L3629). A new test with 'run my İstanbul İzmir shortcut' fails on the old code and passes on the new.
Rejected: mapping the range back from the lowercased string.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3629 tool","5a4b1d65:L3861 agent","5a4b1d65:L3882 agent","5a4b1d65:L3883 tool"],"by":["claude-code"]} -->

## D-2816 Contacts and Health lines stay in Chat; PRIVACY.md says so
Decision: the which-one contact line and the Health line stay in Chat's cache; PRIVACY.md says so and says the Mac's contact lookup is under the same switch. docs/MAC_HANDS.md has matching notes.
Why: the review said either file the line in Chat or say so in PRIVACY.md; the PRIVACY route was taken.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3629 tool","5a4b1d65:L4002 agent","5a4b1d65:L4018 agent"],"by":["claude-code"]} -->

## D-2817 Wait for the lead to take batch48 before merging
Decision: hold the merge of the lead until the lead branch takes batch48; the trial merge in a scratch worktree showed seven conflicts.
Why: the lead branch had not taken batch48 ("The lead branch hasn't taken batch48 yet; it moves once batch48's Compile is green."). The lead took it at e53dd4cf and the merge was done then.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4035 agent","5a4b1d65:L4048 tool","5a4b1d65:L4147 tool","5a4b1d65:L4153 agent"],"by":["claude-code"]} -->

## F-build-2804 agent_cases.json is generated from AgentPolicy
After changing the Mac's or phone's AGENT.md tool list, run `python3 tools/soul_fixtures.py` then `python3 tools/soul_fixtures.py --check` (prints ok). agent_cases.json is generated, not hand-edited.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3788 agent","5a4b1d65:L3789 tool","5a4b1d65:L4201 tool"],"by":["claude-code"]} -->

## F-ci-2802 Compile dispatch via gh api works
Dispatch: `gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/dispatches -f ref=claude/v15-hands-more` returned no error; the run id was read from `repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/runs?branch=claude/v15-hands-more&per_page=1` (run 50433332945 on abc6bcb1b, completed success).

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4280 agent","5a4b1d65:L4281 tool","5a4b1d65:L4307 tool"],"by":["claude-code"]} -->

## F-hands-2800 Bridge /hands/call without session and origin is refused, not errored
A test that posted {"name": "messages_send", "arguments": {...}} with no session or origin got status 'refused' with text '...me yourself.' instead of 'error' with the contacts-off line: `assert ('refused', '...me yourself.') == ('error', "I ...in Settings.")`. Fix: send "session": "s1", "origin": "voice" and a "text" such as "text Robin hi".

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3814 agent","5a4b1d65:L3816 tool","5a4b1d65:L3832 agent","5a4b1d65:L3834 tool"],"by":["claude-code"]} -->

## F-merge-2800 Merging batch48 into hands-more: seven conflicts, union resolution
Merging the lead (batch48, then e53dd4cf) into claude/v15-hands-more conflicted in AgentPolicy.swift, agent_cases.json, RouteMirrorTests.swift, PhoneHands.swift, agent_policy.py, test_soul.py and agent_gate.py. Resolved as a union of both sides' rows: Mac enforced list is the lead's plus contacts.read; the phone's list is ours. A Python replace missed the last DEFAULTS row (news.today) in agent_gate.py; check the DEFAULTS by grep after resolving.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4048 tool","5a4b1d65:L4155 tool","5a4b1d65:L4168 agent","5a4b1d65:L4179 agent","5a4b1d65:L4180 agent"],"by":["claude-code"]} -->

## F-tools-2802 check_all.sh took about 30 minutes in a background run
The full gate was run in the background with a 7200000 ms timeout and read in 10-minute sleeps. It finished with exit 0 after about 30 minutes: AmikaCore swift test 3649 tests in 660 suites (1 known issue), Bridge pytest 4304 passed, amika-brain 4511 passed.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4232 agent","5a4b1d65:L4240 agent","5a4b1d65:L4245 tool","5a4b1d65:L4262 tool"],"by":["claude-code"]} -->

## R-2800 Lead: push with [skip ci], then one Compile when at most one is running
The lead's instruction to workers: "Gate: check_all.sh takes over 30 min, so give it a long timeout. Push with [skip ci], then ONE Compile when at most one is running. End with your report as your final message."

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3629 tool"],"by":["claude-code"]} -->

## D-2818 messages_with: a read by a contact's name is held for a yes under contacts.read
Decision: With messages.read on and contacts.read at ask first, messages_with by a name is held and asked about: "Want me to look Sam up in your contacts and read your messages with them? Say yes and I will." A yes looks the name up and reads. A no, a flagged turn, another source's yes, a late yes, or Delete All looks nothing up. A number or an address needs no lookup. Implemented as Tool.also_uses, a second AGENT.md door a call goes through, decided by its arguments.
Why: The lead's review of abc6bcb1, SHOULD 1: a read by name was refused (CONTACTS_ASK) instead of asked about.
Rejected: refusing the read outright.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4343 agent","5a4b1d65:L4349 agent","5a4b1d65:L4364 agent","5a4b1d65:L4402 agent","5a4b1d65:L4409 agent","5a4b1d65:L4424 agent","5a4b1d65:L4499 agent"],"by":["claude-code"]} -->

## D-2819 Recent conversations never say a number or address
Decision: messages_recent never says a number or an address, in the spoken line or in the data sent to her brain. Someone not in contacts is "a number not in your contacts" or "an address not in your contacts"; several are counted ("three from people you haven't saved"). With contacts.read off, nobody is named.
Why: The lead's review of abc6bcb1, SHOULD 2: "Recent conversations read raw phone numbers aloud (around lines 233–244). Never read a number aloud."
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4343 agent","5a4b1d65:L4432 agent","5a4b1d65:L4433 tool","5a4b1d65:L4499 agent"],"by":["claude-code"]} -->

## F-hands-2801 A messages_send in the same Hands host is refused after an untrusted messages read
After a messages read of untrusted content, the session is tainted, so a messages_send in the same Hands host returns status `refused`, not `held`. The test test_contacts_ask_first_holds_a_read_by_name_and_asks failed with `AssertionError: assert ('refused' == 'held'`. Fix: the send is tested on its own host (a new ctx_for host), since the read taints the session.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4397 tool","5a4b1d65:L4401 agent","5a4b1d65:L4402 agent","5a4b1d65:L4404 tool"],"by":["claude-code"]} -->
