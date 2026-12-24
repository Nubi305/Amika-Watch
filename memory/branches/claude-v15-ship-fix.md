---
title: Notes from branch claude/v15-ship-fix
type: branch-notes
branch: claude/v15-ship-fix
---
# Notes from branch `claude/v15-ship-fix`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-85400 Her own words wait for the turn's crisis verdict (ship-fix 1)
Decision: none of her own words for a turn is shown, spoken or sent to the Watch before that turn's crisis screen has given its verdict (AmikaCore WordsHold.swift; wired into AmikaPhone/Models/PhoneModel.swift reply paths).
Why: before this, a reply her own mind wrote went on with the phrase backstop's verdict once the screen had run past TurnVerdicts.replyWait (2 s, a cold start or a busy phone), so her first words could be out before the card. Source: docs/briefs/ship-fix.md item 1 and R-022.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L190 agent","c4cabdc5:L199 agent","c4cabdc5:L205 agent"],"by":["claude-code"]} -->

## D-85401 Home's fixed care line is never cut before the number (ship-fix 3)
Decision: on a flagged turn with no words of her mind's to keep, the care line is written in full with the emergency number (CareReply.said), and Home's bubble and the card follow the line without cutting it (HomeCareFollow; AmikaPhoneUITests/HomeCareLineUITests.swift pins it at every text size on the Mac).
Why: screens run 51317083583 showed Home's bubble ending at "If you're in danger now, call".
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L395 agent","c4cabdc5:L405 agent","c4cabdc5:L434 agent","c4cabdc5:L456 agent"],"by":["claude-code"]} -->

## F-build-85400 swift test fails if a test file is edited while it builds
Editing AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift during a swift test build failed it with: error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift' was modified during the build, then error: fatalError and rc=1. Fix: leave test files alone until the build ends, then restart it.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L458 tool","c4cabdc5:L466 agent"],"by":["claude-code"]} -->

## F-ci-85400 Screenshots in a CI job log: decode with screens_from_log.py; step output can land inside a picture
python3 -I /home/user/Amika-Watch/.github/scripts/screens_from_log.py job.log pics writes each SCREENSHOT-BEGIN to SCREENSHOT-END picture as a .jpg. Other step output can interleave inside a picture's base64 (job.log lines 546 and 561 in the screens job); the widget picture still decoded and loaded.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L250 tool","c4cabdc5:L256 agent","c4cabdc5:L480 tool","c4cabdc5:L485 tool"],"by":["claude-code"]} -->

## F-tools-85400 Ship-fix brief cites note ids that do not exist
The ship-fix brief cites F-release-27800, D-27839, D-27801, D-27802, D-27832, R-27807 and R-27808. node .context-librarian/cli.mjs show returned "no entry" for each of them.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L44 agent","c4cabdc5:L47 tool"],"by":["claude-code"]} -->

## F-build-85401 A #expect that reads a @MainActor property fails to compile inside a test func
In AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift, #expect(WordsHold.bound > TurnVerdicts.replyWait) inside an unannotated test func failed with: error: main actor-isolated class property 'replyWait' can not be referenced from a nonisolated autoclosure. Fixed by putting @MainActor on func bound().

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L563 tool","c4cabdc5:L568 tool","c4cabdc5:L576 agent"],"by":["claude-code"]} -->

## F-tests-85400 Source pins read a fixed-length window of the Swift file
The source pin wholeLinesWaitToo in AmikaCore/Tests/AmikaCoreTests/WordsHoldTests.swift searched only model[start...].prefix(1400) of PhoneModel.swift and failed to find the expected call. Widened to prefix(3000) and the pin passed (185 tests in 21 suites, rc=0). A pin that slices a file by a fixed length needs a window big enough for the function it checks.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L594 tool","c4cabdc5:L601 agent","c4cabdc5:L602 tool"],"by":["claude-code"]} -->

## D-85402 Speech to text joins phrases in the core, not in the glue
Decision: every final phrase is joined in range order in AmikaCore (HeardPhrases.swift); the glue in AmikaPhone/Services/AnalyzerSpeech.swift only collects them with their starts.
Why: the lead's sixth fault, 'speech to text keeps only the first phrase', confirmed in Apple's SpeechTranscriber.Result doc ('The phrases are sent in order.').

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L674 agent","c4cabdc5:L675 tool","c4cabdc5:L747 agent","c4cabdc5:L754 agent"],"by":["claude-code"]} -->

## D-85403 Worker report to the lead goes in the commit message and the reply when send_message is refused
Decision: the report for the lead goes in the last commit's message and in the reply to the user, who forwards it. This session does not retry send_message.
Why: send_message was refused: 'non-retryable (elevated_session_untrusted_device)'. The file route in D-23652 was not used.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L683 tool","c4cabdc5:L838 agent"],"by":["claude-code"]} -->

