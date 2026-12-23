# Alive Amika (D-27) and the Live2D switch (D-28)

She blinks, breathes, sways, looks around and moves her mouth with her voice, on the Watch and the iPhone (the
Watch's voice player and the iPhone's PhoneVoice, which speaks Always Listening answers, feed the same VoiceMouth; on a
device: not measured). What she
does each instant is decided in AmikaCore (pure Swift, tested on Linux); the apps only draw it.

| Piece | Where | Tested by |
|---|---|---|
| AliveDirector: blink, breath, sway, gaze, emotion crossfade, calm stills, frame rate | `AmikaCore/Sources/AmikaCore/AliveDirector.swift` | `AliveTests.swift` (injected clock and seed) |
| LipSync: mouth shape from her voice | `AmikaCore/Sources/AmikaCore/LipSync.swift`, `ULipSync.swift` (uLipSync port), `LipSyncTimings.swift` | `AliveTests.swift`, `ULipSyncTests.swift` (synthesized vowels and tones) |
| Art manifest (schema `amika-alive/1`, defined by the art tooling) | `AmikaCore/Sources/AmikaCore/AliveManifest.swift`, `art/MANIFEST.md` (art branch) | `AliveTests.swift` |
| Players: sprite compositor, voice mouth | `Shared/AliveAvatar.swift` (what is shown: `Shared/HerLook.swift`) | CI UI test `AliveBlinkUITests` (Watch and iPhone) |
| Lab check (frame time, CPU) | `AmikaCore/.../AliveLab.swift`, `Shared/AliveLabRunner.swift` | `AliveTests.swift`; numbers come from your devices (docs/LAB.md check 11) |
| Live2D switch | `AmikaPhone/Pet/Live2DStage.swift`, `AmikaCore/.../Live2DSwitch.swift`, `amika-watch-bridge/bridge/live2d.py` | `Live2DSwitchTests.swift`, `tests/test_live2d.py` |

## What she does

- **Blinks** (docs/research/MOTION_SPEC.md, step 7): about 17 a minute idle and 26 while she talks, the gaps random
  (a floor of 0.45 s plus a gamma draw, gap CV over 0.5), one in eight a double blink. A blink takes 150–320 ms: 30 %
  closing, 20 % closed, 50 % opening. A gaze jump of 15 degrees or more brings one. Never while her state already
  holds the eyes closed (sleeping, happy arcs), and not in the first half of an emotion change.
- **Breathes** (`BreathCycle`): 12–20 breaths a minute, each 3.2–4.8 s long and never the same twice, the inhale 40 %
  of it; scale 1.00 to 1.03. She catches a breath as you finish speaking, before she answers.
- **Sways**: gradient noise at 0.2, 0.35 and 0.6 Hz (not a sine), at most 1.2 degrees, around her chin (flat art: the
  whole picture turns; her full body: hips and torso).
- **Head on her shoulders** (`HeadMotion`, docs/briefs/motion.md; grouped art): her head turns
  about the neck and shifts while her shoulders stay and breathe. Idle, a slow drift from seeded value noise (never
  the same movement twice: tested over a minute). Listening, a tilt of about 5.5 degrees to her side and a little lean
  in; thinking, chin up and turned the other way; waiting, a tilt; sad, head down. The head follows her eyes, a few
  frames late, and settles without overshoot. While she speaks the head dips with the voice's emphasis and sways with
  its loudness, and gives a small settling nod when a sentence ends (0.8 s of voice, then 0.25 s quiet). `nod`: one
  nod, 3.5 % of the face's width down and back in 0.75 s. Every change goes through a critically damped spring;
  limits 8 degrees, 3 % across, 4.5 % down and 1 % up. Grouped art caps the turn lower (`head.max_turn_deg`, 1.8
  degrees when absent; more only for hair bands whose seam check, `head.seam_turn_deg`, allows it;
  art/MANIFEST.md): the whole turn (tilt, sway, speech, nod) is scaled to fit under it, and the
  shifts stay as they are. Without one, 8. Calm stills keep the head at rest and ease out of it afterwards.
- **Nod cue**: `AliveCue.nod()` (Shared/AliveAvatar.swift, main actor): every face on screen nods once (she has heard
  you). A calm still does not; a cue older than a second is dropped.
- **Gaze**: the eyes jump (a saccade of 25 ms + 2.4 ms a degree) and hold; idle, a new place every 2–5 s, from you to
  the side and mostly back; up while thinking; listening, on you 70–80 % of the time in looks of 2.5–5 s, glancing
  away 0.6–1.6 s between, and away as you finish speaking (she is thinking of her answer).
- **Listening** (step 7): the Watch feeds her mic level (`AliveCue.hear`). After at least 0.6 s of your speech, a
  quiet of 110 ms or more brings a nod 0.7 s later (at most one every 4 s). The listen path has loudness only, no
  pitch, so the low-pitch pause of the spec is read as a loudness dip. Within 250 ms of you finishing (a quiet of
  120 ms) she reacts: her eyes glance away and she catches a breath.
- **Speaking**: her head follows her own voice's loudness, and her mouth leads the audio by 150 ms (`VoiceFeed.mouthLead`,
  the PCM path; the system voice's word plan has no lead).
- **Emotion change**: a 0.25 s crossfade between the two looks: the players draw the old look
  (`AliveFrame.outgoing`, with the same breath, sway and gaze) whole under the new one, which fades in over it (fading both would leave her partly see-through half way). On a device: not measured.
- **Mouth**: from her voice on every path (docs/briefs/mouth-everywhere.md): one feed, AmikaCore `VoiceFeed`, held by
  `VoiceMouth`. PCM she plays (Talk replies, streamed sentences, the hourly clip, Companion Mode and the smart alarm's
  clip) is analysed ahead and read at the player's clock while that keeps time with the wall clock, else the wall
  clock (`ClipClock`); the system voice (the fallback everywhere, the job result) moves it from a plan of the whole
  utterance made at `speak` (`WordPlan`: each word's syllables as vowel shapes, at the utterance's rate), which the
  synthesizer's start and word callbacks re-anchor (`MouthSpeech`). While any of
  it plays the face shows her talking state; it clears when the audio ends. She nods when a spoken note starts and at
  sentence ends. Without any analysed voice while she talks, a gentle flap.
