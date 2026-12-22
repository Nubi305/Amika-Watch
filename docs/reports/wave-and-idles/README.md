# A wave and three ways of standing, made by hand (2026-12-22)

`tools/live3d/author.py` makes them, for the two places where no clip was good enough. **Not in the app yet:** this is the
motion and its pictures; the Swift director plays them in a later step.

- `wave.png`, `wave.json`: key poses to draw from, laid out like the sheets in `../pose-sheets/`. `wave.mp4`: today's
  wave beside it.
- `idle_hip`, `idle_hands`, `idle_arm` (`.png`, `.json`): the three stances. `idle.mp4`: a minute of today's idle beside
  ours, seed 7.

**Wave.** Up in 0.42 s, two swings to 1.22 s, back at rest by 1.83 s. The forearm swings from the elbow and the hand
trails it by 70 ms; she leans a little and tips her head.

**Standing.** Weight on one leg with that hip out; one hand over the back of the other, fingers closed; one hand holding the other arm. Each is
also used mirrored, so there are six. She holds one 8-20 s, then takes 1.9-2.8 s to move into another: hips first, then
back, arms, hands and head, with a small step of each foot. Never the same stance twice running, no fixed order, and every
visit differs a little. In between come small fidgets, each stance with its own four. Breath, sway from the ankles and
slow head movement run underneath.

| motion | skate p95 cm/s | skate max cm/s | jerk rms m/s3 | jerk max m/s3 | bones moving | hands cm/s | elbow off hinge deg | wrist bend deg | in torso cm | in head cm | hand in skirt cm | leg out of skirt cm | hand in hand mm (bar 3) | repeat body | repeat hands |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| today idle | 1.8 | 19.6 | 2.6 | 160.4 | 0.51 | 1.6 | 0.0 | 25.1 | 0.0 | 0.0 | 3.5 | 0.3 | 23.0 | 0.75 | 0.90 |
| our idles | 0.0 | 46.2 | 2.2 | 43.5 | 0.40 | 2.8 | 3.1 | 39.8 | 0.0 | 0.0 | 1.5 | 4.0 | 0.8 | 0.86 | 0.98 |
| today wave | 0.0 | 0.0 | 138.2 | 883.8 | 0.11 | 55.7 | 72.6 | 6.0 | 0.0 | 0.0 | 0.0 | 0.3 | 0.0 | - | - |
| our wave | 0.0 | 0.0 | 186.1 | 712.4 | 0.43 | 51.7 | 5.7 | 19.7 | 0.0 | 0.0 | 0.0 | 0.3 | 0.0 | - | - |

Three runs of a minute each, on the stand-in. "Skate max" counts the feet while they step; standing between steps they move
0.0 cm/s (three runs of two minutes). Over ten minutes, four seeds, no 60 s window of her head and hips correlates with
itself above 0.88 at any lag from 2 s (bar: 0.95).

**Known limits**
- Ten seeds of a minute each: the clasped hands stay within 3 mm of each other's skin but for one moment of 5.0 mm.
- The hands alone reach 0.99 in some 60 s windows: with two or three changes in a minute, two similar changes line up. The
  spec's bar is for head and hips; whether a viewer notices is for the blind reviewer.
- "Leg out of skirt" is a knee against a skirt that hangs still. One change in the filmed minute shows a sliver for under a
  second. The app's skirt has springs; not tried with them yet.
- No face, gaze or blinks here: the director adds those.
- Whether people can name the loop after 30 s has not been tried on anyone.
- The figure is `tools/her3d`'s made-up stand-in (`claude/v15-her-3d`, `b889558`), not Amika (D-009).
