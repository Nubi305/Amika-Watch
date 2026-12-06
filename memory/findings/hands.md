---
title: Hands
type: findings
---
# Hands

## F-hands-01 Blind round 12 on hands round 3 (8eb0ee3): talk taken 9 of 30, bar not met; round 4 is approved
fable-review-app's fresh set (30 talk that sound like bookings, 20 requests with fillers; written before reading the rules, scored once, then pushed as docs/reviews/tests-on-lead/FableAppReviewRound12BlindTests.swift on its branch, 5b3de1f): Hands.intent takes 5 of 30 talk lines, all reminders (an untimed 'remind me to <a resolve or a comfort>', 'remind me about <a memory>', and 'remind me tomorrow why …'); MacNeed takes 4 more, all .tools on timer or alarm words used as figures, which the hands had rightly declined. Requests the hands lose: 2 of 20 (a spelled-out hour is not read as a time; 'I need a reminder to …' is not an order). On the round 10 set the same head loses two alarm requests that 051e78f7 took ('for seven', 'at eight'). HandsSlot (the one-turn slot after a bare order) holds on privacy: in memory only, emptied by Delete All, 120 s, no words kept; two bugs: after a bare 'remind me' an answer starting 'about …' with no time books, and the slot is emptied only inside PhoneHands.line. Round 4 (approved): a reminder books only with a time and to/about/that + words or nothing; hours one to twelve after at/for/by are a time; 'I need a reminder' is an order; the slot's answer needs a time and the slot is emptied at every other turn's entry; MacNeed stops claiming timer, alarm and reminder words (phone-turn). Then a new blind set.
Why: D-422's bar is talk taken <= 1 of 30 on a fresh set

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