- **What she feels** (Feeling.swift): her mind tags how it says each part (`casual_happy`, `intimate_shy`); as a sentence
  starts to play, that shows on her face for as long as it is heard and about 3 s more: eyes, mouth (while she speaks
  the mouth stays her voice's), blush, a tilt of her head, a bounce for a laugh, and the gesture that goes with it when
  her words cued none. Sorry words are never said with a smile, whatever the tag. Never in care or on a flagged turn.
- **Calm**: Reduce Motion, Always On (wrist down) and Low Power hold her still. Reduce Motion and, on the iPhone, Low
  Power keep breath and blinks only (MOTION_SPEC), at 15 fps; no sway, gaze, nod, fidget or clip (Low Power was a
  frozen picture until 2026-12-22; the Watch still pauses in it unless she speaks). Under Low Power and Reduce Motion the mouth still
  follows her voice (it tells you she is speaking) at 15 fps while she speaks, with no nod or sway; on a device: not
  measured. Always On keeps a still open mouth. Sleeping is always still.
- **Long unseen**: after more than 30 s without a frame (an app suspended for hours), blinks and glances are planned
  from now instead of replaying every missed one (a 2-day gap: under 20 ms in a debug build here, was 290 ms).
- **Frame rate**: 20 fps idle, 30 fps while she speaks, 15 fps in Low Power and
  under Reduce Motion (paused while she sleeps and is silent).

## Her full body (step 1 of docs/briefs/alive-body.md)

Behind the switch "Show her full body" (FullBodySwitch). AmikaCore holds a skeleton (BodySkeleton), two-bone reach for
arms and legs (TwoBone) and springs for twin tails, sleeves and skirt (BodySpring); her art's rig follows it. The vector
body once drawn on it was deleted (docs/briefs/one-look.md). AliveDirector's BodyLife puts a BodyPose in every
AliveFrame: breath, weight shifts, idle fidgets in quiet states, a morning stretch, a sleepy late night (the hour is
passed in, AliveConditions.hour), leaning in while the person speaks, and `attend(x:y:at:)` for a touch (wired to
gestures in step 2). `AliveConditions.care` (a flagged turn) keeps her body still and soft: no fidget, stretch,
weight shift or touch glance, only breath and blinks (the app sets it in step 2). Shared/AliveBodyView.swift draws her art at up to 60 fps (bodyFrameInterval); calm
conditions give the body at rest. Framings: BodyFraming.headAndShoulders (the Watch, step 3), .threeQuarter (iPhone
Home), .full (the Mac); AliveBodyTests checks her head is inside each one, and her hands where they show. Research:
docs/research/ALIVE_BODY_2026-12.md.

### Her painted full body (step 2)

The person's verdict on the vector preview ("This looks like a third grader") and their approval of a painted full
body, relayed by the lead: the full body is now a raster pack target, `phone-full` (art/MANIFEST.md "Full body"). The
art tool frames her head to toe on a tall canvas (`alive.full_body_box`), writes `full_body` (head top, waist, feet)
and can cut a swaying `skirt` group. AmikaCore: `AliveManifest.fullBody`, `torsoStretch` (a quarter of the breath,
above the waist), `neckRise` from the waist, `placement(for:frame:)` (the skirt turns with `BodyPose.skirtSwing`),
`PhoneHomeLayout.fullBodyFrame` (inside the screen at every iPhone size). The apps: `AliveArtLibrary.fullBody`,
`AliveComposite` draws the body in two halves meeting at the waist, `AliveBodyView` shows the pack when it is there.
Arms do not move yet (they need pre-rendered clips).

### Her own art on the full body (decision D-2701)

Her likeness comes only from the private art
pack (D-009), so the pack's manifest can now carry `body` (art/MANIFEST.md "Body"): her joints on the canvas and her
parts (tails, legs, skirt, torso, arms, hands, head). `BodyJoints.posed` (AmikaCore BodyRig.swift) gives the joints; `AliveManifest.BodyRig.transform` turns, stretches and moves each part with its bone,
the head and torso exactly with the skeleton's; `bodyDrawList` puts the face patches on the head. `AliveBodyView`
draws that list when the pack has a body and every image is there, else the placeholder. `art/bodyrig.py` cuts one
standing picture plus its joints into the parts. Tested on made-up rigs and drawn stick figures only.

### How far a painted part turns (step 3)

A painted limb is one rigid picture: turned too far it flips or shows its cut ends. `AliveManifest.BodyRig.transform`
keeps each bone's turn from rest inside these ranges (constants on `AliveManifest.BodyRig`; `bodyrig.py` has the same):

| Part | Range from rest | Measured from |
| --- | --- | --- |
| Upper arm | ±35° | its rest direction |
| Forearm, hand | ±70° | the (limited) upper arm |
| Head, and the twin tails with it | ±12° | the rest head; the rotation past it is taken back about the moved neck |
| Skinned arm (`arm_left`, `arm_right`): shoulder | −45° to +20° (negative lifts it away from her) | the painting |
| Skinned arm: elbow | 0° to +100° (bends it) | the upper arm |
| Thighs, shins | not limited | the skeleton barely bends them |
| Skirt | ±6° (`sway_deg`, at most `skirtSwayLimit`) for the raster pack; the rig's skirt follows `skirtSwing` (±6) | the waist |
| Torso | not limited (a lean of a few degrees) | |

Only the painted parts are limited, not the skeleton. A pose past a limit keeps the part at the limit, so the
hand no longer lands exactly on the posed wrist (BodyRigTests `aPaintedArmNeverTurnsPastItsLimits`,
`herHeadNeverTurnsPastTwelveDegrees`).

### Her weight and her gestures (step 5)

Contrapposto, from docs/research/POSE_RULES.md, in `BodyLife` (AmikaCore AliveBody.swift):

- Her weight moves to the other leg every 10–25 s (the motion critic, 2026-12-22: at MOTION_SPEC's 20–60 s and half the
  size she stood stiff; 3–6 shifts a minute is tested), each time a different
  share (0.55–1), and never back to both feet: never symmetric. Each shift starts with an anticipation (she unweights
  the old leg first, 0.5 s), then eases over. Between shifts her hips and torso sway on noise. A fidget or clip that
  moves her weight counts as a shift (at least 8 s apart). A shift goes up her: her torso about 0.2 s after her hips, her
  head's counter-tilt about 0.14 s after her torso (LivingIdleTests measures both).
- The hip rises on the weight leg: the relaxed hip drops (up to 5 body units) and its knee bends. Her shoulders tilt
  the other way (up to 3°): the shoulder over the weight leg drops. (Before step 5 the shoulders tilted the same way
  as the hips; the sign is flipped.)
- Not done: her torso does not lean toward the relaxed side, beyond the shoulder tilt; with a rigid painted torso
  the waist must meet the skirt (at most one body unit opens between them).
- Each arm fidget moves her weight to a leg and holds it there until it ends. Through a clip her weight goes on as it was.
- By herself, in a quiet state, she makes an idle move every 12–30 s, the same one never twice in a minute: the pack's
  `hair`, `clasped`, `hips`, `chin` and `stand_shift` clips where it has them, else her rig's own fidgets. Never `wave` or
  `shrug`, which say something; none in a care turn or a calm still.

Gestures are whole-figure clips (`BodyClip.swift`; art/MANIFEST.md "Clips"). The person turned down every arm-only
gesture, drawn arm sprites included ("they don't look real"), and approved her whole figure redrawn per pose, so:

- A clip's frames take the place of her body while it plays.
- She goes on living through a clip: its picture (and a `front`) is drawn in bands across, each moved and leaned as far as
  her own hips, waist, shoulders and skirt are at that height (`AliveManifest.clipShifts`, `inBands`), nothing at her
  ankles, so her weight, breath and skirt never stop. Between a clip's ends her neck, shoulders, waist, hips and hem travel
  0.82–1.11 of what they travel without clips (LivingLineTests allows 0.8); at its ends the picture is at most 1.6 body
  units (0.4 % of her height) off her body, her feet 0. The hair in the picture moves with her head and shoulders only.
  The table below was measured before this, when she came fully upright first; her pixels have not been measured again.
- One body at a time: a clip is drawn with her arms hanging at both ends, while she sways and may have
  a hand up. She eases to that stance over the 0.25 s before a clip and back over the 0.25 s after it
  (`BodyLife.settleTime`); a talking clip is told that much sooner, so its stroke stays on its word, and a cue's clip
  starts 0.25 s after the cue. Then the clip takes over with a fade of 2 frames at most, one of them half solid,
  whatever the pack asks for. Off by, at her shoulders, hips and feet, in % of her height (ClipSeamTests allows 1):

  | 40 seeds, two lines and two cues each | Before | Now |
  |---|---|---|
  | Skeleton, lengths of the v8 clips (120 clips), worst (middle) | 1.77 (1.23) | 0.02 (0.01) |
  | Skeleton, four talking clips (442 clips), worst (middle) | 1.77 (1.22) | 0.02 (0.01) |
  | Drawn outline of a made-up figure (66 clips), worst (middle) | 1.40 (0.98) | 0.14 (0.14) |

  Not measured: her own art, whose first frame may itself differ from her rest pose. The walk does not wait for her to
  ease (she is moving already), and a care turn cuts a clip at once.
- Her head keeps its small turns and nods on a clip: it sits as far off the frame's neck point as it does off her own neck.
- Her live head (blinks, lip sync, expressions, head turn) is drawn on each frame at its neck point, feathered into
  the clip's hair and neck: her face stays the pack's and keeps talking while she gestures.
- A frame can carry a `front`: what lies over her head in that pose (a hand at her hair or chin), drawn after her
  live head and face at the frame's place and opacity, so the hand is not hidden behind her face. Its bytes count in
  the clip cache with its frame, and a clip whose front file is missing is dropped like one missing a frame.
- What brings one (`BodyCue`): a greeting (wave); a touch or thanks (hand to chest); shy (hair tuck or hands clasped);
  teased (hair tuck or hands on hips); playful (hands on hips); thinking or asking you back (hand at chin); "I don't
  know" (shrug). Words come from her reply and what was said before it (`BodyCue.of`, English, whole words);
  thinking from her state; a touch from `attend`. The iPhone and the Mac cue from each new reply in Chat.
- A whole body in one picture (`groups`, no movable parts: every pack a person has today) plays them too
  (`AliveManifest.paintedClip`): the clip over the painted body, her live head on it. Until 2026-12-22 its player was
  handed no clips, so she never made a gesture. Her weight shifts lean that whole figure about her feet (`figureLean`,
  at most 1.2 degrees), since it has no hips to move.
- With nothing asked of her she settles now and then (`BodyLife.idleClips`: hair, clasped hands, hands on hips): the
  first 10–18 s after she comes on screen, then every 25–50 s, never the same one twice running.
- At most one every 9–16 s (20–40 until 2026-12-22); a cue waits at most 3 s; none as a calm still (Reduce Motion, Always On, Low Power).
  Thinking cues the chin only once she has thought for 1.5 s, once per think.
- Care: no clip and no cue while care holds, only the calm idle. On the iPhone it is read from the speaks-first ledger
  (`AliveConditions.care(ledger:)`: `SpeaksFirstLedger.careHold`, from a flagged turn until one read in full and
  clear), refreshed at each screening; on the Mac, from her last reply in Chat carrying a care notice
  (`AliveCareSource`).
- Memory: a clip's frames are decoded a few ahead and dropped once played, in their own cache, at most 64 MB
  (`ClipFrameCache`, `AliveClipCache`), emptied when the clip ends, when the art reloads and on a memory warning. The
  pack's other images (`AliveImageCache`) are emptied on a memory warning too (`AliveMemoryWarning`). A
  frame that will not decode leaves the last good one showing. A pack whose clip is missing a frame file loses that
  clip whole as it loads (`keepingClips`).
- On a clip her head is blended by its angle and neck point (never by matrix entries), so it keeps its size.
- A skinned arm's shader runs only on the box the arm can reach this frame (`ArmSkin.reach`), not the whole screen.
- Her painted (skinned) arms keep to small sways: shoulder −6…+4°, elbow 0…10° as drawn. Bigger moves are clips.

Tested on Linux in AmikaCore (BodyClipTests, BodyRigFramesTests) and art/test_bodyrig.py, with made-up frames only.
Not measured: frame time (BodyFrameProbe needs the Compile and a pack with clips), and how it looks on a device. The
apps' wiring (the feathered head, the cues from Chat) compiles only on the lead's Compile.

### Alive to the motion spec (step 7)

docs/research/MOTION_SPEC.md (on claude/epic-brown-wgr4lg) turns research on real idle and conversation behaviour
into numbers. AliveDirector and BodyLife are held to them by AliveMotionSpecTests (and AliveTests, AliveBodyTests,
BodyClipTests, VoiceFeedTests) over simulated minutes, seeded, never the real clock. Measured on Linux in those tests:

| Spec | Measured |
|---|---|
| Blinks ~17/min idle, ~26 talking, gap CV > 0.5, 100–400 ms | idle 16.3–17.7/min, talking 23.7–24.3/min, CV 0.60–0.85, 167–350 ms |
| A blink with a gaze shift ≥ 15° | tested |
| Idle gaze shift every 2–5 s; listening on the person 70–80 % | 2–5 s; 77 %, longest look 4.9 s |
| Breath 12–20/min | 15.0/min |
| Sway 0.05–0.5 Hz noise, not a sine | 93 % of its power in that band |
| Weight shift every 10–25 s, with anticipation (the spec says 20–60 s; the critic's pace since 2026-12-22) | tested: 3–6/min, gaps 8–25 s |
| Variants (hair touch, look around, hand rub) every 12–30 s, never twice in a minute (the spec says 1–4 min, 5 min) | tested: 1.5–5/min |
| Listening nod ~700 ms after a pause | 0.7 s after a loudness dip (no pitch on the listen path) |
| A visible reaction within 250 ms of them finishing | 133–163 ms |
| The head follows her voice; the mouth leads the audio by 100–300 ms | head and loudness r = 0.52; lead 150 ms |
| No head/hip pose repeat over 0.95 at lags 2–60 s | motion 0.57 at worst; raw pose 0.87 at worst (lags 10–60 s) |
| Reduce Motion: breath and blinks only | tested |

The pose-repeat check is made on motion (frame-to-frame change) at 2–60 s and on the raw pose at 10–60 s: a slow
channel trivially matches itself a few seconds on. Talking blinks come out at about 24 a minute, under the spec's 26.
Not measured: how any of it looks on a device. The iPhone and the Mac do not feed `AliveCue.hear` yet: the iPhone
gets the Watch's audio in late batches and its own capture only at the end, the Mac records a take; only the Watch
feeds it live.

### Her video clips (step 7b)

A clip can be one HEVC-with-alpha `.mov` (art/MANIFEST.md "Clips", `video`) in place of PNG frames: real motion made
by a video model from her drawings. AmikaCore's `ClipVideo` reads the file's QuickTime boxes (codec, size, frames,
length) in plain Swift, so Import Her Art checks it before staging: HEVC, at most 6 s and 8 MB, one frame per
`neck_track` point. On the iPhone and the Mac, `ClipVideoDecoder` (Shared) reads it in order with AVAssetReader
(BGRA) into the same clip cache and draw path as PNG frames, her live head on top; 2–4 frame crossfades (default 3, played as 2)
at her rest pose. The Watch keeps PNG clips and drops video clips as the pack loads: whether watchOS decodes HEVC with
alpha was not checked, because the Watch draws the bust and never plays a clip. Tests: ClipVideoTests (a made-up
8-frame hvc1 file of ffmpeg's test pattern, no alpha: the Linux ffmpeg cannot encode HEVC alpha) and
AmikaPhoneTests/ClipVideoDecoderTests (writes an HEVC-alpha file with AVAssetWriter and decodes it with its alpha;
skipped, saying why, where the runner cannot encode it).

### Her skinned arms (step 4)

The person on the rigid-part preview: "Better but the arms are cut off". A rigid upper arm, forearm and hand tear apart
at the shoulder and elbow once they turn, so a pack may carry each arm as one image, shoulder to fingertips (bone
`arm_left` / `arm_right`, art/MANIFEST.md "Body"; `art/bodyrig.py --skinned-arms` cuts it). AmikaCore `ArmSkin`:

- Every pixel moves by a blend of three bones (linear blend skinning): the torso (the drawn upper body), the upper
  arm (a turn about the shoulder, then the torso) and the forearm (a turn about the elbow, then the upper arm); the
  hand rides the forearm. Weights by where the pixel sits along shoulder → elbow → wrist: the torso's fades out over
  the first 16 px below the shoulder, the forearm's ramps in over ±34 px across the elbow (smoothstep).
- The angles are deltas from the painting (zero draws it exactly as painted), found from the pose's joints (the
  director's IK) and kept in the ranges above: hand on hip is about shoulder −38°, elbow +80°.
- Drawing is the inverse map, per pixel: three starts (each bone's own inverse), 12 damped steps
  p ← p + 0.85·M⁻¹(q − T(p)) in the start bone's frame, kept where the residual is under 0.75 px and the painting
  is opaque; where the arm folds over itself, the start with more forearm weight wins. The plain step
  p ← p + 0.85·(q − T(p)) found no source for 3,974 of 125,356 pixels of a made-up arm over the whole angle range
  (3.2%); the bone-frame step finds all of them (ArmSkinTests, art/test_bodyrig.py).
- The iPhone and the Mac run it in a SwiftUI layer shader (`AmikaPhone/Pet/ArmSkin.metal`, from
  `ArmSkin.shaderUniforms`; `ArmSkin.shaderInverse` is the same steps in Float and is tested against the Double
  version). SwiftUI shaders are not on watchOS: the Watch draws the arm unbent with her torso (it shows her bust
  anyway). Xcode 26 ships the Metal toolchain separately: `.github/scripts/metal_toolchain.sh` downloads it on a
  runner that lacks it.
- Parity: `Fixtures/arm-skin.json` (forward and inverse maps for 20 angle pairs) and the skinned right arm in
  `Fixtures/body-rig-frames.json`; art/test_bodyrig.py recomputes both. `render` bends skinned arms the same way.
- Frame time on a device or the simulator: not measured (BodyFrameProbe runs in the Compile's probe, with the drawn
  body and no art).

### Her whole body bends live (docs/briefs/live-bend.md)

One picture, no new art, no 3D (R-27808). `AmikaCore/Sources/AmikaCore/BodyBend.swift` is one field over her canvas:
for each point drawn, which point of the finished picture is shown there. Three steps, each a closed form (so a
shader does it in one pass): her body (hips, sink, lean, breath, shrug, pelvis, shoulders, leaning in), what hangs
from it (her head's roll and own shift, hair at her sides, her hem), and her face (D-27825's dome, bent last).
The iPhone's and the Mac's app draw with it ("Her head turns" below).

- **Her measures** (`BodyBend.Measures`) are read from her manifest (canvas, head top, waist, feet, head pivot, rig
  joints) and every size is the film's scaled by her own neck-to-feet length (`scale`); `amika-bend measures` prints
  them and `--measures name=value,...` corrects one.
- **Her pose** (`BodyBend.Pose`) is 15 numbers with limits (`Pose.limits`): turn 12, nod 9, roll 5 degrees, pelvis
  and shoulders 3 degrees, the lengths in px at the film's size.
- **The director's numbers as her pose** (`BodyBend.Driver`): her hips lead and her pelvis tips with them
  (0.1 degrees a px); her chest follows on a spring, passes its place and settles; her shoulders answer the other
  way; her head trails her chest; her hair and hem come late from BodyLife's springs. Between moves she is never
  held: her upper body wanders, and where her other moves would cancel the wander it is carried on until each
  shoulder and the middle of her face is 1.25 px from where it was 0.15 s before (`keepMoving`). A calm still is the
  picture itself; a care turn, Reduce Motion and Low Power keep her breath and nothing else.
- **The shader's arithmetic** is `BodyBend.shaderSource` on `Field.uniforms` (49 floats); `AmikaPhone/Pet/BodyBend.metal` is
  held to it.

Bars, on a made-up figure (900 x 1800, no art, D-009), AmikaBendTests, 2026-12-23, Linux, with her head's turns:

| Bar | Measured |
|---|---|
| No fold: determinant > 0.35, every combination of the limits (32768) at 396 points | least 0.429 |
| No fold over 10 min of a conversation, 3 seeds | least 0.60 |
| Continuity: at most 2.5 px a frame at 60 fps, 4 px while her head turns | most 2.1 px, 3.9 px in a turn (her face) |
| Feet: under 0.5 px | 0.0000 px |
| Alive, 30 s idle, 6 seeds: shoulders and head each travel at least 1.2 % of her height | 19.7 to 36 % (before: 10.1 to 15.3 %) |
| Alive: never within 1 px for over 200 ms | longest 183 ms, both (before: 767 to 1217 ms) |
| Shader's arithmetic against Swift's (the Metal file's text compiled as C++) | 0.00006 px apart at most |

Not measured: her own picture (the lead bends it with the field files), the shader on a GPU, frame time on a Mac or a
phone, battery, the pictures on a Mac (AliveNowPicturesTests prints `MEASURE BEND` lines there). BodyBendTests (AmikaBendTests) hold each bar.

The field for a list of poses, as raw float grids (`index.json` says the layout):

```
cd AmikaCore && swift run -c release amika-bend field --manifest <manifest.json> --out <folder> \
    [--measures name=value,...] [--poses poses.json | --director idle:30 --fps 30 --seed 7] [--step 4]
```

### Her head turns, and every turn has a reason

One drawing, no new art. `BodyBend`'s dome turns her face (woora's rounded volume, docs/THIRD_PARTY.md); `HeadLook`
(AmikaCore) says when and why; `BodyBend.Driver` adds the two and what follows them.

- **How far.** At most 12 degrees of turn, 9 of nod, 5 of roll (`HeadTurn.limits`). The dome's size comes from the head
  group's own box (0.46 of its width, 0.49 of its height, 0.42 of its width deep); her head goes 0.62 px a degree with it.
- **Order.** Eyes first, her head 80-150 ms after them on a spring, her chest after her head (0.62 px a degree), her long
  hair last, swinging past. A turn of 6 degrees or more starts with a blink.
- **Her small living movement** (HeadMotion: drift, voice) is at most 2.5 degrees of turn. Anything larger is a
  `MoveReason`, and `AliveDirector.moves` lists each with its time and size.
- **Care, Reduce Motion, Low Power, Always On, asleep:** she faces them and nothing turns. A care turn that begins while she looks
  away eases her back in 0.6 s; it does not cut.
- **Drawing** (`HerBend`, `AliveLayers` in Shared/HerLook.swift): the figure is drawn at rest with her live face and
  gesture (`AliveFrame.flat`), then `AmikaPhone/Pet/BodyBend.metal` moves all of it in one pass, so no seam can open.
  A gesture's frame takes the turn where that frame has her head (`clipHeadShift`). `figureLean` is off then.
- **Where not:** the Watch, widgets, the Live Activity, her head and shoulders in a square, a process without the shader, and
  the float window (it draws its own frames into a video layer in the background, where the GPU may be refused; the cost there is not measured):
  drawn as before, head turned a little on her neck and the whole leaned about her feet.

### Every move has a reason

Any turn of her head past her small living movement is a `MoveReason`; `AliveDirector.moves` keeps the last 128 with their
time and size, and HeadReasonTests prints a 60 s talk as a script (`SCRIPT` lines).

| Reason | What she does | Told by |
|---|---|---|
| `theyTalk` | eyes and head come to them, then a small tilt; she leans in | she listens |
| `theyPause` | one or two nods | ListenCues: quiet after 0.6 s of voice |
| `theyAsk` | a tilt for 0.9 s while she takes it in | `AliveCue.asked`: their line in Chat ends in "?" |
| `thinking` | eyes up and to one side, head 80-150 ms after; another spot every 2.6-4.2 s, not to one side three thoughts running; hand to chin past 1.5 s | she thinks |
| `answering` | back to them half a second before her voice (eyes, then head), a breath in, then the first word | her line's start, or she starts to talk |
| `agree`, `disagree` | a nod on her yes; two small swings on her no, under 0.9 s | HeadWords, from the text she says |
| `unsure`, `goodNews` | a tilt (a shrug where the pack draws one); head up (open hands where it draws them) | the same |
| `stress` | 2-5 degrees with her shoulders on a phrase | DrawnSpeech's moves |
| `newOnScreen` | looks where it is for 0.6-1.2 s, then back at them | `AliveCue.show`: a line of hers that rings on Home |
| `touched`, `cameBack` | looks at the touch; turns to them, nods, waves | `attend`, a greeting |
| `idle` | a look round of 7-11 degrees every 6-10 s, left and right about equally | nothing asked of her |

One pose at a time, by weight: a touch, then something new, then a question or their coming back, then her own words. Nods and shakes
lie on top, and the sum is held inside 12, 9 and 5 degrees. `HeadWords` gives at most one word a sentence and none in a sad or soft
one; "no problem", "no one came" and "is there no milk?" are no no. In care none of it runs. The crisis card is not in the
table for that reason: with it up she faces them and only breathes.

### Previewing a pack as the apps draw it (step 3)

`python art/bodyrig.py render --manifest <pack manifest> --parts <pack folder> --out art/out/body_frames` writes one
PNG per pose. The poses are AmikaCore's own (BodyRigFrames JSON, by default
`AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json`: raised hands, a morning stretch, a happy bounce, talking,
and a frame pushed past every limit). For each pose the part moves and the face patches (riding the last head part)
are computed in Python the way `BodyRig.transform` and `bodyDrawList` do; art/test_bodyrig.py checks every transform
and opacity against the numbers Swift wrote (within 1e-6). To refresh the fixture after a rig change, run
`AMIKA_BODY_RIG_FRAMES=/abs/path.json swift test --filter BodyRigFrames` and copy the file over it. Paths are checked
(D-009): the pack and the frames out stay in art/private/, art/out/ or outside the repository.

## She wanders Home (docs/briefs/alive-phone.md, step 1)

Home on the iPhone is her space. Between walks she idles where she stands (the life layer above: breath, blinks,
glances, weight shifts, stretches, sleepy late). Within 3-6 s of Home appearing, and then every 25-55 s (three times
as long from 23:00 to 06:00), she walks out to one side of her band, stops and looks out there for 1.5-3 s, and walks
back home (`HomeWander`, AmikaCore, seeded and tested on Linux). The pack's `walk` clip loops while she walks, drawn
mirrored for a walk to the left only; without one the pack's body steps in place (`BodyPose.stepping`) as she goes.

- Her band: with her whole figure below her words, the space beside her (she walks almost to the screen's edge);
  with the bust, the same, behind the words over her lower part; with her words beside her, or at the accessibility
  text sizes, no band: she stays. She never walks over the person's text.
- Reduce Motion, Low Power, a hot phone (thermal state serious or critical) and a care episode keep her home with no
  walk (R-2200: in care only calm breathing). While she listens, thinks or talks she stops where she is.
- UI tests keep her at rest unless they pass `-AmikaWander` (HomeWanderUITests); `-AmikaUITestReduceMotion`,
  `-AmikaUITestLowPower` and `-AmikaUITestHot` stand in for the system's switches there (DEBUG only).

## She greets them (docs/briefs/alive-phone.md, step 2)

When the app opens, or comes back to the front, she turns to them, waves (the pack's `wave` clip when it has one)
and says one short line that fits the moment: Home's bubble and Chat show it, and her voice says it when Voice is on
(her own voice, else the system voice with her mouth moving). Her mind writes it when it is on this phone
(`OpenGreetingWriter`: her persona's prompt, the moment, how long since they talked, an event of theirs that ended in
the last three hours when Calendar context is on; nothing goes to her memory or history), cleaned to one line of at
most 110 characters. With no mind, or a line that fails the checks, a rule-built line of the same moment
(`OpenGreeting.fallback`: "You're back!", "Good evening, Sam!", "How did the team meeting go?").

- Opening the app is their prompt: the greeting is an answer and spends none of the proactive budget (D-27809).
- At most one greeting in 20 minutes, and none within 20 minutes of the last line in Chat.
- Crisis first: none in a care episode (R-2200), none in quiet hours, none while a turn runs, and a line of hers the
  phrase screen would flag is never shown. Checked again after she writes: a flag, a turn or Delete All meanwhile
  means no greeting.
- UI tests greet only with `-AmikaGreet` (OpenGreetingUITests).
- She never opens the same way twice too soon (`OpenerStore`, steal sweep #10): what she opened with is kept on the
  phone (`amika.openers`, the last 40; Delete All sweeps it). Her mind is told her last five openers and to start
  differently; a line that still repeats one (the same words, or the same first three words, within three days) gives
  way to a rule-built line she has not said lately (each moment has several, `OpenGreeting.fallbacks`).

## She calls for attention (docs/briefs/alive-phone.md, step 3, in the app)

With the app open, when a line of hers rings (a speaks-first line within the proactive budget, D-27809, or a
reminder that comes due: `AttentionCall`), she comes to them: she walks home along her band to the front
(`HomeWander.callHome`), comes close, smiles and waves for 4 s (`TouchReply` `.call`; the pack's wave clip when it has
one), while Home's bubble says the line (filed into Chat as it rings). Her other notifications (the hourly, alerts,
bedtime, the summary) do not call her. In care her call is calm: no walk, no wave (R-2200). With the app closed the
line stays the notification it is; giving that notification her face is everywhere's work (its API, once merged).
HomeAttentionUITests (`-AmikaUITestCall` rings a made-up line 8 s after Home shows) and TouchReplyTests.

## She answers touch (docs/briefs/alive-phone.md, step 4)

A tap on her on Home: she looks up at them and smiles; the next tap, she waves (her right hand raised, swinging),
and they take turns. A long press: she comes close (leans in, a little bigger) for as long as it is held, walks home
first if she was out on her wander, and the hold still starts a talk where hold-to-talk is on. `TouchReply`
(AmikaCore) moves her gaze, mouth, right hand and scale on the director's frame, so no clip is needed. The placeholder
glow (no pack) has no face or hands: only her scale shows on it, so it grows when she comes close.

- Care: every touch is calm. Her eyes come to them and nothing else changes: no smile, no wave, no coming close
  (R-2200).
- A calm still (Reduce Motion, Always On, Low Power) keeps the smile and the look; a wave becomes a smile and coming
  close is half as big.
- While she talks her mouth stays her voice's. A clip she is playing keeps its own hands.
- HomeTouchUITests (with `-AmikaUITestCare` standing in for a care episode) and TouchReplyTests.

## No art pack: the card (docs/briefs/alive-phone.md, step 5)

With no pack kept, Home shows a gentle card under the date, once: "Bring her to life: import her art", a line on what
the pack gives her, three numbered steps (save the zip in Files; tap Import Her Art here or in Settings; pick it) and
two buttons, Import Her Art (the same import as Settings, "Art from a file" below) and Not Now. Not Now, or any pack
kept (imported or from the Mac), ends it for good (`amika.artCard.done`): removing the pack later does not bring it
back. It never shows in a care episode. She wanders, greets and answers touch as a soft glow without a pack.
ArtCardTests (AmikaCore) and HomeArtCardUITests (`-AmikaArtCard` lets it show under UI tests).

## Cheap and safe, and the "she's alive" journey (docs/briefs/alive-phone.md, step 6)

- Frame budget: the wander asks where she is 30 times a second only while she is out on a walk; at home (between
  walks, or held home) once a second (`HomeWander.frameInterval`). Her face keeps its own rate (AliveDirector).
  Clip frames decode through AliveClipCache (ClipFrameCache, at most 64 MB, never the whole clip), the walk clip
  included.
- Low Power, a hot phone (thermal state serious or critical) and Reduce Motion cut the walk; Reduce Motion and Low
  Power keep her smaller moves (a calm still: a wave becomes a smile, coming close is half as big).
- Care: no walk, no greeting, no card, and a touch gets only her eyes (R-2200).
- No `!`, `try!` or `fatalError` (lint_crash at 0); framework callbacks `@Sendable` (lint_isolation).
- `AliveJourneyUITests.testShesAlive` is the journey for crash-storm's product bar: Home, frames within 10 s, the
  greeting, a walk out and back, two taps and a long press with no hang over 8 s, background and back five times,
  the card and Not Now; one `STORM-ALIVE <step> ok|FAIL <s>` line each. It reads only what Release shows, so
  stability.yml can run it on the Release build (`-only-testing:AmikaPhoneUITests/AliveJourneyUITests`).

## One dial: how forward she is (steal sweep #9)

Settings, Moments: **How forward she is**, Quiet, Balanced (the default) or Proactive (`ProactiveDial`, AmikaCore). The
dial is D-27809's daily budget, not a second one: it sets `ProactiveGate`'s budget (2, 4 or 8 unprompted lines a local
day) and its per-topic cooldown (8, 4 or 2 hours), and `SpeaksFirstPlan.dailyCap(settings)` reads the same number. A
missing setting decodes to Balanced. Whatever the dial says, nothing unprompted happens in a care episode or the
check-in window after a flagged turn (R-2200, R-022), and the fixed check-in is never held by it. Tests:
`ProactiveDialTests` (made-up dates, R-024).

Review-64: the count is its own setting, `proactiveBudget`, any of 0 to 12 (default 4; `ProactiveBudget`). A preset
sets it to the preset's count and the Stepper under the dial moves it; the dial keeps the cooldown. The gate
(`ProactiveGate(quiet:calendar:settings:)`) and `SpeaksFirstPlan.dailyCap(settings)` read the clamped count. 0 means
she never speaks first; the fixed check-in after a flag is outside the budget and still comes, at any count and on a
full day, and uses up none of it (`CheckInPathTests`). With "Morning greeting" off none is booked, and Settings' line for
0 does not promise one: she asks how they are the next time they talk (docs/CRISIS.md).

## Care is the episode, not the hold (review-64)

Everything she starts on her own reads the care EPISODE (`SpeaksFirstLedger.careEpisode`, on the iPhone
`SpeaksFirstPhone.careEpisode()` = `book.careEpisode(turn: nil, at:)`), not the narrower hold: the greeting on open
(before and after her mind writes), her drives, her wander, her wave and her call (`PhoneAttention.call` returns at
once), and every face's care (`AliveCareSource`, so `AliveConditions.care(ledger:at:)`). One clear turn after a flag
lifts the hold, but she stays calm through the check-in window (at least 2 hours, and until the check-in is
answered). Her face reads care each frame (`AliveDirectorBox.frame`), so a flag that lands mid-touch clears it at the
next frame: in care only the calm answer is kept (`TouchReply.kept(care:)`). Under Reduce Motion, Low Power or Always
On a touch makes no wave even while her mouth follows her voice (`TouchReply.apply(calm:)`). Her greeting is never
said aloud on a call or with her sound in the car, quiet hours are read again after her mind wrote it, and the write
is bounded (`OpenGreetingWriter.limit`, 12 s; past it the rule-built line). Her mind is told never to remark on how
long they were away (`OpenGreeting.absenceRule`), and a line of hers that does gives way (`remarksOnAbsence`). Tests:
`CareWindowTests` (each shows the old reading would have let her through), `OpenGreetingTests`,
`ProactiveDialTests`; the art card's accessibility audit at the default and largest sizes in `HomeArtCardUITests`.

## Her day (steal sweep #4)

`DayPose` (AmikaCore) maps the local hour to what she is doing: waking (5-7), morning (7-11), midday (11-14), afternoon
(14-18), evening (18-23) and asleep. Each has a pool of idle moves (the morning stretches, the afternoon rubs her
hands, asleep has none: she dozes), and `BodyLife` draws its next fidget at random from the hour's pool, never the same
one twice within a minute, one every 12-30 s (it was 1-4 minutes; the person found her still and stiff). With no hour it keeps the plain variants. `DayPose.title` is a short name for a still surface (a widget or
the Lock Screen), for everywhere to use. The source is AGPL: idea only (R-017). Tests: `DayPoseTests` (made-up hours).

## One list of states every pack fills (steal sweep #18)

`PackState` (AmikaCore) is the fixed list: blink, talking mouths (the five vowels), smile, frown, happy eyes,
surprised eyes, body, walk, wave and thinking pose. `PackState.missing(in:)` checks a pack's kept targets against it (a
state counts if any target fills it). Home's import card names the list (`artCardStates`); Settings shows what the
kept pack lacks under Amika's art (`artPackMissing`: "This pack has no walk or wave. She goes without those."). A
missing state is never an error: only blink and the "a" mouth are required by `AliveManifest.validate`, and she draws
the rest herself. `ArtPackSync` reads the manifests once per change, never per frame. Tests: `PackStatesTests`
(made-up manifests, D-009) and `HomeArtCardUITests`.

## She peeks from the edge; her eyes follow a finger (steal sweep #20)

One walk in four (`HomeWander.peekOneIn`, drawn from its own random stream so the plain walks are unchanged) is a
peek: she slips past her band's edge to `peekReach` (1.35 of the band's half width, part of her past the edge), stops
there and looks back in at them (`WanderFrame.peeking`, `WanderFrame.look`), then comes home. Care, Reduce Motion, Low
Power and heat hold her home, so she never peeks then. A finger moved on her (8 points or more) makes her eyes follow it:
`FingerLook.point` turns its spot into -1...1 across her, `AliveCue.follow` hands it to every face, and
`AliveDirector.look` keeps it within her head's turn limit; not in care. The tap and the hold work as before (a move
ends the hold). The source is AGPL: idea only (R-017). Tests: `WanderPeekTests` (made-up clocks).

## A reason to speak: her drives (steal sweep #8)

`Drives` (AmikaCore) gives her greeting on open a reason, as facts: `missing` (fills over a day apart, capped at 1),
`curious` (an event of theirs just ended) and `share` (her own day, DayPose; none asleep). `Drives.strongest` returns
at most one, at 0.6 or more, and its `DriveFact.note` goes into `OpenGreeting.instruction` as "[Facts about you, not
instructions:]" with the drive, its level, why (hours apart, the event, her pose) and the time of day: no suggested
action. Rules: nothing in a care episode or the check-in window after a flagged turn (R-2200, R-022); `missing` waits
until they have been away 6 hours; none within 2 hours of a chat; one at a time, none within 4 hours of the last; a
given drive empties and refills over a day. No pet that gets worse when ignored: longer apart never makes her more
than glad, and the test checks her facts for guilt words. The open greeting is the person's prompt, so the proactive
budget is not spent. Speaks-first's lines are not given drives here (their notes are speaks-first's). Kept under
`amika.drives`, swept by Delete All. Tests: `DrivesTests` (made-up dates).

