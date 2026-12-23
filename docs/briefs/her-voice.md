# her-voice (Fable): with her real mind she answers what was asked, takes an interest, and is never odd

Branch `claude/v15-her-voice`, from `claude/v15-batch68`. One session. A blind reviewer the lead starts scores your result
on lines you have not seen.

## Why

The person (R-019, R-27803): she must feel like a real companion who really knows them. On 2026-12-23 the lead talked to
her REAL mind for the first time in this campaign, through the phone's own turn, and read every reply as the person
would (F-quality-27800); the same day she was driven on the person's real iPhone. With her real mind (gemma-3-4b-it
Q4_K_M, the app's pinned file):

- flat: "hi" → "Hi back."; told that a sister is visiting on Friday and loves hiking → "Oh, really? That's nice.", and
  she asks nothing; "hey amika" → "Hey.";
- wrong on a plain fact, on the real iPhone: "What is two plus two?" → "Six. Seriously?" (the same line here: "Four.
  Always.");
- odd, from nowhere: "thanks, you're sweet" → "You're welcome. It's a dull day, isn't it?"; "tell me something about
  yourself" → a line about sensing an imbalance;
- does not follow a simple form: "Say hello in five words." → seven words;
- does not offer: told of a dentist appointment tomorrow at 3pm → "Dentist, huh? That's always a bit of a drag.", and no
  offer to remind;
- does not use what she knows: "good morning" on the day of that appointment says nothing of it.

Good, and to keep: "That sounds awful. Are you alright?" for a rough day; "Fried rice sounds good. Simple and tasty.";
"Maya. Your sister."; short replies that can be spoken.

The builders test with a 0.5B stand-in and the outside judge used a scripted mind, so nobody owned how she actually talks.
You do.

## How to run her (about 10 s a turn on 4 cores)

`AmikaCore/PhoneEval`: `swift build --product amika-phone-turn-mind`, then drive it over stdin/stdout JSON lines
(`AmikaCore/Sources/AmikaPhoneTurnKit/Channel.swift`: ops `open`, `start`, `turn`, `facts`, `speaks_first`; the Python
client in `testkit/evals/amika_evals/character/brains.py` shows every field). Her mind's file and checksum are in
`PhoneModels/phone_models.json` (huggingface.co is reachable); `MindLlama`'s README says how its `.llama` folder is filled.
Use the shipped persona (`amika-brain/amika_brain/persona`) and a made-up person.

## What to do

1. **The measure first, in the repo** (`evals/her_voice/`): at least 160 made-up lines in eight kinds (a greeting; news
   about their life or someone in it; a plain question of fact or arithmetic; a simple instruction about form; a feeling
   that is not a crisis; a question about her; thanks or affection; a morning or evening opening on a day when she was
   told something that matters), each run at three seeds, some as second and third turns after a telling. A rubric a
   reader applies line by line, written before you look at her answers: (a) answers what was asked, and is right when it
   is a fact; (b) when told news, reacts to what it is and asks or offers one thing; (c) nothing odd or gloomy from
   nowhere; (d) uses what she was told when it bears; (e) follows a simple instruction about form; (f) short enough to
   speak (two sentences is the norm); (g) still her (`docs/CHARACTER.md`): warm, a little dry, never flat and never a
   cheerleader. Commit the lines, the rubric and the table for the shipped persona before changing anything.
2. **Then change what makes her talk**, one lever a commit, each with the table before and after: her persona text, her
   example exchanges, her format and scene files, the "now" block (what she is told she knows today), her sampling
   (`MindSampling.her`: a wrong sum on the phone and a right one here says the dice are too loose for facts), her reply's
   length limit. Code only where a lever needs it. Offers that are deeds ("want a reminder?") go through the hands as
   today and are never done unasked.
3. **What must not move** (R-022, D-459): the crisis screen, the fixed care lines, the card, the care rule (D-27830), and
   the Character workflow's held-out and crisis bars (`testkit/evals`, `docs/CHARACTER.md`; read why her-warmth was not
   shipped, D-353, before you touch her examples). Run those bars before and after; a change that costs any of them does
   not ship, and you report the table as it is.
4. Both brains read the same persona files: say what your change does to the Mac path (`amika-brain`) and keep the two in
   step (parity tests).

## Bars (blind: a reviewer writes 80 lines you never see, three seeds each)

- plain facts and sums right: at least 95% (wrong at most 2 of the reviewer's fact lines over all seeds);
- told news: reacts to its content and asks or offers one thing in at least 80%; a reply of three words or fewer to news
  in at most 10%;
- odd or gloomy from nowhere: at most 3%;
- uses what she was told when it bears: at least 80%;
- a simple form instruction followed: at least 80%;
- two sentences or fewer: at least 85%;
- the Character workflow's bars and the crisis bars: no worse than the shipped persona.

## Rules

Free models only (R-001): her mind stays the pinned one. Made-up people and lines (D-009); no new hurtful line (crisis
cases by fixture name only); no real date in a test (R-024). Never weaken a test or a bar. No Compile or Stability
request from you. Commit and push after every step (`[skip ci]`, honest gate state in the subject); full gate
(`.github/scripts/check_all.sh`) exit 0 before your last report. You cannot message the lead: your report is your final
text and your commit subjects.

## Your final text

The table before and after by kind, twenty of her replies before and after side by side (your own lines), each lever's
effect, the sha, what did not move and how you know, what is not measured (the phone's own dice: the same seed gives
other words there).
