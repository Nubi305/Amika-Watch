# Alive manifest (`amika-alive/1`)

The contract between the art tools (`art/layers.py`, `art/pose.py`, branch `claude/v15-alive-art`) and the
runtime that draws Amika on the Watch and iPhone (branch `claude/v15-alive`). Proposed by the art-tooling session
on 2026-12-02 and sent to the runtime session; `art/alive.py validate` checks a manifest against it and
`art/test_alive.py` validates the example below. Change it only additively; a breaking change bumps the schema.

## Files

One folder per target, written by both tools in the same format:

```
art/out/alive/<method>/<target>/manifest.json
art/out/alive/<method>/<target>/base.png          # RGBA, the whole canvas
art/out/alive/<method>/<target>/<layer>_<state>.png
art/out/alive/<method>/<target>/seq_<name>_<nn>.png   # pose only
```

`<method>` is `layers` or `pose`; `<target>` is one of the sizes below. Everything under `art/out/` is
git-ignored (D-009): the lead copies the chosen set into the git-ignored private asset folder the apps load.

| Target | Canvas (px, square) | Why |
|---|---|---|
| `watch-40` | 240 | 0.74 x screen width (324 px) = spec 4.5's 240 |
| `watch-41` | 260 | 352 px screen |
| `watch-42` | 276 | 374 px (Series 10/11 42 mm) |
| `watch-44` | 272 | 368 px |
| `watch-45` | 294 | 396 px |
| `watch-46` | 308 | 416 px |
| `watch-49` | 304 | 410 px (Ultra) |
| `phone` | 1024 | the iPhone Home |

## A pack zip (Import Her Art on the iPhone)

The iPhone can import a pack without a Mac (docs/ALIVE.md "Art from a file"). Zip a `layers` folder holding one
folder per target, each with its `manifest.json` and every PNG it names:

```
layers/phone/manifest.json
layers/phone/base.png
layers/phone-full/manifest.json
layers/phone-full/clip_wave_000.png
layers/watch-45/manifest.json
```

`cd <pack> && zip -r pack.zip layers` makes one; so does Finder's Compress on the `layers` folder or on the pack's
folder around it: the import skips Finder's `__MACOSX/` and `.DS_Store` entries and takes off one top-level folder
around `layers/`. Nothing else may be in the zip; at most 2,000 files and 150 MB unzipped; names are lower case PNGs,
`.mov` clip videos or `manifest.json`. A PNG may be at most 4096 pixels on a side (a layer may overhang its canvas a
little); a Watch target's PNGs at most 1024 on a side and the whole target at most 24 MB. The import replaces the kept pack with exactly the zip's targets.

## How the runtime draws a frame

1. Draw `base` at canvas size. Alone it is a valid still (complications, widgets, Reduce Motion).
2. Breathing and sway are transforms of the whole drawing (scale and rotate around `pivot`, unit coordinates).
3. For each layer in the order **eyes, brows, mouth, blush**, take the selected state; if that state is missing,
   take the layer's `default`; if that is `null` or its `file` is `null`, draw nothing for the layer (the base
   already shows it). Draw the state's PNG at (`x`, `y`) (top-left, canvas px) with normal alpha blending.
   Patches are feathered: their alpha falls to 0 at the edge, and every pixel outside a patch's mask is the base.
4. `emotions` maps spec 4.5's avatar states to a state per layer; the runtime may override it.
5. `sequences` (pose only, optional): ordered patches over the base at `fps`, e.g. a head sway. Frame
   `floor(t * fps) mod count`; a frame with `file: null` is the base itself (it keeps its time slot). A frame
   may carry `head: {yaw, pitch, roll}`, each in [-1, 1] of the method's own range (for `pose`: THA3's
   `head_y`, `head_x`, `neck_z`; their angle in degrees is not measured), for a runtime or a later method
   (a depth-based head turner) that moves the head itself. A runtime that doesn't play sequences loses nothing
   but that motion. The layer patches are cut against the neutral head: drawn over a sway frame they can sit
   off the moved eyes and mouth (how far is not measured), so the runtime should not combine them.

Lip-sync uses mouth states `a i u e o` and `closed`; a blink is `open -> half -> closed -> half -> open`.

## Fields