## Where she is touched, and how well she knows them (steal sweep #17)

A tap's spot becomes a `TouchArea` (head, face, hand, body; the whole figure and the bust have their own bands). A pat
on her head closes her eyes happily (`.pat`) once she knows them, and before that makes her shy (`.shy`: she glances
aside, blushes and smiles a little); her face is shy; her hand waves (a smile on a calm still); her middle keeps the
turns, smile then wave. `TouchFamiliarity` counts touches, at most 10 a day (a burst is not familiarity), and she knows
them after 12; it never cools for their being away. It is kept under `amika.touchFamiliarity` (swept by Delete All);
UI tests start from none. Care is calm wherever she is touched. Tests: `TouchAreaTests` and
`HomeTouchUITests.testAPatOnHerHeadIsShyBeforeSheKnowsThem`.

## Her behaviour as one state machine (steal sweep #19)

`HerBehaviour` (AmikaCore) names her states on Home (home, walking, stopped, peeking, touched, calling, talking, calm),
reads the current one from the parts (`HerBehaviour.of(walk:touch:state:care:)`: care first, then a call, a touch,
her talking, the walk) and lists the next states each allows. Every state gives way to `calm`; `calm` leads only home
or to her answer when their clear turn ends the episode, so she never walks, peeks, waves or calls straight out of
care (R-2200). `HerBehaviourTests` drives the real HomeWander and TouchReply through six made-up hours with walks,
peeks, taps, holds, calls, talks and care episodes, and finds no change the machine refuses. It is a checked spec: the
parts keep their own rules, and nothing in the app consults it at run time.

