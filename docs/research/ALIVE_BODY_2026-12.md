# What makes a drawn character feel alive (alive-body research, 2026-12)

For docs/briefs/alive-body.md. What game and VTuber projects do so a character feels present, and what Amika takes.
We take ideas, never code (R-017), and bundle nothing proprietary or paid (R-001). Licences marked "recorded" come
from docs/REUSE.md; "not re-checked" means nobody in this project has read that licence file yet (R-002).

## What they do

| Project | Licence | What it does that makes the character feel alive |
|---|---|---|
| Live2D Cubism (ideas only) | SDK proprietary; never bundled | Breath as a slow sine on chest and shoulders; eye blink on a random timer with a short close; physics pendulums on hair, sleeves and skirt that trail head and body motion; idle motions in groups played at random; expressions as additive blends over the base pose. |
| Open-LLM-VTuber | MIT except its Live2D samples (recorded) | Each sentence carries an emotion tag; the avatar's expression changes at the moment that sentence plays, not when the text arrives. |
| Project AIRI (moeru-ai) | MIT (recorded) | Auto blink, auto look-at and idle eye movement are on by default for every model: liveliness is the default, not an option. |
| Amica (semperai) | not re-checked | VRM body with idle animation, blinking and look-at, emotion presets driven from the reply's tags, and lip sync from the voice's loudness. |
| ChatdollKit | not re-checked | Unity companion kit: the model's reply chooses a face and an animation together, and a "thinking" animation plays while the reply is generated. |
| Inochi2D | BSD-2-Clause (recorded) | An open 2D puppet format: parts on a bone tree with deformers and simple physics, the open counterpart of Cubism's model. |
| Rive state machines | runtimes not re-checked; the editor is a paid product (not used) | Animations as states with blended transitions driven by inputs (numbers, booleans, triggers): the app sets inputs, the machine decides the motion. |
| VRM expression presets | specification not re-checked | A fixed list of expressions (happy, angry, sad, relaxed, surprised), the five vowels for lip sync (aa, ih, ou, ee, oh), blink and look up/down/left/right, so every model answers the same names. |
| Talking Head Anime 3 | code MIT; weights CC BY 4.0 (recorded) | Already in art/pose.py for pre-renders: head and body turn, eye and mouth shapes as pose parameters. |

## What makes the difference (across all of them)

1. **Never perfectly still.** Breath, blinks at uneven intervals (sometimes double), small eye movements and slow weight
   shifts run all the time. A character that freezes between lines reads as a picture.
2. **Secondary motion.** Hair and cloth lag behind the body and settle with a small overshoot. This is the single
   cheapest thing that makes 2D feel physical (Cubism's pendulums, Inochi2D's physics).
3. **Attention.** Eyes go first and the head follows; she looks at whoever speaks and at what is touched.
4. **Timing tied to speech.** Expression and gesture change when the sentence is heard, not when it is generated.
5. **Variety from a small set.** A few idle motions, played at random with random gaps, feel alive; one loop feels
   mechanical.
6. **Time and energy.** Slower and sleepier late at night, a stretch in the morning: the character has a day.

## What Amika takes (and where it lives)

- **One state model, many players.** Like Rive's machine and VRM's presets, AmikaCore decides every number
  (AliveDirector, now with BodyLife) and the players only draw it. Tested on Linux, the same on every screen.
- **Breath, blinks, gaze** were already there (D-27). Step 1 adds breath to the chest and shoulders.
- **Pendulums for the twin tails, both sleeves and the skirt** (BodySpring, underdamped, driven by their anchor's
  speed): they trail and settle. Ideas from Cubism's physics; our own two-line spring.
- **Two-bone reach** for arms and legs, so hands go to targets (hair tuck, clasp, stretch, a raised hand) and knees
  bend when her weight shifts.
- **Idle motion group:** weight shifts every 6 to 14 s; a fidget every 9 to 20 s (hair tuck, hands clasped, a look
  around), only in quiet states. A stretch once in the morning; heavier lids and a slower breath late at night. The
  hour is passed in, never read in tests (R-024).
- **Attention:** she leans in while the person speaks; a touch draws her eyes (step 2 wires the touches).
- **Step 2, from Open-LLM-VTuber and ChatdollKit:** her reply tone and a closed list of sentence cues choose an
  expression and a gesture at the moment the sentence plays; a thinking pose while her brain works. No gesture claims
  a deed she did not do (no done-pose without a real booking).

## What we do not take

- No Live2D SDK or Cubism Core in the apps (the optional Live2D view loads OpenAmika's own engine from the person's
  PC, D-28; unchanged). No Rive editor files, no paid runtime, no VRM model (no free way to make one of her).
- No raster art or image models here (D-009 keeps the private reference out of all of this): her body is drawn vector
  code, like her face, and the preview images are renders of that code only.
