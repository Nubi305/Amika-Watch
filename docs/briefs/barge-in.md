# Task: barge-in (branch claude/v15-barge-in)

He should be able to cut her off at any moment and have her know what he heard. Today, on the Mac (scouted on the
lead at 5a20d898):
- while she speaks, the hotkey or Talk stops her: `MacTalk.onPress(.talking)` returns `.stopHerThenListen`
  (AmikaCore MacCompanion.swift:735), `MacPlayer.stop()`, and leaving the SSE loop makes the Bridge mark the turn
  superseded (bridge/streaming.py:56,299; openamika_live.py `_preempt`, `_note_interruption`);
- while she is **thinking** (8-13 s on Intel) he can't: `onPress(.thinking)` is `.ignore`, the Talk button is disabled
  (MacMainView.swift:198), typed send is guarded;
- the Mac never calls `POST /talk/stop {played_ms}` (`BridgeClient.stopTalk` exists), so the cut point is estimated
  from the clock (bridge/interruption.py);
- amika-brain never reads the Bridge's `my_partial` (sent at openamika_live.py:406), so a protected, cut reply stays
  whole in her history: she "remembers" saying what he never heard;
- no voice barge-in on the Mac (Silero VAD is only in AmikaVoiceKit, for Lite).

## What to build

1. Cut at any moment on the Mac: during thinking, the hotkey, Talk or Stop ends her turn (the brain stops its model;
   the Bridge drops the turn) and listens; during speech as now.
2. The Mac sends what was played (`played_ms`) when he cuts her off.
3. amika-brain keeps in her history only what he heard (`my_partial`), so "what were you saying?" gets an honest answer.
4. Voice barge-in on the Mac, off by default: his voice over hers stops her, with echo cancellation (AVAudioEngine's
   voice processing) so her own voice from the speakers does not. If you can't make it reliable, leave it out and say so.

## How it is checked (the judge)

- Intel runner step (intel-mac.yml, yours): 8 Talks, each cut 1 s into her voice, then "what were you saying?": her
  history holds only the heard part (assert on the brain's state) and the reply doesn't quote an unheard sentence
  (rule) in **8 of 8**; her model idle **within 1 s** of the cut in 8 of 8 (llama-server's slot state).
- Mac: AmikaCore tests for the new onPress table and the played_ms; one mac-app.yml run on your branch (dispatch it
  at most twice) with a Mac UI test that cuts a turn while thinking.
- amika-brain and Bridge pytest; `check_all.sh`.

## Files you own

AmikaMac/ (MacModel, MacVoice, MacMainView), AmikaCore `MacCompanion.swift` and its tests, `bridge/interruption.py`
and the stop paths in `bridge/streaming.py`, the `my_partial`/interrupt handling in amika-brain (`brain.py` history,
`__main__` protocol), the barge-in step in intel-mac.yml, AmikaMacUITests. Not `ollama.py` or segmenting (first-word's).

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