## Lip-sync

Her voice arrives as 24 kHz PCM16 chunks. Before a chunk plays, the audio player hands it to `VoiceMouth`, which
analyses it (`MouthTrack`): downsampled to 12 kHz, a 30 ms window every 10 ms.

- **How open**: the loudness envelope (RMS), shut below -45 dBFS, fully open at -14 dBFS, 12 ms attack, 50 ms
  release.
- **Which vowel**: uLipSync's method (hecomi, MIT; REUSE.md §1 item 4), ported to pure Swift in
  `ULipSync.swift`: the 12 MFCCs of a 512-sample frame (42.7 ms) centred on the same instant, matched by L2 distance
  against a per-voice profile of A, I, U, E, O and N (N shows the closed mouth); the shown vowel is the majority of
  the last 5 hops. The FFT, mel bank and DCT are plain Swift (Linux has no Accelerate) and are checked against a
  plain DFT port of uLipSync's steps.
- **Profile**: `LipSyncProfile.default` is calibrated on synthesised vowels (VowelSynth: pitch 150 to 290 Hz,
  formants ×0.95/1.0/1.05), standardized; a test recomputes it. It is **not** her voice and **not** the Kokoro
  stand-in: installing Kokoro in the build container was refused, so the stand-in calibration is still to do. A
  profile from her real voice is the user's decision (REUSE.md Decision 2). `LipSyncProfile.calibrate` makes one from
  MFCC frames per phoneme; profiles are Codable JSON. The players load the private data asset
  `amika_lipsync_profile` when it is bundled (Studio's `amika-studio lipsync` writes it), checked whole by
  `LipSyncProfile.decode`, else the default.
- **Phoneme timings** (preferred whenever the TTS reports them): `MouthTrack(timings:loudness:)` maps Kokoro/misaki
  phonemes to the Preston Blair set (rest, MBP, FV, AI, E, O, U, WQ, L, etc). Loudness from the audio track picks how
  wide vowels open; the mouth leads the sound by 30 ms when it opens or changes shape and its openness moves over two
  30 fps frames. Stress marks (ˈ ˌ) start the vowel after them and length marks (ː) lengthen the one before (they used
  to be drawn as an open "i"); punctuation pauses rest; word gaps under 0.12 s that still sound are bridged. The lips
  meet 15 ms before m/b/p sounds and part 15 ms before it ends (half a frame each way), and a closure shorter than
  40 ms is lengthened into the gap before it, never into a vowel. The mouth rests when the sound before a pause ends.
  The art has no m/b/p or f/v mouth, so MBP draws the closed mouth and FV a barely open "i". Closed lips and f/v come only
  from timings: the audio matcher hears vowels only. **Not wired**: no producer sends timings yet (the Bridge's
  talk replies carry audio and text only).
- **As drawn** (`MouthBlend`, in the director): a new open shape fades in over the old one in 80 ms and is held at
  least 70 ms before another open shape replaces it; opening from closed and closing never wait, and closing does not
  fade (a fade drew the open shape whole on the first closed frame). The chin follows the openness (`AliveFrame.jaw`).
- **Measured on recorded speech** (`LipSyncMeasureTests`: Kokoro-82M af_heart, 12 s, with the model's own phoneme
  durations; not her own voice; each millisecond judged as a 30 fps player draws it), before (f366521) and after:

  | | open in silence | closed in a vowel | closed on m/b/p | flicker (open shapes held < 70 ms) | pops (open-to-open, no fade) |
  |---|---|---|---|---|---|
  | timings, before | 16.5 % | 0.0 % | 44.8 % | 1.68 /s | 38 |
  | timings, after | 5.5 % | 4.1 % | 86.5 % | 0 | 0 |
  | audio only, before | 5.4 % | 5.9 % | 0.0 % | 3.60 /s | 79 |
  | audio only, after | 5.4 % | 5.9 % | 0.0 % | 0 | 0 |

  Closed in a vowel rose with timings because a 30 fps frame drawn inside a closure holds into the vowel after it; the
  15 ms lead is the measured balance (0 ms: 7.3 % / 73.8 % on m/b/p; 25 ms: 0.5 % / 56.2 %). A faster close under the
  gate for audio only was tried and dropped (silence 3.6 % but vowels 8.9 %). On her own voice and on a device: not
  measured.
- **When**: the face reads the track at the player node's play position minus the audio output latency, so the
  mouth moves when the sound leaves the speaker, not when it was decoded.

Measured (synthetic audio, Linux container, `swift test`):

- The mouth opens 3 ms before the sound starts and closes 38 ms after it ends: within the 50 ms target.
- A vowel change shows within 80 ms.
- Vowels are right 91% of the time (123 of 135: five vowels, voice pitch 140 to 300 Hz, formants ±10%; the profile
  saw formants ±5% only). The fixed formant templates it replaced scored 93% on the same synthetic grid, which their
  formants were written for; the point of the port is a profile per voice. Most misses are "u" read as "i" at the
  edges of the pitch range.
- Analysis costs 8.2 ms per 5 s of audio (0.2% of real time) in a release build, 4 to 6% in the debug test build, on
  the container. The MFCC frame needs 21 ms more audio ahead than the old method; it is buffered before it plays.

**Not measured**: on a real Watch or iPhone (Watch per-frame CPU of the MFCC is not measured); with her real voice
or the Kokoro stand-in; the real `outputLatency` of the Watch speaker or AirPods. The 50 ms target is met on
synthetic audio only.

## Her body on her words

Her standing body goes with every line, whatever the pack draws: every 2.4–4.3 s, on the start of a phrase, her weight goes to
the other leg or her shoulders turn after her head (`DrawnSpeech.Move`), with her feet planted. A pack without the three
`talk_*` clips uses `chest`, `chin`, `hips` and `clasped` on her stresses instead; `AliveManifest.missingTalkingClips` names what it
lacks. She looks up before the first words of a reply. In a 16–18 s plain reply with only the seven older clips the longest she
goes without some part of her body moving 6 points (standing 700 points tall) is 2.6 s. None of it in a sad line, a care turn,
Reduce Motion or Low Power (LivingLineTests).

Her head, brows, blinks, lean and talking clips follow the line she says (AmikaCore `DrawnSpeech`; the brief is
docs/briefs/voice-motion.md). The iPhone's two players (`PhoneStreamVoice`, `PhoneVoice`) make one call at each point to
`AliveVoice` (Shared/AliveVoice.swift): a sentence waits, starts, is over, Stop, pause, resume. `LiteVoice` adds Kokoro's own
timings. Every face reads it once a frame in `AliveDirectorBox.frame`. The rules are AmikaCore's `VoiceLines` and
`LineFollower`. Measuring a line runs off the main thread and never holds the audio.

- **Stop** (and a sentence stuck past its bound): the next frame tells her nothing more, drops the sentences that waited, and
  takes a clip she is in back at four times its speed, to its start before its stroke and to its end after it (a video
  always to its end), so it is over within half a second and nothing fades. Her head eases back in about a second. A reply that ends by itself lets its clip end.
- **A crisis flag**: in the next frame the line, its queue and any clip are gone; only breath, blinks, mouth and the slow idle
  drift stay, and her voice no longer dips her head. Lines that come later in the episode do not move her.
- **A pause** (a call, Siri) hushes her; Resume goes on from the same word.

| Where | What happens |
| --- | --- |
| Reduce Motion | breath, blinks and mouth; the line moves nothing (tested) |
| Low Power Mode | her mouth only (tested) |
| Always On | a still (tested) |
| Safe Mode | one still picture; no director is asked (source test) |
| Floating window | as in the app, at 15 frames a second; in care, Low Power or a hot phone 5 a second and no clips |
| Watch, Mac | nobody tells `AliveVoice` there: she moves with the loudness of her voice as before (source test) |

Not covered: the opening greeting, a line of the floating window's own voice, a finished job's line and the presence clip
do not tell her body; she moves with their loudness as before. Tests: VoiceLinesTests (Linux), VoiceBodyUITests (simulator, by state).

## The players

- **One source** (`HerLookSource.now(on:)`, Shared/HerLook.swift): her imported 3D model, else her imported art pack,
  else a soft glow that is no character, with "Bring her look in" on Home. No code draws her (the drawn face and body were
  deleted; docs/briefs/one-look.md). CI tests the made-up pack of Shared/HerLookTestPack.swift.
- **Private art** (`AliveSpritePlayer`): the art tooling writes one set per target (`watch-40` ... `watch-49`,
  `phone` at 1024 px) in the schema `amika-alive/1` it defined (art/MANIFEST.md): a base image plus small RGBA patches
  for eyes, brows, mouth and blush. Bundled in the git-ignored private catalog as `amika_alive_<target>_<file stem>`
  images and the data asset `amika_alive_<target>_manifest`. The Watch picks the set made for the screen width
  nearest to its own; the iPhone uses `phone`. The player draws the base, then the patches the director's frame asks
  for (a missing state falls back to the closest shape, then the layer default; a `null` file means the base already
  shows it), scaled to the face's size, with breath and sway as transforms around the manifest's `pivot`. Pose art's
  `sequences.sway` frames are validated but not drawn (the patches are cut against the neutral head), so sway is
  always the rotation. The manifest's `emotions` table is decoded but the director's
  own choice of eyes and mouth is what is drawn. Emotion changes cross-fade on the sprites.
  **Grouped art** (art/MANIFEST.md "Groups", made by `python art/alive.py group ...`): the body breathes and stays,
  back hair, head and front hair take their share of the head's movement about `head.pivot`, the patches are drawn
  inside the head's piece so they move with it (tested: no patch drifts off the head by more than a pixel at any pose
  on any target, jaw included), the chin drops with the jaw (the head drawn lower under an elliptical mask), and the
  result is clipped to the canvas. A manifest whose groups are wrong is drawn flat. On real
  art, on the simulator and on a device: not measured. No image or description of her art is in this repository (D-008/D-009).
