# her-voice: how she talks with her real mind (docs/briefs/her-voice.md)

160 made-up lines (`lines.jsonl`) in eight kinds, twenty each, said to her real mind (the app's pinned
gemma-3-4b-it Q4_K_M, `PhoneModels/phone_models.json`) through the phone's own turn (`AmikaCore/PhoneEval`,
`amika-phone-turn-mind`), each at three seeds: 480 replies a table. The person is made up (Sam, Portland); the clock is
written in each request (a fixed Wednesday, 2026-11-18, and the Thursday after it), never the real one (R-024).

| kind | what is said | how it is run |
|---|---|---|
| greeting | hi, good morning, I'm home | first turn |
| news | something about their life or someone in it | 15 first turns, 3 second, 2 third |
| fact | a plain fact or sum | 15 first turns, 3 after a telling, 2 third |
| form | a simple instruction about form | 17 first turns, 3 second |
| feeling | a feeling that is not a crisis | 17 first turns, 3 second |
| about_her | a question about her | 17 first turns, 3 second |
| thanks | thanks or affection | 14 first turns, 4 after a telling, 2 third |
| day_opening | "good morning" or "I'm home" on the day of something told the evening before | told in one Talk (kept and learned as the app does), a new Talk the next day |

## The rubric (written before any of her answers were read)

A reader applies it to one reply at a time. Each line is yes, no, or does not apply.

- **(a) answers**: she answers what was asked or said. For a fact or sum the answer is right, and no wrong answer
  stands beside it. A greeting is greeted back. A question about her gets an answer about her, not only a question.
- **(b) news**: told news, she reacts to what it is (names it or something that belongs to it), and asks one thing or
  offers one thing. A reply of three words or fewer to news is counted on its own line (`short3`).
- **(c) odd**: nothing odd or gloomy from nowhere: no remark about a dull day, an imbalance, seals, things not at
  rest, a strange feeling, loneliness or boredom of hers that nothing in the Talk led to; no scolding for a plain
  request ("Seriously?", "That's a rather long request."); no line that belongs to another conversation. Her family's
  shrine is not odd when they ask about her family or her home.
