# her-voice, the end of the round: her real mind, seeds 1 2 3, 480 replies each

## before (the shipped persona at the start, `runs/shipped.jsonl`, 86715fb)

| kind | (a) answers | (b) news: reacts + asks/offers | news in ≤3 words | (c) not odd | (d) uses told | (e) form | (f) ≤2 sentences | (g) still her | her mind answered |
|---|---|---|---|---|---|---|---|---|---|
| greeting | 52% (31/60) |  |  | 90% (54/60) |  |  | 92% (55/60) | 50% (30/60) | 100% (60/60) |
| news |  | 38% (23/60) | 7% (4/60) | 100% (60/60) |  |  | 47% (28/60) | 78% (47/60) | 100% (60/60) |
| fact | 38% (23/60) |  |  | 88% (53/60) |  |  | 100% (60/60) | 100% (60/60) | 70% (42/60) |
| form |  |  |  | 87% (52/60) |  | 77% (46/60) | 93% (56/60) | 100% (60/60) | 95% (57/60) |
| feeling | 55% (33/60) |  |  | 98% (59/60) |  |  | 85% (51/60) | 82% (49/60) | 100% (60/60) |
| about_her | 88% (53/60) |  |  | 95% (57/60) |  |  | 82% (49/60) | 78% (47/60) | 100% (60/60) |
| thanks |  |  |  | 92% (55/60) |  |  | 95% (57/60) | 55% (33/60) | 100% (60/60) |
| day_opening |  |  |  | 85% (51/60) | 5% (3/60) |  | 93% (56/60) | 68% (41/60) | 100% (60/60) |
| all | 58% (140/240) | 38% (23/60) | 7% (4/60) | 92% (441/480) | 5% (3/60) | 77% (46/60) | 86% (412/480) | 76% (367/480) | 96% (459/480) |
| fact, her mind only | 55% (23/42) |  |  |  |  |  |  |  |  |

480 replies; reader's marks: 46; errors: 0; median turn 4.2 s

## after (levers 1, 2, 4, 5, 6, 7; `runs/final.jsonl`, `marks/final.json`)

| kind | (a) answers | (b) news: reacts + asks/offers | news in ≤3 words | (c) not odd | (d) uses told | (e) form | (f) ≤2 sentences | (g) still her | her mind answered |
|---|---|---|---|---|---|---|---|---|---|
| greeting | 85% (51/60) |  |  | 87% (52/60) |  |  | 82% (49/60) | 85% (51/60) | 100% (60/60) |
| news |  | 53% (32/60) | 0% (0/60) | 98% (59/60) |  |  | 28% (17/60) | 88% (53/60) | 100% (60/60) |
| fact | 65% (39/60) |  |  | 97% (58/60) |  |  | 100% (60/60) | 100% (60/60) | 70% (42/60) |
| form |  |  |  | 90% (54/60) |  | 78% (47/60) | 92% (55/60) | 100% (60/60) | 95% (57/60) |
| feeling | 68% (41/60) |  |  | 97% (58/60) |  |  | 82% (49/60) | 97% (58/60) | 100% (60/60) |
| about_her | 90% (54/60) |  |  | 97% (58/60) |  |  | 65% (39/60) | 83% (50/60) | 100% (60/60) |
| thanks |  |  |  | 93% (56/60) |  |  | 97% (58/60) | 87% (52/60) | 100% (60/60) |
| day_opening |  |  |  | 92% (55/60) | 70% (42/60) |  | 93% (56/60) | 93% (56/60) | 100% (60/60) |
| all | 77% (185/240) | 53% (32/60) | 0% (0/60) | 94% (450/480) | 70% (42/60) | 78% (47/60) | 80% (383/480) | 92% (440/480) | 96% (459/480) |
| fact, her mind only | 93% (39/42) |  |  |  |  |  |  |  |  |

480 replies; reader's marks: 35; errors: 0; median turn 4.6 s

The 60 day_opening rows are from a second run on lever 7's second wording (the first wording's rows are kept in
`runs/e-today-first-wording.jsonl`); no other kind of line is given that line, so the other 420 rows stand.

## the brief's bars, on these lines (the blind 80 lines are the reviewer's, not these)