## F-tools-85401 Apple developer documentation JSON is reachable by curl from this session
curl to https://developer.apple.com/tutorials/data/documentation/ returned the JSON for speech/speechtranscriber/result and its alternatives and range pages; the abstract text was read from it. The earlier note that the hosts were unreachable applied to other hosts.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L674 agent","c4cabdc5:L675 tool"],"by":["claude-code"]} -->

## F-tools-85402 Swift toolchain on this Linux box sits in /opt/swift/usr/bin, off PATH by default
The Swift 6 toolchain is in /opt/swift/usr/bin and is not on PATH by default (see F-tools-55). Runs worked with PATH=/opt/swift/usr/bin:$PATH set in the same command. /opt/swift/usr/bin/swiftc -parse on the Apple-only Swift files printed no error lines (grep count 0). The Apple files are not compiled on Linux.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L807 agent","c4cabdc5:L808 tool","c4cabdc5:L817 agent"],"by":["claude-code"]} -->

## F-voice-85400 Speech to text keeps every final phrase, not only the first
Speech to text (the glue in AmikaPhone/Services/AnalyzerSpeech.swift) kept only the first final phrase, so a two-sentence clip with a pause came back with the first sentence only. Apple's SpeechTranscriber.Result doc: 'A phrase or passage of transcribed speech. The phrases are sent in order.' Fixed in ship-fix 6: every final phrase is collected with its start and joined in range order in AmikaCore (HeardPhrases.swift). Not measured on a device.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L674 agent","c4cabdc5:L675 tool","c4cabdc5:L747 agent","c4cabdc5:L754 agent","c4cabdc5:L826 agent"],"by":["claude-code"]} -->

## D-85404 In PhoneModel.answerOnIPhone the raw stream is made as let (rawWords, input) and given only to let…
Decision: in PhoneModel.answerOnIPhone the raw stream is made as `let (rawWords, input)` and given only to let events = WordsHold.held(rawWords) { ... verdictFirst(id, heard) } (unverified), which then feeds streaming.run. verdictFirst wraps verdicts.verdict(...) (unverified) in `held(...)`, so every verdict reports its card to her care hold.
Why: the first gate failed with GATE-EXIT=1 on two older source pins (eachEntryEndsWhereTheHoldIsTold and herTurnShowsStillThinkingAndHerWordsOrItsEndClearIt) that read the exact text of answerOnIPhone and the verdict call. The first name tried, `asked`, appeared 12 times in the window, so a count pin failed; `rawWords` is unique.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L859 tool","c4cabdc5:L890 agent","c4cabdc5:L896 agent","c4cabdc5:L920 agent"],"by":["claude-code"]} -->

## F-tests-85401 A pin that counts how often a short name occurs in a slice of a Swift source file fails when the…
A pin that counts how often a short name occurs in a slice of a Swift source file fails when the name also appears in other text. In WordsHoldTests.swift, `between.components(separatedBy: "asked").count == 3` failed with `Expectation failed: (between.components(separatedBy: "asked").count → 12) == 3`; a regex count of `[(, ]asked[,)]` gave 5, not 2. Fix: rename the stream to a name unused in that function (`rawWords`) and count that name instead.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L902 tool","c4cabdc5:L915 tool","c4cabdc5:L921 tool"],"by":["claude-code"]} -->

## D-85405 Ship-fix 7: 'Her mind is ready' notice shows once per download
Decision: the 'Her mind is ready' notice shows once per download and stays hidden across launches (AmikaCore/Sources/AmikaCore/MindReadyNotice.swift; glue in AmikaPhone/Onboarding/PhoneSetup.swift). Why: the old rule showed it whenever her mind went from not ready to ready while the app ran, and every launch starts not ready until her file is checked, so the notice came back on each launch, days after the download. Rejected: keeping the in-memory not-ready-to-ready edge rule.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1043 agent","c4cabdc5:L1054 agent","c4cabdc5:L1076 agent"],"by":["claude-code"]} -->

## F-tools-85403 checkpoint rejects --summary; the positional form exited 1 and saved nothing
node .context-librarian/cli.mjs checkpoint --summary "..." --next "..." (unverified) failed with unknown flag --summary for checkpoint; see node .context-librarian/cli.mjs checkpoint --help (unverified). Retried with the text as a positional argument and `--next`; it exited 1 and printed the command's usage text, and nothing was saved. The worker recorded its state in the reply file and the commit message instead.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L981 tool","c4cabdc5:L985 agent","c4cabdc5:L986 tool"],"by":["claude-code"]} -->

