# Pose sheets: Talk's moves, Think, Laugh (2026-12-22)

For drawing her 2D look from real motion. Each `.png` has a column per key pose, whole body above and waist up below,
both from the front, with its time in seconds. The `.json` beside it has every joint of every key in metres and in the
pictures' pixels, and every bone's turn, fingers too.

| sheet | seconds | the word lands at | what it is |
|---|---|---|---|
| talk_both_hands | 1.70 | 0.93 | both hands come up before her waist, palms in, and lift |
| talk_left_lifts | 1.80 | 0.83 | her left hand lifts across her chest, the right stays down |
| talk_right_presses | 1.70 | 0.70 | her right hand presses down and comes back, the left stays down |
| think | 4.00, holds as long as wanted | - | loose fist under her chin, the other hand under that elbow, head tilted |
| laugh | 3.23 | hand there at 0.53 | fingers before her mouth, nose clear, left hand on her belt; one bob is keys 4 to 5 |

- **From the clip:** the shape of the middle of each move and the fingers.
- **Ours:** the rise from rest and the way back, resting one arm in the one-handed moves, and a wider swing (1.2 times
  for both hands, 1.9 for one), because the clip's own hands move only about 8 cm.
- **Talk holds three different moves,** not more: a fourth stretch of it looked the same as `talk_left_lifts`.
- **Not in them:** faces (the clips have none), eyes looking away, and springs: hair and skirt just hang.

The person in the pictures is `tools/her3d`'s made-up stand-in (branch `claude/v15-her-3d`, commit `b889558`), not
Amika (D-009). Clips: `art/MOTION_SOURCES.md`. Made again in half a minute by `tools/live3d/pose_sheet.py`.
