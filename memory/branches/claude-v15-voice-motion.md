---
title: Notes from branch claude/v15-voice-motion
type: branch-notes
branch: claude/v15-voice-motion
---
# Notes from branch `claude/v15-voice-motion`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-11200 Motion trial: OpenANI-1 is the candidate; LAM timed without loading its weights
Decision: step 1 measures OpenANI-1 with its real weights and times LAM_Audio2Expression with untrained weights only. Rejected: loading LAM's real pickle weights. Why: the brief says weights come only as safetensors or ONNX and never unpickle a downloaded file, and LAM's weights ship only as a pickle. Step 2 (motion quality on an idle clip) waits on the user's answer about LAM.

**Superseded 2026-12-22:** The lead ruled OpenANI-1 out on rights; its clone, weights and outputs were deleted, so it is no longer the motion candi

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["1063e2fc:L31 agent","1063e2fc:L119 tool","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-art-11200 OpenANI-1 motion model timed on CPU: fast enough for step 2, phone and concurrent load not measured
Setup: 4-core Xeon 2.30 GHz, PyTorch 2.16, 32-bit weights, 36.6M parameters. Plain (the author's benchmark mode): 4 threads 4.3 to 6.6 ms a frame, typical 0.4 s window 47 to 51 ms; 1 thread 8.4 to 8.6 ms a frame, window about 101 ms. Guided (the author's app, guidance 1.5/1.5, three body calls per step): 4 threads 8.4 to 13.7 ms a frame, window 94 to 145 ms; 1 thread 16.3 to 17.1 ms a frame, window 194 to 202 ms (real-time factor 0.51, the worst case). The author's 5.29 ms claim was not reproduced in plain mode; their own speed loop gave 3.5 ms but with blank input and no guidance. Memory about 350 MB above PyTorch; loading 0.4 to 0.5 s; the first window needs 0.76 s of look-ahead audio. Not measured: iPhone speed, speed alongside the language model and voice, ONNX Runtime or Core ML. Motion quality not judged yet (step 2).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L160 tool","1063e2fc:L173 tool","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-art-11201 LAM_Audio2Expression weights are a PyTorch pickle; face timed with untrained weights only
Real weights `lam_audio2exp_streaming.tar` (in 3DAIGC/LAM_audio2exp) are a zip of `lam_audio2exp_flow/data.pkl` plus tensor data, i.e. a pickle, which the brief forbids loading (never unpickle a downloaded file). No safetensors or ONNX copy was found on Hugging Face. So its face quality is not measured. Speed and memory with untrained weights (102.1M parameters): 408 MB in 32-bit, about 204 MB in 16-bit, about 510 MB RAM above PyTorch. One call covers 2.13 s of sound; a call takes 75 ms on 4 threads, 130 ms on 2 threads, 234 to 241 ms on 1 thread. OpenANI-1's face is 5.6M parameters and costs about 1.2 ms a frame on 4 threads. Recommendation: drop LAM (the agent's, awaiting the user).

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L119 tool","1063e2fc:L179 tool","1063e2fc:L184 agent","1063e2fc:L197 agent"],"by":["claude-code"]} -->

## F-build-11200 Stubbing torchaudio with types.ModuleType breaks transformers import
Creating a fake `torchaudio` as `types.ModuleType("torchaudio")` made transformers fail on import with `ValueError: torchaudio.__spec__ is None` (from `_is_package_available` in transformers' import_utils). Fix: set ta.__spec__ = importlib.machinery.ModuleSpec("torchaudio", None) (unverified) on the stub. After the fix, the LAM bench ran.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L172 tool","1063e2fc:L178 agent","1063e2fc:L179 tool"],"by":["claude-code"]} -->

## F-build-11201 transformers sdpa attention cannot return attentions for LAM
Loading LAM with the sdpa attention path failed: `ValueError: The `output_attentions` attribute is not supported when using the `attn_implementation` set to sdpa. Please set it to 'eager' instead.` Use eager attention for the LAM network.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L188 tool"],"by":["claude-code"]} -->

## F-voice-11200 Stock Kokoro voice makes test speech for motion trials
Test lines are made by speak.py with the stock Kokoro model from onnx-community/Kokoro-82M-v1.0-ONNX at revision 1939ad2a8e416c0acfeecc08a694d14ef25f2231 (voices af_heart, af_sarah, af_nicole, af_bella; tokenizer.json present). Run in the uv Python 3.12 venv `kv` (misaki==0.9.4, spacy==3.8.18, en-core-web-sm). Eight lines, 1.82 s to 66.12 s, PCM16 at 24 kHz with phoneme timings json. Made-up speech, not a real voice test.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L129 agent","1063e2fc:L132 tool"],"by":["claude-code"]} -->

## R-11200 Model weights only as safetensors or ONNX; never unpickle a downloaded file
From the voice-motion brief (docs/briefs/voice-motion.md): "Weights only as safetensors or ONNX; never unpickle a downloaded file." Applies to any downloaded model in the motion and voice trials.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L31 agent"],"by":["claude-code"]} -->

## D-11201 Motion trial: no OpenANI-1; no-model body first, LAM for the face only, then a plan for a small own model
Decision: OpenANI-1 is dropped. Ship the no-model body (MotionDirector's procedural layers) regardless. LAM_Audio2Expression is a private face-only trial, weights loaded safely and timed on this CPU; its rights answer comes from motion-audit. Then write a plan (not a training run) for a small own model (a few million parameters: audio features to arm, head and spine curves) on data whose licence allows a shipped app, with sizes and time on 4 CPU cores.
Why: the lead's message that OpenANI-1 is out on rights (restated at L211).
Rejected: OpenANI-1 as the motion model.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L204 tool","1063e2fc:L211 agent"],"by":["claude-code"]} -->

## F-art-11202 bpy (Blender Python) is not importable on this box
`python3 -c "import bpy"` fails with `ModuleNotFoundError: No module named 'bpy'`, and `which blender` found nothing. Her 3D model's Blender script (F-art-27) cannot run here.

<!-- librarian {"since":"2026-12-22","evidence":["1063e2fc:L243 agent"],"by":["claude-code"]} -->
