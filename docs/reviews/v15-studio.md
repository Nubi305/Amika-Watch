# Review: studio (v15-studio)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-studio

**Verdict: fix**

Tests: At fabeae7 in my own worktree: Bridge pytest 1215 passed, 8 skipped (venv had every dependency the suite needs; the studio's own venv files requirements-voice.txt / requirements-motion.txt are not part of that venv). AmikaCore swift test: 554 tests in 82 suites passed. CI: Studio workflow run 46910957493 success, but on de04aee (before the last merge); no run seen for fabeae7. Probes run: pip dry-run of both studio requirements files (voice fails, motion resolves), pins checked against huggingface.co, genie-tts 2.0.2 wheel hashed and read, green-key and face-crop probes on studio.motion.

## Blocking

### B1. amika-watch-bridge/studio/requirements-voice.txt

The documented voice-venv install fails. Line 7-8 gives genie-tts a --hash; pip then switches to --require-hashes mode for the whole file, and torch, numpy, soxr (and every dependency of genie-tts: onnxruntime, pyopenjtalk-plus, ...) have no hash.

Failure scenario: Reproduced: `pip install --dry-run --no-deps -r studio/requirements-voice.txt` ends with `ERROR: Hashes are required in --require-hashes mode, but they are missing from some requirements ... torch==2.15.0`. So the command in docs/STUDIO.md and in the file header (`studio/.venv-voice/bin/pip install -r studio/requirements-voice.txt`) cannot build the venv the voice job and the Bridge fallback need. The header's claim 'Installed and imported in this repo's cloud container' cannot have been made with this file as committed. Fix: drop the --hash (pin by version only) or hash every requirement including transitive ones.

### B2. amika-watch-bridge/studio/cli.py

`amika-studio voice` never uses the voice venv. Line 91: `voice.default_worker_cmd(args.voice_python or sys.executable)`; the launchers (amika-studio, amika-studio.cmd) pick studio/.venv-motion or the Bridge .venv, never studio/.venv-voice. Only bridge/fallback_voice.py default_python() looks for .venv-voice.

Failure scenario: User follows docs/STUDIO.md: builds studio/.venv-voice, runs `./amika-studio voice --openamika <dir>`. The Genie worker is started with the Bridge venv's python (checked: `import genie_tts` there -> ModuleNotFoundError), convert exits non-zero, and after downloading the 411 MB resource pack the job stops with 'Genie could not convert her model'. Works only with the undocumented-in-STUDIO.md flag --voice-python. Fix: default to studio/.venv-voice's python when it exists (same lookup as fallback_voice.default_python) and say so in the error.


## Non-blocking

- studio/motion.py key_alpha: chroma key (0,177,64) is applied to the whole frame, so any green in the look itself is keyed out. Probe: an opaque region coloured (40,180,90) gets alpha 28 instead of 255 -> holes on the iPhone clip, black patches on the Watch clip. If the locked look has green hair, eyes or clothes the clips are wrong. Pick the key colour farthest from the rest image's own colours (or check and refuse). No despill either: edge pixels keep green in the packed-alpha colour half.
- studio/motion.py face_scores crashes when the tracked face leaves the canvas by rounding. Probe: 1024 px frames, face box (300,6,400,400), frame shifted up 8 px -> track_face gives (0,-8), face_scores raises `ValueError: operands could not be broadcast together with shapes (0,400) (400,400)` (a traceback, not a StudioError, after the clip was generated). Clamp the crop. Needs a face box within a few px of an edge, so rare.
- Brief point 1 says the Bridge uses the fallback 'when OpenAmika's voice server is down (Lite on the PC)'. The fallback is wired only into LiveOpenAmika._speak (brain up, voice server failing) and the hourly clip. When OpenAmika is wholly down and Lite Amika answers, nothing calls the fallback voice (no reference in bridge/lite*.py), so Lite replies stay text-only. Say so in docs/STUDIO.md or wire it (may belong to voice-b).
- The launcher runs every job in studio/.venv-motion once it exists; requirements-motion.txt has no python-socketio, so `amika-studio lipsync` with the default source (her voice server) and `amika-studio all` die with ModuleNotFoundError: socketio (traceback, not a StudioError). No single documented venv can run `all` (Bridge venv has no torch/diffusers, checked).
- studio/lipsync.py voice_server_voice sends `"language": "ja"`; docs/OPENAMIKA_API.md says the voice server's language values are English / Japanese / Chinese. Not measured against a real server; send "Japanese" like the Bridge does.
- studio/voice.py WorkerClient: timeout_s is stored and never used; `readline()` blocks forever if the Genie worker hangs during the measure step (the Bridge's async client does have timeouts).
- Genie's optional RoBERTa model (GenieData(Optional)/RoBERTa in High-Logic/Genie) is not pinned or fetched. For a Chinese-language voice Genie then feeds zero BERT features (genie_tts/GetPhonesAndBert.py) which changes prosody; docs/STUDIO.md does not mention it. Fine for Japanese/English.
- Resume key for `generate:<clip>` (motion.py) omits --steps, --size and guidance: rerunning with other values silently reuses the old frames, against state.py's own promise ('changing them redoes the step').
- Genie's resource pack contains three pickles (polyphonic.pickle, engdict_cache.pickle, namedict_cache.pickle) that genie_tts loads with pickle.load. They are pinned by SHA-256 so this is acceptable, but docs/STUDIO.md only mentions the .pth as an unpickle; add one line.
- preflight needs 22 GiB FREE VRAM for Wan; a 24 GB card with a desktop running usually has less, so most real runs will need --force-vram. Not measured; consider a lower threshold with offload on.
- FALLBACK_VOICE_DIR / FALLBACK_VOICE_PYTHON are read straight from os.environ rather than the Bridge settings; they are not in the Bridge README's environment list (docs/STUDIO.md only).

## Claims not checked

- Wan 2.2 TI2V-5B through diffusers WanImageToVideoPipeline at 704x704, 40 steps, with model CPU offload: never run (the branch says so). Whether that pipeline class loads this repo (its model_index names a different class) and the pinned torch 2.15.0 / diffusers 0.43.0 / transformers 5.22.2 set works together was not checked by the branch or by me (versions do resolve on PyPI).
- Wan figures (525 s per 5 s clip, 22.8 GB peak on a 4090; I2V-A14B needing 80 GB) and the licence statements about LTX-Video and HunyuanVideo/FramePack in docs/STUDIO.md: quoted from upstream pages, not verified in this review.
- Genie measurements on the base model (load 10.8 s, first audio 1.0-2.7 s, RTF 0.63, lip-sync 39 % held-out on the Genie stand-in): not reproducible here without the voice venv; note the committed requirements file cannot build that venv.
- 'Python MFCC = Swift MFCC to 3.7e-13': the fixture test passes here, but the fixture's Swift side comes from branch claude/v15-alive a215ea8, which is not on this branch; I did not regenerate it.
- HER_VOICE_FILES hashes (OpenAmika manifest, MekaHime revision a3934e5a): not verified by me.
- Everything on her real voice and look, HEVC/packed-alpha playback on devices, real clips against the 200 KB Watch budget, amika-studio.cmd on Windows: not measured (the branch says so honestly).
- No CI run found for the reviewed commit fabeae7: the latest Studio run (46910957493, success) is on de04aee, before the merge of the base branch. macOS CI did not compile MotionManifest.swift on this branch (Linux swift test passes).

## Merge notes

- Verified good: all 37 pinned files (Wan 20, Genie 17) match Hugging Face at the pinned revisions (LFS oid+size via the tree API, small files downloaded and hashed). Wan weights are safetensors only. The genie-tts wheel hash matches PyPI. Genie's converter does torch.load(weights_only=False) on the .pth exactly as documented, guarded by the SHA-256 check or --allow-unpinned-voice. No image, audio, base64 blob, model file or personal detail in the diff; prompts describe no real person; --out inside the repo is refused. No training on the look (D-33).
- bridge/features.py: one new line `FEATURES.append("bridge.fallback_voice")` placed before bridge.hardening; other branches append in the same spot, keep hardening last.
- bridge/openamika_live.py: adds class attribute `fallback_voice` and changes `_speak`'s except branch to `return await self._speak_fallback(...)`. voice-b (her voice on the PC, D-32) and perf (chunk relay) touch the same function: expect a conflict; keep both the fallback call and their changes.
- fallback_voice.register does `ctx.state.setdefault("tts", HourlyVoice(...))`, and HourlyVoice calls the private `ctx.openamika._speak(turn_id, 0, [(text, "neutral")])`. If voice-b also fills ctx.state["tts"], feature order decides who wins; settle it at merge. A rename of _speak breaks hourly voice silently (it falls back to the tone).
- tests/conftest.py: new autouse fixture sets FALLBACK_VOICE_DIR=off; likely textual conflict with other branches adding fixtures at the end of the file.
- Motion input contract with alive-art: motion.load_look reads amika-alive/1 `phone/manifest.json` keys `base`, `canvas.width`, `regions.face {x,y,width,height}`, `layers.mouth`, `layers.eyes.states[*].{file,x,y,width,height}`. Check against alive-art's final manifest (regions.face) when both are merged.
- Runtime contract: AmikaCore/Sources/AmikaCore/MotionManifest.swift (new, uses PetState) and its fixture Fixtures/studio/motion_manifest.json; asset naming `amika_motion_<target>_<file stem>`; lip-sync profile is expected as private data asset `amika_lipsync_profile` with LipSyncProfile's camelCase keys (`standardDeviations`), a type that lives on claude/v15-alive, not here. No app target, entitlement or Info.plist change; no player exists yet for the clips (alive runtime's job).
- No storage tables, no migrations, nothing for Delete All (the Bridge stores nothing for this feature; outputs live in ~/AmikaStudio, outside the Bridge data folder: mention in PRIVACY/Delete All docs that Delete All does not remove ~/AmikaStudio).
- .gitignore gains the two studio venv folders; .github/workflows/studio.yml is a new separate workflow (Ubuntu, ffmpeg) per the CI convention. New env vars: FALLBACK_VOICE_DIR, FALLBACK_VOICE_PYTHON. New authed route GET /voice/fallback (no contract fixture in tests/test_contract.py; no Swift model reads it yet).
- The installer branch should create studio/.venv-voice only after the requirements-voice.txt fix, and pass --voice-python (or rely on the fixed default).
