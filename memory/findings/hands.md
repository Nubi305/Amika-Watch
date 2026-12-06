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

## F-hands-03 Hands blind round 15 on phone-hands 2004f69f: talk taken 0 of 30, bar met; no wrong time booked
fable-review-app wrote 30 talk lines and 20 requests in round 5's two new shapes (a time before the order; turning an alarm or timer off), a third as speech-to-text writes them, a third run-on, and ran Hands.intent and MacNeed on phone-hands 2004f69f (its branch c0c11e8, FableAppReviewRound15BlindTests.swift). Talk taken: hands 0 of 30, MacNeed 0 of 30. Requests not taken 3 of 20, all turning off: the time in words before the noun ('seven a.m. alarm', 'six thirty alarm'; '7am' and '6:30' are taken) and one run-on; MacNeed claims 1 of them for the Mac. All ten time-first requests book the said time; nothing booked at a time he did not say. 15-a (low): 'At six thirty wake me up' asked at 14:00 books 6:30pm today. 15-b (nit): names are not kept (an alarm 'for the gym' is stored as 'Alarm'), so a cancel by name asks which among several. A cancel that matches two alarms cancels nothing and asks which; the next turn was not checked. All sent to phone-hands as round 6.
Why: The reviewer's blind set, written before it read the code, run once; merged at e7f221ee.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-hands-04 Blind round 18 on hands round 6 (d98f02a5): talk 0 of 30, wrong time 0, BLOCKER 18-a cancel-all after a narrowed Which o
fable-review-app, set committed before reading the code (its branch 4c2a609). Talk taken 0 of 30 (bar met). 30 requests: right action and time 19, not taken 7, name not kept or not found 4, wrong time booked 0, wrong thing cancelled in the set 0. 18-a (reproduced 4 of 4, HandsNames.which): after 'You have 2 alarms like that', the answers both / all of them / both of them become 'cancel all my alarms' and cancel every alarm or timer. Also: only 'wake me (up)' is taken as a wake-up (get me up, a wake-up at, waking me not taken); names after the time or duration not kept; 18-d cancel by a two-word name or one with an apostrophe not taken and MacNeed says .tools; day + part of day not taken; 'wake me at six every morning' not taken. Wake rule edges and both clock changes hold where taken. Sent to phone-hands as classes.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
