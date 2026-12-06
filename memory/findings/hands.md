---
title: Hands
type: findings
---
# Hands

## F-hands-01 Blind round 12 on hands round 3 (8eb0ee3): talk taken 9 of 30, bar not met; round 4 is approved
fable-review-app's fresh set (30 talk that sound like bookings, 20 requests with fillers; written before reading the rules, scored once, then pushed as docs/reviews/tests-on-lead/FableAppReviewRound12BlindTests.swift on its branch, 5b3de1f): Hands.intent takes 5 of 30 talk lines, all reminders (an untimed 'remind me to <a resolve or a comfort>', 'remind me about <a memory>', and 'remind me tomorrow why …'); MacNeed takes 4 more, all .tools on timer or alarm words used as figures, which the hands had rightly declined. Requests the hands lose: 2 of 20 (a spelled-out hour is not read as a time; 'I need a reminder to …' is not an order). On the round 10 set the same head loses two alarm requests that 051e78f7 took ('for seven', 'at eight'). HandsSlot (the one-turn slot after a bare order) holds on privacy: in memory only, emptied by Delete All, 120 s, no words kept; two bugs: after a bare 'remind me' an answer starting 'about …' with no time books, and the slot is emptied only inside PhoneHands.line. Round 4 (approved): a reminder books only with a time and to/about/that + words or nothing; hours one to twelve after at/for/by are a time; 'I need a reminder' is an order; the slot's answer needs a time and the slot is emptied at every other turn's entry; MacNeed stops claiming timer, alarm and reminder words (phone-turn). Then a new blind set.
Why: D-422's bar is talk taken <= 1 of 30 on a fresh set

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-hands-02 Blind round 14 on the hands (round 4 + spelled-out numbers, c3ed22e2): talk taken 0 of 30, the bar is met
The app's reviewer wrote 30 lines of talk and 20 requests before reading the head's rules and ran them once on c3ed22e2. Hands.intent: talk taken 0 of 30; requests not taken 8 of 20 (6 sideways wordings with no timer, alarm or remind word; 1 with the time before the order; 1 turning off a named alarm); all 12 plain requests taken, every spelled-out number among them. MacNeed.of, its number before B2: talk taken 1 of 30 (.tools on a line that begins with setting an alarm among evening worries); 1 of 20 requests claimed for the Mac (the named alarm's turn-off, which the iPhone holds). The set is on the reviewer's branch now (docs/reviews/tests-on-lead/FableAppReviewRound14BlindTests.swift, 6de916a): no longer blind, kept from the rules' authors as held-out. Not checked: what the hands booked for each request taken; what her mind says to the 8 handed to it.
Why: D-422's bar on a fresh made-up set: talk taken at most 1 of 30

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
