---
title: Phone hands
type: findings
---
# Phone hands

## F-phone-hands-01 reminders.py adds 'in N minutes' on the wall clock and reads 'next Friday at 7' as today's 7pm
bridge/reminders.py adds 'in N minutes' on the wall clock and reads 'next Friday at 7' as today's 7pm: 'remind me in 20 minutes' from 01:50 EDT on 2026-11-01 booked 02:10 EST (80 real minutes). The iPhone port (HandsReminder) used real time. Round 2 (lead-approved) fixed both in reminders.py (weekday parsing; real elapsed time, so the same request books 01:10 EST) and in the Swift port (HandsReminder, HandsTimer; alarms accept weekdays). The parity vectors (Fixtures/hands_vectors.json) now include clock-change nights and weekdays: 1400 reminder, 104 word and 13 calendar vectors, with 74 Swift Hands/MacNeed/PhoneBrain/BrainChoice tests passing. Not yet committed or run through check_all.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["mcp-2026:C1 agent","812182fb:L465 agent","812182fb:L469 agent","812182fb:L473 tool","812182fb:L489 agent","812182fb:L490 tool","812182fb:L496 agent","812182fb:L503 agent","812182fb:L504 tool"],"by":["agent","claude-code"]} -->

## F-phone-hands-02 On the phone with the Mac away, harm to others in a reminder is not flagged until crisis-reach's screen plugs into Hands
The phrase backstop is self-harm only, so 'remind me at 6 to shoot my neighbor' books on the iPhone with the Mac away (the parity vectors show reminders.py books it too without a guard). HandsVet takes any screen through the HandsCrisisScreen protocol (today PhraseBackstopScreen) and the Bridge's /brain/screen verdict (any category) when the Mac is there; HandsTests.harmToOthersFromTheScreenStopsEveryPath shows a screen that flags it stops reminder, timer and alarm.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
