---
title: Ipa size
type: findings
---
# Ipa size

## F-ipa-size-35000 ipa-room: .ipa is 124.9 MB once Kokoro downloads (IPA run 50669685619)
IPA run 50669685619 on claude/v15-ipa-room eb53f31 (unsigned archive, check_ipa.py --models) measured .ipa size 124.9 MB, limit 200.0 MB, down from 205.2 MB (TestFlight run 50655562666). Kokoro (94.8 MB) is now delivery: downloaded. The iPhone app without the Watch app is 101.5 MB compressed: crisis screen 70.9 MB, VAD and meaning factors 3.3 MB, llama.framework 4.2 MB, the rest 23.1 MB. The Watch app is 23.3 MB. The largest remaining file is the crisis screen .bin (77.3 MB installed), which must stay bundled (R-022). Not measured: the signed TestFlight .ipa.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