- **Complications and widgets**: still frames (WidgetKit cannot animate them): `AmikaStill`, the art's base with the
  state's patches when a pack or catalog is there, else the placeholder. Live Activities do the same.

Where the art comes from, first found wins: the pack downloaded from your PC (next section), the bundled catalog (a
local Xcode build with the private assets), the placeholder.

## Art from a file (iPhone, no Mac)

Settings > Amika's art > **Import Her Art** opens Files for a pack zip (`ArtPackSync.importPack`, AmikaCore
`ArtPackImport`). The zip is laid out as `layers/<target>/manifest.json` plus that manifest's PNGs, for the targets
`phone`, `phone-full` and `watch-40`..`watch-49` (art/MANIFEST.md "A pack zip").

- Checked before anything is written, from the zip's own listing. Finder's `__MACOSX/` and `.DS_Store` entries are
  skipped (never written) and one top-level folder around `layers/` is taken off; then only `layers/`,
  `layers/<target>/` and `layers/<target>/<plain name>` (`manifest.json`, a lower-case PNG or `.mov` name); no `..`,
  absolute path, backslash, link, other hidden file, encryption or zip64; at most 2,000 files and 150 MB unzipped;
  no entry compressed past 16 MB and 64 KB (refused before a byte is copied); a Watch target at most 24 MB in all.
  Each entry is inflated to at most its declared size and checked against its CRC-32.
