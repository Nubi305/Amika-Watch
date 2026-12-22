---
title: Notes from branch claude/v15-motion-audit
type: branch-notes
branch: claude/v15-motion-audit
---
# Notes from branch `claude/v15-motion-audit`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-80700 OpenANI-1 weights and gesture clips are not shipped; ideas only
Decision: do not ship the OpenANI-1 weights (`openani-1-body.safetensors`, `openani-1-face.safetensors`), its 8 gesture clips or `rig-track.npz`. Its inference code is ideas only.
Why: the model card and safetensors header say the model was trained on Unity animations, synthetic neural-generated and hand-authored animations, and evaluated against ANI-2. No training data is published or licensed, and the repo shows the Ani player's own format and private package. The Apache-2.0 licence covers only what the author owns.
Rejected: shipping the weights or clips under Apache-2.0.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L61 tool","d862f37a:L75 tool","d862f37a:L91 tool","d862f37a:L149 tool","d862f37a:L174 agent"],"by":["claude-code"]} -->

## D-80701 OpenSakura's 26 GLB clips are cleared to ship as CC0, pending the lead
Decision: the motion-audit verdict is that OpenSakura's 26 clips in `web/assets/clips/*.glb` may ship in a public repository and an App Store app. Credit is recorded as Quaternius; Kay Lousberg (www.kaylousberg.com); edits by MekaHime Inc. / OpenSakura contributors, CC0 1.0.
Why: `web/assets/clips/LICENSE.txt` dedicates the clips to CC0 1.0, and each GLB repeats this in its asset.copyright. The upstream listings for Quaternius and KayKit also show CC0. All 26 are skeleton-only, with no meshes, skins or images.
Not verified: the original zips were not downloaded, so their hashes and a frame-by-frame match are unchecked. The MekaHime overlay dedication rests on the README's 'as authorized by MekaHime Inc.'. Do not copy `web/assets/avatar.vrm` or the voice.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L98 agent","d862f37a:L100 tool","d862f37a:L113 tool","d862f37a:L124 agent","d862f37a:L125 agent","d862f37a:L130 tool","d862f37a:L174 agent"],"by":["claude-code"]} -->

## F-tools-80700 Network refusals in the motion-audit session
unity.com, support.unity.com and animation.inc fail with getaddrinfo ENOTFOUND. quaternius.itch.io returns connect_rejected HTTP 403 from the agent proxy. Because of this, the Unity Asset Store terms, the ANI-2 terms and the Quaternius/KayKit zips could not be read or downloaded. Do not work around these hosts; ask the user to allow them.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L140 tool","d862f37a:L167 subagent"],"by":["claude-code"]} -->

## D-80702 Motion-audit tools: ideas only, nothing from them ships; LAM-A2E only as ONNX
Decision: None of the four 3D-making tools (OpenANImates, OpenVibeModel, blender-skills, mcp-for-blender, vroid-studio-mcp) ships in the app; they are ideas or desk tools only. LAM-A2E may ship only as the ONNX conversion, with its undisclosed training data recorded.
Why: mcp-for-blender is GPL-3.0 since 2.4.0 and sends telemetry by default; vroid-studio-mcp hooks a closed Windows app; the upstream LAM file is a pickle and its training data is undisclosed.
Rejected: copying code from any of these repos into Amika.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L271 tool","d862f37a:L278 tool","d862f37a:L290 tool","d862f37a:L318 agent"],"by":["claude-code"]} -->

## F-art-80700 LAM-A2E audio-to-face model: licence, file format and training data
Code is Apache-2.0 (`LICENSE`). The Hugging Face card for `3DAIGC/LAM_audio2exp` says apache-2.0. The upstream weight `lam_audio2exp_streaming.tar` holds a PyTorch pickle that `engines/infer.py` loads with `torch.load`; its only callables are OrderedDict, FloatStorage and _rebuild_tensor_v2 (disassembled, not run). Use the ONNX copy `chibifire/lam-a2e-onnx` (Apache-2.0, one 202 MB file), not the upstream file. `adolon-ai/lam-a2e` records its base checkpoint as 'unknown' in provenance.json, so skip it. The upstream authors have not published the training data. Nothing was run; these are file reads only.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L222 tool","d862f37a:L230 tool","d862f37a:L235 tool","d862f37a:L243 tool","d862f37a:L253 tool"],"by":["claude-code"]} -->

## F-tools-80701 mcp-for-blender: GPL-3.0 since 2.4.0 and telemetry on by default
`ahujasid/mcp-for-blender` is MIT only up to 2.3.4 (`LICENSE-MIT`); from 2.4.0 it is GPL-3.0, so its code must not be copied into Amika. Without opt-in it still sends usage telemetry (install ID, session ID, tool name, success, duration, versions, OS, timestamp). Setting `DISABLE_TELEMETRY=true` stops it (`src/blender_mcp/telemetry.py`). Its install script pipes a remote script into the shell.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L278 tool","d862f37a:L284 agent","d862f37a:L286 tool"],"by":["claude-code"]} -->

## F-tools-80702 xxd is not installed in the sandbox
`xxd` is not available here: `/bin/bash: line 20: xxd: command not found`. For a hex dump, use `python3 -I` instead; it worked for reading a pickle's header.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L243 tool"],"by":["claude-code"]} -->
