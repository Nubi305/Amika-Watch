# Task: watch-reply (branch claude/v15-watch-reply)

Spec 13: "a reply dictated on the Watch sends". Every step is in code (scouted on the lead at 5a20d898):
Watch `ThreadDetailView` (WatchViews.swift:290-325: dictate, chip, Send, confirm) -> `WatchViewModel.reply(to:text:)`
(:435) -> `WCMessage.replyRequest(ReplyAsk)` or the 24 h RetryQueue -> iPhone `PhoneModel.handle(.replyRequest)`
(PhoneModel.swift:345) -> `sendReply` (:202) -> `BridgeClient.reply` -> Bridge `POST /reply` (app.py:232, refuses
`confirmed=false`) -> Gmail send in thread or Graph reply (mail_sources.py:732) -> thread to WAITING -> `.replyResult`
back to the Watch. Tested: the Watch UI to "Queued" (WatchReplyUITests.testThreadOpenAndSend) or a fake iPhone
(ScreensUITests, `uiTestAnswer`); the Bridge with mail fakes; DayInLifeSwift's stand-in. **Not tested:** the iPhone's
handling of a reply that came from the Watch, through the real iPhone app to a real Bridge. Paired-simulator
WatchConnectivity has never worked on the runner (wc-pair: 0 pings, F-ci-64), so one test can't span both apps.

## What to build

1. Move the iPhone's reply handling (replyRequest in, Bridge call, replyResult out, the confirm and error cases) into
   AmikaCore where it can be tested on Linux, and have PhoneModel call it.
2. An iPhone UI test that injects a Watch `replyRequest` (a DEBUG-only launch switch, made-up thread and text) into
   the real iPhone app pointed at a real Bridge (mock brain, mail fakes, made-up key), and asserts the fake Gmail got
   the send in the thread, the Bridge logged the reply as sent, and the replyResult the app would send the Watch says
   sent. Also the refusal path (Bridge 400 or down: the Watch is told "Not sent").
3. Run it where a real Bridge runs beside the simulators: a new stage of art-proof.yml (stage=reply), or another
   macos-15 workflow; dispatch it at most twice.

## How it is checked (the judge)

- AmikaCore tests for the handler: sent, refused, Bridge down, unconfirmed, queued retry; contract fixtures unchanged.
- The stage's run on your branch: the injected reply reaches the fake Gmail (assert on its recorded request), both
  paths pass; the run id in your report. A must-fail check: with the switch off, the test fails.
- Bridge pytest unchanged or added to; `check_all.sh` green.

## Files you own

The new AmikaCore reply handler and tests, the replyRequest branch of AmikaPhone `PhoneModel.handle` and `sendReply`,
a new AmikaPhoneUITests file, the reply stage (art-proof.yml or a new workflow) and its scripts, Bridge test fixtures
for it. Not the Watch views (they pass), not ci.yml.

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
