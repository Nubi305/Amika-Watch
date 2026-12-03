---
title: Lipsync
type: findings
---
# Lipsync

## F-lipsync-01 Lip-sync at 30 fps: closures, closing fade and the 15 ms closure lead
Measured in AmikaCore LipSyncMeasureTests (Kokoro af_heart recording with its phoneme durations, judged per ms as a 30 fps player draws). (1) Kokoro/misaki stress marks ˈ ˌ arrive as tokens with durations; mapped as consonants they drew an open "i" — merge them into the next phoneme. (2) A closing fade of 40 ms costs a whole frame per closure (m/b/p drawn closed 86% -> 49%): close at once, fade only opening and shape changes. (3) Closure lead trade-off (closed in a vowel / m/b/p closed): 0 ms 7.3/73.8, 15 ms 4.1/86.5 (chosen), 25 ms 0.5/56.2. (4) A faster release under the gate in the audio-only path trades silence-open 5.4->3.6% for vowel-closed 5.9->8.9%: rejected. Result: timings open in silence 16.5% -> 5.5%, m/b/p closed 44.8% -> 86.5%, closed in a vowel 0 -> 4.1%; flicker and pops 0.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->
