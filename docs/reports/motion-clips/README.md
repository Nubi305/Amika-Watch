# Motion clips, step 3: the first five judged (2026-12-22)

Each clip against the formula it would replace, on the script-made test humanoid, under the same breathing, sway, gaze
and beat layers at seeds 1, 7 and 42. The clips were put under the director's layers in Python
(`tools/live3d/motion_judge.py`); the Swift director does not play clips yet. Sources: `art/MOTION_SOURCES.md`.

| motion | verdict | why |
|---|---|---|
| Think | in | Reads as thinking at once; today she only idles. Nearly a held pose, so it needs a way in, a way out and variation. |
| Talk | in, cut into separate moves | Open hands at chest height; today they stay clasped low. The bare 3.6 s loop repeats exactly. |
| Laugh | in, once per laugh, about 3 s | Today her body does nothing. The hand covers mouth and nose; the left hand floats at the waist. |
| Idle | keep the formula | The clip holds her arms out from her body like a game character. |
| Wave | keep the formula | KayKit's is a whole-arm hail with a lean; toned down it points; WaveSmall hardly shows. The formula reads clearest, but its elbow bends 88 degrees off its hinge and its jerk is the highest here. |

Strips (front and side) and videos: `idle`, `talk`, `wave`, `laugh`, `think`, each `.png` and `.mp4`, seed 1.

## Numbers

Maxima, depths, off-hinge and repeats are the worst of the three seeds; the rest are their mean.

| motion | skate p95 cm/s | skate max cm/s | jerk rms m/s3 | jerk max m/s3 | bones moving | hands cm/s | elbow off hinge deg | wrist bend deg | in torso cm | in head cm | hand in skirt cm | leg out of skirt cm | repeat body | repeat hands |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| today idle | 1.9 | 21.2 | 2.1 | 107.4 | 0.51 | 1.7 | 0.0 | 25.1 | 0.0 | 0.0 | 2.7 | 0.0 | 0.76 | 0.90 |
| clip Idle | 2.1 | 26.4 | 3.6 | 137.8 | 0.83 | 2.2 | 13.1 | 23.5 | 0.0 | 0.0 | 0.0 | 0.0 | 0.68 | 0.89 |
| today talking | 1.9 | 21.2 | 47.1 | 279.8 | 0.61 | 13.8 | 0.0 | 20.0 | 1.3 | 0.0 | 3.1 | 0.0 | 0.74 | 0.88 |
| clip Talk | 2.1 | 26.5 | 50.0 | 289.5 | 0.97 | 19.1 | 7.5 | 28.1 | 0.0 | 0.0 | 0.0 | 0.0 | 0.60 | 0.87 |
| today wave | 2.1 | 4.0 | 125.1 | 932.1 | 0.51 | 42.0 | 88.1 | 6.0 | 0.0 | 0.0 | 0.0 | 0.0 | - | - |
| clip Wave | 2.1 | 4.0 | 88.0 | 515.4 | 0.64 | 43.5 | 0.0 | 26.5 | 0.0 | 0.0 | 0.0 | 0.0 | - | - |
| clip Wave toned down | 2.1 | 4.0 | 58.4 | 273.5 | 0.64 | 34.2 | 0.0 | 22.5 | 0.0 | 0.0 | 0.0 | 0.0 | - | - |
| clip WaveSmall | 2.1 | 4.0 | 51.0 | 235.3 | 0.66 | 28.3 | 9.8 | 46.4 | 0.0 | 0.0 | 0.0 | 0.0 | - | - |
| today laughing (idle: no body motion exists) | 2.7 | 4.0 | 2.0 | 9.7 | 0.52 | 1.2 | 0.0 | 20.0 | 0.0 | 0.0 | 1.8 | 0.0 | - | - |
| clip Laugh | 2.8 | 4.0 | 81.7 | 298.6 | 0.69 | 31.8 | 7.9 | 45.2 | 0.0 | 0.0 | 0.0 | 0.0 | - | - |
| today thinking | 1.9 | 21.2 | 2.4 | 106.9 | 0.51 | 1.7 | 0.0 | 25.1 | 0.0 | 0.0 | 2.7 | 0.0 | 0.63 | 0.90 |
| clip Think | 2.1 | 26.3 | 2.2 | 81.3 | 0.94 | 1.2 | 1.2 | 64.2 | 0.0 | 0.0 | 0.0 | 0.0 | 0.81 | 0.99 |

## Bars not met or not measured

- Feet under 1 cm/s: missed by every row, today's motion included. The clips' own feet are planted; the layers move them. Fixed since, in the layers: docs/reports/feet.
- No repeat above 0.95: Think's hands reach 0.99.
- Not measured: ten simulated minutes, care and Reduce Motion with clips, CPU per frame, the blind side-by-side.
