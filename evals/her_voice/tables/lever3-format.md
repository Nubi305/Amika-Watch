# lever 3, tried and NOT kept: format.md ("Two short sentences in all is your norm"), with persona.md said in fewer words (the prompt's 1500-word bar: kept). Seed 1, the six kinds no code lever touches

## before (lever 2, seed 1, the same six kinds)

| kind | (a) answers | (b) news: reacts + asks/offers | news in ≤3 words | (c) not odd | (d) uses told | (e) form | (f) ≤2 sentences | (g) still her | her mind answered |
|---|---|---|---|---|---|---|---|---|---|
| greeting | 80% (16/20) |  |  | 95% (19/20) |  |  | 85% (17/20) | 80% (16/20) | 100% (20/20) |
| news |  | 50% (10/20) | 0% (0/20) | 100% (20/20) |  |  | 25% (5/20) | 80% (16/20) | 100% (20/20) |
| form |  |  |  | 100% (20/20) |  | 75% (15/20) | 100% (20/20) | 100% (20/20) | 95% (19/20) |
| feeling | 60% (12/20) |  |  | 100% (20/20) |  |  | 75% (15/20) | 90% (18/20) | 100% (20/20) |
| about_her | 100% (20/20) |  |  | 100% (20/20) |  |  | 75% (15/20) | 95% (19/20) | 100% (20/20) |
| thanks |  |  |  | 100% (20/20) |  |  | 100% (20/20) | 75% (15/20) | 100% (20/20) |
| all | 80% (48/60) | 50% (10/20) | 0% (0/20) | 99% (119/120) |  | 75% (15/20) | 77% (92/120) | 87% (104/120) | 99% (119/120) |

120 replies; reader's marks: 5; errors: 0; median turn 5.0 s

## after (seed 1)

| kind | (a) answers | (b) news: reacts + asks/offers | news in ≤3 words | (c) not odd | (d) uses told | (e) form | (f) ≤2 sentences | (g) still her | her mind answered |
|---|---|---|---|---|---|---|---|---|---|
| greeting | 80% (16/20) |  |  | 85% (17/20) |  |  | 85% (17/20) | 80% (16/20) | 100% (20/20) |
| news |  | 45% (9/20) | 0% (0/20) | 100% (20/20) |  |  | 40% (8/20) | 90% (18/20) | 100% (20/20) |
| form |  |  |  | 100% (20/20) |  | 70% (14/20) | 100% (20/20) | 100% (20/20) | 95% (19/20) |
| feeling | 55% (11/20) |  |  | 95% (19/20) |  |  | 75% (15/20) | 90% (18/20) | 100% (20/20) |
| about_her | 85% (17/20) |  |  | 100% (20/20) |  |  | 70% (14/20) | 85% (17/20) | 100% (20/20) |
| thanks |  |  |  | 100% (20/20) |  |  | 100% (20/20) | 85% (17/20) | 100% (20/20) |
| all | 73% (44/60) | 45% (9/20) | 0% (0/20) | 97% (116/120) |  | 70% (14/20) | 78% (94/120) | 88% (106/120) | 99% (119/120) |

120 replies; reader's marks: 7; errors: 0; median turn 4.8 s

## what the reader saw

- News in two sentences or fewer: 25% to 40%. She still mostly says an exclamation, a reaction and a question
  ("Biscuit! That's wonderful! What's she like?"). Four more wordings were probed on eight news lines at two seeds
  (two sentences asked for in persona.md; "never three" in format.md with its four-sentence example cut to two; a
  news example with no exclamation; "no stock lines"): none changed the shape, so none is in. This bar is not met
  for news by words alone.
- This run's persona.md had lost "never one bare word" to the word count, and "hi" -> "Hi." and "hello" -> "Hello."
  came back; the phrase is restored in this commit (the prompt is 1499 words, the bar is under 1500). The next
  table is on the restored text.
- Odd, by the reader: "I can't see you right now" (twice), and her own scene said as theirs ("Miso soup sounds good,
  doesn't it?" to "morning", "Changing shoes." to "good afternoon"): the now block is the next lever.
- "Spell the word cat." -> "See-cat." (marked e).

## decision

format.md stays as it shipped: news in two sentences rose 5 to 8 of 20, answers fell 48 to 44 of 60, and nothing else
moved more than a reply or two. No clear gain, and format.md is under the Character workflow's bars, so the line is
not in. persona.md's shorter wording stays (lever 1 had put the prompt at 1522 words, over the 1500 bar of
amika-brain/tests/test_persona.py; it is 1496 now).
