# Seams

A seam is a place where two pieces of Amika were built on different branches, each tested against a stand-in of the
other, and never run together (F-merge-02; D-68 was the first one found: the crisis card on streamed turns). This is
the list from `docs/briefs/seams.md`: each seam, the two real pieces, the test that joins them, and what it showed.

Result: **held** (the test passed as the code was), **fixed** (the test failed, the fix is named), **not testable
here** (and why). Everything below was run on Linux (pytest, `swift test` in AmikaCore). Nothing was run on a Mac, an
iPhone or a Watch: every app-side fix is compiled only by `swiftc -parse` here and is **not measured** on a device.

Test files: `amika-watch-bridge/tests/test_seam_*.py`, `amika-brain/tests/test_seam_bridge_paths.py`,
`AmikaCore/Tests/AmikaCoreTests/Seam*Tests.swift`.

## Every rule on every Talk door of the Bridge

The doors: `POST /talk`, `/audio`, `/talk/stream` and `/audio/stream` (each with a brain that streams and one that
answers whole), `WS /live`. Test: `test_seam_talk_paths.py`, the real app from `tests/conftest.py`, one test per rule,
run through every door.

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| Medical instruction to her (spec 18.2) x streamed turns | `bridge/medical.py` (7aca427) and `bridge/streaming.py` (b10637e) | `test_a_medical_question_carries_her_instruction_on_every_door` | **fixed** in `bridge/streaming.py`: the four streamed doors sent no "You are not a medical professional" for a medical question (`assert MEDICAL_NOTE in brain.lines[-1]` failed on all four) |
| Day context (calendar, weather, home) x streamed turns | `bridge/day_context.py` `context_line_hooks` (7b1137f) and `bridge/streaming.py` | `test_the_day_context_reaches_her_on_every_door` | **fixed** in `bridge/streaming.py`: streamed turns never called the hooks, so she did not know his day on the Watch's normal path (`'UNTRUSTED "Lunch with Sarah"'` missing on all four) |
| One-user rule (spec 24.1) x `/talk/stream` | `app.py` `unknown_user` (e16ed16) and `bridge/streaming.py` | `test_another_users_turn_is_refused_on_every_door` | **fixed** in `bridge/streaming.py`: `/talk/stream` answered a turn with another `user_id` (200, expected 403 `unknown_user`) |
| English-only line (spec 16.4-h) x streamed turns | `bridge/reply_rules.py` (e16ed16) and `bridge/streaming.py` | `test_a_reply_in_another_script_gets_the_english_line_on_every_door` | **fixed** in `bridge/streaming.py`: the streamed `done` text is now what `/talk` returns (the line was missing on all four) |
| Chat history x live dialog | `bridge/chat_history.py` (4b441a2) and `bridge/live_dialog.py` (0ebc949) | `test_every_turn_is_in_the_chat_history_whatever_its_door`, `test_a_live_turn_he_stopped_or_her_brain_failed_is_kept_as_the_streamed_one_is` | **fixed** in `bridge/live_dialog.py`: a `/live` turn was never written to chat history (`AssertionError: /live: []`); a stopped turn keeps what he heard with the same mark as a streamed one. Held on the six HTTP doors |
| Medical note under her reply (`care.notes`) x every door | `bridge/crisis.py` and both talk paths | `test_a_medical_question_gets_the_apps_note_on_every_door`, `test_the_medical_note_stays_when_the_crisis_card_is_switched_off` | held |
| Health values only when opted in x every door | `health_context` and both talk paths | `test_health_values_reach_her_only_when_opted_in_on_every_door` | held |
| Quiet hours in her context x every door | settings and both talk paths | `test_quiet_hours_reach_her_on_every_door` | held |
| Crisis card x every door | `bridge/crisis.py` and both talk paths | `tests/test_care_on_every_path.py` (the model for this work, D-68) | held |

## The Bridge with her real brain (amika-brain)

Test: `amika-brain/tests/test_seam_bridge_paths.py` (the `with-the-bridge` job): amika-brain's services and the
Bridge's real app, no fake of either.

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| Honesty rule (D-65) x streamed text turn | `amika_brain/honesty.py` (fc57a27) and `/talk/stream` | `test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial` | held |
| Honesty rule x streamed spoken turn | `honesty.py` and `/audio/stream` | `test_asked_aloud_whether_she_is_an_ai_no_streamed_event_carries_a_denial` | held |
| Medical instruction x her real mind, streamed | `bridge/medical.py` and amika-brain's prompt | `test_a_medical_question_reaches_her_mind_with_the_instruction_on_the_streamed_path` | held after the `streaming.py` fix above (it failed before it) |
| Crisis card x streamed turn answered by her real brain | `bridge/crisis.py` and amika-brain | `test_the_crisis_card_rides_on_a_streamed_turn_answered_by_her_real_brain` | held |