## D-85406 Home's Morning card: morning window or pending day line only, and time words come from the clock on each read, never aft
Decision: Home's Morning card (MorningHomeCard) shows only in the morning window or while her day line waits. Its time words are made on each read by the clock, so a stale time is not kept. The card never shows from noon on. Pinned in AmikaCore/Sources/AmikaCore/MorningCard.swift and MorningCardTests.swift (commit cd39924).
Why: the user's cross-session message: "The Morning card read 'Good morning. It's 8am.' at about 11:10 ... a morning card after noon is wrong either way."
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1111 agent","c4cabdc5:L1193 agent","c4cabdc5:L1207 agent"],"by":["claude-code"]} -->

## D-85407 Setup on Home folds to one line once her mind is ready
Decision: once her mind is ready, the Setup card on Home is one line (what is left, the Watch) that opens the whole card, where the row can be acted on. Commit 7a5a056. Tests in AmikaCore/Tests/AmikaCoreTests/SetupHomeLineTests.swift.
Why: the code comment states the card was filling half of Home for days, and the Watch row's action sits only in the full card.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1232 agent","c4cabdc5:L1256 agent"],"by":["claude-code"]} -->

## F-tools-85404 send_message from a worker session is refused with elevated_session_untrusted_device
A worker session's send_message to the lead's session was refused with `elevated_session_untrusted_device`; nothing was sent. It was asked for twice and tried once. Worked: the report goes into a file in the repo (docs/briefs/ship-fix-reply.md) and into the commit subjects, pushed on the worker's branch.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1318 tool"],"by":["claude-code"]} -->

## D-85408 ship-fix: faults 8, 9, 10 reverted on claude/v15-ship-fix; fix 7 kept
Decision: Revert ship-fix faults 8, 9 and 10 on claude/v15-ship-fix (reverts 74ca54f, 338d31d, b3880c3); keep fix 7 (its deletedAll pin in AmikaPhone/Onboarding/PhoneSetup.swift). Pushed at e39484f.
Why: The lead reassigned the three Home faults to another builder (app-pro), so they must not stay on this branch.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1344 agent","c4cabdc5:L1360 agent","c4cabdc5:L1361 agent","c4cabdc5:L1371 agent"],"by":["claude-code"]} -->

## F-voice-85401 Home's Talk button does not run the Chat path; the 25 s hang is not yet traced to a cause
Home's Talk calls `model.wiring.talkTapped()` (Views/HomeWiringViews.swift:20,35; long-press on her HomeStageViews.swift:277), not `phoneTalkTapped`. `phoneTalkTapped` is Chat's button (Views/ChatStatusBar.swift:130) and the intent (Intents/PhoneIntentDoor.swift:66). `Listening... Tap to cancel` is `PhoneTalk.buttonTitle` (Core/PhoneWiring.swift:806), visible text only on the full button at accessibility sizes.
Home Talk has no wall-clock recording limit; Chat's has 20 s (PhoneWiring.swift:372 vs StreamingRelay.swift:740).
`LiteListener.transcribe` can take 15 + 10 s, and a failed Home turn can run it twice (LiteAmika.swift:156,185; PhoneModel.swift:2766,1363). The 30 s queue give-up is silent for Home Talk (PhoneModel.swift:1844,2151).
The checkup's speech row skips mic, VAD and SFSpeech (PhoneCheckup.swift:153).
Cause on the real iPhone: not measured (read-only trace; the mapping above is read from code, the cause is inferred).

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1406 subagent"],"by":["claude-code"]} -->

## D-85409 Home's Talk recording has a 20 s clock while listening
Decision: Home's Talk (`PhoneWiring.talkTapped`) ends a recording by the clock after 20 s (`AwaitBound.recording`), as Chat's recording already does. It also returns after a mic start failure.
Why: AwaitBound.recording's comment: "the recorder's own 5 s and 10 s count sound, and a microphone that gives none would never reach them." Home's Talk had no clock limit while listening, so a silent mic left it listening with no end.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1530 agent","c4cabdc5:L1544 agent","c4cabdc5:L1545 tool","c4cabdc5:L1565 agent","c4cabdc5:L1572 tool"],"by":["claude-code"]} -->

## D-85410 Talk listening: a click does not start the turn; nobody speaking gets 8 s
Decision: UtteranceRecorder (AmikaCore/Sources/AmikaCore/WakeWord.swift) does not judge the first 0.3 s; sound under 0.2 s is a click, not a first word; with nobody speaking listening ends at 8 s (was 5 s); the clip starts 0.5 s before the first word and is 10 s at most. Home's Talk, Chat's Talk and the request after a wake share this recorder. Commit b8064bf on claude/v15-ship-fix.
Why: the lead's measurement on the real iPhone was that listening ended about a second after the tap. Any 60 ms of sound started the turn, so a click ended it after 1.5 s of quiet and the clip held no words.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1624 tool","c4cabdc5:L1669 agent","c4cabdc5:L1682 agent","c4cabdc5:L1707 agent"],"by":["claude-code"]} -->

