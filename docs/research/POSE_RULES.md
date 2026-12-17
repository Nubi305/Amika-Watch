# How her body poses are built (figure-drawing rules)

The person sent figure-drawing references on 2026-12-17:
- an arm anatomy sheet (bones, then muscle volumes, the forearm's twist);
- figure sheets: a walking pose with a hand at the chest and at the hair, and a standing pose with both hands on the
  hips, with joints drawn as circles.

These are the rules taken from them. The sheets themselves are others' art and are not copied (R-017).

## Construction

- Build every pose on a skeleton first: joints as circles (shoulder, elbow, wrist, hip, knee, ankle), limbs as
  tapered volumes between them, then the muscles, then the clothes. The private art pipeline does this with a depth
  mannequin (`docs/ALIVE.md`; finding F-art-14).
- Arms: a rounded deltoid cap over the shoulder joint, running a third of the way down the upper arm; the upper arm
  fullest a quarter to a third of the way down; a visible point at the elbow when bent; the forearm fullest just below
  the elbow, tapering to a slim wrist; a hand about a third of the forearm's length, a little wider than the wrist.
- Landmarks at rest: the elbow at waist height; the wrist near the hip joint; the fingertips at the upper thigh.

## Weight and balance (contrapposto)

- The weight-bearing leg sits under the neck. The hip on that side rises, and the shoulders tilt the other way.
- The relaxed leg's knee bends and turns slightly in; its heel may lift.
- The torso leans a little toward the relaxed side. The head stays over the supporting foot.
- In motion, shift the weight slowly (2–4 s) between sides, never in perfect symmetry. Every gesture rides on a weight
  shift (BodyLife's `weight`, `hipDrop` and `torsoRoll` already have these hooks).

## Gestures, as drawn key poses

| Gesture | Key pose |
|---|---|
| Hands on hips | Elbows out about 45°, wrists at the narrowest part of the waist above the hip bone, fingers forward and down, shoulders slightly back |
| One hand on hip | The same on one side, with weight on that side's leg, the other arm relaxed |
| Hand to chest | Palm flat at the sternum, elbow in, fingers slightly spread; soft, often with a smile or a "me?" |
| Touching hair | The hand behind the ear or along a strand at shoulder height, elbow raised forward, head tilted toward the hand |
| Hand at chin | The forearm vertical, knuckles or fingertips under the chin, the other arm across the waist holding the elbow (thinking) |
| Walking | Each arm swings opposite its leg, the hand relaxed, the forearm hanging slightly forward |
| Wave | The forearm up from a bent elbow, the palm toward the viewer, a small side-to-side at the wrist |

Each gesture is 4–6 drawings (key pose plus in-betweens), held 2–3 frames each at 24 fps (anime limited animation,
D-599). Drawings are made privately from her art (D-009).
