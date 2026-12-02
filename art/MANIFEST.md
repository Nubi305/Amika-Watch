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
| `layers` | object | `eyes` and `mouth` required, with at least the states `eyes.closed` and `mouth.a` (the runtime blinks and lip-syncs with them, and shows the drawn placeholder for a set without either); `brows` and `blush` optional |
| `layers.<l>.default` | string or null | state shown when none is selected |
| `layers.<l>.states.<s>` | patch | `{file, x, y, width, height}`; `{file: null}` = the base shows it |
| `emotions` | object | avatar state -> `{layer: state}` |
| `sequences` | object, optional | name -> `{fps, loop, frames: [patch + optional head]}` |
| `sequences.<n>.frames[i].head` | `{yaw, pitch, roll}`, optional | numbers in [-1, 1] |
| `bytes_total` | int | all files of the target together |
| `budget_bytes` | int or null | 200000 for Watch targets (spec 4.5: under 200 KB), null for the iPhone |
| `credits` | [string] | attributions to show (THA3's CC BY 4.0 for `pose`) |

States: eyes `open half closed happy_closed surprised look_up`; mouth `closed a i u e o smile frown`;
brows `raised sad`; blush `on`. A tool may leave out states it cannot make (the pose model makes no blush),
except `eyes.closed` and `mouth.a`; `emotions` then names only states that exist.

A patch is drawn once over the base with the "over" operator. The tools make each target's patches so that this
gives the full-size composite brought to the target's size, within 1/255 per channel where base and frame are
opaque (`alive.EXPORT_MAX_ERROR`, tested on synthetic art). To get there a patch's alpha is the resized mask or,
at a few pixels, a little more (up to three px around it), with the colour solved to match; so a patch's colours
are meant for drawing over its own base, not for use on their own. `--quantize-watch` palettes colour and alpha
together and gives up that bound (alpha 0 stays 0).

A sequence frame's patch covers the whole box its render changed (corners included, with a 4 px soft edge
outside it). Drawn over the base it can add pixels but not erase them: where a swayed head leaves a transparent
gap, the base's outline still shows. The runtime draws sway and breathing as transforms and plays no sequences.

Keep-out circles (`keep_out` in a tool's `regions.json`, image px: `[{cx, cy, r}]`) never reach the manifest:
the tools cut them out of every mask, hard-edged and after feathering, so a facial mark such as a mole always
shows the base.

The runtime (branch `claude/v15-alive`, `AmikaCore/Sources/AmikaCore/AliveManifest.swift`) bundles each target
as `amika_alive_<target>_<file stem>` images plus a data asset `amika_alive_<target>_manifest`, and maps its
brow names `worried` -> `sad`, `focused` -> `raised`.

Keys are snake_case. Unknown keys are ignored by readers, so fields can be added without a new schema.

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