## Delete All

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| Delete All x every table any module created | `bridge/storage.py` `wipe_all` and every feature module's tables | `test_seam_delete_all.py::test_delete_all_empties_every_table_the_app_created` (a marker row in every table of the real app's database, then `DELETE /data`) | held |
| Delete All x what he heard of a cut reply | `storage.py` and `LiveOpenAmika.last_cut` (streaming, b10637e) | `test_delete_all_forgets_what_he_heard_of_a_cut_reply` | **fixed** in `bridge/streaming.py`: her cut-off reply stayed in the Bridge's memory after Delete All; it is now a registered store (`cut_replies`, listed in `/debug`; fixture `debug_ops.json` updated) |
| Delete All on the iPhone x typed messages waiting (v1.5 queue) | `PhoneModel.wipeThisPhone` (c509538) and `StreamingRelay`'s queue (a7a6e63) | `SeamLitePathTests.deleteAllOnTheiPhoneForgetsWhatWaitsInMemory` | **fixed** in `AmikaPhone/Models/PhoneModel.swift`: a message typed while she was busy stayed in the queue through Delete All and would be sent to the Bridge afterwards (`clearQueue()` existed and nothing called it); her replies kept for a resend, half-arrived Watch audio and the lite draft go too. Checked by reading the app's source in the test; not measured on a device |
| Delete All on the Watch | `WatchViewModel.wipeThisWatch` and the stores of every Watch piece | read by hand: streaming text, approvals, ideas, moments, art, day store are all cleared; `DeleteAllTests` already scans every storing call | held (by reading; no new test) |

## Mail from people he does not know (D-59)