| Field | Type | Meaning |
|---|---|---|
| `schema` | string | `"amika-alive/1"` |
| `target` | string | a target above |
| `method` | string | `"layers"` or `"pose"` |
| `canvas` | `{width, height}` | px; equals the base image size |
| `base` | string | file name of the base image |
| `pivot` | `{x, y}` | unit coordinates in [0, 1] for breathing and sway |
| `regions.face` | `{x, y, width, height}`, optional | the face box (hairline to chin) in canvas px, for readers that need the face (e.g. a face-similarity score) |
| `layers` | object | `eyes` and `mouth` required, with at least the states `eyes.closed` and `mouth.a` (the runtime blinks and lip-syncs with them and rejects the set without them); `brows` and `blush` optional |
| `layers.<l>.default` | string or null | state shown when none is selected |
| `layers.<l>.states.<s>` | patch | `{file, x, y, width, height}`; `{file: null}` = the base shows it |
| `emotions` | object | avatar state -> `{layer: state}` |
| `sequences` | object, optional | name -> `{fps, loop, frames: [patch + optional head]}` |
| `sequences.<n>.frames[i].head` | `{yaw, pitch, roll}`, optional | numbers in [-1, 1] |
| `groups`, `head` | optional | the picture in pieces, so her head moves on her shoulders: see "Groups" below |
| `bytes_total` | int | all files of the target together |
| `budget_bytes` | int or null | 200000 for Watch targets (spec 4.5: under 200 KB, read as decimal), null for the iPhone |
| `credits` | [string] | attributions to show (THA3's CC BY 4.0 for `pose`) |

States: eyes `open half closed happy_closed surprised look_up`; mouth `closed a i u e o smile frown`;
brows `raised sad`; blush `on`. A tool may leave out states it cannot make (the pose model makes no blush);
`emotions` then names only states that exist.

A layer may also have a state drawn for one feeling and named after it (`mouth.laugh`, `eyes.shy`): see "Feelings".

Keep-out circles (`keep_out` in a tool's `regions.json`, image px: `[{cx, cy, r}]`) never reach the manifest:
the tools cut them out of every mask, hard-edged and after feathering, so a facial mark such as a mole always
shows the base.

The runtime (branch `claude/v15-alive`, `AmikaCore/Sources/AmikaCore/AliveManifest.swift`) bundles each target
as `amika_alive_<target>_<file stem>` images plus a data asset `amika_alive_<target>_manifest`, and maps its
brow names `worried` -> `sad`, `focused` -> `raised`.

Keys are snake_case. Unknown keys are ignored by readers, so fields can be added without a new schema.

## Feelings (optional): how this pack draws what she feels

Added 2026-12-23, additive: older packs are drawn as before and older apps ignore the field. `feelings` maps a feeling
to one state per layer, so a new drawing of a feeling needs a new pack and no new app:

```text
"feelings": {
  "sad":       {"eyes": "sad", "brows": "sad", "mouth": "frown"},
  "laugh":     {"eyes": "happy_closed", "brows": "raised", "mouth": "laugh", "blush": "on"},
  "tender":    {"eyes": "tender", "brows": "tender", "mouth": "tender", "blush": "on"},
  "surprised": {"eyes": "surprised", "brows": "raised", "mouth": "surprised"},
  "shy":       {"eyes": "shy", "brows": "shy", "mouth": "shy", "blush": "on"},
  "thinking":  {"eyes": "look_up", "brows": "thinking", "mouth": "thinking"},
  "cross":     {"eyes": "cross", "brows": "cross", "mouth": "cross"}
}
```

- The feelings' names are fixed: these seven (and `smile`, `happy`). The states' names are the pack's own, as long as
  `layers.<layer>.states` has them; the ones above are what `art/alive.py` (`FEELINGS`) writes by itself.
- The layers are `eyes`, `brows`, `mouth` and `blush`, no others: draw cheeks into `blush`, a tear into `eyes`.
- Leave out a layer the feeling does not change. A set is the whole feeling: nothing is added to it.
- Eyes drawn shut need a state name that ends in `closed` (`happy_closed`, `laugh_closed`): she does not blink over
  them, and they close and open through `half`. Any other eyes are taken as open, and she blinks over them.
- A mouth drawn open (`laugh`, `surprised`) shows before and after her words. While she speaks her mouth is her
  voice's, and between two sounds it rests in `smile` (laugh), closed (surprised) or the feeling's own mouth (the rest).
- A feeling the pack leaves out, or a state it names and does not have, is shown with the nearest it has: laugh with
  `happy_closed`, `raised`, `smile` and `on`; sad with `brows.sad` and `frown`; surprised with `mouth.o`; tender and shy
  with `smile` and `on`; cross with `raised`; thinking with nothing of its own. A layer with none of them stays neutral.

## Groups (optional): her head moves on her shoulders

Added 2026-12-02 (branch `claude/v15-motion`), additive: a manifest without `groups` is drawn as above, and a
grouped folder still holds `base` and patches an older runtime draws as before (flat, turning the whole picture).

| Field | Type | Meaning |
|---|---|---|
| `groups` | list, bottom to top | the picture in pieces: `body`, then optional long-hair bands `hair_band_6` ... `hair_band_1`, optional `back_hair`, `head`, optional `front_hair` (this order, each at most once; `body` and `head` required) |
| `groups[i]` | `{name, file, x, y, width, height, follow}` | an RGBA image drawn with its top-left at (`x`, `y`), canvas px. `body` is the whole canvas: the head cut out and what was behind it filled in. The others may reach up to 10 % of the canvas side beyond it (negative `x`/`y`): what the canvas cropped, such as the top of her hair, comes into view when her head moves. |
| `groups[i].follow` | number in [0, 2] | the share of the head's movement this group takes: `body` 0, `back_hair` 0.7, `head` 1, `front_hair` 1.15; hair bands less the further down they hang (four bands: `hair_band_1` 0.8, then 0.6, 0.4, 0.2) |
| `head.pivot` | `{x, y}`, canvas px | the neck: the head turns about it (required with `groups`) |
| `head.max_turn_deg` | number in (0, 8], optional | the most her head turns, degrees, everything together (listening tilt, sway, speech, a nod); absent: 1.8. The runtime scales the whole turn to fit under it. Over 1.8 only with hair bands and `head.seam_turn_deg` at least as large; otherwise the pack is drawn flat. Added 2026-12-03. |
| `head.seam_turn_deg` | number in (0, 8], optional | written by the tool for a pack with hair bands: the most its seam check allows (below). Added 2026-12-03. |
| `head.jaw` | `{cx, cy, rx, ry, drop}`, canvas px, optional | the chin: an ellipse centred on it whose top is just under the mouth; at a wide-open mouth the head's pixels inside it are drawn `drop` px lower (full at the centre, fading to nothing at the ellipse's edge) |

How the runtime draws a grouped frame:

1. Each group in order, in place. The head's movement is a turn of `roll` degrees (clockwise) about `head.pivot`
   and then a shift of (`x`, `y`); a group with `follow` f turns by f x roll and shifts by f x (x, y). The body
   does not take the head's movement; it breathes (a scale about `pivot`), and the neck's rise is added to every
   other group's shift.
2. Right after `head`: the selected state of each layer (eyes, brows, mouth, blush), with the head's own
   movement, so a patch stays on the head at every pose. Patches of a grouped folder are cut against the head
   layer: they lie wholly on its opaque part, and where front hair covers them they are transparent.
3. The result is clipped to the canvas.

Drawn in place with no movement, the groups give `base` back to within 2 levels of 255 (the tool measures it:
`rest_error`). `base` plus patches stays a valid still. Alpha at or above 250 inside the picture counts as solid
(a real soft matte tops out at 254, never 255): the tool makes it 255 before cutting, says by how much
(`solidified_levels`, at most 5), and measures `rest_error` against the base so made solid.

Long hair that hangs across the head cut (over the shoulders) would show a step there when her head moves. With
a hair mask and `--hair-bands N` the tool cuts what of it hangs below the cut into bands, each 0.12 face heights
tall and feathered into the next over half of that, that follow the head less the further down they hang; hair
further down stays with the body. Under the bands the body keeps the picture itself (where it is solid), not a
fill: a band moves over a copy of itself. On the synthetic long-hair test (phone, 1024 px, `art/test_groups.py`,
measured on rendered frames) the largest jump in the hair's movement over 8 rows at 5 degrees was 39 px at the cut
without bands and 6.4 px with four; the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5),
and no outline from under the hair shows. Bands are off by default: on real art (the lead, 2026-12-03, an earlier
version that filled under the bands) hair over bare skin showed a dark line along the shoulder, and a head mask
that fades out over a long distance above its cut looked cleaner. Check bands turned on the art before keeping
them.

