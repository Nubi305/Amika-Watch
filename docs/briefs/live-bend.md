# live-bend: her whole drawn body moves live, on the picture itself (Opus; branch claude/v15-live-bend, from claude/v15-batch67)

The person, 2026-12-22: "she is not really moving or showing real emotions … I need a real her to feel like a real
person". They approved a film ("Much better") in which one drawing of her is bent: weight moving from leg to leg,
shoulders answering the hips, breath in the chest, head turning, hair arriving late. The app shows none of that: her
pack is a body in ONE picture, so the app can only tilt the whole of it (`AliveManifest.figureLean`, 1.2 degrees).
Your job is that film, live, in the app, from the pictures people already have. No new art, no 3D (R-27808).

## What to build

1. **AmikaCore `BodyBend.swift`** (plain Swift, tested on Linux): one displacement field over her canvas, `where does the
   picture shown at this point come from`, driven by numbers the director already makes (BodyPose, breath, sway, gaze,
   headRoll/X/Y, voice nods, hair and skirt springs). Everything in canvas units measured from the manifest: `full_body`
   (head top, waist, feet), `head.pivot`, the `body` rig's joints when it has them, the groups' boxes. The parts, with the
   sizes that worked in the film (canvas 1080 wide, her head pivot at 594,485, waist 1073, feet 2031; scale all by her own
   measures, never by these numbers):
   - hips: a sideways shift that is 0 at the feet, full at the hips and fades above the waist; the pelvis tips about 0.1
     degrees per pixel of shift; the shoulders tilt the other way. Feet never move (under 0.5 px).
   - chest: a lift of about 3.4 px and a widening of 0.6 % on the in-breath, strongest between the collar and the ribs.
   - lean: her upper body shifts, growing smoothly from the hips to the neck; the neck and head go with it.
   - head turn from one drawing (D-27825): the face as a rounded shape: its middle moves most (a dome,
     (1 - r^2)^0.75 inside an ellipse a little larger than the face), the outline not at all, the chin 35 % less than the
     nose; the head's own shift (0.62 of the turn) fades out through the neck and the hair beside it. Turn up to 12, nod 9,
     roll 5 degrees. Her head picture is a separate group above the body: bend the finished picture (body, clip, head and
     face together), so no seam can open.
   - hair at the sides and the skirt's hem: late, from the springs.
2. **`BodyBend.metal`** on the iPhone (a SwiftUI layer shader over the finished figure in `AliveLayers`, uniforms from
   Swift, the same arithmetic; `ArmSkin.metal` is the pattern) for every surface that shows her whole figure in the app.
   watchOS, widgets and the Live Activity have no shaders: they keep `figureLean`. When the bend is on, `figureLean` is off.
   FloatRenderer (the floating window) draws with Core Graphics: a mesh of small quads, or `figureLean` there with the
   reason and its cost measured.
3. **Moves with a reason.** The director's numbers drive it: weight shift every few seconds (MOTION_SPEC), a slow lean toward
   the person while they speak, head turned and tilted while she listens and thinks, a nod on her own stressed words, a
   small rise before she speaks, chest and shoulders with laughter, a settle after a gesture. During a gesture clip the same
   field runs on the clip's frames (breath, hair, lean), eased to zero over the last 0.25 s before the clip starts and ends,
   so nothing jumps.
4. **Care, Reduce Motion, Low Power, Always On** as docs/ALIVE.md says: in care only breath; a calm still is the identity
   (byte for byte the picture of today).

## Bars (measure each; print the numbers)

- No fold: the field's Jacobian determinant stays above 0.35 everywhere on her, at every limit together (test over a grid,
  every combination of limits, plus 10 minutes of the director at 3 seeds).
- Continuity: no point of her moves more than 2.5 canvas px between frames at 60 fps outside a saccade-driven head turn, and
  4 px inside one. Feet under 0.5 px always.
- Alive: over 30 s idle, shoulders and head each travel at least 1.2 % of her height, and never hold within 1 px for more
  than 200 ms while she is not a still. Give the same numbers for today's app beside them.
- The Metal text and the Swift field are the same arithmetic: a test that reads the .metal file's constants is not enough;
  port check by running the Swift field in the same order of steps as the shader (as `ArmSkin.shaderInverse` does).
- Cost: at Home's size one pass, no allocation per frame; frame time is measured on the Mac (MEASURE line, stand-in pack) and
  must stay under 4 ms on that Mac; the battery on a phone is "not measured".
- Pictures on the Mac: extend `HerLookTestPack.paintedFiles()` (a body in one picture) and AliveNowPicturesTests: identity,
  each part at its limit, all at once; print one sheet into the Compile log.

## Rules

Read `node .context-librarian/cli.mjs brief`, docs/ALIVE.md, docs/research/MOTION_SPEC.md, D-27825, D-27826, F-art-27801. The
person's art and likeness are private (D-009): you never get them; use made-up figures only, and make a checkerboard figure to
see the field. The lead tries your field on the real art and answers with what looks wrong. Ideas may come from anywhere, code
only where its licence allows it (R-017). Tests with made-up times (R-024). Never weaken a check. `lint_one_look.py`: `AliveLayers(`
only in HerLook/AliveAvatar, `AliveComposite(` only in HerLook, `BodySprites.` only in HerLook/AliveBodyView. claude/v15-voice-wire
(talking clips, `DrawnSpeech.swift`) is another worker's; its head-turn step is now yours; leave its files alone.
No Mac run of your own without asking: push [skip ci] and say what to probe. Commit subject: step + gate exit (R-28900).

Push after step 1 alone (the core field, its tests, and a small Swift program or test that writes the field for a list of poses as
JSON or a raw float grid, so the lead can bend the real picture with it), and end your turn with a report: the numbers against the
bars, what is not measured, and the exact command that writes the field. Then steps 2 to 4 in one more push.
