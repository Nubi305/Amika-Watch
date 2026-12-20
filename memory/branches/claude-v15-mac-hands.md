---
title: Notes from branch claude/v15-mac-hands
type: branch-notes
branch: claude/v15-mac-hands
---
# Notes from branch `claude/v15-mac-hands`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2900 Mac tool host: every tool through one Hands gate; only voice/typed turns act; MCP calls read-only unless --as-person
bridge/hands (docs/MAC_HANDS.md): Tool(name, policy=AGENT.md id, schema, kind, confirm) in a Registry; Hands.call gates by AGENT.md (refuse/ask/run), holds send/capture/delete for a yes even when on (messages.send alone may skip it when on, WARN_ON), runs nothing on a flagged turn, and lets only origins voice/typed act or answer a hold; any other origin (message, mail, web, app_intent, listen_ahead, tool, mcp) runs only reads that are on. Stop-recording tools (stops=True) always run. MCP over HTTP (/mcp) is localhost-only and origin mcp; stdio --as-person makes the client's calls typed turns with a confirm tool. 13 new AGENT.md ids (messages.*, mail.read, apps.open, shortcuts.run, files.*, notes.*, capture.*, presence) in agent_policy.py, agent_gate.py, AgentPolicy.swift and soul fixtures. Rejected: per-tool gating (a tool could skip a floor).
Why: The brief's floors (ask first holds for a plain yes from the person's own turn; read content never starts an action) mus