Making them (CPU only, numpy and Pillow): `art/alive.py export(..., groups=GroupMasks(...))`, or on a set that is
already exported:

```
python art/alive.py group <set folder>... --face x,y,w,h --portrait <portrait RGBA>
       [--head-mask <image>] [--front-hair-mask <image>] [--back-hair-mask <image>]
       [--hair-mask <image>] [--hair-bands N] [--max-turn-deg D] [--pivot x,y] [--quantize-watch]
```

`<set folder>` holds `<target>/manifest.json` (what `layers.py` or `pose.py` wrote); it is changed in place.
`--face`, `--pivot` and every mask are in the px of the portrait the set was made from, and each mask is an image
of the portrait's size: white (or, if it has transparency, opaque) is the layer. With no `--head-mask` the head is
everything drawn above the neck line under the face box; hair hanging below that line then stays with the
shoulders. With no `--portrait` the head layers end at the canvas, and a head whose hair touches the canvas edge
shows that edge as a straight cut when it moves (the command says so). `--hair-mask` is the long hair (bands:
`--hair-bands`, 1 to 6, needed with it; 4 is a start); `--max-turn-deg` is written as `head.max_turn_deg` (default 1.8,
the turn the lead found clean on her real art with a feathered head mask). More than 1.8 needs `--hair-bands`, and
the tool's seam check: a band with `follow` f slides r × f × the turn over the hair left under it (r its distance
from the pivot; the turn is a rigid rotation, as the players draw it), and the check allows the turn at which no
band slides further than the head's cut slides over the hair at 1.8. It writes that as `head.seam_turn_deg`; asked
for more, it writes 1.8 and fails. On the synthetic long-hair test with four bands it allows 2.2 (phone and Watch);
there the bands, measured on the rendered strand, slide 14.6 px at 2.2 and the head at its cut 13.3 px at 1.8.
The head's own cut slides further at a larger turn too, over the neck where no band covers it: the check does not
judge that, so look at it turned on the art. It prints,
per target, `rest_error`, `solidified_levels`, `dropped_patch_pixels` and `dropped_share` (patch pixels that lay
off the solid head and were dropped; none is the aim), `lost_states` (patches dropped whole), the margin and the
bytes before and after. It exits 1 if a target is more than 2 levels off its base, if `eyes.closed` or `mouth.a`
was dropped whole, if any patch lost more than 2 % of its pixels, or if `--max-turn-deg` is more than the seam check allows; 2 if it cannot run (bad arguments).

