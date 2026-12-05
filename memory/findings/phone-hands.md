---
title: Phone hands
type: findings
---
# Phone hands

## F-phone-hands-01 reminders.py adds 'in N minutes' on the wall clock and reads 'next Friday at 7' as today's 7pm
bridge/reminders.py: now + timedelta on a ZoneInfo datetime is wall-clock arithmetic, so 'remind me in 20 minutes' at 01:50 EDT on 2026-11-01 books 02:10 EST (80 real minutes). The iPhone port (HandsReminder) uses real time; the parity vectors (Fixtures/hands_vectors.json, 462 reminder vectors) leave clock-change nights out, and HandsTests.inMinutesIsRealTimeAcrossTheClockChange pins the iPhone's behaviour. Also: a weekday is ignored ('remind me next Friday at 7 to X' books today 7pm); kept in the port for parity, refused for alarms (HandsTimer.otherDay). Not fixed in the Bridge: reminders.py is the lead's to change.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-hands-02 On the phone with the Mac away, harm to others in a reminder is not flagged until crisis-reach's screen plugs into Hands
The phrase backstop is self-harm only, so 'remind me at 6 to shoot my neighbor' books on the iPhone with the Mac away (the parity vectors show reminders.py books it too without a guard). HandsVet takes any screen through the HandsCrisisScreen protocol (today PhraseBackstopScreen) and the Bridge's /brain/screen verdict (any category) when the Mac is there; HandsTests.harmToOthersFromTheScreenStopsEveryPath shows a screen that flags it stops reminder, timer and alarm.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
