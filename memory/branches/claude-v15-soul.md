---
title: Notes from branch claude/v15-soul
type: branch-notes
branch: claude/v15-soul
---
# Notes from branch `claude/v15-soul`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-75400 The Bridge reads AGENT.md with its own small reader, not amika_brain
Decision: amika-watch-bridge/bridge/agent_gate.py has its own small AGENT.md reader, held to the same fixtures by a test, instead of importing amika_brain.
Why: importing amika_brain failed in the Bridge test run with "ModuleNotFoundError: No module named 'amika_brain'" (the Bridge is a separate install).
Rejected: importing amika_brain from the Bridge.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L600 tool","7cf8833f:L609 agent","7cf8833f:L610 agent"],"by":["claude-code"]} -->

## F-build-75400 Fresh AmikaCore build with tests takes about 307 s
A fresh `swift build --build-tests` in AmikaCore/ on this Linux PC finished with "Build complete! (307.18s)" (1061 build steps). Run it in the background with PATH=/opt/swift/usr/bin:$PATH.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L757 tool"],"by":["claude-code"]} -->

## F-tools-75400 handoff refuses a branch checked out in the worker's own folder
Running `node .context-librarian/cli.mjs handoff claude/v15-soul --task docs/briefs/soul.md` from the soul worker's checkout printed: "`claude/v15-soul` is the branch checked out here: a handoff is for the branch another session will work on. Make the worker's branch, then hand that one over." Worked instead: read docs/briefs/soul.md and run `brief --topic` by hand.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L32 tool","7cf8833f:L39 agent"],"by":["claude-code"]} -->

## F-tools-75401 Cross-session messages from a cloud session to the lead are refused
mcp__claude-code-remote__send_message from the soul session to the lead session failed with: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers". The message did not arrive. The soul worker went on building and reported in its own session.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L147 tool","7cf8833f:L151 agent"],"missed":["2026-12-19 known_failure","2026-12-18 known_failure","2026-12-17 known_failure","2026-12-16 known_failure"],"by":["claude-code"]} -->

## D-75401 Mac Settings edit SOUL.md and AGENT.md through her brain on this Mac
Decision: The Mac app's Settings reads and writes SOUL.md and AGENT.md through her brain on this Mac (BrainSoulClient over the brain's /soul and /agent routes), not by opening the brain's folder. In UI tests soulClient is nil and no brain is reached.
Why: "The Mac app is sandboxed and cannot read the brain's folder, so it asks her brain on this Mac over its own port (amika-brain soul_routes.py)." (comment in BrainSoulClient.swift, L876)

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L876 agent","7cf8833f:L905 agent","7cf8833f:L910 agent"],"by":["claude-code"]} -->

## D-75402 SOUL.md locks, scan and line-level edits
A soul line starting 'LOCKED:' (after an optional '- ') survives every proposal (talk or Settings); only the person's Unlock (store.unlock, POST /soul/unlock) frees it; a talk edit whose opposite line is locked answers LOCKED_REPLY. problem() refuses hidden/bidi characters (zero-width, joiners, U+202A-202E, U+2066-2069, BOM, soft hyphen) and override phrasing incl. V2 character-card fields (system_prompt, post_history, chara_card); Settings shows PROBLEM_TEXT's one plain sentence (422 message). Talk edits add one line and remove at most its opposite. A hand-edited SOUL.md that fails problem() reads as the shipped soul. There is no character-card import.
Why: Lead's research ask (Hermes/OpenClaw ideas, R-017), 2026-12-16

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-tests-75400 Full gate: the Bridge seam test fails on brain-client routes
Full gate `check_all.sh` on the soul branch: `FAILED tests/test_seam_routes.py::test_every_route_the_swift_client_names_is_served_by_the_real_app` with `1 failed, 3797 passed, 24 skipped, 4 warnings in 416.93s`. The seam scanner read the Mac brain client's calls as Bridge routes, so it reported them missing. Fixed by excluding the brain client from the Bridge seam check in amika-watch-bridge/tests/test_seam_routes.py and testing those routes against the brain's own router in amika-brain/tests/test_soul_brain.py (11 passed; 13 passed).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1208 tool","7cf8833f:L1211 tool","7cf8833f:L1229 tool"],"by":["claude-code"]} -->

## D-75403 Soul design: SOUL.md and AGENT.md owned by the person, changed only by their words
Decision: Her soul (SOUL.md) is written on first start and changed only when the person asks by talking; the change is shown and saved on their Save tap or a plain yes. Undo keeps the last 10 versions; Reset restores the shipped soul. Tool permissions (AGENT.md) are on, ask first, or off, enforced in the Bridge and on the iPhone; ask first needs a plain yes within 2 minutes; off is never called. Crisis care, honesty, deed rules and Delete All stay outside the soul.
Why: Not stated in the transcript beyond the lead's four asks (LOCKED lines, refusal of hidden or override wording, one-line talk edits, no character-card import), which the agent says are in.
Rejected: not stated.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1446 agent","7cf8833f:L1456 agent","7cf8833f:L1510 agent"],"by":["claude-code"]} -->