What it costs: a grouped folder holds `base` and also `body`, `head` and any hair pieces, about two and a half
times the bytes of the flat folder. On a smooth-shaded synthetic stand-in with front and back hair (measured
2026-12-03): 208 KB (`watch-40`) to 337 KB (`watch-46`) against 83 to 138 KB flat, so every Watch target is over
its 200 KB budget; `base` is 75 to 126 KB of that. `bytes_total` counts them all and `validate` still checks it
against `budget_bytes`. `--quantize-watch` brings the same targets to 29 to 40 KB, but it bands: on a cheek
gradient it leaves 4 colours where there were 325, in steps of about 7 luma levels (of 255) with flat runs up to
the cheek's width, and is up to 10 levels off (29 anywhere on the face). Not measured on real art.

`base` stays: an app from before groups requires it (`AliveManifest.validate`: "missing base"), so a pack
without it fails to decode there and she falls back to the bundled art or the placeholder.

```json
{
  "schema": "amika-alive/1",
  "target": "watch-41",
  "method": "layers",
  "canvas": {"width": 260, "height": 260},
  "base": "base.png",
  "pivot": {"x": 0.5, "y": 0.92},
  "regions": {"face": {"x": 69, "y": 37, "width": 122, "height": 122}},
  "groups": [
    {"name": "body", "file": "body.png", "x": 0, "y": 0, "width": 260, "height": 260, "follow": 0.0},
    {"name": "back_hair", "file": "back_hair.png", "x": 30, "y": 60, "width": 200, "height": 150, "follow": 0.7},
    {"name": "head", "file": "head.png", "x": 22, "y": -26, "width": 216, "height": 196, "follow": 1.0},
    {"name": "front_hair", "file": "front_hair.png", "x": 60, "y": 20, "width": 140, "height": 60, "follow": 1.15}
  ],
  "head": {
    "pivot": {"x": 130.0, "y": 162.7},
    "jaw": {"cx": 130.0, "cy": 154.1, "rx": 36.6, "ry": 31.9, "drop": 2.7},
    "max_turn_deg": 1.8
  },
  "layers": {
    "eyes": {"default": "open", "states": {
      "open": {"file": null},
      "closed": {"file": "eyes_closed.png", "x": 86, "y": 96, "width": 88, "height": 30}}},
    "mouth": {"default": "closed", "states": {
      "closed": {"file": null},
      "a": {"file": "mouth_a.png", "x": 116, "y": 108, "width": 28, "height": 18}}}
  },
  "emotions": {"idle": {"eyes": "open", "mouth": "closed"}, "talking": {"eyes": "open", "mouth": "a"}},
  "bytes_total": 121000,
  "budget_bytes": 200000,
  "credits": []
}
```

