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
5. `sequences` (pose only, optional): ordered patches over the base at `fps`, e.g. a head sway. A runtime that
   doesn't play them loses nothing but that motion.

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
| `layers` | object | `eyes` and `mouth` required, `brows` and `blush` optional |
| `layers.<l>.default` | string or null | state shown when none is selected |
| `layers.<l>.states.<s>` | patch | `{file, x, y, width, height}`; `{file: null}` = the base shows it |
| `emotions` | object | avatar state -> `{layer: state}` |
| `sequences` | object, optional | name -> `{fps, loop, frames: [patch]}` |
| `bytes_total` | int | all files of the target together |
| `budget_bytes` | int or null | 204800 for Watch targets (spec 4.5: under 200 KB), null for the iPhone |
| `credits` | [string] | attributions to show (THA3's CC BY 4.0 for `pose`) |

States: eyes `open half closed happy_closed surprised look_up`; mouth `closed a i u e o smile frown`;
brows `raised sad`; blush `on`. A tool may leave out states it cannot make (the pose model makes no blush);
`emotions` then names only states that exist.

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
  "budget_bytes": 204800,
  "credits": []
}
```
