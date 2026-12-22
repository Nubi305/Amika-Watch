# Making her from drawings

Run this alone, on your own machine. Nothing here opens a network connection, and `sealed.py` has the system shut the network and proves it. Every download with its hash, and the whole run in order: `docs/research/MODEL_3D.md`, "The private run, step by step".

**1. Install once** (needs a network, no design yet): steps 1 and 2 of that page, with Python 3.13.

**2. Make a folder outside the repository** with `front.png`, `side.png` and `back.png`:
- one figure in each, on plain paper (or transparent), same scale in all three, feet at the bottom, at least 1500 pixels tall;
- front: arms straight and a little away from the body, both corners of one eye showing; side: face outline clear of hair from brow to chin;
- clean areas of colour with a dark outline work best. Soft painted shading reads less well.

**3. Copy `tools/her3d/standin_drawn/settings.json` into it and change the values.** Each mark is `[x, y]` in pixels from the picture's top left. To read one, open the drawing in any image editor and rest the pointer on the spot (on a Mac, Preview shows a size while you drag a selection from the top left corner). Within 2 pixels is close enough. Use the eye and brow that show best; either side works.

| In `front` | Where to point | Marks |
|---|---|---|
| `chin` | lowest point of the chin, on her middle line | 1 |
| `eye_inner`, `eye_outer` | the two corners of the eye's opening | 2 |
| `eye_upper`, `eye_lower` | 3 points along each lid's edge, **under** the lashes | 6 |
| `iris` | its middle, its right edge, its bottom edge | 3 |
| `brow` | inner end, highest point, outer end | 3 |
| `mouth_corner`, `mouth_middle` | on the mouth's line | 2 |
| `jaw` | 5 points along the face's edge, from beside the chin up to eye height | 5 |
| `parting` | where the fringe parts, near the top | 1 |
| `bangs` | the tip of each large lock of the fringe | about 7 |
| `side_locks` | for each lock before the ear: its two edges at eye height, then its tip. `[]` for none | 3 |
| `neck` | the neck's edge, halfway down | 1 |
| `shoulder` | the joint's middle, half an arm's thickness under the shoulder line | 1 |
| `wrist` | the middle of the wrist, where the hand starts | 1 |
| `waist` | the waist's edge, at the belt's middle | 1 |
| `hem` | the skirt's lowest point, on her middle line | 1 |

That is about **38 marks**. Then `height` in metres, `side.chin` and `side.facing`, a name, and **6 colours**: `skin`, `hair`, `iris` (top, bottom), `top`, `skirt`, `boot`. A colour is `"#rrggbb"` or a spot to sample, `["front", x, y]`. List every colour a garment has (its shade, its trim), the main one first. `line` and `belt` are optional. `parts` turns the belt, bow, clip and collar on or off. It took us no more than one sitting for the made-up sheet; how long it takes you is not measured.

**4. Build and look** (about 2.5 minutes each, on four cores):

    ~/her3d/bin/python tools/her3d/sealed.py make.py --design <folder> --out <folder>/her.vrm
    ~/her3d/bin/python tools/her3d/sealed.py preview.py <folder>/her.vrm --design <folder> --out <folder>/look

**5. Correct and run again.** `look/likeness.png` shows drawing, model and difference side by side (red: missing, blue: too much). `look/likeness.json` gives each view's overlap (0.93 or more is good), its colour distance (under 12 is good) and the three things most off, with the mark to check. Fix marks first. `look/walk.gif` and `look/turn.gif` show the hair and skirt moving; add `--clips <pose sheets>` (`docs/reports/pose-sheets/*.json` from the motion-clips work) to see her play one. To overrule any number, add it under `"set"`, in the shape of `standin/design.json`, for example `"set": {"body": {"hand": 0.78}, "mouth": {"curve": 0.2}}`.

**A hand on her chin.** Every model names the place: a node `contactChin` on the skin under the head bone, and its child `contactChinFinger`, half a finger out from it. A player of clips (the previews do it for the clip `think`) puts the middle of the index finger's middle bone (halfway from `IndexIntermediate` to `IndexDistal`) on `contactChinFinger`, turns the hand so that the little finger's knuckle to the index finger's points from `contactChinFinger` to `contactChin`, and lets the arm follow with two-bone IK. `contact.py` is that rule in 40 lines, with its fade.

**Her eyes at rest** are 90% as open as drawn, so that she doesn't stare. `"set": {"eye": {"open": 1.0}}` keeps them as drawn.

**What it can't read yet:** patterns and folds on the skirt, trousers or a short skirt, heels and laces, hats, glasses, braids and tied-up hair. The top is painted from the drawing, so whatever is drawn on it shows, but flat. What hair hides on the back is filled with the plain colour.

Keep the folder and everything made from it out of the repository and off any website.