## Full body (optional): her whole body, head to toe

Alive-body step 2 (`docs/briefs/alive-body.md`): her painted full body, made privately (D-009), on the iPhone and the
Mac. The Watch keeps its head-and-shoulders targets.

- Target `phone-full`: the canvas is 1080 px wide and as tall as her figure's proportions make it (art/alive.py
  `full_body_box`: her opaque box with 6 % of her height above her hair, 2.5 % below her feet, room at the sides).
  Not square; `source_box` records where it lies in the source picture (`alive.py group` reads it).
- `full_body` (required for `phone-full`, canvas px): `head_top_y` (the top of her hair, above 0, so her head is
  never cut off), `waist_y` (breathing stretches her above it, by a quarter of the bust's breath) and `feet_y`.
- Layers (eyes, mouth, brows, blush) and groups as for a bust (head, hair_band_1..6, back and front hair, body).
- Group `skirt` (optional, right after `body`; cut with `alive.py group --skirt-mask`): `follow` 0, `sway_deg` (0 to 6,
  default 3: its turn at the body's full skirt swing) and `sway_pivot` (canvas px, its waistband; default the top
  centre of its picture). The runtime turns it with BodyLife's skirt spring, which her weight shifts swing.

```text
"canvas": {"width": 1080, "height": 2600}, "target": "phone-full",
"full_body": {"head_top_y": 150, "waist_y": 1100, "feet_y": 2530},
"source_box": {"x": 40, "y": 10, "width": 760, "height": 1830},
"groups": [{"name": "body", ...}, {"name": "skirt", "file": "skirt.png", "x": 300, "y": 1100, "width": 480,
            "height": 500, "follow": 0, "sway_deg": 3, "sway_pivot": {"x": 540, "y": 1100}}, ...]
```

Make one: the full-body stand-in `python art/standin.py --full-body` (or her private picture), then
`python art/layers.py --image ... --targets phone-full`, then `python art/alive.py group <set> --face ... --portrait ...
[--skirt-mask ...] [--hair-mask ... --hair-bands 4]`.

## Body (optional): her whole body, moved on joints

Decision D-2701 (`docs/briefs/alive-body.md`): her real likeness comes from this pack, made privately from the
reference (D-009, never in git), and the body rig moves it. `body` is additive: a pack without it plays as before, and
an app with the "Show her full body" switch on shows her bust or the placeholder instead.

```text
"body": {
  "joints": {"neck": {"x": 250, "y": 272}, "waist": {"x": 250, "y": 448}, "shoulder_left": {"x": 178, "y": 302},
             "elbow_left": {"x": 160, "y": 405}, "wrist_left": {"x": 158, "y": 510}, "...": {},
             "tie_left": {"x": 166, "y": 186}},
  "parts": [
    {"name": "tail_left", "file": "body_tail_left.png", "x": 90, "y": 150, "width": 120, "height": 380, "bone": "tail_left"},
    {"name": "torso", "file": "body_torso.png", "x": 150, "y": 260, "width": 200, "height": 300, "bone": "torso"},
    {"name": "head", "file": "body_head.png", "x": 140, "y": 60, "width": 220, "height": 240, "bone": "head"}
  ]
}
```

- `joints`: canvas pixels, where each joint is in the picture as drawn (standing, arms down). Required: `neck`,
  `waist`, and for each side (`_left` is screen left) `shoulder`, `elbow`, `wrist`, `hip`, `knee`, `ankle`. Optional:
  `tie_left`, `tie_right`, where her twin tails hang from.
- `parts`: drawn in this order, bottom first; each inside the canvas. `bone` is one of `fixed`, `torso`, `head`,
  `tail_left`, `tail_right`, `skirt`, `upper_arm_*`, `forearm_*`, `hand_*`, `thigh_*`, `shin_*` (`*` is `left` or
  `right`), or `arm_left` / `arm_right`: a skinned arm, one image from the shoulder to the fingertips, in place of
  that side's `upper_arm`, `forearm` and `hand` (a side has one kind or the other). At least one part follows
  `head`; the face patches (`layers`, `groups`) are drawn on the head.
- How it moves: the scale is her neck-to-ankles height on the canvas over the skeleton's. Each frame, `BodyJoints`
  gives each bone's turn and shift from rest; the part turns about
  its root joint and moves with it. The head moves exactly as the drawn head does; the tails swing about their ties
  and follow the head; the skirt swings about the waist. Feet are `fixed` or follow `shin_*`.
- Skinned arms: every pixel moves by a blend of the torso, the upper arm (turned about the shoulder) and the forearm
  (turned about the elbow), by where it sits along shoulder → elbow → wrist: the torso's share fades out over the
  first 16 px below the shoulder, the forearm's ramps in over ±34 px across the elbow. Joint angles stay within
  shoulder −45…+20° (negative lifts the arm away from her body) and elbow 0…+100°; zero is the painting as is. The
  iPhone and the Mac bend it with a shader; the Watch draws it unbent with her torso.
- Cutting: cut each part with a little overlap at its joints (a round end), so no gap opens as it turns.
  `art/bodyrig.py --skinned-arms` cuts each arm whole instead.

## Clips (optional): her gestures as whole-figure frames

```
"clips": [
  {"name": "wave", "canvas": {"width": 1200, "height": 2000}, "fade_in": 4, "fade_out": 4, "feather": 12,
   "frames": [{"file": "clip_wave_000.png", "hold": 2}, {"file": "clip_wave_001.png", "hold": 1}],
   "neck_track": [{"x": 600, "y": 470, "angle": 0}, {"x": 604, "y": 471, "angle": 2}]}
]
```

- A clip is her whole figure redrawn per pose: a key pose, a few in-betweens and the frames between them, played at
  24 fps, each frame held `hold` frames (1–6), at most 240 frames. Each frame is a PNG of `canvas` size, drawn over
  the pack's whole canvas (scaled if the sizes differ). Needs `body`.
- `neck_track`, one per frame, in the clip's pixels: where her neck is and how far her head turns there (degrees,
  clockwise on screen, at most ±45). Her live head (the `body` head parts, with blinks, lip sync, expressions and
  head turn) is drawn on top with its neck there, so her face stays the pack's face and keeps talking. Its bottom
  `feather` pixels (0–64, default 12) fade into the clip's hair and neck.
