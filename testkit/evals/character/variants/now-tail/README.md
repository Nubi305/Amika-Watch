# now-tail

`now-settled` (the shipped block, D-100) with one move for the first-word brief (docs/briefs/first-word.md): what
changes with each Talk and what she remembers (`{context_fresh}`) now come before her clock, on a line of their own,
and her clock (`{clock_short}`) is the last line before `[He says:]`. Same words as `now-settled`; only the order of
those two parts changes.

Why: in the quiet after her reply her model reads ahead (`OllamaMind.preread`). With `now-settled` it can only read up
to the clock line, so the next Talk still reads the clock, the changing parts, what she remembers, `[He says:]` and
his words: about 55 tokens on the Intel runner (run 47251226029, F-mac-34), about 3.4 s before her first token. With
the clock last, the reading ahead reads the whole block as the last Talk gave it (`preread_whole`), and the next
Talk reads only its clock line, `[He says:]` and his words when nothing else changed, or from the first change on
(what she remembers, when his new words recall something else).

Its `examples.json` is a copy of the shipped one. Run against `shipped` with the same seeds on held-out; it ships only
within 0.04 of the shipped score on each seed and when tools/first_sound.py `--tail new` beats the old order on the
Intel runner (the lead's terms, 2026-12-04).
