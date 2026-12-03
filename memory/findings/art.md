---
title: Art
type: findings
---
# Art

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-art-02 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5; rest_error is measured against the base so made solid); recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py).
Why: The lead's run on the private pack: every patch was dropped and art/alive.py group still exited 0

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->
