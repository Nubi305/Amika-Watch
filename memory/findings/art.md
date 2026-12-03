---
title: Art
type: findings
---
# Art

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-art-proof-01 Art-pack proof on simulators: what run 46999081091 showed, and two test traps
art-proof.yml (workflow_dispatch only; branch claude/v15-art-proof) runs the real Bridge (mock brain, made-up key) with a made-up pack from art/proofpack.py. Run 46999081091 (4f6db07): on the iPhone simulator Home showed the pack's art from the Bridge, Settings said From your Mac, she blinked on it, her mouth flapped while talking (14 open / 10 closed of 24 looks); with no pack the same check failed with Home does not show the pack's art (the check can fail). On the Watch simulator the files the Bridge served, handed over by -AmikaUITestArtPack (no WatchConnectivity), were drawn, survived a relaunch, blinked, and a delete brought the drawn face back. Run 47004745570 (13a7205): 9 passed; the Watch mouth test and the iPhone Delete All test failed for test reasons, fixed in 549b3ee. Traps: (1) a workflow_dispatch-only workflow not on the default branch is 404 to dispatch until it has run once: register it with one push-triggered run, then remove the trigger. (2) On the 41 mm Watch the Home shows the time first and her mouth is below the first screen: scroll by dragging from the time text above her, not from her face, because the hold-to-talk area takes a drag that starts on her as a hold (run 47004745570 saw 0 of 24 looks with the mouth open). A full swipe at Home's end opens Settings. (3) After a scroll down in Settings the iOS 26 tab bar minimizes (AmikaPhone/Views/PhoneViews.swift:26 tabBarMinimizeBehavior(.onScrollDown)), so app.tabBars.buttons["Amika"] is not found; Tabs.o…

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code"]} -->

## F-art-02 The art-proof Ollama tap needs a HEAD handler, because `ollama pull` starts with HEAD /
Tried: the tap (.github/scripts/ollama_tap.py, on port 11434) had no HEAD handler. In run 47029648006 (0f208ac) the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' failed with `Error: something went wrong` from `ollama pull gemma3:4b`. Worked: HEAD now passes through with no body (commit 982d006); test_head_passes_through_with_no_body in .github/scripts/test_ollama_tap.py fails without the fix and passes with it. A failed pull now prints the tap's and Ollama's logs.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code"]} -->

## F-art-03 Stage 2 on GitHub's macos-15 arm64 runner (7 GiB) runs her model on the CPU, no Metal
Run 47033987450 (982d006): the runner's GPU has no Metal. Its logs show "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver" and torch's "Skipping device Apple Paravirtual device that does not support Metal 2.0". Ollama ran gemma3:4b on the CPU: persona read 105.0 s for 1748 tokens (60.1 ms per token). After the iPhone simulator booted, Ollama stopped answering and her persona read took 370.9 s (212.2 ms per token). A Talk sent during warm-up was answered 'warming' in 0.1 s; she was ready after 122 s. Not measured with Metal; not the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2129 tool","e2f266b5:L2137 tool","e2f266b5:L2142 tool"],"by":["claude-code"]} -->
