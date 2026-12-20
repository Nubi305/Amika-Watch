---
title: Notes from branch claude/v15-phone-look
type: branch-notes
branch: claude/v15-phone-look
---
# Notes from branch `claude/v15-phone-look`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-phone-look-11600 phone-look: llama.cpp b13004's XCFramework already has mtmd; Gemma 3 4B's smallest projector is f16, 851 MB
- The release zip's ios-arm64 and macOS slices export mtmd (121 and 242 `_mtmd_` symbols, mtmd.h and mtmd-helper.h in the umbrella header folder); the simulator slice comes from build-xcframework.sh, which sets LLAMA_BUILD_MTMD=ON. No rebuild of the XCFramework is needed for her eyes. The Linux build (tools/mind/build_llama_linux.sh) needed -DLLAMA_BUILD_MTMD=ON and the `mtmd` target.
- Gemma 3 4B's projector: ggml-org/gemma-3-4b-it-GGUF@d0976223 mmproj-model-f16.gguf, 851,251,104 bytes, SHA-256 8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb. Every published projector for this model (ggml-org, unsloth, bartowski, lmstudio-community, the qat repo) is f16/bf16 at that size or f32 at twice it: f16 is the smallest.
- Linux, 4 cores, CPU, her Q4_K_M + the projector: mind load 0.48 s, projector load 0.48 s, first token with an image 33 s (the projector's encode 26 s, the image's 256 tokens decoded 4 s), peak RSS 3.9 GB.
Why: Measured on the pinned files in step 1 (e458cd8), so the next look work need not rebuild or re-search

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-phone-look-11601 phone-look step 1 and step 3 core pushed; Compile runs green
The phone-look worker pushed claude/v15-phone-look at step 1 e458cd8 (MindLook on mtmd, projector downloaded; Compile 50679464021 green with the look bench) and step 3 core 1df72af (LookOnPhone crisis order; Compile 50685608050 green). Still to do: step 2 (camera button and PhotosUI picker in Chat, share-extension image, 'Amika, look' by voice, wire LookOnPhone.prepare into PhoneModel's turn) and steps 4-5 (privacy: no image kept, nothing in notifications, PRIVACY.md; camera button states; projector in MindDownload).

<!-- librarian {"since":"2026-12-20","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->