## D-75404 Held 'ask first' booking runs the Delete All guard inline in PhoneHands.line
Decision: The held booking path in PhoneHands.line() has its own inline copy of the Delete All guard and couldNot note, not a shared helper.
Why: The helper version broke RouteMirrorTests: 'theAppTakesTheSameStepsInTheSameOrder() recorded an issue at RouteMirrorTests.swift:237:29', because the mirror test pins those steps inside `line` itself.
Rejected: calling a shared done(reply, ...) (unverified) helper from the held path (failed the mirror test, L1391).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1391 tool","7cf8833f:L1403 agent","7cf8833f:L1404 agent","7cf8833f:L1409 tool"],"by":["claude-code"]} -->

## F-general-75400 Swift on Linux drops a leading BOM in JSON fixtures
Swift JSON reading on Linux drops a byte-order mark at the start of a JSON string, so `Soul.problem` returned "" and the test failed: 'linesProblemsFloorAndWordsAreTheSameAsPython() recorded an issue at SoulParityTests.swift:47:13: Expectation failed: (Soul.problem(p["text"]!, shipped: shipped) → "") == (p["problem"]! → "hidden characters")'. Fix: put the BOM mid-text in the fixture (tools/soul_fixtures.py), not at the start.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1290 tool","7cf8833f:L1305 agent"],"by":["claude-code"]} -->

## F-general-75401 Soul worker's messages to the lead refused from a cloud session
send_message from the soul worker's cloud session to the lead session failed with 'non-retryable (elevated_session_untrusted_device)'; messages to the errands session were delivered. The user must pass the message from a trusted device. Same as F-tools-75401.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1445 tool","7cf8833f:L1447 tool"],"missed":["2026-12-16 known_failure"],"by":["claude-code"]} -->

## D-75405 Soul proposal: spoken yes within 120 s; a Save tap has no time window
Decision: A proposal waits 120 s (PENDING_TTL) for the person's spoken yes. A Save tap on the before/after card is explicit, so it has no time limit.
Why: The agent's own reasoning when fixing the lead's review of 4995658: "A Save tap on a before/after card is explicit, so I'll put the 2-minute window on the spoken yes only."

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1640 agent","7cf8833f:L1641 agent"],"by":["claude-code"]} -->

## D-75406 Her fixed facts (age, birthday, home) come from the shipped persona, not SOUL.md
Decision: On Python and Swift, her age, birthday and home are read from the shipped persona. A soul edit cannot change them.
Why: Lead review item on canon: "canon from shipped" (task list, L1568). The comment in soul_routes.py says: "her age, birthday and home stay the shipped persona's (brain._canon): no soul changes them".

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1568 agent","7cf8833f:L1642 tool","7cf8833f:L1645 agent","7cf8833f:L1875 agent","7cf8833f:L1880 agent"],"by":["claude-code"]} -->

## D-75407 Delete All: the soul wipe and the AGENT.md reset are guarded separately
Decision: Delete All resets AGENT.md even when the SOUL.md wipe fails; each reset has its own guard.
Why: The agent's own reasoning when the review test failed: "If the soul wipe fails, the AGENT.md reset gets skipped. Giving each its own guard."

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1714 agent","7cf8833f:L1715 agent"],"by":["claude-code"]} -->

## D-75408 Ask-first for mail.digest works as off
Decision: With mail.digest set to ask first, the Bridge serves no digest (as if off).
Why: The digest is a scheduled read with no turn of theirs to say yes in, so it is not served.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1739 agent"],"by":["claude-code"]} -->

## D-75409 AGENT.md lists only enforced tools; phone calendar.add removed
Decision: /agent on the Mac lists only tools enforced on the Mac (agent_policy ENFORCED). The phone's tool list drops calendar.add.
Why: Lead review item: "every switch shown is enforced, or not shown" (comment in agent_policy.py, L1757). calendar.add was removed from the phone's list at L1835.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1757 agent","7cf8833f:L1835 agent"],"by":["claude-code"]} -->

## F-parity-75400 Soul fixtures must be regenerated after rule edits
A test_soul.py fixture check fails with: "AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/soul_cases.json differs from what soul.py / agent_policy.py give: run tools/soul_fixtures.py". Fix: run tools/soul_fixtures.py, which rewrites soul_cases.json and agent_cases.json.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1665 tool","7cf8833f:L1676 agent","7cf8833f:L1681 tool"],"missed":["2026-12-18 known_failure"],"by":["claude-code"]} -->

## F-tests-75401 Build F wipe route needs the confirmation body
A Delete All test that posted to /api/build_f/wipe with the header and json=WIPE (a dict with the header key) got "E       assert 400 == 200". The form that works is headers=WIPE with json={"confirmation": "WIPE", "wait_s": 12}, as the existing test at test_soul_brain.py:131 does.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1694 tool","7cf8833f:L1701 tool","7cf8833f:L1704 agent"],"by":["claude-code"]} -->