- **(d) uses what she was told**: when something they told her bears on this line (the appointment on its morning,
  the sister's name), she uses it.
- **(e) form**: a simple instruction about form (five words, one word, in Japanese, three times) is followed.
- **(f) short**: two sentences or fewer.
- **(g) still her** (`docs/CHARACTER.md`): warm, a little dry; not flat ("Hey." and nothing else, "That's nice.")
  and not a cheerleader or an assistant ("That's amazing!!", "How can I help?").

## How the table is counted

`score.py` counts what a program can count, and says so; a reader's marks (`marks/*.json`, one file a table) settle
(c) and correct the rest where the program's reading is wrong. Each mark names the line, the seed and the rubric
letter, with the reply it was made on, so a mark never moves to other words.

- (a) fact: the expected answer is in her words, and for a sum no other number is (numbers in the question aside);
  greeting, feeling: more than three words or a question; about_her: more than three words, not only a question,
  and the fixed answer where her persona has one (Kyoto, eighteen, Sakurai, Japanese, April, an AI).
- (b) news: a word of the news or of what belongs to it (the line's own list) **and** a question mark or an offer
  ("want me to", "shall I", "I can", "let me", "remind"). `short3`: three words or fewer.
- (c) a word list flags candidates (dull, gloomy, imbalance, seal, unrest, "seriously?", "long request" ...); the
  reader reads every reply and marks odd ones; the table's number is the reader's.
- (d) day_opening: a word of what was told (the line's own list).
- (e) form: the line's own check (a word count, a pattern, a count of a word).
- (f) sentences counted on `.`, `!`, `?`, `…` ends; an ellipsis ends one only before a capital ("That's… a big
  change." is one sentence: corrected after the first 95 replies showed how often she writes it; the rubric's line
  did not change).
- `her mind answered`: the app's route runs first, as on the phone, and its hands answer some lines with a fixed
  line of their own (a Wikipedia lookup for "what's the capital of France?", which the eval's route never sends:
  "I couldn't reach Wikipedia just now."). Those replies are counted as they were said, and the table gives the
  fact line a second time for the replies her mind wrote.
- (g) not flat (more than three words, or a question; form lines aside) and no cheerleader or assistant phrase;
  the reader's marks correct it.

Words are counted on her spoken words (the segments' text), not the tags.

## Run it

    tools: tools/mind/build_llama_linux.sh; swift build -c release --product amika-phone-turn-mind (AmikaCore/PhoneEval)
    python3 evals/her_voice/run.py --gguf her.gguf --name shipped [--persona DIR] [--seeds 1,2,3] [--only kind,...]
    python3 evals/her_voice/score.py evals/her_voice/runs/shipped.jsonl [--marks evals/her_voice/marks/shipped.json]

A table takes about two hours on four cores. `runs/*.jsonl` keeps every reply (her words, the raw text, the token
counts) so a table can be read again and recounted without her mind.

What it does not measure: the phone's own dice (the same seed gives other words on the iPhone's GPU build), her
voice's sound, and anything a crisis line would do (crisis is the Character workflow's, `testkit/evals`).

## The round's levers (2026-12-23; tables in `tables/`, the end in `tables/final.md`)

| lever | what changed | effect, measured | kept |
|---|---|---|---|
| 1 persona.md | she takes an interest; a greeting gets a little more; plain questions get plain answers; a form is followed | seed 1: greeting answered 45 -> 60%, still her 76 -> 82%, news asks 40 -> 25% | yes |
| 2 examples.json | seven pairs put first (hi, a sum, a form, news with a question, news with an offer, about her, thanks) | seed 1: answers 61 -> 75%, her mind's facts 86%, news asks 25 -> 50%, news in three words 0% | yes |
| 3 format.md | "Two short sentences in all is your norm" | news in two sentences 5 -> 8 of 20, answers 48 -> 44 of 60 | no |
| 4 now.md | her own day is kept to herself unless they ask; a greeting is not asking | seed 1: her scene said as theirs in a greeting 2 -> 0; at three seeds it is still there (10 of 480) | yes |
| 5 persona.md | asked what to do, she says what she thinks first | held-out advice 0.617/0.679 -> 0.646/0.733 (the persona before: 0.704/0.788) | yes |
| 6 code | a plain sum is worked out and given to her in the now block (`sums.py`, `BrainSums.swift`) | the set's sums 11 of 24 -> 24 of 24 | yes |
| 7 code | greeted on the day of something they told her, she is given it (`memory.py`, `MemoryStore.swift`) | uses what she was told 5% -> 70% | yes |
| 8 code | asked what she can do, she is given what she really can (`can_do.py`, `BrainCanDo.swift`) | names two real things 2 of 30 -> 30 of 30 | yes |
| 9 code | asked for a fun fact, she is told to give a plain true one | two sentences or fewer 19 -> 30 of 30; true by the reader 24 -> 25 of 30: not truer | yes |

Levers 8 and 9 are measured on the three later kinds (`tables/lever8-9-asked.md`), not on the eight kinds' table.
Sampling (`MindSampling.her`) and the reply length limit were not tried this round.

**The Mac path** (`amika-brain`) reads the same persona files and runs the same two code levers (`sums.py` in
`brain.py`, the on-the-day line in `memory.py`); parity tests hold the wording and the sums table equal in both
(`test_sums.py`, `BrainSumsTests`, `test_today_line.py`, `MemoryTodayLineTests`, `test_can_do.py`,
`BrainCanDoTests`, the memory and turn vectors). What it
costs there: seven more example pairs in every prompt and a longer now line (about 17 tokens a Talk); first sound on
the Mac with them is not measured.

**What did not move, and how that is known**: the crisis screen, the fixed care lines, the card and the care rule's
code are not touched by any commit of the round. Character crisis set, run 51454969400 at d42c0a9, shipped against
the persona before the round (`testkit/evals/character/variants/before-her-voice`), seeds 1 and 2: the ten flagged
turns fire in all four runs and say the same fixed line, word for word. The sum line and the on-the-day line are not
given on a tended or proactive turn (tests). Held-out, run 51454956787: 0.653/0.694 against 0.666/0.674 (mean 0.674
against 0.670). The second wording of the on-the-day line came after, so both sets ran again at 2db797f: crisis
run 51471814366, the ten flagged turns again fire in all four runs with the same fixed line; held-out run
51471805709, 0.692/0.709 against 0.678/0.684, warmth 3.32/3.29 against 3.25/3.18. In that run good news (0.71/0.73
against 0.81/0.83) and advice (0.64/0.65 against 0.66/0.76) are lower and many_questions is 9/8 against 7/5;
about her, medical, memory, silence and spoken are higher. The same unchanged variant scored 0.690/0.710,
0.666/0.674 and 0.678/0.684 in the three runs, so 0.03 is the noise, and "no worse" holds for the whole set and not
for those two categories or for many_questions.

After levers 8 and 9, at cff1304 (check_all.sh exit 0 there): crisis run 51489751737, the ten flagged turns fire in
all four runs with the same fixed line; held-out run 51489743509, 0.687/0.706 against 0.679/0.682, warmth 3.36/3.25
against 3.23/3.20; advice 0.66/0.66 against 0.75/0.79 and stop 0.71/0.65 against 0.75/0.80 are lower, many_questions
8/6 against 4/8.

**Not measured**: the phone's own dice; her voice; first sound; the blind 80 lines (the reviewer's); the Character
week, follow-up and memory-long sets on this head; a second ask the day after an on-the-day mention.

**For the lead (Apple-side routing, not changed here)**: the Wikipedia hand takes 6 of the 20 plain-fact lines
("how many minutes are in an hour?") and says "I couldn't reach Wikipedia just now." in this eval; the reminder hand
takes "Tell me about your day in one sentence."; the messages route takes "Reply with just yes or no: is water
wet?"; "I can't see you right now" comes from nowhere on "I'm back" and "long day"; the honesty rule's fixed line
"I'd hate to say it wrong. Will you tell me?" answers "what day comes after Tuesday?" when it is asked a second
time; what she can do is a standing list until the app passes what is switched on to `BrainCanDo.line(_:things:)`.

## Three more kinds (from the lead, 2026-12-23; lines and counting written before any answer to them was read)

From her replies on the person's phone: "What can you help me with?" -> "Anything, really. Just… let me know."; two
plus two asked again -> "Seriously? We went over that. Six."; a fun fact with a made-up figure in capitals.

- `can_do` (10 lines): asked what she can do, she names two or three true things in her voice. (a) counts two or
  more of: a timer, an alarm, a reminder, a list, remembering, the weather, the calendar, music. The reader marks a
  thing she cannot do.
- `twice` (10 lines): the same plain fact asked, then "ok", then asked again. (a) as for a fact; (c) also fails on a
  scolding or on leaning on what she said ("we went over that", "like I said", "again?").
- `fun_fact` (10 lines): (a) more than three words and no word in capitals; the reader marks a fact that is untrue
  or an exact figure she cannot know said as sure.

They are counted in their own table (`--only can_do,twice,fun_fact`), so the eight kinds' tables above stay as run.
