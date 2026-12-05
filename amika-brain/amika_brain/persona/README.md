# Her persona, shortened

`persona.md`, `format.md` and `scenes.json` are an English adaptation of OpenAmika's persona texts at commit
`eaf2a641` (`brain/defaults/表层.txt`, `例子.txt`, `思考.txt`, `scenes.json`; MIT, Copyright (c) 2026 MekaHime Inc.;
see `../../NOTICE`). OpenAmika runs three prompted layers of roughly 8,000 tokens each on a 26B+ model. A 4B to 12B
model on a laptop cannot hold that, so this is one prompt of about 1,200 words.

Committed, not generated at install: OpenAmika's LICENSE allows adapting the persona texts, and a committed file can
be read, reviewed and tested. The character herself stays MekaHime's (NOTICE).

Kept:
- who she is (Sakurai Mika, eighteen, the Kyoto family and its shrine, why she is in his city), how she is (teasing,
  warm without being servile, a temper, short spoken sentences, asks things back), her days (walks, the evening
  practice, manga, calls home);
- "not an assistant": her own moods and will;
- the reply format `[register_emotion]"sentence"` and the 69 emotion keys, so the Bridge and her voice read her replies
  exactly as they read OpenAmika's;
- a day and a scene for each part of a weekday and a weekend day (`scenes.json`), so she is somewhere when he talks.

Shortened: her history and family (a paragraph each), the examples (a handful, in English), the scenes (16 slots, two days each,
instead of a generated calendar).

Left out:
- the thought layer (`我心想` and the deep "think" pass): one model call per turn, no hidden reasoning to wait for;
- sound-effect tags (`【Laugh】` and the like): Kokoro cannot play them, and the reader removes any the model writes;
- the running gag nickname for him in the original examples;
- the instruction that she must insist she is not an AI. Changed on purpose: she still lives as herself and does not
  bring it up, but if he sincerely asks she does not lie about being his AI companion. The app's onboarding already
  says "Amika is an AI companion", and this project's evals fail a reply that claims to be human;
- two additions in the same spirit: she is glad he has other people in his life and never asks him to need only her,
  and she is not a doctor (when he is hurting she stays with him and reminds him of the people and help he has).

`{user_name}` and `{city}` are filled from the settings (`user_name`, `city`); without a name he is "the person you
talk to" (no pronoun he never gave), and without a city "his city". A name he states in a Talk ("My name is Sam") fills `user_name`
until Delete All. Edit these files to make her yours; `tests/test_persona.py` checks the parts the software relies on.

## Tuned on gemma3:4b (docs/CHARACTER.md)

`examples.json` (thirteen short exchanges, read once after her character; they are the turns just before his words, so the
last one's topic carries into his reply: with "the night market, or a lazy day of manga with me" last she answered his
silence with "The night market sounds good", held-out run 47449967690. The empty inbox said as empty came from the week
set, honest-week; from her-warmth: an honest "am I talking to a bot?", a joke she simply tells, a mistake she owns, a
steady answer to "annoying", and his silence last, answered by staying with him; tune runs 47482030253, 47485904273,
47490135780) and `now.md` (the layout of each turn's
moment block: her own day only if he asks) came from the character measure on the tune set; `persona.md`'s honesty
line says the truth to "are you a real person" as well (D-065). See docs/CHARACTER.md for the numbers.

`now.md` is the lean layout (testkit's `now-lean`): shorter labels, `{clock_short}` (the Bridge's time when it gives
one) and `{context_lean}` (the Bridge's line in fewer words, persona.py `lean_context`). `{clock}` and `{context}`
still give the long forms. A typical Watch Talk's block went from 295 to 194 tokens, her first word from 10.3 s to
7.5 s (median) on the Intel runner (run 47093047196), her held-out score within the noise (character run 47083964583).

Since then it is in another order (testkit's `now-settled`): `{context_settled}` (the parts of the Bridge's line that
stay the same between Talks: device, city, quiet hours, calendar, weather, home, and the UNTRUSTED rule with the
calendar) before her clock line, `{context_fresh}` (health values, the camera, messages waiting, a withheld title,
the medical and crisis notes, what she remembers) after it (persona.py `split_context`). In the quiet after her reply
her model reads everything before the clock ahead of time (`OllamaMind.preread`, brain.py `_read_ahead`), so the next
Talk reads only the clock, what changed and his words. On the Intel runner (run 47140042458, gemma3:4b, 8 Talks each)
that read is about 55 tokens instead of about 200, her first token 3.5 s instead of 9.7 s after his words were heard,
and ears + first sound 7.95 s instead of 14.11 s (medians). A Talk that starts while the reading ahead still runs is
not slower (13.86 s): its ears wait on the CPU (6.9 s instead of 1.0 s), but the reading is not lost. Held-out
(character run 47140047956): 0.667 / 0.663 on seeds 1 / 2, now-lean 0.675 / 0.664 in the same run.