Test: `test_seam_strangers_mail.py`: the real live feed (a stranger's mail with a marker in its subject) through each
consumer.

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| D-59 x the digest | triage and the digest summary | `test_the_digest_itself_treats_the_stranger_as_d59_says` | held |
| D-59 x the morning brief | triage and `moments` | `test_the_morning_brief_never_says_a_strangers_subject` | held |
| D-59 x scheduled tasks | triage and `bridge/scheduler.py` | `test_a_scheduled_task_never_hands_her_a_strangers_subject` | held |
| D-59 x her Talk context | triage and the context line | `test_her_talk_context_never_carries_a_strangers_subject` | held |
| D-59 x the journal | triage and `journal` | `test_the_journal_keeps_no_strangers_subject` | held |
| UNTRUSTED text x the rule that goes with it | `bridge/sanitize.py` `UNTRUSTED_RULE` (7b1137f) and `bridge/scheduler.py` (969a313) | `test_every_context_with_untrusted_text_carries_the_rule_for_it` | **fixed** in `bridge/scheduler.py`: a scheduled task handed her mail text marked UNTRUSTED without the sentence that tells her not to follow it |
| D-59 haptic on the devices | `DigestResponse.alertingCount` and the Watch/iPhone callers | read by hand: both use `alertingCount` | held (by reading) |

## Replies made on the iPhone (Amika Lite)

A Lite reply never passes the Bridge or amika-brain, so a rule that lives only there does not reach it. For each, the
rule is now in AmikaCore (tested on Linux) and the app makes a one-line call.

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| Honesty rule (D-65) x Lite | `amika_brain/honesty.py` (fc57a27) and `LiteAmika.reply` / `PhoneModel.liteText` (5959753) | `SeamHonestyTests` (6 tests) and `test_the_iphones_copy_of_the_honesty_rule_is_held_to_the_same_answers`, both on `Fixtures/honesty.json` | **fixed**: `AmikaCore/Sources/AmikaCore/Honesty.swift` (the same patterns, the same fixed line) and `PhoneModel.liteText` calls `Honesty.said`. Before, Lite's model text went out unchecked. Whether Apple's model denies it in practice: not measured |
| Medical note and instruction x Lite | `bridge/medical.py` and `CrisisBackstop.screened` / `LitePrompt` | `SeamLitePathTests` (labelled set, note, prompt) and `test_seam_medical_on_lite.py` | **fixed**: `AmikaCore/Sources/AmikaCore/MedicalRule.swift` (written from medical.py by `amika-watch-bridge/tools/gen_medical_swift.py`, same labelled file), `CrisisBackstop.screened` adds the note, `LitePrompt.turn` adds the instruction. Before, Lite had the instruction only when health values were in its prompt, and never the app's note |
| Who speaks (D-57) x a Lite reply to a turn made on the iPhone | `TalkVoice.phoneSpeaks` (D-57, written for Watch turns) and the iPhone's own Talk/typed turns (a7a6e63) falling back to Lite | `SeamLitePathTests.aLiteReplyToAniPhoneTurnIsSaidOnTheiPhoneAndNotSentToTheWatch`, `aLiteReplyToAWatchTurnKeepsD57`, `quietHoursSilenceTheiPhonesOwnLiteReplyToo` | **fixed**: `TurnOrigin` in `AmikaCore/Sources/AmikaCore/VoiceRoute.swift`; `PhoneModel.relay` and `PhoneTalkVoice.phoneSpeaks` use it. Before, by reading the code, a Lite reply to the iPhone's own turn was spoken only if the Watch was on its charger and was sent to the Watch as a `talk_reply` it ignores. Not measured on a device |
| Crisis card x Lite and error replies | `CrisisBackstop` and `PhoneModel.onPhone` | `CrisisBackstopTests` (existing), `SeamLitePathTests.theiPhoneCallsTheseRulesOnItsLitePath` | held |
| Quiet hours x Lite | `LitePrompt.build` | `LiteModeTests` (existing) | held |
| Wake on the iPhone | `PhoneModel.answerWakeOnPhone` → `turn(text:pcm:source: .wake)` (talk-flow, the turn door: the Talk button's route, her mind on the iPhone first) | AmikaCore `TalkFlowWakeTests` (the route read from the source) | the iPhone's rules as on Chat's Talk; the Bridge's `/audio` only where that route asks the Mac |

## Approvals

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| An approval parked by a streamed turn x the approval cards | the Bridge's `approval` stream event (b10637e) and `SparksModel` / the Watch's cards (the approvals branch) | `SeamStreamApprovalTests` (the Bridge's own stream fixture through the iPhone's parser and relay) | **fixed**: `StreamEvent.parksAnApproval` in `AmikaCore/Sources/AmikaCore/StreamEvents.swift`, and `AmikaPhone/Services/StreamingRelay.swift` fetches the approvals (which pushes them to the Watch) when the event arrives. Before, `StreamRelay` kept the event and nothing read it: the card appeared only when Approvals was next opened. Not measured on a device |

## Messages between Watch and iPhone, and routes

| Seam | The two pieces | Test | Result |
|---|---|---|---|
| WC messages: encoded on one side, handled on the other | `AmikaCore/WCMessage.swift` and `WatchViewModel` / `PhoneModel` | read by hand: every case has a sender and a handler on the other device; `MessagingAndAudioTests` round-trips each | held (by reading) |
| The medical note on its way to the Watch | `CareNotice` and `talk_reply` `care_notes` | `SeamLitePathTests.aMedicalQuestionToLiteGetsTheAppsNoteUnderHerReply` | held |
| Routes the Swift client calls x routes the Bridge serves | `AmikaCore` sources (66 calls) and the real app's router | `test_seam_routes.py::test_every_route_the_swift_client_names_is_served_by_the_real_app` | held |
| The Talk doors the iPhone uses x the doors the rule tests cover | `BridgeClient` and `test_seam_talk_paths.py` `DOORS` | `test_the_talk_doors_the_iphone_uses_are_the_ones_the_talk_path_tests_cover` | held |

## Not testable here

| Seam | Why |
|---|---|
| `WS /live` and the apps | No app code opens `/live` yet (only AmikaCore's `LiveMessages`). The Bridge side is in the tables above; there is no second real piece to join |
| The Mac app | Not merged into this branch |
| Lite's model (Apple Foundation Models), Kokoro on the iPhone, the iPhone's speaker for its own Lite reply, the approval card arriving mid-turn | Need an iPhone and a Watch. The rules are tested in AmikaCore; the app lines are parsed (`swiftc -parse`) and read by the tests from source. Not measured |
| `ctx.state[...]` keys set by one module and read by another | Listed by hand (`crisis_screen`, `context_line_hooks`, `talk_context_hooks`, `chat_history`, `health_opt_in`); each one that a Talk door reads is covered by the door tests above. No general test |