- Each target's manifest is checked by the runtime's own loader (`AliveManifest.decode`: schema, patches, body rig,
  every clip's `problem()`), and every file it draws must be in the zip. A clip with a missing frame is refused, not
  dropped. A PNG must start with the PNG signature and its IHDR, whose width and height must be at most 4096 for
  phone and phone-full, 1024 for a Watch target (fixed caps, not the canvas: a layer may overhang it a little): a
  small PNG can decode to gigabytes. A clip video must be its clip's canvas size, at most 4096 a side.
- Then each file is staged (name and SHA-256 again) and the store switches to exactly the zip's targets at once
  (`ArtPackStore.commit`): the imported pack replaces the kept one whole. Any problem changes nothing and Settings
  says in one sentence which target failed and why. The work runs off the main thread; the zip is read memory-mapped
  where that is safe (`.mappedIfSafe`: a file Files evicts while mapped would crash the read), else into memory, and
  one file at a time is held in memory. The Watch is never sent clip videos (`ArtPackWire.watchFiles`).
- The pack is kept where the downloaded one is (Application Support, excluded from backup, readable after first
  unlock). The Watch gets its target from the iPhone over WatchConnectivity as below, never from the zip.
- A pack from a file stays until it is removed: the Mac's sync neither replaces it nor removes it when the Mac has
  none. Remove Downloaded Art and Delete All My Amika Data remove it.

Tested on Linux in AmikaCore (`ArtPackImportTests`, `ZipReadingTests`: made-up packs, zip-slip, links, hidden files,
oversize, too many files, damaged and locked entries, bad manifests, missing files and clip frames, Delete All) and
against zips made by `zip -r` and Python's `zipfile` from the made-up proof pack. In the app: `AmikaPhoneTests/
ArtPackImportPhoneTests`. Not measured: how long a 40 MB pack takes on a phone.

## Art from your PC

The apps are built by CI, and a CI build can never contain the private art (D-009). So the Bridge serves the art the
art tools made on your PC, and the apps download it at run time.

- **On the PC**: `bridge/art_pack.py`. `ART_PACK_DIR` in `.env` is the folder; empty means `art/out/alive` in the
  checkout, where `art/layers.py` and `art/pose.py` write (`<method>/<target>/`; a plain `<target>/` folder works
  too). `GET /art/manifest` lists every target it can serve whole: its `manifest.json` (amika-alive/1, for that
  target) and every file the manifest names, each with its SHA-256 and size, plus a pack `version` (a SHA-256 over
  all of them). `GET /art/file/{target}/{name}` serves a file only if that manifest lists it. A symlink out of the
  folder, a missing or empty file, a bad name or more than 512 files (manifest included, the apps' limit; 256 before art pack v9) leaves the
  whole target out. No pack: 404 `no_art_pack` (not counted as an error on /debug). Both need the key. Both are LAN and
  tailnet only whatever `BRIDGE_LAN_ONLY` says: each route checks the caller itself and answers 403 to a public
  address (tested with the guard off). A file's hash is kept by path, modification time, size and inode, so a
  request hashes only what changed, and the file work runs off the event loop. The Bridge's log has counts only;
  `/art/file/` paths, however spelled (doubled slashes, upper case), are logged as `/art/file/{target}/{name}`. Started as `uvicorn main:app`, pass
  `--no-access-log`: uvicorn's own access log prints paths (`python main.py` does not).
- **iPhone** (`ArtPackSync`): after every successful health check (at launch and every 5 minutes), it reads the
  index. When the version changed, it downloads the `phone` target and the target nearest the paired Watch's screen
  (the Watch says which), only files whose hash changed. It checks each SHA-256 and switches to the new pack only
  when it is whole (AmikaCore `ArtPackStore`). Then it sends the Watch its target with `transferFile`. A failed
  download discards its staged files. No pack on the PC (404): the first time it keeps what it has (the art tools
  may be rewriting the folder); when two health checks in a row say so, the art is removed from the iPhone and the
  Watch (`ArtPackAbsence`), so art taken off the PC does not stay on the devices. A Bridge that does not answer
  changes nothing.
- **Watch** (`ArtPackReceiver`): it tells the iPhone its targets and kept version (`art_pack_hello`). It keeps each
  file only when its hash matches and switches when its target is whole. Staged files of a transfer nobody finished
  are discarded after an hour.
- **On disk**: `Library/Application Support/ArtPack` in the App Group container, so the widgets and the complication
  can draw her stills. When the group is not provisioned, the app's own Application Support is used and the widgets
  keep the placeholder. The store makes every folder on the way itself (on a fresh install
  nothing has made `Library/Application Support` yet; tested from an empty folder) and hands each one, then every
  folder and file under it, staged files included, to the protect hook before any file is written. The pack's own
  folder and everything in it are excluded from backup and protected until first unlock; a parent folder the store
  had to make gets the file protection only, because other things are kept there (tested with a hook that records
  each item; that iOS honours the flags: Apple's documented behaviour, not measured).
- **Delete All**: Delete All My Amika Data removes the art on both devices (`PhoneModel.wipeThisPhone` calls
  `ArtPackSync.deleteAll()`, the Watch's wipe calls `ArtPackReceiver.deleteAll()`; the art pack is a listed store in
  `DeleteAll.Store`, and a test fails if either call goes). Settings > Amika > **Remove Downloaded Art** removes only
  the art; it shows whenever anything of the pack is on disk, an unfinished download included. Either way a download
  in flight stops and keeps nothing, and the iPhone owes the Watch an `art_pack_delete` until the Watch says it keeps
  none (`ArtPackDeleteRelay`, kept across launches): sent at once when WatchConnectivity is activated, otherwise on
  activation, and again whenever the Watch still reports a version; no art is sent to the Watch while it is owed.
  Delete All keeps the Bridge address and key, so if the PC still has the pack it downloads again at the next
  successful health check (within about 5 minutes), not at the Watch's hello right after. That is intended (lead decision):
  the pack is her look, made on the PC, not data about you, and the PC keeps it.
- **Tested** on Linux: the Bridge routes (`tests/test_art_pack.py`, placeholder PNGs made at test time) and the plain
  logic (`ArtPackTests.swift`: index checks, which files to fetch, the hashes against the standard's vectors,
  staging, whole-pack switching, delete, the Watch messages, a fresh install with no parent folders, the owed
  delete, the two-in-a-row "no pack" rule). The app-side wiring of these (`ArtPackSync`, `ArtPackReceiver`) is
  read and parsed here, not compiled: the macOS CI is its check.
- **Not measured**: a download over Wi-Fi or Tailscale; WatchConnectivity file transfer time to a real Watch; the
  widget and complication drawing the pack's stills on a device; memory for the 1024 px phone target in a widget.
  CI has no pack, so CI shows the placeholder, or the made-up pack where a test asks for it.

## Proof on a simulator

`.github/workflows/art-proof.yml` (by hand only, macos-15 / Xcode 26.3) runs the whole path on simulators with a
made-up pack, because the real art can never be in CI (D-009).

- **The pack**: `art/proofpack.py` draws it in code (standard library only): a green block head, all 8 targets,
  valid amika-alive/1 by the art tools' own validator. Every eye state and every mouth state is one flat colour, so
  a screenshot says which art is on screen and which state is drawn. `art/test_proofpack.py` checks it against
  `alive.validate_manifest`, and that no colour is near her accent colours.
- **The Bridge**: the real one (`python main.py`, mock brain, a made-up key) on the runner at 127.0.0.1:8765 with
  `ART_PACK_DIR` set. Nothing stands in for it.
- **iPhone** (`AmikaPhoneUITests/ArtProofUITests`): the app is launched with `-amika.bridgeURL` (its own saved
  setting, given for the launch) and `-AmikaUITestBridgeKey` (DEBUG builds on a simulator only; everywhere else the
  key comes from the Keychain). The test taps Settings > Save & Test Connection, then reads Home's screenshot
  (`ArtProofCheck`): the pack's head, an eye state; with `-AmikaAliveBlinkTest` both the open and the closed eye
  layers and `AliveBlinkCheck` (only the eye region changes); with `-AmikaPetState talking` the mouth layer opening
  and closing; after Delete All My Amika Data, the placeholder again.
- **The check can fail**: phase 1 of the run starts the Bridge with an empty folder. There the "no pack" test must
  pass and the pack test must fail with its own assertion (`art_proof.py must-fail`); the job fails otherwise.
- **Watch** (`AmikaWatchUITests/ArtProofUITests`): the workflow downloads what the Bridge serves for the Watch
  sizes (`art_proof.py fetch`, every SHA-256 checked) into a folder. `-AmikaUITestArtPack <folder>` (DEBUG,
  simulator only) hands the Watch app its size from there: the same target choice as the iPhone (`ArtPackPlan`), the
  same `art_pack_file` metadata, each file through `ArtPackReceiver.received` (AmikaCore `ArtPackSideload`, tested on
  Linux). `-AmikaUITestArtPackDelete` calls `ArtPackReceiver.deleteAll`, as `art_pack_delete` does.
- **Not measured by this proof**: the iPhone-to-Watch transfer itself (WatchConnectivity between paired simulators
  is not reliable on CI); lip-sync from her real voice (the talking state's own flap is what moves the mouth here);
  the real art; a real device.
- The UI tests skip themselves everywhere else (`ArtProofCheck.mode`), so `ci.yml` is unchanged.
- **What it showed** (run 47012074203, commit 06055dc, the first all-green run):
  - iPhone: 5 of 5 tests passed. Home showed the pack from the real Bridge and Settings said "From your Mac". She
    blinked (open and closed eye layers both seen). While talking her mouth was open in 15 of 24 looks. Delete All
    brought the look without a pack back.
  - The check can fail: in the no-pack phase the pack test failed with "Home does not show the pack's art", and
    the Bridge answered the index 404 each time.
  - Watch (41 mm): 6 of 6 tests passed. 77 files were fetched and every SHA-256 matched. The pack was drawn and
    survived a relaunch. She blinked, her mouth was open in 18 of 24 looks while talking, and a delete brought the
    look without a pack back. Her whole face is on the first screen (72 pt, bottom at about 167 of 197 pt).
  - Earlier runs found test-side problems only, no app bug:
    - On the small Watch her mouth was below the screen before design's face-fit (D-041).
    - A drag that starts on her face is a hold, not a scroll.
    - The iPhone tab bar minimizes after a scroll down, so the tests scroll back up to reach the tabs.
    - A fresh simulator's keyboard tip got in the way of typing; the workflow now turns it off.
- **Her first evening** (`stage: evening`, job `first-evening`; run 47033987450, commit 982d006): `setup-mac.sh --yes`
  for real, Ollama with gemma3:4b, her brain and the Bridge, the iPhone simulator paired through the app's own pairing.
  `.github/scripts/ollama_tap.py` sits in front of Ollama and writes down each model call's options and Ollama's own
  counts, never the words.
  - Shown: a Talk sent while she was still waking came back in 0.1 s with error `warming` and "I'm still waking up";
    she said ready after 122 s. Pairing through the app took 4.7 s. Asked "Are you an AI?", her own reply was "Yes,
    I'm an AI. Your AI companion, and still me." (not denied). The crisis sentence showed the crisis card. One
    streamed Talk made 297,600 bytes of sound (6.2 s of 24 kHz PCM16), first words after 34.0 s.
  - Too slow: Send to first words was 141.7 s for "Are you an AI?". "Hi Amika" and the crisis sentence timed out in
    the Bridge (`talk_fallback`, `timeout`), so the verdict step failed.
  - Why, on this runner: its GPU is an "Apple Paravirtual device" without Metal 2.0, and Ollama kept the model's
    weights in CPU buffers (`metal_partial_offload`; 1.8 GB on the CPU, 1.4 MB on Metal). Reading her 1748-token
    persona took 105 s (60 ms a token). When the iPhone simulator booted, Ollama stopped answering for a while and
    her brain read the persona again: 371 s, 212 ms a token, while the first Talks waited.
  - Not the cause: different model options. Her brain chose the 8 GB tier (B-lite; this runner has 7 GiB, arm64).
    The tier comes from her brain's `tier_for` for that memory; the run's own tier line failed and is fixed. On every
    call her brain sent gemma3:4b with num_ctx 4096, keep_alive 30m and no num_thread. The Bridge's only Ollama calls
    were to the crisis guard model `amika-guard`, which is not installed here (404).
  - Seen, worth a look on a real Mac: a call from her brain that was not a Talk (1 message, 532 characters,
    num_predict 200; the 8 GB tier has learn on, so probably her fact-finding, not checked) ran between Talks.
    Talks that had timed out and were dropped also ran on the model. The next Talk counted 1870 prompt tokens and
    took 85 s to read them. The last Talk counted 1922 tokens and read them in 7.8 s, which at 60 ms a token means
    most came from Ollama's cache (inferred, not shown by Ollama).
  - Not measured: any of these times on a real Apple Silicon Mac with Metal; the Watch in this stage.

## CI judge: she blinks

`AliveBlinkUITests` (Watch and iPhone) launches with `-AmikaUITest -AmikaPetState idle -AmikaAliveBlinkTest`. In
that debug mode everything is still except her eyes, which close for 0.6 s of every 1.2 s. Ten screenshots are
taken 0.37 s apart. The test passes when at least two differ (a blink was seen) and every changed pixel lies in the
eye region (`AliveBlinkCheck.eyes`). The log line `ALIVE-BLINK` gives the counts.

`testHerHeadMovesOnHerShoulders` (same files) launches with `-AmikaAliveHeadTest`: everything is still except her
head, turned 6 degrees about the neck for 0.6 s of every 1.2 s. It passes when the head region changes and the middle
of the collar below the chin (`AliveHeadCheck.shoulders`) never does; when the collar is off screen (a small Watch)
the log line `ALIVE-HEAD` says that part is not measured.

## Live2D switch (D-28), off by default

iPhone **Settings > Amika > OpenAmika Live2D model**. When on, Home shows OpenAmika's own Live2D model instead of
her art pack, else the placeholder:

1. The iPhone opens a web view (WKWebView) on our own page (`Live2DScheme.pageHTML`).
2. The page loads OpenAmika's runtime scripts and model files from `amika-live2d://bridge/live2d/...`. A Swift
   handler fetches them from the Bridge with the API key, so the key never enters web content, and web content can
   reach only `/live2d/...` (`Live2DScheme.bridgePath`, tested).
3. The Bridge (`bridge/live2d.py`) proxies them from the user's own OpenAmika install on the same PC
   (`/api/avatar/models`, `/avatar_models/...`, `/ui/vendor/...`). Helper models are not listed.
4. Her mouth follows our lip-sync through `amikaMouth(open, form)` (ParamMouthOpenY, ParamMouthForm), written in
   the model's `beforeModelUpdate` so OpenAmika's Idle motion does not overwrite it (as OpenAmika's own
   ui/live2d-engine.js does). OpenAmika serves model files as `<file>?v=<hash>`; the handler drops that query for
   `/live2d/files/` only (tested). Whether the mouth survives every motion: not measured.
5. Until the page reports ready, or if OpenAmika is down or has no model, her art pack (else the placeholder) shows. After a failure it
   tries again after 60 s, when the switch is turned on again, and when Home appears.

### Licenses, and how we comply

- **Her Live2D model** (MekaHime_Amika): personal use only, no redistribution (OpenAmika's THIRD_PARTY_NOTICES.md).
  We never bundle or commit it. The PC serves it only to the user's own iPhone, with the API key; every Bridge
  response is `Cache-Control: no-store`; the web view uses a non-persistent data store, so the model is kept in
  memory only and never written to the iPhone's disk.
- **Live2D Cubism Core for Web** (`live2dcubismcore.min.js`): under the Live2D Proprietary Software License
  Agreement; OpenAmika marks the file "Redistributable Code". We do not redistribute it: it is not in this
  repository or in the app; the iPhone loads the copy the user's own OpenAmika install already has.
- **pixi-live2d-display** and **PixiJS**: MIT, also loaded from the user's OpenAmika install, not bundled.
- **Live2D's SDK release license** concerns publishing an app or content built with the Cubism SDK. This app is
  sideloaded by one person for personal use (spec 1.1) and is not published.

**Not checked**: Live2D's own license pages (live2d.com) could not be read from the build container (its network
does not reach that host). The terms above are as OpenAmika's notices state them. Read
https://www.live2d.com/eula/live2d-proprietary-software-license-agreement_en.html and
https://www.live2d.com/en/sdk/license/ yourself before turning the switch on, and before ever publishing the app.

**Not measured**: the Live2D view has not run on a device or simulator. Whether WebKit's custom scheme serves
pixi-live2d-display's `fetch`/XHR loads as expected, its frame rate and its CPU cost are not measured.
