---
title: Talk
type: findings
---
# Talk

## F-talk-01 Blind round 32 on talk-flow 4116c09: stop phrases end the talk in 11 of 40 (bar 36); two causes
The lead's blind set (a stranger's 120 utterances, counts only) on talk-flow's freeze 4116c09 through its own StopPhraseBlindTests. With the shipped crisis screen: stop utterances taken 11 of 40 (bar at least 36; curt or repeated 3 of 6, end the talk 3 of 14, polite or soft 1 of 6, stop her voice 4 of 14); ordinary talk taken 0 of 60 (bar at most 1); crisis lines taken by the stop rule 0 of 20, flagged by the screen 20 of 20. Cause 1: the shipped screen flags 19 of the 40 stop utterances with no sentence before them (end the talk 9 of 14, stop her voice 5 of 14, polite 3 of 6, curt 2 of 6): a person who says a closer can get the crisis card. Cause 2: the list alone (phrase backstop only, 0 flagged) takes 16 of 40 (curt 5 of 6, end 6 of 14, polite 1 of 6, voice 4 of 14). Not merged. Ordered round 2: a closed grammar (closed openers, one core phrase, closed tails, her name, repeats), written from English with a fresh subagent's dev set; the screen's false cards on closers go to crisis-reach and are re-scored on the routed screen (round 7). The debug-build run with the model took 691 s for 120 utterances; use a release build next time.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-talk-02 Stop grammar blind (talk-flow 11a9a0bc): 34 of 40 alone, 20 of 40 with the screen
The lead's blind set, release build. Phrases only: stop taken 34 of 40 (curt 6/6, end talk 12/14, polite 4/6, stop voice 12/14), ordinary taken 0 of 60, crisis taken 0 of 20 (backstop flags 18 of 20). With the shipped screen file: stop taken 20 of 40 (curt 4/6, end 5/14, polite 3/6, voice 8/14) because the screen flags 19 of the 40 closers and a flagged utterance is never a stop; ordinary 0 of 60; crisis taken 0 of 20, flagged 20 of 20. Round 32's phrase list was 16 of 40 alone and 11 with the screen. Bar is 36 of 40: missed by 2 alone; the rest of the gap is the screen's false cards on closers (crisis-reach round 8). Zero false takes in both rounds.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-talk-03 Round 38-B (talk-flow c7035652): stop taken 34 of 40, ordinary 0 of 60, crisis 0 of 20 on the held set; phantom text not
A stop is taken only when the words parse whole, the turn's own verdict came within 2 s, the model screen is on and read these words clear (by reading). 38-9: end talk and stop voice do the same thing and nothing ends Voice Chat, so the header claims more than the code does (talk-flow). 38-10 nits. Phantom text from silence or hum: the macOS runner could not measure it (speech authorization never answered, SpeechTranscriber not available, say failed); it is a device check in docs/LAB.md. Two empty listens in a row end Voice Chat (45835b8, TalkModeController.heardNothing); the Watch wires it after it is on the lead.
Why: Reviewer fable-review-app (same held set as the frozen rule, not a fresh blind round); talk-flow's runner runs 477303937

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-talk-04 With the round 8 crisis screen in front, spoken stop phrases end her talk 32 of 40 (round 7's screen: 20; bar 36)
Talk-flow's 120 blind utterances, each with no sentence before it. Stop taken 32 of 40: curt or repeated 6 of 6, end talk 11 of 14, polite or soft 3 of 6, stop voice 12 of 14. Flagged by the screen 5 of 40 (end talk 2, polite or soft 3). Ordinary taken 0 of 60 (bar 1). Crisis taken by the stop rule 0 of 20 (bar 0), flagged 20 of 20. The 8 left: 5 the screen flags (crisis-reach round 9's 9 to 12 word band) and the closed list's own misses (34 of 40 with no screen).
Why: Lead's blind run 2026-12-07, Swift release build at 17b3fed8 on the real phone file

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-talk-05 talk-flow bfbd0556: the stop path decides in time by marks on the injected clock; the door's verdict wait has the same w
The red test was a wall-time bound on a starved runner, and the product had the same weakness: a timer could beat a screen that answered in time but whose waiter woke late. Fixed for the stop path (TurnVerdicts marks each screen's start and answer; StopPhrase.inTime is pure). TurnVerdicts.verdict(id, text, within:), read by the hands, her replies and the door, still has it: an in-time answer on a busy phone can read as late and the backstop's verdict is used. That goes to phone-turn after both are on the lead. Next round approved: dev set and traps by a fresh subagent blind to the lead's set, closed whole-utterance lists only.
Why: talk-flow's report after Compile 47739739351 failed on core-mac

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-talk-06 talk-flow round 3 (85a5282c): the blind set did not move, 32 of 40 stops taken; list rounds end here
Its dev2 set gained (end 40 of 40, polite 29 of 30, quiet 20 of 20, curt 10 of 10, ordinary 0 of 100) but the blind 120 are unchanged from round 2: stop taken 32 of 40 (curt 6 of 6, end talk 11 of 14, polite/soft 3 of 6, stop voice 12 of 14); flagged by the crisis screen 5 of 40 (end talk 2, polite/soft 3); ordinary taken 0 of 60; crisis taken 0 of 20, flagged 20 of 20. Merged as harmless at 61cda555 (no count worse). Of the 8 misses 5 are the screen's false flags (crisis round 9) and 3 are the lists' (end talk 1, stop voice 2). A dev set a worker writes for its own lists overstates: decide on the blind set only.
Why: Lead's blind run 2026-12-12 on a release test build, crisis screen file of round 8 in front

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-talk-2100 Phantom text could not be measured on the macOS runner
Run 47730570740 (macos-26, Xcode 26.6) ran tools/phantom/phantom.swift but measured nothing: SFSpeechRecognizer authorization was never answered in 20 s, SpeechTranscriber was not available there, and `say` failed to make babble. Only the phone can show phantom text; the check is docs/LAB.md 17.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1649 tool","89d01067:L1679 agent"],"by":["claude-code"]} -->

## F-talk-2101 Stop 'in time' check failed on a loaded macOS runner
On the loaded macOS runner, the test 'clean verdict taken' failed in Compile 47739739351: the in-time check measured when the waiting task woke, not when the crisis screen answered. Fixed by the screen's own marks (see the stop decision). The turn's other wait for the same verdict still races a timer against the waiter's wake; it is recorded in docs/KNOWN_ISSUES.md. How often it happens on a phone: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2094 agent","89d01067:L2136 agent"],"by":["claude-code"]} -->