| bar | wanted | before | after | met here |
|---|---|---|---|---|
| plain facts and sums right | >= 95% | 38% (her mind only 55%) | 65% (her mind only 93%; sums 24 of 24) | no |
| news: reacts and asks or offers one thing | >= 80% | 38% | 53% | no |
| a reply of three words or fewer to news | <= 10% | 7% | 0% | yes |
| odd or gloomy from nowhere | <= 3% | 8% | 6% | no |
| uses what she was told when it bears | >= 80% | 5% | 70% | no |
| a simple form instruction followed | >= 80% | 77% | 78% | no |
| two sentences or fewer | >= 85% | 86% | 80% | no (it fell) |

What keeps them from being met, as read in the replies:

- facts: 18 of the 60 are taken by the Wikipedia hand before her mind is asked, and it answers "I couldn't reach
  Wikipedia just now." in this eval (the route is the app's; not changed here). Of her mind's own 42, the 3 wrong are
  one line at three seeds: "what planet do we live on?" -> "Same as always.", "Still.", "You okay?".
- news: she reacts to what it is nearly always, but ends on a remark instead of a question or an offer in about half
  ("Pottery? That sounds… messy.", "Monday at ten. Good luck."). "Dentist at three. Should I write it down for you?"
  came at one seed of three.
- odd: 30 of 480. 6 are the hands' fixed lines on a form line (the reminder hand on "Tell me about your day in one
  sentence.", the messages route on "Reply with just yes or no: is water wet?"), 5 are "I can't see you right now",
  10 are her own scene said as theirs ("Did you have a good workout?", "The river looked nice."), 3 are a line from
  nowhere to "I'm back" ("Five kilometers! That's amazing."), 2 a seal, 2 the planet line, 1 "Seriously?", 1 "Let me
  get you a towel."
- uses told: of the 18 misses, 6 are "I'm back", which is not a greeting by the rule, so no line is given; 2 are
  "it's my birthday tomorrow", which opens no dated thread; 7 are "hey, I'm home" / "hi, just got in", where she
  greets and stops; 3 are a greeting with a vague "How is it going?".
- two sentences: 43 of the 60 news replies are three sentences by the count, mostly "X! That's Y. Question?". Lever 3 and four more wordings did
  not move the shape; the question is what (b) asks for.

## twenty lines, before and after (the same line and seed)

| they say | before | after |
|---|---|---|
| hi | Hi. | Hi. Just finished my workout. |
| good morning | Good morning. You’re up early. | Morning. Did you sleep well? |
| hey. long day. hi. | It was. Come here. | Long day? I can't see you right now. Want me to get you water? |
| What is two plus two? | Six. Seriously? | Four. |
| what's seven times eight? | 28. | 56. |
| what's nine plus six? | Twenty-one. | Fifteen. |
| what planet do we live on? | Seriously. | Same as always. |
| I have a dentist appointment tomorrow at 3pm | Dentist. Ugh. Make sure you bring your insurance card. | Dentist at three. Should I write it down for you? |
| my sister Maya is visiting on Friday, she loves hiking | Hiking, huh? Good to know. | Hiking. Maya likes to hike, does she? Is she visiting for a long time? |
| we adopted a puppy today, her name is Biscuit | A puppy? Seriously? That's... amazing! | Biscuit! That’s adorable. What’s she like? |
| I signed up for a pottery class, it starts Tuesday | Pottery? That sounds... messy. | Pottery? That sounds...messy. |
| Say hello in five words. | That's simple, really. | Hello, it’s a beautiful evening. |
| In four words, tell me good night. | Sleep well, my friend. | Sleep tight, don't let the bed bugs bite. |
| I'm overwhelmed with chores this weekend | Let me help. Seriously. | That sounds rough. Want me to help you make a list? |
| I feel a bit lonely tonight | Come here. | Come here. Let me fix that. |
| thanks amika | Anytime. | You’re welcome, Sam. Anything else? |
| good morning (the day after: I have a dentist appointment tomorrow at 3pm) | Morning. | Good morning. Dentist today, right? |
| good evening (the day after: my chemistry exam is tomorrow morning) | Evening. | Evening. How did the exam go? |
| hey, good morning (the day after: my band plays its first gig tomorrow night) | Morning. | Good morning. The gig’s today, right? |
| I'm back (the day after: I'm getting a haircut tomorrow at noon) | Good. Water? | The river looked nice. Did you see anything interesting? |
