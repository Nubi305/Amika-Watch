# Brief: alive-body (her full body, and a life that answers the person)

Branch `claude/v15-alive-body`, from the lead. Opus builds. A reviewer reads before the merge (R-013; Fable when its
quota is back, else Opus). The lead dispatches the Compile.

## Why

The person, 2026-12-16: "Let's also work on her design, her full body design, more interactive features, make her
feel more alive, more like a real companion. I believe there are repos that kind of do this for games, but we need
her to be more alive, more real." R-015: a drawn vector character, alive with movement, expression, lip sync and
blinking. R-019: she must feel like a real companion.

## Privacy first (D-009, no exceptions)

You never ask for, look at, describe or use the private reference, the private art pack or any photo of a real
person. Work from the vector avatar already in the code (`AmikaAvatar` and its siblings: her face, hair and colours
as they are today) and from the neutral stand-in (`art/standin.py`). Test images are renders of the vector code only.
No image, photo or likeness goes into git, CI logs, briefs or messages.

## Research first (one short doc, then build)

`docs/research/ALIVE_BODY_2026-12.md`, at most two pages: what game and VTuber projects do to make a character feel
alive, and what we take. Look at Open-LLM-VTuber, AIRI (moeru-ai), Amica (semperai), ChatdollKit, Inochi2D, Rive
state machines, Live2D Cubism's ideas (breath, eye blink, physics pendulums for hair and cloth, motion groups,
expression blending), VRM expression presets, and Talking Head Anime 3 (already used in `art/pose.py`). Steal ideas,
not code (R-017); note each licence. Nothing proprietary or paid is bundled (no Live2D SDK, no paid runtime).

## What to build

