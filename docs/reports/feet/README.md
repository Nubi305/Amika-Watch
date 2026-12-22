# Her feet stay where they stand (motion-clips item 3)

The sway, the weight shift and the pushed-out hip move her hips. The layers turned the legs back by the pelvis's roll,
which keeps the soles level but lets the feet travel with the hips. Now `MotionLegs` (AmikaCore) solves both legs last,
from wherever the layers put the hips to where the feet stand: the hips are let down until both legs reach, the knees
stay a little soft, and the free leg bends by itself when that hip drops. Forward sway tips her from the ankles.

![before and after](feet.png)

Red lines: where the ankles stand. `feet.mp4` has the same 20 s side by side, before on the left. The figure is
tools/her3d's made-up stand-in; its skirt is drawn hanging, without the app's springs.

Three seeds, a minute each, on the stand-in's own legs (`tools/live3d/feet.py`), every foot and toe joint:

| motion | | p95 cm/s | max cm/s | farthest cm |
|---|---|---|---|---|
| idle, thinking and talking | before | 1.92 | 20.78 | 5.74 |
| idle, thinking and talking | after | 0.03 | 0.04 | 0.00 |

(The three share the layers that move her feet, so the numbers are the same. 0.03 cm/s is the dump's own rounding.)

- **The 20.8 cm/s was a jump.** Leaving a pushed-out hip, the hips skipped about 6 mm across the middle in one frame. The
  push now has a side of its own and passes through zero. The hardest jerk in idle went from 107 to 13 m/s³.
- **CPU per frame, ten simulated minutes, release build, this container:** 72 to 247 µs before (five seeds, two runs), 2.9
  to 3.3 µs after. The leg solve is not what saved it: `MotionBone.mirror` compared bone names as strings, for every bone,
  each frame she stood on her other foot. It is a table now. Not measured on a phone.
- **Whose legs.** The solve needs the model's joints. `MotionDirector.body` takes them and `Live3DPoseDriver.body` reads them
  from the model; the app's stage does not pass them on yet (one line in `Live3DStage.swift`, which waits for the lead).
  Until then she stands on a standard adult's legs: on the two test models that slides 0.56 cm/s at most, 0.5 cm in all.
- Reduce Motion is unchanged (her hips rest, so do her legs). In a care turn the feet stand still too.
- The feet stand at the model's own rest place, toes straight ahead. The three stances of item 2 have their own feet;
  `MotionLegs` takes those when the director plays them (item 5).

`MotionLegsTests` follows the pose down each leg with its own arithmetic: five seeds, idle, thinking, talking and listening,
two bodies, under 0.001 cm/s; the same check on legs that only stay level reads over 1 cm/s and 3 cm. `FeetTests`
(springcheck) reads the joints back off the two model files.
