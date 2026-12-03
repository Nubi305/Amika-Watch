---
title: Art
type: findings
---
# Art

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-art-proof-01 Art-pack proof on simulators: what run 46999081091 showed, and two test traps
art-proof.yml (workflow_dispatch only; branch claude/v15-art-proof) runs the real Bridge (mock brain, made-up key) with a made-up pack from art/proofpack.py. Run 46999081091 (4f6db07): on the iPhone simulator Home showed the pack's art from the Bridge, Settings said From your Mac, she blinked on it, her mouth flapped while talking (14 open / 10 closed of 24 looks); with no pack the same check failed with Home does not show the pack's art (the check can fail). On the Watch simulator the files the Bridge served, handed over by -AmikaUITestArtPack (no WatchConnectivity), were drawn, survived a relaunch, blinked, and a delete brought the drawn face back. Traps: (1) a workflow_dispatch-only workflow not on the default branch is 404 to dispatch until it has run once: register it with one push-triggered run, then remove the trigger; (2) the Watch Home shows the time first, so on the small Watch the lower part of her face (the mouth) is below the screen: scroll with short drags before judging the mouth (a full swipe at Home's end opens Settings). The iPhone-to-Watch transfer itself is not measured.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L640 agent","e2f266b5:L641 tool","e2f266b5:L649 tool","e2f266b5:L657 tool","e2f266b5:L664 agent","e2f266b5:L749 agent","e2f266b5:L750 tool","e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent"],"by":["agent"]} -->
