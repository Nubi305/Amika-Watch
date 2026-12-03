# now-lean

The shipped persona with a shorter moment block (now.md): shorter labels around it, the clock as "Tuesday 20:30."
from the Bridge's time when it gives one, and the Bridge's context line in fewer tokens (`{context_lean}`,
amika-brain/amika_brain/persona.py `lean_context`: its time and time zone go into the clock, the device is two words,
the home part and the rule about UNTRUSTED text are shorter). Same facts as `shipped`; every Talk reads this block,
so fewer tokens here means her first word sooner. Run against `shipped` with the same seeds.
Its `examples.json` is a copy of the shipped one (a variant without one has none).

It shipped (amika-brain's `persona/now.md` was this file) from Intel run 47093047196 (first word 10.3 s to 7.5 s) and
character run 47083964583 (within the noise). The layout before it is the `now` variant; after it, `now-settled` (the same words, settled context before the clock).