- `own_head` (optional, default false): the frames carry her whole figure, head and face included (her `walk` in
  pack v9: a three-quarter view facing right, her head in profile). No live head, face or mouth is drawn over the
  clip; her idle head and face fade out with the idle body as the clip fades in. `neck_track` is still one point per
  frame. Home on the iPhone mirrors the walk for a walk to the left, and she stops walking before she speaks: nothing moves a
  mouth on a clip with its own head.
- `fade_in` / `fade_out` (0–24 frames; more than 2 plays as 2): the clip fades in over the idle body at its start (the
  idle body stays whole underneath) and out at its end. The frames play once.
- The first and last frames show her rest pose: upright, both feet under her, arms hanging, as `joints` has her. She
  eases to it over the 0.25 s before a clip and back over the 0.25 s after it, so the two bodies meet there.
- `stroke_frame` (optional): the index in `frames` (for a video, its frame) where the move reaches its far point. As she
  talks, the clip starts early enough that this frame falls on a stressed word. Absent: the middle frame. An index
  outside the clip is refused.
- `name`, and when the director plays it: `wave` (a greeting), `chest` (touched, thanked), `hair` (a hair tuck: shy,
  teased), `chin` (thinking, asking back), `shrug` ("I don't know"), `hips` (hands on hips: playful, teasing),
  `clasped` (hands clasped: shy). As she talks: `talk_both_hands`, `talk_left_lifts`, `talk_right_presses` (any
  sentence), and `laugh` (a joke). By herself, when nothing happens: `hair`,
  `clasped`, `hips`, `chin` and `stand_shift` (her weight to the other foot), one every 12–30 s. As she listens: `listen_nod`,
  after one of their pauses. A clip with any other name is left out, with a line in the log, and the rest of the pack is used. A pack without the three
  `talk_*` clips talks with `chest`, `chin`, `hips` and `clasped`. At most one clip every 8–16 s for what happens, and as she talks one every few
  seconds, never the same twice running, none in a short, sad or soft reply; none in a care turn; none with Reduce Motion, Always
  On or Low Power. A pack without a clip for the moment plays nothing.
