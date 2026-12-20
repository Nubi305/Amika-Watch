---
title: Phone hands
type: findings
---
# Phone hands

## F-phone-hands-02 On the phone with the Mac away, harm to others in a reminder is not flagged until crisis-reach's screen plugs into Hands
The phrase backstop is self-harm only, so 'remind me at 6 to shoot my neighbor' books on the iPhone with the Mac away (the parity vectors show reminders.py books it too without a guard). HandsVet takes any screen through the HandsCrisisScreen protocol (today PhraseBackstopScreen) and the Bridge's /brain/screen verdict (any category) when the Mac is there; HandsTests.harmToOthersFromTheScreenStopsEveryPath shows a screen that flags it stops reminder, timer and alarm.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-hands-26800 hands_vectors.json regenerates byte-identical after the Bridge rule change
Running amika-watch-bridge/tools/gen_hands_vectors.py after the round 3 reminder rule rewrote AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json with identical bytes (1400 reminder, 104 word, 13 calendar vectors). That held for round 3 only. Round 4 (a reminder with no time is not booked) moved 70 reminder vectors (five untimed sentences at 14 clocks); the word and calendar vectors did not move. Round 4b's spelled-number change was brought back to byte-identical with round 4a. The Python reminder tests and test_hands_talk.py passed after each change.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L2790 tool","812182fb:L2797 agent","812182fb:L3528 agent","812182fb:L3772 tool","812182fb:L3776 tool"],"by":["claude-code"]} -->

## F-phone-hands-26801 Apple's AlarmManager.cancel(id:) page does not give the error for an unknown id
Apple's documentation for AlarmManager.cancel(id:) says it cancels the alarm with the specified ID and deletes it even with a repeating schedule. The page does not say what is thrown for an unknown id; the AlarmError page had no usable text. Not checked on a phone.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8284 agent","812182fb:L8285 tool","812182fb:L8287 agent"],"by":["claude-code"]} -->

## F-phone-hands-26802 A reminder time with no am/pm: the next matching clock time; with a day it had no rule and 12 booked midnight (before ro
With no day, 'remind me at N to stretch' books the next N o'clock, am or pm, whichever is first after now (New York: at 00:30, 1 gives 01:00; at 13:05, 1 gives 01:00 the next day; at 17:40, 3 gives 03:00 the next day). Python and Swift agree.
Before round 39, with a day and no am/pm the rule could not apply: 'remind me at 5 tomorrow' booked 5am, and 'remind me at 12 tomorrow to call' booked 2026-12-02T00:00:00-05:00 (asked at 2026-12-01T13:05 New York); 'remind me on friday at 12 to call' booked 2026-12-04T00:00:00-05:00. Round 39 changed this: 12 with a day is noon, so those two sentences now book 2026-12-02T12:00 and 2026-12-04T12:00, and 'remind me at 5 tomorrow' books 17:00.
The lead's proposed rule (with a day and no am/pm, 1 to 7 is pm and 8 to 11 is am) would change 28 of 1680 vector rows, from two sentences: 'remind me next Friday at 7 to call Sam' (07:00 to 19:00) and 'remind me at 6 05 tomorrow to water the tomatoes' (06:05 to 18:05). None of the 214 reminder sentences in the Swift tests change. In a probe with the rule patched, tests/test_hands_vectors.py::test_the_iphones_hands_vectors_are_current failed (1 failed, 304 passed).
Superseded in part by the round 39 ruling: 6 and 7 with a day and no am/pm now ask back instead of reading pm; 1 to 5 pm, 8 to 11 am and 12 noon stand. See the round 39 decision.
Corrected 2026-12-15 by the self-check (L10951); it said: "With no day, 'remind me at N to stretch' books the next N o'clock, am or pm, whichever is first after n…

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L10795 tool","812182fb:L10806 tool","812182fb:L10811 agent","812182fb:L10848 tool","812182fb:L10951 tool"],"by":["claude-code"]} -->

## F-phone-hands-26803 Round 39 vector regeneration: 28 reminder rows changed, 84 added
Running amika-watch-bridge/tools/gen_hands_vectors.py after the round 39 day rule wrote 1764 reminder, 130 word, 13 calendar and 1414 ask-back vectors. Against the previous file, reminder rows changed 28 and were added 84, none removed. The 28 changed rows are 'remind me next Friday at 7 to call Sam' and 'remind me at 6 05 tomorrow to water the tomatoes' at each clock (now they ask back). Word and calendar vectors did not change. The regenerated file passes the --check mode and matches the Bridge.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11044 tool","812182fb:L11140 tool"],"by":["claude-code"]} -->

## F-phone-hands-26804 reminders.py adds 'in N minutes' on real time and parses weekdays; 'next Friday at 7' asks, not today's 7pm
Replaces F-phone-hands-01.

bridge/reminders.py now adds 'in N minutes' as real elapsed time (_utc(now) + timedelta), so it no longer lands on the wrong side of a clock change. Weekdays are parsed: 'remind me on Friday at 5 to pick up the dry cleaning' books Friday 17:00, and 'remind me next Friday at 7 to call Sam' asks 'Morning or evening?' (a bare 6 or 7 with a day asks, round 39) rather than booking today's 7pm. The parity vectors (Fixtures/hands_vectors.json, 1764 reminder vectors as regenerated in round 39) include clock-change nights and weekdays. HandsTests.inMinutesIsRealTimeAcrossTheClockChange pins the iPhone's behaviour. Alarms accept weekdays and refuse only a day she cannot book (e.g. 'next week at 7').
Corrected 2026-12-15 by the self-check (L11012, L11083); it said: "bridge/reminders.py: now + timedelta on a ZoneInfo datetime is wall-clock arithmetic, so 'remind me in 20 minutes' at 01:50 EDT on 2026-11-01 books 02:10 EST (80 real minutes). The iPhone port (HandsReminder) uses real time; the parity vec…"

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11012 tool","812182fb:L11083 tool"],"by":["claude-code"]} -->

## F-phone-hands-28900 RouteMirrorTests pins the exact text of PhoneHands' Hands.reply call
RouteMirrorTests reads AmikaPhone/Services/PhoneHands.swift as text and requires `Hands.reply(to: said, intent: intent` and a call ending `among: among)`. Adding a parameter at the end of Hands.reply's signature fails `theAppTakesTheSameStepsInTheSameOrder()`. Fix: keep the call order in PhoneHands and move the parameter in the signature instead (errands step 2, 7013fca).

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L791 tool","4cb2a130:L802 tool","4cb2a130:L806 agent"],"by":["claude-code"]} -->