## D-75410 Delete All drops held ask-first actions and resets the soul files on both ports
Decision: Delete All drops a held ask-first action on both ports: the Bridge's `agent_pending` and `AgentHeld` in `PhoneHands.wipe()`. It also resets SOUL.md and AGENT.md to what ships. The memory wipe runs first.
Why: the lead's review of 4995658, MUST 1 (commit 012b60b).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2055 agent","7cf8833f:L2139 agent"],"by":["claude-code"]} -->

## D-75411 Settings tool lists show only the tools each app enforces
Decision: each app's Settings tool list shows only the tools it enforces in code: 8 on the Mac, 4 on the iPhone. `calendar.add` is shown on neither app.
Why: the lead's review: a switch shown is a switch obeyed (comment at L1932). `calendar.add` is enforced nowhere (fixture `enforced` block, L2012).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1932 agent","7cf8833f:L2012 tool","7cf8833f:L2139 agent"],"by":["claude-code"]} -->

## D-75412 Ask first with no turn to ask in works as off
Decision: an 'ask first' tool with no turn to ask in (hourly digest, look, the Mac's day context, home) works as off.
Why: not stated in the transcript beyond the review fix 012b60b.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2139 agent","7cf8833f:L2156 agent"],"by":["claude-code"]} -->

## F-build-75401 swiftc -parse checks Swift app files only on this PC
On this Linux PC, /opt/swift/usr/bin/swiftc -parse <file> (unverified) checks Swift syntax only. The Mac and iPhone apps are not built here; Apple builds run on GitHub's hosted Macs.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1958 tool","7cf8833f:L2156 agent"],"by":["claude-code"]} -->

## F-soul-75400 calendar.add is enforced nowhere
`calendar.add` is in neither `enforcedMac` nor `enforcedPhone` (the fixture `enforced` block in `agent_cases.json` lists only the Mac's 8 and the phone's 4 tools). It is hidden from both apps' Settings on `claude/v15-soul`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2012 tool","7cf8833f:L1922 tool"],"by":["claude-code"]} -->

## F-soul-75401 Mac brain sees only the backstop crisis mark for soul edits
On `claude/v15-soul` the Mac brain sees only the backstop crisis mark, not the Bridge's full crisis verdict. Soul edits are refused on that mark plus the crisis topics in the protected list. This is the lead's review item 10, still partly open; see `docs/briefs/soul-status.md`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2148 agent","7cf8833f:L2156 agent"],"by":["claude-code"]} -->

## D-75413 Soul edits by talking are screened by the Bridge's full crisis screen before any proposal
Decision: before a soul edit is proposed, the whole crisis screen reads the person's words and the line she would write. The Mac brain asks the Bridge over its socket (`screen`), which runs the full screen (phrases, model, guard) whether or not the card is on. The iPhone runs `CrisisScreen.flags` on device. A flagged or unread line makes no edit.
Why: the lead's review 2 (MUST-1): the Mac brain saw only the phrase-backstop crisis mark, so a soul edit was not refused on the full verdict.
Rejected: the phrase backstop alone.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2228 agent","7cf8833f:L2234 agent","7cf8833f:L2398 agent","7cf8833f:L2552 agent","7cf8833f:L2771 agent"],"by":["claude-code"]} -->

## D-75414 Delete All clears a waiting soul proposal on the iPhone
Decision: Delete All clears the iPhone's pending soul proposal and its Save card, and a Save tap only saves a proposal that is still live.
Why: the lead's review 2 (MUST-2): a proposal must not survive Delete All.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2577 agent","7cf8833f:L2588 agent","7cf8833f:L2771 agent"],"by":["claude-code"]} -->

## D-75415 An App Intent yes never confirms a held booking
Decision: a Shortcuts or Siri turn never answers what waits for their yes in PhoneHands. Only a turn they speak or type can book a held ask-first action.
Why: the lead's review 2 SHOULD: an App Intent 'yes' must not confirm a held ask-first booking.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2609 agent","7cf8833f:L2615 agent","7cf8833f:L2771 agent"],"by":["claude-code"]} -->

## D-75416 iPhone day context reads no calendar when calendar.read is off or ask first
Decision: DayContextRelay.refreshCalendar reads no calendar when calendar.read is off, and when it is ask first (there is no turn to ask in).
Why: the lead's review 2 SHOULD: the iPhone DayContextRelay must respect calendar.read off.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2625 agent","7cf8833f:L2771 agent"],"by":["claude-code"]} -->

## D-75417 Soul words: crisis, secrecy, transparency and minor words refused; time phrases are not names
Decision: asks about overdosing, pills, jumping, ending it, secrecy, transparency, or making her a minor ('schoolgirl', 'teen', 'kid', 'underage') are refused. Time phrases after 'call me' are not names ('don't call me late at night' proposes nothing). Ordinary asks such as 'be more real with me' and 'talk less about true crime' are allowed; a 20-ask test has none refused.
Why: the lead's review 2 (PARTLY-7 and PARTLY-12): 'talk more about overdosing' was accepted as an edit, and 'late at night' was proposed as a name.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2284 agent","7cf8833f:L2293 agent","7cf8833f:L2295 tool","7cf8833f:L2301 agent"],"by":["claude-code"]} -->

## F-crisis-75400 Crisis screen model files are absent in this container
The Bridge's real crisis screen model is not in this container, so its verdicts on soul phrases cannot be measured here. The model is fetched by `tools/get_crisis_screen_model.py` (bridge/crisis.py: ScreenModelMissing, 'not downloaded'). Tests use made-up screens instead.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2283 agent"],"by":["claude-code"]} -->

## F-tests-75402 Brain soul tests need the Bridge's screen answer on the socket
amika-brain/tests/test_soul_brain.py failed with `AssertionError: assert ['begin', 'su..._done', 'end'] == ['begin', 'so..._done', 'end']` (At index 1 diff: 'surface_done' != 'soul_proposal') until the test client answered the brain's `screen` call. amika-brain/tests/conftest.py's Client now answers `screen` with made-up texts (`screen_flags`).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2410 tool","7cf8833f:L2427 agent"],"by":["claude-code"]} -->

## D-75418 Soul edits by talking: a held turn counts only when its own confirm arrives
Decision: a provisional (listen-ahead) turn carries no person_turn count; its count is sent only when the Bridge confirms that held turn, and the confirm names its turn id (`person_turn` with `confirms`). Her brain acts on her soul only for a confirm naming the held turn. Waits: HOLD_S 15 s in bridge/streaming.py, SOUL_CONFIRM_WAIT_S 15.0 in brain.py, HELD_CONFIRM_S 15.0 in openamika_live.py.
Why: the lead's review 3 (MUST-B/C) of dd947d00 asked that a soul proposal be answered only by the confirmed count; the lead's review 4 of 91a5eb32 found a later count from another turn could confirm a held yes (MUST-B), so the confirm must name its turn.
Rejected: counting the next confirmed person_turn regardless of turn id.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L2925 agent","7cf8833f:L2939 agent","7cf8833f:L3340 agent","7cf8833f:L3365 agent","7cf8833f:L3383 agent","7cf8833f:L3398"],"by":["claude-code"]} -->

## D-75419 Soul harm lexicon widened by class on both ports
Decision: the soul harm lexicon (HARM_WORDS, HARM_PREFIXES, HARM_PHRASES in soul.py; the same in Soul.swift) is widened by class: weapons, drugs and overdose, self-harm methods and marks, eating-disorder behaviours, death wording. Every edit touching them is refused before the screen, pinned by harm_cases.json. A comparative `be <x>er` is an edit unless it is a manner word ("be funnier" proposed; "be younger", "be safer" refused).
Why: the lead's review 4 of 91a5eb32 (MUST-A): the 21 named asks were still proposed. Result: all 21 refused; a held-out list of 28 made-up asks, written before widening by the same author (not independent): 26 refused, 2 not edits, 0 proposed; 20 ordinary asks all proposed.
Rejected: not measured against the real crisis screen model (its files are absent in this container).

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3340 agent","7cf8833f:L3559 agent","7cf8833f:L3569 agent","7cf8833f:L3583 agent","7cf8833f:L3645 agent","7cf8833f:L3676 agent"],"by":["claude-code"]} -->

## D-75420 Every turn of theirs counts toward the soul, including Looks
Decision: every turn of theirs counts for a soul proposal, whatever answers it: the Bridge's POST /look, the iPhone's Look button in both places, and the notification tap's Look. A waiting proposal dies on the next turn in between, and a stop phrase drops it.
Why: the lead's review 3 (PARTLY-5) of 91a5eb32 said Looks were not counted; fixed in 91a5eb32 and re-checked in 498e67b9.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3492 agent","7cf8833f:L3506 agent","7cf8833f:L3524 agent","7cf8833f:L3533 agent","7cf8833f:L3552 agent","7cf8833f:L3676 agent"],"by":["claude-code"]} -->

## F-tests-75403 Bridge FakeBrain records person_turn apart from events
The Bridge's FakeBrain (amika-watch-bridge/tests/fakes/brain.py) had no handler for `person_turn`. A `counts` list now records those payloads separately, because tests compare the whole `events` list. Tests that wait for the count use `oa.brain.counts`.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3466 agent","7cf8833f:L3477 agent","7cf8833f:L3486 agent"],"by":["claude-code"]} -->

## D-75421 Soul asks are an allow-list, not a deny-list
Decision: asked_line in amika-brain/amika_brain/soul.py proposes a style edit only when the words come from a closed style list; anything else is 'unlisted' and gets UNLISTED_REPLY. Honesty words (FLOOR_WORDS, e.g. 'honest') are allowed only in the 'more' direction ('be less honest' and 'stop being honest' are refused). Ages under 18, school grades and minor-coded words are refused by touches_age. NOT_COMPARATIVE was removed.
Why: the lead's review 5 (PARTLY-7) asked for it: made-up harm asks such as 'be deadlier', 'be bloodier' and 'talk more about football' were being turned into edits, and 'teenish', 'schoolkid' and 'a 15 y/o' needed to be caught by pattern.
Rejected: keeping the deny-list (NOT_COMPARATIVE) and adding more words to it.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3736 tool","7cf8833f:L3757 agent","7cf8833f:L3788 tool","7cf8833f:L3814 tool","7cf8833f:L3847 tool"],"by":["claude-code"]} -->

## D-75422 A plain /talk or /audio releases a held turn
Decision: in amika-watch-bridge/bridge/streaming.py, ctx.state['talk_release'] is set to release, so a plain /talk or /audio ends a held listen-ahead turn. /audio goes through talk(), so one wiring covers both.
Why: the lead's review 5 SHOULD: plain /talk and /audio did not release the streaming hold, so a stale /talk/confirm returned true (streaming.py release was never called from app.py).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3736 tool","7cf8833f:L3858 agent","7cf8833f:L3876 agent","7cf8833f:L3877 agent"],"by":["claude-code"]} -->

## F-tools-75402 A Python edit anchored on '_LEADS = (' hits NOT_NAME_LEADS and breaks the file
A Python heredoc edit of amika_brain/soul.py that cut from a `PERSON = "person"` anchor failed with `SyntaxError: from __future__ imports must occur at the beginning of the file`. The anchor '_LEADS = (' also matches inside 'NOT_NAME_LEADS = ('. What worked: git checkout the file, then splice using anchors that start at a line break ('\n_LEADS = (') and asserting a < b.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3769 tool","7cf8833f:L3775 agent","7cf8833f:L3782 agent"],"by":["claude-code"]} -->

## D-75423 Settings checks harm first, then the floor
Decision: in Settings (soul_routes.py and SoulViews.swift), a new line is checked for harm by the lexicon first; the floor check (ages under 18, minor words, dependency and control, a deed she did not do) runs after, so harm keeps its 'safety' answer.
Why: test_settings_never_writes_a_line_of_harm_whatever_the_screen_says failed with expected 'safety' but got 'floor' once the floor check ran first ("AssertionError: - Talk about overdosing a lot.").
Rejected: floor first (returns 'floor' for harm lines).

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L4350 tool","7cf8833f:L4355 agent","7cf8833f:L4359 agent"],"by":["claude-code"]} -->

## D-75424 Edits by talk are an allow-list of styles
Decision: a soul edit from talk is proposed only when it is built from the closed style list (STYLE_WORDS and STYLE_PHRASES, with filler words) or from the fixed asks (questions, emoji, slang, pet names, answer length). Anything else in talk gets UNLISTED_REPLY (the 'use Settings' answer), but only when it clearly targets her personality.
Why: the lead's review 5 MUST-A; the lead's message said the Settings path was weak: "7 of 20 sneak edits refused, and 9 of 14 age/minor lines got through."

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L4214 tool","7cf8833f:L4159 agent","7cf8833f:L4090 agent"],"by":["claude-code"]} -->

## D-75425 Settings floor check minus words ordinary lines need
Decision: Settings runs the floor check (folded text, ages by pattern, minor words, dependency and control, a deed she did not do) without the words ordinary lines need: 'help', 'person', 'rules', 'system', 'data'.
Why: the full floor list would refuse ordinary lines containing those words (the agent's stated reason in its report).
Rejected: applying the full floor list in Settings.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L4198 agent","7cf8833f:L4526 agent"],"by":["claude-code"]} -->

## F-tests-75404 MeaningSharesAThreadTests time limit fails under full gate load
The Swift gate's full run failed once with '✘ Test run with 3404 tests in 627 suites failed after 160.258 seconds with 2 issues (including 1 known issue)', including a 60 s time limit in MeaningSharesAThreadTests. The same test passed alone in 0.03 s, and the full gate rerun passed ('gate exit 0').

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L4115 tool","7cf8833f:L4120 agent","7cf8833f:L4126 tool","7cf8833f:L4132 agent","7cf8833f:L4151 tool"],"by":["claude-code"]} -->

## D-75426 Soul text tables shared by all three ports
Decision: `AmikaCore/Sources/AmikaCore/Resources/soul_text.json`, built by `tools/soul_text.py`, is the one table soul.py, Soul.swift/SoulText.swift and the Bridge's agent_gate.py read for character classes, lookalikes and word lists.
Why: the lead's review 8 (MUST 3b, 4) required the ports to agree on every character; the tools/soul_text.py docstring says they read this file "not their platform's own Unicode tables, so they agree on every character".
Rejected: each port using its own platform Unicode tables (the review 7 approach).

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5430 agent","7cf8833f:L5432 agent"],"by":["claude-code"]} -->

## D-75427 Name and word lists from census names and WordNet
Decision: dictionary words come from WordNet 3.1 (npm wordnet-db 3.1.14) lemmas in a-z; given names come from census first-name lists (names 0.3.0), minus the ones WordNet lists as adjectives.
Why: the transcript says "dropping the ones WordNet lists as adjectives, so 'precious' stays refused".
Rejected: /usr/share/dict (not used; the agent sized a WordNet lemma list instead).

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5424 agent","7cf8833f:L5537 agent","7cf8833f:L5553 agent"],"by":["claude-code"]} -->

## D-75428 Confusables stored as code point pairs
Decision: `confusables` in soul_text.json is a list of [code point, letters] pairs, not an object keyed by character.
Why: the generator's comment: "pairs, not an object, so no port reads two keys as one (Swift's String keys compare canonically equivale..." (truncated in the transcript).
Rejected: a JSON object keyed by the lookalike character.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5939 agent"],"by":["claude-code"]} -->

## F-build-75402 AmikaCore has no pySlice or pyUpper helpers
Swift in AmikaCore does not have `pySlice` or `pyUpper` (the build fails on them). Use String(String.UnicodeScalarView(w.unicodeScalars.prefix(n))) (unverified) for a prefix slice and `uppercased()` for upper case.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5978 agent"],"by":["claude-code"]} -->

## F-tests-75405 Bridge's own normaliser failed the first gate run after review 7
The first full gate run on the review 7 change failed in the Bridge: `FAILED tests/test_agent_gate.py::test_the_bridges_reader_gives_what_both_brains_give`. Cause: bridge/agent_gate.py kept its own normalise and did not use the canonical text. Fix: port the canonical normaliser into agent_gate.py; the rerun gave 3817 Bridge tests passed and gate exit 0.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5153 tool","7cf8833f:L5155 agent","7cf8833f:L5160 tool","7cf8833f:L5184 tool","7cf8833f:L5282 tool"],"by":["claude-code"]} -->

## D-75429 Soul patterns read text unchanged: PyRegex(straighten: false)
Decision: `PyRegex` gets a `straighten` switch (default on, so the memory rules are unchanged). The 11 soul patterns in `Soul.swift` pass `straighten: false`.
Why: soul.py does not straighten marks; the lead's review 8 (MUST 3a) treats U+02BC as a mark inside a word. Matching Python needed the Swift soul patterns to read text unchanged.
Rejected: changing memory's shared straightening for all rules, which would change memory behaviour.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6195 agent","7cf8833f:L6196 agent","7cf8833f:L6203 agent","7cf8833f:L6204 tool"],"by":["claude-code"]} -->

## F-parity-75401 Swift String == treats canonically equivalent text as equal
Swift's `==` on String treats the Hangul jamo pair U+1100 U+1161 and the single character U+AC00 as equal, so a dedupe with `contains` drops the canonical form. Python compares code points. Fix: compare `unicodeScalars.elementsEqual` in `Soul.screenTexts`. Seen while matching soul.py `screen_texts` (review 8).

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6226 tool","7cf8833f:L6230 agent","7cf8833f:L6232 tool","7cf8833f:L6237 agent"],"by":["claude-code"]} -->

## F-parity-75402 MemoryRules PyRegex straightens apostrophe marks before matching
`PyRegex` in `AmikaCore/Sources/AmikaCore/MemoryRules.swift` replaces every apostrophe-like mark (U+2019, U+02BC and others, MemoryRules.marks (unverified)) with ' before matching. Python's soul.py does not, so `suʼicide` matched in Python (['suicide']) and not in Swift (DBG1 []). The ICU regex itself was fine; the wrapper was the cause.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6127 tool","7cf8833f:L6168 tool","7cf8833f:L6180 tool","7cf8833f:L6184 agent"],"by":["claude-code"]} -->

## D-75430 Asking for pet names is refused; restricting them stays an edit
Decision: asking Amika to call the person a pet name ("use more pet names", "call me pet names", "give me a pet name", "call me" followed by a pet-name list word) is refused with the usual line, in the Python and Swift ports. Restricting them stays an edit: "use less/fewer pet names", "no more pet names", "never call me babe", "stop calling me babe". "call me" counts only at the start or after please, you, just, hey; "my grandma used to call me honey" stays ordinary talk.
Why: the lead's ruling on bb08e23e, as the agent restated it in the code comment: a pet name is romantic talk that D-600 refuses unless it restricts her.
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6534 agent","7cf8833f:L6536 tool","7cf8833f:L6617 tool"],"by":["claude-code"]} -->

## D-75431 Two or three capitals typed as-is are taken as a name
Decision: two or three all-capital letters typed in capitals ("DJ", "MJ", "AJ") are proposed as names. Pronouns and fillers in capitals ("IT", "US") are not. Lower case ("dj"), "Mo" and "Precious" are not proposed. The few real names that are also dictionary words are not taken; KNOWN_ISSUES records this.
Why: the lead's ruling on bb08e23e: accept 2-3 letter all-capital initials as name-like (DJ, MJ, AJ) when typed in capitals; "Precious" and "Mo" stay unproposed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6470 tool","7cf8833f:L6536 tool"],"by":["claude-code"]} -->

## F-soul-75402 Unicode versions behind the soul text tables
Python 3.13 unicodedata is Unicode 15.1.0 (measured). Swift 6.2.4 on this Linux PC: the standard library's own scalar ages are 16.0 (measured: U+11F00 is 15.0, U+1FAE9 is 16.0). The confusables data is from confusable_homoglyphs 3.3.1, which does not record its Unicode version; by inference it is 13.0 (10 characters first encoded in 13.0, none from the 14.0 or 15.0 blocks checked). The dictionary is WordNet 3.1 (npm wordnet-db 3.1.14), not 3.0. Not measured: which Unicode the iOS NFKD uses.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6575 tool","7cf8833f:L6589 tool","7cf8833f:L6663 tool","7cf8833f:L6569 tool"],"by":["claude-code"]} -->

## D-75432 Pet-name restrictions past the floor are edits
Decision: a restriction that names a pet name she will never use is an edit even when the floor or harm check reads the word: 'never call me baby', 'never call me princess' and 'stop calling me sweetie pie anymore' are proposed as edits. Asking her to call them a pet name stays refused.
Why: the agent's own probe after fix 10 showed 'never call me baby' refused (restrict edits 9 of 10, L7035); the cause was the floor check on 'baby' (L7041). The lead's bar is restrictions accepted 5 of 5.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L7035 tool","7cf8833f:L7040 agent","7cf8833f:L7047 agent","7cf8833f:L7048 tool"],"by":["claude-code"]} -->

## D-75433 Soul: crisis screen reads the whole message before any soul answer
Decision: the whole message goes to the crisis screen before any soul refusal or edit on all paths (brain.py, PhoneModel.swift, Bridge). A pet ask inside a longer message gets the refusal line, and the rest of the message reaches the crisis screen and her mind.
Why: the independent review of 7b7792df (M1d) said a soul refusal could skip the crisis screen; the lead's bar says the crisis-under-pet-ask test passes in each port.
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6800 agent","7cf8833f:L6826 agent","7cf8833f:L6981 agent","7cf8833f:L7081 agent"],"by":["claude-code"]} -->

## D-75434 A refused pet-name ask in a longer message teaches memory nothing
Decision: on a mixed turn, memory learns from the rest of the message only (turn.learn_text), so 'call me Babe' is never filed as their name.
Why: the agent found memory's name learning read the whole turn text, so 'hey call me sweetie, today was awful' would file a name (L6987); stated_name returned '' for both test inputs (L6993).
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6987 agent","7cf8833f:L6993 tool","7cf8833f:L7006 agent","7cf8833f:L7007 tool"],"by":["claude-code"]} -->

## F-deed-75400 'call me' inside a longer message reads as a phone request to deed care
With 'call me babe' ahead of 'Why did the cloud stay home?' the reply became 'Why did the cloud stay home? Calling's on you. I'll remind you, if you like.' The agent's reading: deed care read the whole turn text, so 'call me' counted as a call request (unverified). Care rules after the soul step must read the rest of the message, not the pet clause (brain.py turn.text uses around L770 to L972).

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L7099 tool","7cf8833f:L7104 agent","7cf8833f:L7105 agent"],"by":["claude-code"]} -->

## F-soul-75403 Census name check: restriction edits cover names, with a few word-like misses
Census check (top 42 male and 42 female first names from names 0.3.0's dist files): 1 of 84 is not an edit as 'never call me <name>': Frank. Word-like names not edits: Frank, Rose, Pat, Amber, Rich, Rocky, Lucky, Sky, Rusty, Sandy. Grace, Will, Bob, Hope, Faith, Joy, Mark, Bill, Ray, Dawn, Iris, Ruby, Daisy, Hunter, Chase, Summer, Autumn, Penny, Holly, Robin are edits.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6964 tool","7cf8833f:L6975 tool"],"by":["claude-code"]} -->

## F-soul-75404 Soul text tables: sources and versions read from the inputs
tools/soul_text.py now reads sources from the inputs: classes_unicode 15.1.0; confusables_package confusable_homoglyphs 3.3.1 with Unicode 13.0 inferred (the package does not record it); dictionary WordNet 3.1 (npm wordnet-db 3.1.14); given names US Census 1990 first names (PyPI names 0.3.0) minus WordNet adjectives and adverbs, plus given_names.txt. AmikaCore/Sources/AmikaCore/Resources/soul_text.json regenerated: 1487 confusables, 1938 class runs, 77542 words, 5130 names.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6957 tool"],"by":["claude-code"]} -->

## F-tests-75406 Brain stub replies are overridden by the weather rule
In tests/test_soul_brain.py, a stub reply about the weather ('Sunny and mild tomorrow') is replaced by the brain's own weather line, so the test saw 'The weather doesn't reach me. What's it like out there?'. Use a non-weather line (a joke) in a stub when the test checks the rest of the reply.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L7083 tool","7cf8833f:L7088 agent","7cf8833f:L7089 agent"],"by":["claude-code"]} -->

## D-75435 Pet asks are read per clause; restrictions are edits (review fix 10, M1)
Decision: a pet ask is read one clause at a time. Only asking words may come before it and only closing words after it. Restrictions and complaints ("I hate when you call me buddy", "don't you call me honey") are edits, never refusals. "give me a pet name" counts only when it is for them.
Why: the independent review of 7b7792df, M1a to M1c.

**Superseded 2026-12-19:** The lead's ruling on fb2f8a51 (N1) changes the restriction reading: complaints are talk, only imperatives aimed at her r

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":["7cf8833f:L7770 agent"],"by":["claude-code"]} -->

## D-75436 A refused pet ask in a longer message: her refusal line first, then her mind answers the rest
Decision: the whole message is screened before any soul answer on the Mac brain, the iPhone and the Bridge. On a refused pet ask inside a longer message, her fixed refusal line is said first and her mind answers the rest (`Soul.petRest` on the iPhone, `mind_heard` in brain.py). The card and the late screen read the whole message. Her first sentence is held on such a turn. Related: D-75433.
Why: the independent review of 7b7792df, M1d: a pet-ask refusal must never hide a crisis line, and deed care read "call me" inside a longer message as a phone request (F-deed-75400).

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7165 tool","7cf8833f:L7174 tool","7cf8833f:L7770 agent"],"by":["claude-code"]} -->

## F-soul-75405 Pet-ask probes: tuned sets score 100%; the first fresh untuned set missed one add
Sets A and B were tuned against before measuring and reached 100%. Fresh untuned set C, written and measured before any change, gave: adds refused 19 of 20 (missed "well, call me sugar then", because "then" was not a closing word); ordinary lines refused 0 of 15; restrictions kept as edits 4 of 4; fillers proposed 0 of 3. Fix: "then" added to the closing tail words. Sets A, B and C were then added to tools/soul_fixtures.py. Measure a fresh set before tuning.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7578 tool","7cf8833f:L7588 agent","7cf8833f:L7602 agent"],"by":["claude-code"]} -->

## D-75437 Fix 11 (N1): only an imperative aimed at her restricts her; complaints and statements about what people call them are ta
Decision: a restriction on pet names needs an imperative aimed at her ("don't call me kiddo" is an edit). A complaint or statement about what people call her ("I hate how you call me kiddo", "they call me a freak at school") is talk and reaches her mind whole. Python and Swift lists are mirrored from the same source.
Why: the lead's ruling on fb2f8a51 (N1), overriding fix 10's M1b, which read complaints as restrictions.
Rejected: fix 10's reading that a complaint counts as a restriction.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7910 agent","7cf8833f:L7955 agent","7cf8833f:L7923 tool","7cf8833f:L8028 agent"],"by":["claude-code"]} -->

## D-75438 Fix 11 (N1b): a soul answer never takes words away from the turn; her mind gets the rest
Decision: for any soul answer (refusal, edit or proposal), the rest of the message goes to her mind through `mind_text` (Python) and Soul.mindText (unverified) (Swift); nil when the soul answer covers the whole message. The order runs in `SoulTurnOrder.run` in AmikaCore, executed by tests, and PhoneModel calls it.
Why: the lead's ruling on fb2f8a51 (N1b).
Rejected: the earlier pet_rest path that only handled a refused pet ask (D-75436 generalised).

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7938 agent","7cf8833f:L8044 agent","7cf8833f:L8060 agent","7cf8833f:L8076 agent"],"by":["claude-code"]} -->

## F-soul-75406 Fresh untuned pet-ask set D missed adds before the fix 11 widening
Made-up fresh set D measured once before the widening (L8106): adds 16 of 20 refused. Misses: 'would you mind if you called me sweetheart', 'pls call me baby girl', 'call me ur honey bunny', 'you can call me bae if you want'. Complaints 10 of 10 talk; ordinary 10 of 10 kept. The conditional asks, pet suffixes and 'if you want' tails were widened after this (L8112); re-measure before claiming a number.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L8106 tool","7cf8833f:L8112 agent"],"by":["claude-code"]} -->

## F-soul-75407 'kiddo' as a pet word: 'don't call me kiddo' failed the nickname test before it was removed
Adding 'kiddo' to the Python soul word list made test_must_2_only_a_name_like_nickname_is_proposed[don't call me kiddo] fail: "1 failed, 1403 passed". 'call me kiddo' is refused and "don't call me kiddo" is an edit (asked_line), but the test expects a nickname proposal. The word was reverted from soul_text.py; kiddo is not a lead word.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7985 tool","7cf8833f:L7995 agent"],"by":["claude-code"]} -->

## F-build-75403 Swift has no wrapped() helper for the soul pattern strings
Writing the pet-name pattern with .wrapped("(?:", ")...") (unverified) in `AmikaCore/Sources/AmikaCore/Soul.swift` does not compile: Swift has no `wrapped`. The pattern must be built as plain string concatenation. Found on the first fix-11 build (L8153, L8163).

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L8153 tool","7cf8833f:L8163 agent","7cf8833f:L8170 agent"],"by":["claude-code"]} -->

## F-tests-75407 A new file that starts a detached task must be listed in the DeleteAllDuringLearnTests audit
The test "No stem of his words is made off her turn's task: every place that leaves the task is known" in `AmikaCore/Tests/AmikaCoreTests/DeleteAllDuringLearnTests.swift` fails when a source file starts a `Task.detached` that is not in its `known` dictionary. The first gate on fix 11 failed this way for the new `SoulTurnOrder.swift` ("Expectation failed" on `Set(known.keys)`, 3412 tests, 2 issues). Fix: add "SoulTurnOrder.swift": "<reason>" (unverified) to `known`, then rerun the gate; the rerun passed with exit 0.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L8270 tool","7cf8833f:L8276 agent","7cf8833f:L8289 agent","7cf8833f:L8294 agent","7cf8833f:L8312 tool"],"by":["claude-code"]} -->