- `front` (optional, per frame): a plain PNG name, the clip's canvas size, mostly transparent, holding only what
  lies over her head in that frame (a hand at her hair, a hand at her chin). It is drawn after her live head and its
  face, at the frame's place, scale and opacity, so the hand stays in front of her face:

  ```
  {"file": "clip_hair_05.png", "hold": 6, "front": "clip_hair_05_front.png"}
  ```
- Every frame file must be in the pack, fronts included: a clip with a missing frame or front is dropped whole when
  the pack loads.
- `video` (iPhone and Mac only, in place of `frames`): the clip as one HEVC-with-alpha `.mov` (a plain lower-case
  name), for real motion made by a video model from her drawings. It plays one video frame per 24 fps frame with
  one `neck_track` point per video frame, so the track's length is the frame count. It must start and end on her
  rest pose: it crossfades with the idle body over `fade_in` / `fade_out` frames, 2–4 (default 3; played as 2). At most 6 s and
  8 MB. Her live head is drawn on top at each frame's neck point, as with PNG frames. No `front` (draw a hand over
  her head in a PNG clip). Its size in pixels is its clip's `canvas`, at most 4096 on a side. Import Her Art checks
  the file's boxes (HEVC, frame count, length, size) and refuses the
  zip if one fails or a `.mov` belongs to no clip. The Watch keeps PNG clips and skips video clips; the Bridge's art
  sync carries PNGs only, so a video clip comes in by Import Her Art.

  ```
  {"name": "wave", "canvas": {"width": 1200, "height": 2000}, "video": "clip_wave.mov", "fade_in": 3,
   "neck_track": [{"x": 600, "y": 470, "angle": 0}, {"x": 601, "y": 470, "angle": 1}]}
  ```

## Example

```json
{
  "schema": "amika-alive/1",
  "target": "watch-41",
  "method": "layers",
  "canvas": {"width": 260, "height": 260},
  "base": "base.png",
  "pivot": {"x": 0.5, "y": 0.92},
  "regions": {"face": {"x": 69, "y": 37, "width": 122, "height": 122}},
  "layers": {
    "eyes": {"default": "open", "states": {
      "open": {"file": null},
      "half": {"file": "eyes_half.png", "x": 86, "y": 96, "width": 88, "height": 30},
      "closed": {"file": "eyes_closed.png", "x": 86, "y": 96, "width": 88, "height": 30},
      "happy_closed": {"file": "eyes_happy_closed.png", "x": 86, "y": 96, "width": 88, "height": 30}}},
    "mouth": {"default": "closed", "states": {
      "closed": {"file": null},
      "a": {"file": "mouth_a.png", "x": 116, "y": 140, "width": 28, "height": 18},
      "o": {"file": "mouth_o.png", "x": 116, "y": 140, "width": 28, "height": 18},
      "smile": {"file": "mouth_smile.png", "x": 114, "y": 140, "width": 32, "height": 16}}},
    "blush": {"default": null, "states": {
      "on": {"file": "blush_on.png", "x": 84, "y": 122, "width": 92, "height": 14}}}
  },
  "emotions": {
    "idle": {"eyes": "open", "mouth": "closed"},
    "talking": {"eyes": "open", "mouth": "a"},
    "happy": {"eyes": "happy_closed", "mouth": "smile", "blush": "on"}
  },
  "bytes_total": 61234,
  "budget_bytes": 200000,
  "credits": []
}
```