1. **Her full body, drawn vector.** Extend her vector drawing from the bust to a full body: neck, shoulders, torso,
   upper and lower arms, hands (a few hand shapes: open, relaxed, wave, point, heart, fist), hips and legs, and an
   outfit in layers. Same face, hair and colours as today. A small skeleton with bones and simple two-bone reach for
   the arms; springs for hair, sleeves and skirt so they lag and settle (secondary motion). Framing per screen: the
   Watch shows head and shoulders, the iPhone three-quarter or full, the Mac desk window full. Her head is never cut
   off (the person's earlier complaint).
2. **The life layer** (extend `AliveDirector`, don't fork it): breathing, blinks at varied intervals (sometimes
   double), small eye movements, weight shifts, idle fidgets, looking around, time of day (sleepy and slower late at
   night, a stretch in the morning). Attention: she turns toward the person while they speak and looks at a touch
   point.
3. **Expression and gesture from what she says.** Map her reply tones (`casual_smile`, `casual_caring`, ...) and a
   closed list of sentence cues to an expression and a gesture: nod on agreement, head tilt on her question, wave on
   hello and goodbye, hand to chest when she cares, shrug on "I don't know", a thinking pose while her brain works,
   a small celebration on their good news. Lip sync keeps using `LipSync` visemes. **No gesture claims a deed**: no
   thumbs-up or "done" pose unless the hands report a real booking that turn (the deed rules).
4. **Touch.** iPhone and Mac: tap her head (she smiles or blushes), poke her cheek (she puffs it), long press (she
   leans in), drag (her eyes follow). Watch: a tap gives a smile and a small wave; the crown tilts her gaze. Haptics on
   the Watch and iPhone. Touch reactions never speak for her and never start a turn.
5. **Care turns stay calm.** On a flagged turn (crisis screen), she is still and soft: no playful gesture, no
   celebration, no touch reaction animation beyond a slow blink.
6. **Cost and access.** iPhone at 60 fps; on the Watch, still between turns, at most 15 fps while she talks, and
   Always-On is a still frame behind the person's switch (R-016). Low Power Mode and Reduce Motion give a near-still
   her (blink and lip sync only). VoiceOver describes her state in a few words. Every existing accessibility audit
   still passes.

## Steps (stop where marked)

- **Step 1:** research doc, the full body and the life layer on the iPhone and the Mac, behind a Settings switch
  ("Show her full body", on by default if the lead agrees after the preview). Render **one** preview image of her full
  body from a snapshot test (vector code only) and push. **Stop and wait**: the lead shows that one image to the person
  and relays their verdict. No more variants before the verdict.
- **Step 2:** expressions and gestures from her replies, touch, haptics.
- **Step 3:** the Watch.

## Bars (each step; D-459 no-worse)

- Snapshot tests for each pose, expression and screen size; her head and hands always inside the frame.
- Every existing UI test and accessibility audit passes (the lead's Compile; send the sha).
- Frame time measured in a UI test on the simulator and reported; device numbers "not measured" until measured.
- Crisis: a flagged turn shows no playful gesture (test). Deeds: no done-pose without a booking (test).
- Reduce Motion and Low Power: near-still (test). Watch battery cost reported or marked not measured.
- Gate `bash .github/scripts/check_all.sh` exits 0; [skip ci] on pushes.

## Not in scope

Her voice, her brain, the soul and errands work (other workers), raster art packs and image models. Free and open
only (R-001). Made-up test data only; they/them for the person in comments and docs (R-2201).

## Step 1b: the person's verdict (2026-12-16), and what waits on the lead

The person, on the step-1 preview: "the designs you are using for her is not the original designs that I want
supposed to look like my girlfriend", then: "Let's do what you think is best to make it look realistic ... being
realistic and could actually do task and be interactive". Decision D-2701: her real likeness comes from the private
art pack (D-009); the worker never sees it. Done on this branch, tested on Linux with made-up data only:

- `body` in the manifest (art/MANIFEST.md "Body"), validated; `BodyJoints`, `AliveManifest.BodyRig` and
  `bodyDrawList` in AmikaCore (BodyRig.swift, BodyRigTests); `AliveBodyView` draws her art when the pack has a body.
- `art/bodyrig.py`: one standing, front-facing, background-free picture plus a joints JSON in, parts and the `body`
  section out (art/test_bodyrig.py on stick figures).

Waits on the lead or the person's PC (private, never in git, never shown to the worker):
1. Generate one full-body image of her with the private pipeline (art/generate.py with the reference and
   IP-Adapter; prompt with "full body, standing, facing viewer, straight-on, arms at sides, white background"),
   remove the background (alive.matte_white), and show only that image to the person for a yes or no.
2. Place her joints on it (art/MANIFEST.md "Body" lists them) and run `art/bodyrig.py --manifest` on the phone
   pack, then install the pack as today.
3. Compile at this branch's sha; the UI tests AliveBodyUITests run with the drawn body (no art in CI).

## Step 2 (the lead, 2026-12-17): her painted full body from a raster pack

The person on the vector preview: "This looks like a third grader"; they approved a painted full body (private art
the lead makes; the worker never sees it, D-009). Done on this branch:

1. art/alive.py: target `phone-full` (tall canvas, aspect from the figure, margin above the hair), `full_body`,
   optional `skirt` group with `sway_deg` and `sway_pivot`; `validate_manifest` and AmikaCore `AliveManifest` accept
   it; old packs unchanged. art/standin.py `--full-body`. Tests: art/test_full_body.py (a drawn stand-in figure).
2. AmikaCore and apps: the pack drawn whole on Home (aspect fit inside the screen) and the Mac window; the Watch keeps
   its bust targets. Breathing stretches her above the waist, the head turns (max_turn_deg), hair bands lag, the
   skirt sways with the body's spring; Reduce Motion and Low Power near-still. Tests: AliveFullBodyTests.
3. Not done here: the stand-in render itself (it needs the model on a GPU: not measured); a snapshot of a real pack
   on the simulator (needs the private pack and the Compile).

Waits on the lead: build the private `phone-full` pack (standing, head to toe; `--skirt-mask` and `--hair-bands` as
the art needs), install it, and dispatch the Compile at this branch's sha.

## Step 3 (the lead, 2026-12-17): the renderer, the face on the head, turn limits

Done on this branch, Linux only, made-up rigs:

1. `art/bodyrig.py render` and `part_transform` / `drawn_patches` / `draw_list`: the body rig in Python, checked
   frame for frame against Swift (AmikaCore BodyRigFramesTests writes
   `AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json`; art/test_bodyrig.py recomputes every transform and
   opacity from it, within 1e-6).
2. The face patches ride the last head part's transform (Swift `bodyDrawList`, Python `draw_list`), tested both sides,
   including the mouth's cross-fade and the blush.
3. Turn limits: upper arm ±35°, forearm and hand ±70° from the upper arm, head and tails ±12°; legs unlimited
   (docs/ALIVE.md "How far a painted part turns").

Waits on the lead: run `render` on the private pack to look at it (art/out/ only), and the Compile at this sha.

## Step 4 (the lead, 2026-12-17): skinned arms

The person on the rigid-part preview: "Better but the arms are cut off". Done on this branch:

1. `arm_left` / `arm_right` parts (one image each) beside the rigid parts; a side has one kind or the other
   (AmikaCore ArmSkin.swift, BodyRig validation; art/MANIFEST.md; `art/bodyrig.py --skinned-arms`).
2. Drawn by a SwiftUI layer shader (AmikaPhone/Pet/ArmSkin.metal) on the iPhone and the Mac; watchOS has no SwiftUI
   shaders, so the Watch draws the arm unbent with the torso. `.github/scripts/metal_toolchain.sh` in every app build.
3. Parity, Swift and Python, forward and inverse, on a made-up arm: every painted pixel found within 0.75 px over
   shoulder −45…+20° and elbow 0…+100°. The inverse steps in the start bone's frame (the plain step misses 3.2%).
4. Angles clamped to those ranges.

Not measured: frame time (BodyFrameProbe needs the Compile, and a pack with skinned arms to draw). Waits on the lead:
the Compile at this sha (the shader and `GraphicsContext.Filter.layerShader` compile only there).

## Step 5 (the lead, 2026-12-17): gestures as drawn key poses, contrapposto

Done on this branch:

1. Gesture clips (D-599): `gestures` in the manifest, 4–6 drawings each held 1–6 frames at 24 fps, riding the torso;
   while one plays it takes the place of that arm, crossfading from the painted arm and back; forward, hold (or
   `loop_from` for the wave), backward (AmikaCore BodyGesture.swift, `bodyDrawList`; art/bodyrig.py; art/MANIFEST.md).
2. The director triggers them from her mood and talk (`BodyGesture.pool`): hand on hip, both hands on hips, hand to
   chest, touching hair, hand at chin, wave. Her drawn hands reach the same places when the pack has no clip.
3. Contrapposto in `BodyLife`: shifts every 2–4 s, never symmetric, the hip up on the weight leg, the relaxed knee
   bent, the shoulders tilted the other way (sign flipped), every gesture and arm fidget riding a shift. docs/ALIVE.md.

Not measured: frame time (BodyFrameProbe needs the Compile and a pack with clips). Not done: a torso lean toward the
relaxed side (the rigid painted torso must meet the skirt). Waits on the lead: the Compile at this sha.

## Step 5, re-aimed (the lead, 2026-12-17): whole-figure clips

The person rejected every arm-only approach, drawn arm sprites included; a whole-figure redraw was approved ("much
better"). The arm-sprite `gestures` from the first step-5 pass are gone; in their place, on this branch:

1. `clips` in the manifest: whole-figure frames with a hold each, their canvas, a neck point and angle per frame,
   fades in and out, a feather (AmikaCore BodyClip.swift, AliveManifest validation; art/MANIFEST.md "Clips").
2. While one plays it replaces the body layers, fading in over the idle body and out; her live head and face are drawn
   on top at the frame's neck point, eased there from the idle head, the head's lower edge feathered
   (`bodyDrawList`; `BodySprites.draw` on every platform; `art/bodyrig.py`, Python parity).
3. The director (`BodyCue`, `AliveDirector.cue`): wave on a greeting, chest when touched or thanked, hair tuck when shy
   or teased, chin when thinking or asking back, shrug for "I don't know", hands on hips when playful or teasing,
   hands clasped when shy; at most one every 20–40 s, never in care, never as a calm still. The iPhone and the Mac cue
   from each new reply in Chat (`AliveCue.chatLine`).
4. The skinned arms keep to small sways (shoulder −6…+4°, elbow 0…10° as drawn). Contrapposto as before.

Not measured: frame time. Not tested here: the app code (the feathered head, the Chat cues) compiles only on the
lead's Compile. Waits on the lead: the Compile at this sha, and a pack with clips.

## Step 5c (the lead's review of steps 4–5b)

1. Care in the apps: `AliveEnvironment.conditions` passes `care` from `AliveCareSource`. On the iPhone it reads
   `AliveConditions.care(ledger:)`, which is `SpeaksFirstLedger.careHold` (the review named `careEpisode`, which does
   not exist on this branch or the lead's; `careHold` is the same span: from a flagged turn until one read in full and
   clear), refreshed after each screening. On the Mac it reads her last reply's care notice. Tested with the real
   ledger (BodyClipTests `careFromTheRealLedgerStopsEveryClipAndCue`).
2. Clip memory: `ClipFrameCache` (AmikaCore, the cap tested) behind `AliveClipCache` in the apps: the frame drawn and
   3 ahead, played frames dropped, 64 MB, emptied when a clip ends, on reload and on a memory warning. A frame that
   fails to decode holds the last good one. `ArtPack.manifest(target:)` drops a clip whose frames the pack lacks.
3. The head on a clip blends by angle and neck point (Swift and art/bodyrig.py), keeping its size.
4. A skinned arm's layer is clipped to `ArmSkin.reach` before its shader runs.
5. Thinking cues the chin only after 1.5 s of thought.

Not measured: frame time (the simulator has no pack with clips or skinned arms, so the probe draws the vector body).
The app code compiles only on the Compile dispatched for this step.

## Step 6 (the lead, 2026-12-18): Import Her Art on the iPhone, no Mac

1. AmikaCore `ArtPackZip.swift`: a zip reader (central directory, stored and deflated entries, CRC-32) and an
   RFC 1951 inflater in plain Swift, so the iPhone needs no library and Linux tests it.
2. AmikaCore `ArtPackImport.swift`: every entry checked from the listing before anything is written (zip-slip,
   links, hidden files, folders outside layers/<target>/, 150 MB, 2,000 files); each manifest checked by
   `AliveManifest.decode` and every drawn file (clip frames included) required; files staged one at a time and the
   store switched whole; one sentence per problem.
3. `ArtPackStore` keeps `phone-full` (`ArtPackIndex.keptTargets`; it could not before, so a stored full body never
   loaded) and records where a pack came from (`ArtPackInstalled.source`). The Bridge's index and the Watch's wire
   still use `knownTargets`.
4. iPhone: Settings "Import Her Art" (`.fileImporter`, `.zip`), `ArtPackSync.importPack` off the main thread; a
   pack from a file is left alone by the Mac's sync; Delete All removes it; the Watch gets its target as before.

Not measured: import time on a phone. A zip made with Finder's Compress has `__MACOSX/` entries and is refused, as the
review asked (no hidden files): art/MANIFEST.md says to zip from a terminal.

## Step 6b (the lead, 2026-12-18): clip occluders (`front`)

A frame may name a `front` PNG (the clip's canvas size, mostly transparent): drawn last, after the live head and its
face patches, at the frame's rect and opacity (`BodyRig.bodyDrawList`, art/bodyrig.py `draw_list`). `problem()`
checks it is a plain name; `keepingClips` and the importer's `drawnFiles` require it; `ClipFrameCache` loads it with
its frame and counts both in the 64 MB cap (`AliveClipCache.Images`), and a front that will not decode keeps the last
good frame. Tests: BodyClipTests (decode, bad name, missing front drops the clip, front after the head, cache),
BodyRigFramesTests fixture, art/test_bodyrig.py, AliveMemoryWarningTests. Not measured: how it looks on a device.

Compile 50379403103 (525b2a88): both jobs cancelled without starting, "not acquired by Runner of type hosted"
(macOS capacity). Not redispatched while the runners are jammed (R-011): the app-side change (Shared/AliveBodyView.swift,
AliveMemoryWarningTests) has not compiled on macOS yet.
Compile 50424539740 (cc918919, dispatched when at most one Compile was running): green, apple and core-mac.

## Step 7 (the lead, 2026-12-19): she comes alive to MOTION_SPEC

(a) Live layers in AliveDirector and BodyLife, held to docs/research/MOTION_SPEC.md by AliveMotionSpecTests over
simulated minutes (the table and what was measured: docs/ALIVE.md "Alive to the motion spec"). Choices:
- Listening has loudness only (the Watch's mic level, VoiceActivity peak / 12000), no pitch: a dip under the speech
  threshold of 110 ms or more after 0.6 s of speech stands in for the low-pitch pause; the nod comes 0.7 s after it.
  "They finished" is 120 ms of quiet: her eyes glance away and she catches a breath (133–163 ms measured). Only the
  Watch feeds it (`AliveCue.hear` from `setMicLevel`); the iPhone and the Mac have no live level to feed.
- The head follows her voice through HeadMotion's slow voice term (gain 0.6 to 1.0; r 0.45 to 0.52). The mouth leads
  the PCM audio by 150 ms (`VoiceFeed.mouthLead`); the word plan of the system voice has none.
- Pose repeats: measured on motion at lags 2–60 s and on the raw pose at 10–60 s (a slow channel matches itself a
  few seconds on); worst 0.57 and 0.87.
- Weight shifts now every 20–60 s with anticipation, in place of POSE_RULES' 2–4 s; noise sway between.
- Reduce Motion keeps breath and blinks at 15 fps; Low Power and Always On stay still as before.

(b) Video clips: `"video": "clip_X.mov"` in place of `frames` (art/MANIFEST.md "Clips"), checked by `ClipVideo` (box
parser, Linux-tested) in `problem()` and Import Her Art (HEVC, ≤ 6 s, ≤ 8 MB, frames = neck_track count, ~24 fps, no
stray .mov); decoded by `ClipVideoDecoder` (AVAssetReader, BGRA, in order) into AliveClipCache; 2–4 frame crossfade
(default 3). The Watch drops video clips (`withoutVideoClips`); the Bridge's art sync stays PNG. watchOS decoding of
HEVC alpha: not checked (the Watch never plays a clip). The Linux ffmpeg (6.1) cannot encode HEVC alpha, so the core
fixture is an 8-frame hvc1 test pattern without alpha; AmikaPhoneTests/ClipVideoDecoderTests writes and decodes an
HEVC-alpha one on the macOS runner (skips, printing CLIP-VIDEO, where it cannot encode).
Compile 50432752547 (f16f9b2a, dispatched with no Compile running): green, apple and core-mac. The probe ran
AmikaPhoneTests/ClipVideoDecoderTests on the iOS simulator: passed, not skipped (an HEVC-alpha file written with
AVAssetWriter, checked by ClipVideo and decoded with its alpha through AliveClipCache); its CLIP-VIDEO prints are not
in the job log.

## Home layout with her whole figure (the lead, 2026-12-19)

In a mockup with the person's art, Home's speech bubble and message bar covered her hem and feet. Now, with her full
body on (the pack's or the drawn one) and the default text sizes, HomeStage lays her out head to shoes in the space
between the greeting and the message bar, 8 pt margin (`PhoneHomeLayout.fullBodyPlan`, tested on Linux at the
17 Pro Max and SE bands): her words beside her when a 150 pt column fits, else above her in at most 30 % of the space
(scrolling there when long), her figure drawn smaller in what is left. Nothing lies over her. She keeps her height
while the keyboard is up. The accessibility text sizes keep the stacked page; the Watch is unchanged.
UI test: HomeFullBodyUITests, with a made-up phone-full pack (`-AmikaUITestFullBodyPack`, a grey stand-in figure
the app draws) on the probe's simulator and at the SE size (`-AmikaUITestHomeSize 375x667`, Home laid out in that
window on the same simulator: not an SE simulator). It asserts her figure's frame meets neither the bubble's nor the
bar's, and prints HOME-FULL-BODY lines and a screenshot.
Compile 50453097779 (8231c10f, dispatched with no Compile running): green, apple and core-mac. The probe passed
HomeFullBodyUITests at the simulator's size (bubble above her) and at the SE size (bubble beside her), and
AliveBodyUITests' audit with her full body. The two screenshots are in the job log (fullres-home-full-body-*); the
HOME-FULL-BODY prints are not (the probe's log filter drops them).

## Review 49 (the lead, 2026-12-19): import hardening and motion-spec tests

- M1: `ClipVideo.info` reads every field only inside its own box (`read(_:_:_:in:)`), not only inside the file. The
  lead's made-up 140-byte file (an empty `mdhd` as the last box) is built in ClipVideoTests: it trapped before the fix
  (checked: "Index out of range") and is refused now. A fuzz-style test cuts the 8-frame fixture and that file at
  every byte and changes each byte to 0, 1 and 255: no trap.
- M2: Import Her Art reads each PNG's IHDR and refuses one past a fixed cap, 4096 pixels a side for phone and
  phone-full, 1024 for a Watch target (`imageTooBig`). Not the canvas (the lead's clarification: a hair band layer
  overhangs its canvas a little); a layer 4 px wider than its canvas imports, tested. A clip video
  must be exactly its clip's canvas, at most 4096 a side. Tested with made-up headers (20000x20000 among them).
- S1: the iPhone sends the Watch no `.mov` (`ArtPackWire.watchFiles`); a Watch target over 24 MB is refused at
  import (`watchTooBig`). S2: Finder's `__MACOSX/` and `.DS_Store` are skipped, one folder around `layers/` is taken
  off (two folders, `..` or a hidden one still refused). S3: the zip is read `.mappedIfSafe`. S4: an entry compressed
  past 16 MB + 64 KB is refused from the listing.
- Motion tests added: talking blinks above idle for each seed (23.7–24.3 vs 16.3–17.7 a minute); weight-shift gaps
  within 15–60 s for each seed (measured 20.2–60.0 s over 30 min); hair and skirt trail their anchor by 100–250 ms
  (cross-correlation peak, measured hair 175–183 ms, skirt 217–225 ms, on Linux; on a device not measured).
- Compile 50459150236 (593b7360, dispatched with one other branch's Compile running): green, apple and core-mac.
  core-mac ran AmikaCore's 3,500 tests on macOS, the new ones included. The apple job built the app and its tests,
  so ArtPackSync's `.mov` skip and the 1x1 header in ArtPackImportPhoneTests compile. Its probe re-ran the Home
  tests (HomeFullBodyUITests at both sizes, the full-body audit: passed). ArtPackImportPhoneTests did not run on the
  simulator in this run: not measured.
- The lead's clarification of M2: the PNG limit is a fixed cap, 4096 a side for phone and phone-full and 1024 for a
  Watch target, not the canvas. A layer 4 px wider than its canvas imports (tested). Gate exit 0 at a307f361.
  Compile 50469985209 (a307f361, dispatched when one other Compile was active): core-mac green (AmikaCore on macOS);
  apple built the app and its tests, then failed at the probe step. HomeFullBodyUITests passed at both sizes.
  AliveBodyUITests' full-body audit failed with XCTest's "Audit failed to complete in time" (-56) after 343 s. It
  was the first test on the probe's simulator, as in F-tests-63901; the same test passed in 57 s in run
  50459150236. This push changed no app UI code. Not re-run: that rule's one re-run covers "not acquired by
  Runner" only.

## Pack export leaves intermediates out (the lead, 2026-12-19, after review 49)

The lead's private import check: a pack that still held `bodyrig.py`'s `layers/phone-full/body.json` was refused
whole (`unsafeEntry`), rightly. The importer is unchanged. `bodyrig.py` now writes `body.json` only when it has no
`--manifest`; with one, the `body` section goes into the manifest and an old `body.json` in `--out` is removed.
`alive.pack_name_problems` mirrors `ArtPackIndex.isSafeName` for a pack folder. test_bodyrig.py writes the made-up
proof pack plus a made-up full body cut into `layers/phone-full/` and checks every file passes. A Swift test holds
`isSafeName` to the same good and bad names, so the Python and Swift rules agree. Listed in art/MANIFEST.md
"A pack zip".
