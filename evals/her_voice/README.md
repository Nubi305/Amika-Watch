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
