# A 30 s reply, two ways (2026-12-23)

`reply.mp4`: the same reply, the same voice, the same seed, side by side. **Watch it before you read the key at the bottom.**

The words are made up; the voice is the stock Kokoro af_heart. The figure is her-3d's stand-in, not her look. Both sides
are given only what the app gives: the plan of the words as the sound starts, then the sound's loudness frame by frame.

Made with `tools/live3d/talk.py STANDIN.vrm reply30.wav LEFT.json RIGHT.json reply.mp4 1 30`; a coin (`secrets.randbelow`)
chose the sides. `docs/motion/clips-handoff/` has the reply's timings and how to make its sound again.

**Five runs of the reply** (seeds 1, 7, 42, 1234, 98765; the video is the first)

| | candidate 3 | this branch |
|---|---|---|
| hand in hand, mm (bar 3) | 23.2 0.0 0.0 23.0 23.3 | 1.7 0.0 0.0 1.7 1.7 |
| both hands at rest, % of the time | 39.6 38.4 35.8 37.1 39.2 | 52.4 56.2 36.4 52.6 44.8 |
| both hands moving at once, % | 45.8 47.6 48.1 47.9 45.3 | 17.6 6.8 17.0 13.9 16.4 |
| a foot sliding on the floor, cm/s | 4.6 3.0 3.1 2.3 5.1 | 0.2 0.0 0.0 0.4 0.0 |
| highest a foot is lifted, cm | 0.9 0.7 0.6 1.0 1.1 | 2.6 0.0 2.6 2.6 0.0 |
| hips side to side, cm | 6.3 4.3 4.1 5.7 5.5 | 10.1 8.0 9.1 9.0 10.4 |

Not measured: whether anyone prefers either. That is what the blind look is for.

<details><summary>Key: which side is which</summary>

Left: this branch (`49e4dc043`). Right: candidate 3 (`7b971b613`).

</details>
