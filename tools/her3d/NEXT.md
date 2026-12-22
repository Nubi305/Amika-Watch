# Parked 2026-12-22: where this stands and the next three steps

Parked on the lead's word; start again only when the lead writes. Delete this file when the three steps are done.

**State.** `dc0068709` is the last commit whose her-3d tests ran and passed. Its full gate was stopped in the tools tests with
no failure seen until then, so it is NOT cleared. The commit that adds this file is work in progress on the lead's four points
(laugh, far eye, profile strand, shoes): looked at in untuned builds only. No test was run on it, and there are no new tests,
no tuned builds, no likeness numbers and no refreshed pictures. `docs/research/MODEL_3D.md`, `GUIDE.md` and the pictures still
describe `dc0068709`.

What changed:
- Laugh: `contact.cover` holds the hand before the mouth, fingers together, thumb along the hand, nose free, about 10 mm off
  the skin on both characters; the clip wears `happy` with raised cheeks (`preview.FACE`). New nodes `contactMouth` and
  `contactMouthFinger`.
- Far eye: its outer part lies on a flatter plane (`Head.eye_plate`, `Head.lift`), z only and left out of the shading; the
  lashes go straight on past the corner; white and lid wall come forward by the same share of their depth (`shallow`).
- Profile: side strands follow the side drawing (`hair.beside`); without one they stay behind the eye's corner.
- Shoes: `outfit.shoe`, a sole line, a heel and an arch.

Open:
- Front view with and without the eye change, 900 x 900, untuned: 144 pixels differ on the drawn character and 74 on the
  numbers one, so it is not pixel-identical yet. They are a 1 px line where the white meets the lid wall and, on the drawn
  character, the edge of a strand at the temple.
- Drawn character in profile: a thin line of bare skin between the fringe's last lock and the side lock. The last edit
  (a wider filler lock in `drawings.py`, `[1.08, 0.22, 0.085, ...]`) was built, but its picture was not looked at.

## Next three steps

1. **Finish the four points.** Look at that filler edit; close the two open points above. To compare the eye alone, build a copy
   with `eye_plate` returning zeros, the `Lash` branch in `head_parts.flat` off and `shallow` adding nothing. Add a test for
   each: the laughing hand clear of the skin and below the nose with its fingers together; the front view unchanged and the far
   eye whole at 45 and 60 degrees; the strand behind the eye in profile; sole and heel.
2. **Measure and show.** Tuned builds and previews of both characters. Bars, from `dc0068709`: front 0.953 / 7.8, side
   0.940 / 11.4, back 0.950 / 9.1, no worse in any; under 40,000 triangles (untuned now 37,038 and 39,194). One before and after
   sheet for the four, no more. Bring the pictures, `GUIDE.md` and `MODEL_3D.md` (numbers, size, SHA-256) up to date. Then the
   full gate on an idle machine, and push the cleared sha.
3. **Prove the sealed run, build nothing more.** With all downloads present, run `sealed.py make.py` and `sealed.py preview.py`
   under `strace -f` (installed in the cloud container): list every process started; show that a socket, a DNS lookup and a
   subprocess with network each fail inside; show that nothing is written outside the output folder (look at `__pycache__` and
   `/tmp`). The filter in `sealed.py` compares call numbers without checking the architecture, so 32-bit and x32 calls are not
   covered: check and close that first. Write the commands and results into `MODEL_3D.md` so the lead can repeat them. Tell
   the lead that `offline.py` allows `os.fork`, and that the macOS wall has not been run.