**Superseded 2026-12-17:** The lead's security review of 95a0501 (6 MUSTs): a yes could run another held call, an MCP client could approve itself, ; replaced by D-2901

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-ci-2900 check_all quick fails on a worker that has not fetched the lead ref
On a worker branch where `origin/claude/epic-brown-wgr4lg` was not fetched, `bash .github/scripts/check_all.sh` (quick) printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` at the app-files-parse step. Fetch the lead ref first (`git fetch -q origin claude/epic-brown-wgr4lg:refs/remotes/origin/claude/epic-brown-wgr4lg`); the step then diffs against it.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L414 tool","610063b1:L423 agent","610063b1:L432 agent"],"by":["claude-code"]} -->

## D-2901 Mac tool host: one Hands gate; a yes names its hold; only voice/typed turns act; MCP read-only with its own key; care ep
bridge/hands (docs/MAC_HANDS.md): every tool through Hands.call. Holds carry an id and digest; /hands/answer must name the id; a second call while one is held drops both. Send/capture/delete/launch always confirm, even on. Origin defaults to unknown (untrusted); only voice/typed act or give a yes; a turn that read untrusted content acts as untrusted after. MCP (stdio and /mcp) is never the person: reads that are on only, no yes over MCP (--as-person removed); /mcp has its own key hands-mcp.key beside AGENT.md, X-API-Key doesn't reach it, local_browser_problem checks locality and Origin. A flagged turn on any device drops all holds and starts a 60-minute care episode (no act/send/capture/launch); every string argument is screened. osascript values go behind a fixed mark so none starts with '-'. apps.open is ask first, by name from the app folders only; files_open checks the resolved target. Captures in ~/Library/Application Support/Amika/Captures, 30-day retention, deleted by Delete All.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-2902 MCP checks its own key before the localhost check on /mcp
Decision: in bridge/hands/routes.py, POST /mcp checks the MCP key first and then the localhost check, so a keyless request to /mcp gets 401 `{"error": "unauthorized"}` as every other route does.
Why: the red-team test test_every_route_without_a_key_is_401_and_says_nothing failed with /mcp returning 403 `localhost_only` for a non-local request with no key.
Rejected: the first rework that checked locality first (it gave 403).

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L859 agent","610063b1:L869 agent","610063b1:L872 tool"],"by":["claude-code"]} -->

## F-hands-2900 Bandit flags try/except in the Delete All hook loop; hook failures are now recorded
bandit -q -r bridge main.py -b bandit-baseline.json flagged bridge/hands/__init__.py:520 as B110 try_except_pass, then B112 try_except_continue after the first fix. Fixed by collecting failed hook names and reporting them, not by continue or pass. bandit then exits 0.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L806 tool","610063b1:L816 tool","610063b1:L820 agent","610063b1:L826 tool"],"by":["claude-code"]} -->

## F-hands-2901 A new test file run against an older commit fails at collection on new names
Running tests/test_hands_review.py in a worktree of 95a0501 gave `ERROR tests/test_hands_review.py` because `from bridge.hands import CARE_FOR` did not exist there. To test behaviour, a shim (getattr with a 60-minute default) was put only in the worktree copy, not the branch. The worktree was removed afterwards.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L764 tool","610063b1:L770 agent","610063b1:L775 tool","610063b1:L781 agent"],"by":["claude-code"]} -->

## D-2903 Mail reply recipients come from Mail's built reply, and send refuses if they changed
Decision: mail_draft and mail_send read the real recipients (Reply-To included) off the reply Mail builds, closed unsaved. The ask shows those addresses; sending builds the reply again and refuses if they changed.
Why: the lead's second review MUST 2 (mail reply recipients) was open; the ask must show who the reply really goes to.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1017 agent","610063b1:L1051 agent","610063b1:L1057 tool"],"by":["claude-code"]} -->

## D-2904 A flagged live turn starts the Mac hands care episode through on_flag hooks
Decision: a live turn that flags calls the `on_flag` hooks (ctx.state["crisis_flag_hooks"]) at turn start when its phrases match and at finish for any source. The Mac host's care episode is one of those hooks.
Why: the lead's second review MUST 1: a crisis turn on /talk must drop held calls and start the care episode (crisis on /talk must start the hands care episode).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1017 agent","610063b1:L1084 agent","610063b1:L1299 agent"],"by":["claude-code"]} -->

## D-2905 Taint without a turn id lasts 120 s, keyed by session
Decision: when a request has no turn id, what was read taints the session for TAINT_NO_ID (120 s) instead of a per-request key.
Why: the cross-session review message: routes set at=ctx.now(), so the key changes on every request, and files_search then files_open in one turn went through. 'If none is sent, taint by session for 120 s.'
Rejected: making the app send a turn_id only (the message asks for it too, but the fallback is still needed).

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L978 tool","610063b1:L1110 agent","610063b1:L1119 agent"],"by":["claude-code"]} -->

## D-2906 A refused MCP call does not start the person's care episode
Decision: a refused MCP tool call (e.g. files_search with crisis words in its arguments) does not set the care episode.
Why: the second review's NIT: a third-party MCP client's args must not start the person's care lockout. The test asserts `not hands.in_care(T0)`.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1215 agent","610063b1:L978 tool"],"by":["claude-code"]} -->

## D-2907 Settings asks before a WARN_ON tool is set to on (Mac and phone)
Decision: AgentPolicy.warning(for:setTo:) in AmikaCore gives the question text for messages.send and shortcuts.run going to on; AmikaMac shows it as a confirmation dialog before the change is applied.
Why: the review's WARN_ON item; the Mac Settings had no warning before a WARN_ON tool was set on.
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1239 agent","610063b1:L1269 agent","610063b1:L1270 agent"],"by":["claude-code"]} -->

## F-hands-2902 Second mac-hands review tests: 18 of 20 fail on 8f7334b
tests/test_hands_review2.py was checked before the fix: run against the old commit 8f7334b in a temporary worktree, 18 failed and 2 passed. The MUST failures show the real bug, e.g. `KeyError: 'crisis_flag_hooks'` and Regex pattern did not match. Expected regex: 'someone other' (unverified). Both MUST 2 mail tests show the old ask line naming no recipient.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1229 tool","610063b1:L1235 tool","610063b1:L1238 agent"],"by":["claude-code"]} -->

## F-tools-2900 Bridge tests need the bridge venv; system python3 lacks fastapi
Running `python -m pytest` from amika-watch-bridge/ with the system interpreter fails at conftest import: ImportError while loading conftest ... ModuleNotFoundError: No module named 'fastapi' (unverified). Use amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider ... (unverified), which ran 129 passed on the hands suites.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1143 tool","610063b1:L1151 agent"],"by":["claude-code"]} -->

## D-2908 Bridge card switch hides the card only; every turn is still screened
Decision: with the crisis card switched off, the Bridge still screens every turn (pairs included) and a flag still stops held actions; the switch only decides whether the card is shown.
Why: the lead's review (SHOULD 2) asked for the Bridge to match the phone; D-366 already settles it on the phone ("the shared screen always screens; the card switch applies only to the card"), and the Bridge's card-off branch skipped screening.
Rejected: keeping the old card-off rule that turned screening off (the three tests that asserted it were updated).

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1415 tool","610063b1:L1420 agent","610063b1:L1479 agent","610063b1:L1555 agent"],"by":["claude-code"]} -->

## F-tests-2900 test_hands_review3.py against the old commit hits the 900 s cap with 600 s waits
Running tests/test_hands_review3.py against 9c432df with its bounded 600 s waits went past the 900 s limit: each failing test waits the full 600 s because the flag never arrives on the old code. Worked instead: rerun in a worktree copy with the wait limit set to 5 s (test-only edit in the copy) plus a shim for the missing `invisible` helper; result 23 failed, 12 passed.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1525 agent","610063b1:L1565 tool","610063b1:L1574 agent","610063b1:L1577 tool"],"by":["claude-code"]} -->

## F-tools-2901 Messages from a worker session to the lead's session are refused from a cloud session
send_message to the lead's session failed first with a pending approval that was closed: "an approval request was still unanswered when the message that follows arrived and was closed", then with "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... Nothing was sent." The owner can send it from the Claude app on a trusted device. Use WrapUp to hand the report to the user and put the report text in the final message.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1375 tool","610063b1:L1628 tool","610063b1:L1632 agent"],"by":["claude-code"]} -->

## D-2909 With the card off, LearnVerdict screens the turn alone for her learning
Decision: when the crisis card is off in Settings, the Bridge's LearnVerdict (bridge/crisis.py) runs its own screening of that one turn, so a flagged turn still settles as flagged for her brain's learning. The card switch hides the card only; the turn's own Screening still runs and fires the hooks.
Why: the turn's Screening with the card off returns no card, so its Care could not say flagged and LearnVerdict would have told her brain 'clear' on a flagged turn. The test with the card off on /talk and /talk/stream showed this after the merge.

<!-- librarian {"since":"2026-12-18","evidence":["610063b1:L1753 agent","610063b1:L1755 tool","610063b1:L1761 agent","610063b1:L1806 tool","610063b1:L1812 tool"],"by":["claude-code"]} -->

## D-2910 Card-off test expects the turn kept for the pair
Decision: test_learn_verdict.py's card-off test (test_with_the_card_off_a_flagged_turn_still_settles_flagged_and_shows_no_card) now asserts the turn is kept for the pair, as the card-off rule requires. Its two verdict checks (flagged, then clear) are unchanged.
Why: the batch45 test asserted that no turn is kept for the pair with the card off, which contradicts the card-off rule (D-366: the switch hides the card only; the Bridge still screens pairs) that the lead accepted in 4cc1a62.

<!-- librarian {"since":"2026-12-18","evidence":["610063b1:L1810 agent","610063b1:L1812 tool","610063b1:L1817 agent","610063b1:L1661 tool"],"by":["claude-code"]} -->

## F-merge-2900 claude/v15-mac-hands and the lead diverge on batch43
Finding: claude/v15-mac-hands carries batch43 (soul 91a5eb32 with review fixes 1-3, errands 4e5d5f1d steps 1-7) but the lead branch claude/epic-brown-wgr4lg at 6ebcc1d does not. Merging the lead into mac-hands gave 7 conflicted files (brain.py, conftest.py, bridge app.py, crisis.py, openamika_live.py, docs/CRISIS.md, docs/compile/REQUEST.md; 21 unmerged entries). Resolved keeping both sides; git merge-base was c539989983b8dcbb5602f9e4a4d35ebc234dc1f6. Gate exit 0 after resolution (74accd6).

<!-- librarian {"since":"2026-12-18","evidence":["610063b1:L1693 tool","610063b1:L1699 tool","610063b1:L1711 tool","610063b1:L1839 tool","610063b1:L1847 tool"],"by":["claude-code"]} -->
