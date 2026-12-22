# face-life: she looks at you, looks away, frowns, softens, and comes closer when you talk (Opus; branch claude/v15-face-life, from claude/v15-batch67)

The person, 2026-12-22: "she is not really … showing real emotions … I need a real her to feel like a real person". On
claude/v15-batch67 her mind's tags now reach her face (`Feeling.swift`, `FeltFace`), but she has little to show them with: six
eye pictures (open, half, closed, happy_closed, surprised, look_up), eight mouths, no brows, no blush, eyes that never look to
the side; and on Home her face is about 85 points wide, so what she does with it is easy to miss.

## What to build

1. **More of a face, when a pack has it** (AmikaCore, manifest, director). The lead draws the pictures from her approved art; you
   make the app ask for them, fall back well without them, and never refuse a pack because of them:
   - eyes: `look_left`, `look_right`, `look_down` (where she looks: from `gazeX/gazeY`, with a dead zone and hold times so they
     never flicker; left and right are hers on screen, say which in MANIFEST.md), `soft` (a warm, slightly narrowed smile of
     the eyes), `wide` (delight), `tears` (moved or sad with someone; never in care).
   - a `brows` layer: `raised`, `sad`, `cross`, `one_up` (teasing); it exists in the schema as worried/focused: keep old names
     working. Brows change with her eyes, never alone by accident.
   - `blush`: `on`; mouths `laugh` (open, laughing), `pout`, `smirk`, `small_smile` (her resting mouth when she is glad).
   - fallback table: what each feeling shows with a full set, and with today's packs (nothing worse than today; a test says so).
   - an older app must still take a pack with these names: check what builds from this branch's lead do with unknown states and
     layers (the importer, `AliveManifest.decode`, the checkup) and say it plainly in your report.
2. **Feelings that breathe.** Look at `FeltFace` as an animator would and make it better: a feeling arrives eyes first, then brows,
   then mouth, then body (40 to 120 ms apart), peaks, and settles to a trace that stays a while (`small_smile`, a softer lid)
   instead of switching off; the next feeling starts from the trace. Between her sentences her face rests on how she feels, not on a blank.
   A mood across minutes (from the last turns' feelings, fading over about ten minutes) picks her resting mouth, how often she
   smiles by herself, how quick she is. Never in care; sorry words never smile (`Feeling.isSorry`); no more than one big expression every few seconds.
3. **She looks at the person.** Listening, on them 70 to 80 % of the time with short looks away (MOTION_SPEC); thinking, up or to the
   side, then back as she starts to answer; idle, around the room, at what just changed on Home (a new card, a message bubble), at
   a finger on the screen; a blink with every large gaze shift.
4. **She comes closer when you talk.** On Home, from the moment they talk or type to her until a few seconds after her last word, the
   view moves in on her upper body like a video call (about 1.8 times, her face near the upper third, eased over 0.6 to 0.9 s, never
   cropping her head at any Dynamic Type size, never covering text or the crisis card, back again when it is over). Reduce Motion: a
   0.3 s crossfade between the two framings. In care: she stays where she is. A setting, on by default, in the same place as her other
   look settings. The clip cache, wander and touches keep working in both framings.
5. **Pictures that prove it**: HerLookTestPack with every new state in its own flat colour; AmikaPhoneTests draws each feeling with
   the full made-up set and with today's set; one UI test on Home: type a message, she comes closer, the face measured before and
   after in points; then back.

## Rules

Read `node .context-librarian/cli.mjs brief`, docs/ALIVE.md, docs/research/MOTION_SPEC.md, art/MANIFEST.md, D-27826, D-27825. The
person's art and likeness are private (D-009): you never get them; made-up blocks only. The drawn Amika is the one look (R-27808): no 3D,
no generated pictures. Crisis screening has no regression (R-022, R-27805). Tests with made-up times (R-024), waits poll, at most 600 s
(R-97200). Never weaken a check. Others at work: live-bend (`BodyBend`, the shader in `AliveLayers`): keep your changes out of
`AliveLayers`' body except the framing; voice-motion (`claude/v15-voice-wire`: `DrawnSpeech.swift`, `Shared/AliveVoice.swift`). No Mac run
of your own without asking: push [skip ci] and say what to probe. Commit subject: step + gate exit (R-28900).

Push after steps 1 and 2 (core only) and end your turn with a report: the exact list of pictures you want drawn, each with its layer, name and
what it must show; the fallback table; the timings; what is not measured. Then steps 3 to 5 in one more push.