## F-voice-85402 Pre-fix UtteranceRecorder: any 60 ms of sound counted as the first word
Before b8064bf, UtteranceRecorder in AmikaCore/Sources/AmikaCore/WakeWord.swift took any 60 ms of sound as the start of speech. A click at the tap or at microphone start therefore began the turn, and 1.5 s of quiet ended it with no words to transcribe. Which sound starts it on the phone is not measured.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1707 agent"],"by":["claude-code"]} -->

## F-voice-85403 The checkup's clip path has no listening rule; the Watch's Talk has a separate one
The phone checkup's clip goes straight to the analyzer with no listening rule, so the checkup cannot show the listening fault. The Watch's Talk uses VoiceCapture (AmikaCore/Sources/AmikaCore/VoiceCapture.swift) with an end-of-speech rule of the same shape; b8064bf did not change it, and nothing is measured on a Watch.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1663 agent","c4cabdc5:L1707 agent"],"by":["claude-code"]} -->

## F-voice-85404 Inference only: the 25 s hang on Home's Talk
The 25 s on Home's Talk equals the analyzer's 15 s limit plus the fallback recognizer's 10 s. This is an inference that fits only if the title had changed or the compact microphone button was showing. The reason is dropped at PhoneModel.swift:2766 (`try?`), so Home shows nothing. Not measured. Home's Talk is PhoneWiring.talkTapped; it records a whole clip and transcribes it, with no streaming. See F-voice-85401.

<!-- librarian {"since":"2026-12-23","evidence":["c4cabdc5:L1595 agent","c4cabdc5:L1627 agent"],"by":["claude-code"]} -->

## D-85411 Home's care line scrolls on to the card's first number
Decision: after her fixed care line, Home scrolls on to the card's first number (`HomeCare.numbersID`), moving only as far as needed, so a card taller than the screen keeps its numbers on screen. Why: Compile 51471884521 failed whole-AccessibilityL at `AmikaPhoneUITests/HomeCareLineUITests.swift:65` ('the card's numbers are not on Home's screen'). The cause is the agent's reading of the code, not measured.

<!-- librarian {"since":"2026-12-24","evidence":["c4cabdc5:L1805 tool","c4cabdc5:L1866 agent","c4cabdc5:L1940 agent"],"by":["claude-code"]} -->

## D-85412 HomeCareLineUITests runs one test per text size
Decision: `HomeCareLineUITests` has 24 tests, one per text size (12 sizes, whole figure and portrait), each with its own 600 s bound. Why: Compile 51471884521 ran the twelve sizes in one test, so a slow or failing size took the others' time.

<!-- librarian {"since":"2026-12-24","evidence":["c4cabdc5:L1867 tool","c4cabdc5:L1940 agent"],"by":["claude-code"]} -->

## F-ci-85401 Pushing REQUEST.md without [skip ci] also starts release-probe
A push that changes `docs/compile/REQUEST.md` without `[skip ci]` starts compile.yml; the standing `release-probe` line in that file also starts the release-probe job. b6f3670 started Compile 51492769769 with a release-probe job too. The line was left in place.

<!-- librarian {"since":"2026-12-24","evidence":["c4cabdc5:L1935 agent","c4cabdc5:L1940 agent"],"by":["claude-code"]} -->

## F-tests-85402 TurnCards pin compares Home's card line exactly
`chatAndHomeDrawTheOneCard` in `AmikaCore/Tests/AmikaCoreTests/TurnCardsTests.swift` pins Home's CrisisCardView(...) (unverified) line as an exact string; changing Home's card line failed it at `TurnCardsTests.swift:396` until the pin was updated to the new line.

<!-- librarian {"since":"2026-12-24","evidence":["c4cabdc5:L1879 tool","c4cabdc5:L1892 agent","c4cabdc5:L1893 tool"],"by":["claude-code"]} -->

## F-voice-85405 Talk fault fix and what is still uncovered
`UtteranceRecorder` in `AmikaCore/Sources/AmikaCore/WakeWord.swift` took any 60 ms of sound as the first word, so a click at the start plus 1.5 s of quiet ended listening with no words. Fixed in b8064bf (first 0.3 s not judged, sound under 0.2 s a click, nobody speaking 8 s as `noSpeechSeconds`, clip starts 0.5 s before the first word). Not covered: her own voice playing when Talk is tapped; the Watch's `VoiceCapture` has the same shape of rule and is unchanged; haptics fire at HomeStageViews.swift:276 and PhoneAlwaysListening.swift:518 just before listening and are not moved. Not measured on a device.

<!-- librarian {"since":"2026-12-24","evidence":["c4cabdc5:L1721 tool","c4cabdc5:L1725 agent","c4cabdc5:L1745 agent"],"by":["claude-code"]} -->
