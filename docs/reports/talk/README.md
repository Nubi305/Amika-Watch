# A 30 s reply, two ways (2026-12-23)

Two stages: **the drawn figure, which is what ships** (first), and the 3D one, which does not ship (below).

## On the drawn figure

`reply-drawn-near.mp4` (waist up: judge mouth and head here) and `reply-drawn.mp4` (whole figure). Same reply, voice and
seed on both sides, the sides are the same in both files. **Watch them before you read the key.**

Each side is moved by its own version's code for the drawn Amika: the same frames the app would draw from, 30 a second.
The picture is her-3d's stand-in drawn once, flat, and bent in Python, not by the app's shader on a GPU, and not her look.
No arm moves on either side: a flat drawing has no arms to move, and the gestures an art pack brings as clips are not in it.
How to make it again: `docs/motion/clips-handoff/drawn-video/`.

**Ten runs of the reply** (seeds 1 7 42 1234 98765 11 12 13 14 15; the video is seed 1; pixels of a 1080 x 1920 canvas)

| mean of ten | candidate 3 | this branch |
|---|---|---|
| mouth opening against the sound's loudness, r | 0.79 | 0.79 |
| mouth ahead of the sound, s | 0.10 | 0.10 |
| how far her face travels, side to side / up and down, px | 32 / 22 | 57 / 28 |
| how fast her face moves, px/s | 14.7 | 22.3 |
| head dip on the 35 loud syllables, px | 0.39 | 0.75 |
| that dip against the same count at shifted times, z | 1.8 (1.3 to 2.2) | 3.4 (2.9 to 3.8) |

So the mouth follows her line equally well in both; what is new is that her head does too. The dip is small: under a pixel
of 1920 on average. Whether a person sees it, or prefers it, is not measured.

<details><summary>Key to the two drawn videos</summary>

Left: candidate 3 (`7b971b613`). Right: this branch (`7f4e9a9e4`).

</details>

## On the 3D stage (not in what ships)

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
