---
title: Art
type: findings
---
# Art

## F-art-02 The art-proof Ollama tap needs a HEAD handler, because `ollama pull` starts with HEAD /
Tried: the tap (.github/scripts/ollama_tap.py, on port 11434) had no HEAD handler. In run 47029648006 (0f208ac) the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' failed with `Error: something went wrong` from `ollama pull gemma3:4b`. Worked: HEAD now passes through with no body (commit 982d006); test_head_passes_through_with_no_body in .github/scripts/test_ollama_tap.py fails without the fix and passes with it. A failed pull now prints the tap's and Ollama's logs.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code"]} -->

## F-art-03 Stage 2 on GitHub's macos-15 arm64 runner (7 GiB) runs her model on the CPU, no Metal
Run 47033987450 (982d006): the runner's GPU has no Metal. Its logs show "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver" and torch's "Skipping device Apple Paravirtual device that does not support Metal 2.0". Ollama ran gemma3:4b on the CPU: persona read 105.0 s for 1748 tokens (60.1 ms per token). After the iPhone simulator booted, Ollama stopped answering and her persona read took 370.9 s (212.2 ms per token). A Talk sent during warm-up was answered 'warming' in 0.1 s; she was ready after 122 s. Not measured with Metal; not the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2129 tool","e2f266b5:L2137 tool","e2f266b5:L2142 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent"]} -->

## F-art-02 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5; rest_error is measured against the base so made solid); recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py).
Why: The lead's run on the private pack: every patch was dropped and art/alive.py group still exited 0

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-art-03 Hair bands over bare skin: a fill under the bands shows a dark line; keep the picture under them
On real art (long hair over bare shoulders), 4 hair bands with a fill under them showed a jagged dark line along the shoulder at +-1.8 and +-3 degrees: the fill does not redraw the shoulder's outline. A head mask fading out over about 110 px above its cut, without bands, looked cleaner, and the lead uses that. Now the body keeps the picture under the bands (where solid), so a band moves over a copy of itself; on the stand-in the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5), phone 1024 px, and no outline shows. Bands are off by default (--hair-bands N is needed with --hair-mask) and the tool says to check them on the art.
Why: The lead's run on the real art with 49da45b

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-lipsync-01 Lip-sync at 30 fps: closures, closing fade and the 15 ms closure lead
Measured in AmikaCore LipSyncMeasureTests (Kokoro af_heart recording with its phoneme durations, judged per ms as a 30 fps player draws). (1) Kokoro/misaki stress marks ˈ ˌ arrive as tokens with durations; mapped as consonants they drew an open "i" — merge them into the next phoneme. (2) A closing fade of 40 ms costs a whole frame per closure (m/b/p drawn closed 86% -> 49%): close at once, fade only opening and shape changes. (3) Closure lead trade-off (closed in a vowel / m/b/p closed): 0 ms 7.3/73.8, 15 ms 4.1/86.5 (chosen), 25 ms 0.5/56.2. (4) A faster release under the gate in the audio-only path trades silence-open 5.4->3.6% for vowel-closed 5.9->8.9%: rejected. Result: timings open in silence 16.5% -> 5.5%, m/b/p closed 44.8% -> 86.5%, closed in a vowel 0 -> 4.1%; flicker and pops 0.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-art-04 --quantize-watch bands her cheeks; grouped Watch packs are over budget on stand-in art
Measured on synthetic stand-in art (smooth shading, not the real art). `--quantize-watch` takes grouped Watch packs to 29–40 KB, but a cheek gradient of 325 colours drops to 4 colours in steps of about 7 brightness levels, with visible blotches. libimagequant is not in this Pillow (features.check_feature False). Without it, grouped Watch packs are 208–337 KB against 83–138 KB flat, over the 200 KB budget in spec 4.5.

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L1074 tool","61181598:L1089 tool","61181598:L1096 tool"],"by":["claude-code"]} -->

## F-art-05 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5); rest_error is measured against the base so made solid; recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py). Grouped-picture tests compare against the solidified base (_solid(base)), since rim pixels at alpha 250 to 254 otherwise differ from the base by up to 5 levels.

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L919 agent","61181598:L930 agent","61181598:L1048 agent","61181598:L1049 tool"]} -->

## F-art-06 Hair bands over bare skin: a fill under the bands shows a dark line; keep the picture under them
On real art (long hair over bare shoulders), 4 hair bands with a fill under them showed a jagged dark line along the shoulder at +-1.8 and +-3 degrees: the fill does not redraw the shoulder's outline. A head mask fading out over about 110 px above its cut, without bands, looked cleaner, and the lead uses that. Now the body keeps the picture under the bands (where solid), so a band moves over a copy of itself; on the stand-in the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5), phone 1024 px, and no outline shows. Bands are off by default (--hair-bands N is needed with --hair-mask) and the tool says to check them on the art.
Why: The lead's run on the real art with 49da45b

<!-- librarian {"since":"2026-12-03","evidence":[]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code"]} -->
