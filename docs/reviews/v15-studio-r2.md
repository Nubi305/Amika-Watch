# Review: studio-b (v15-studio-r2)

Independent reviewer (Fable 5.2, read-only worktree, probes), 2026-12-02. Branch: claude/v15-studio-b

**Verdict: merge**

Tests: At 18801b3 in my own worktree: Bridge pytest 1369 passed, 8 skipped (the lead's venv had everything the suite needs; the studio's own venvs are not part of it). AmikaCore swift test: 633 tests in 89 suites passed. After a trial merge of local claude/epic-brown-wgr4lg: pytest 1370 passed, 8 skipped; swift test 645 tests in 89 suites passed. CI at 18801b3: Studio (Ubuntu, run 46950072717) success; Studio on a Mac: 46950073142 cancelled, 46951864423 still queued; CI (macOS app, 46950072826) still queued. Probes run: pip dry-runs of all three studio requirements files, macOS-arm64 wheel availability, jieba_fast sdist build with gcc and clang 17 on Python 3.13, mlx-gen 0.41.1 wheel read for entry point/flags/model alias, key-colour, face-crop, voice-venv default, resume-key, CLI error paths on a faked 16 GiB Mac. Worktree removed.

## Earlier findings

- **B1 (requirements-voice.txt: one --hash line made pip refuse the whole file)**: fixed. Read the file at 18801b3: four version pins, no --hash. In a fresh scratch venv (Python 3.13.18, Linux) `pip install --dry-run -r studio/requirements-voice.txt` resolved with no error (same for requirements-motion.txt and requirements-motion-mac.txt). For macOS arm64 / cp313, `pip --only-binary --platform macosx_15_0_arm64 --no-deps` found wheels for genie-tts, torch 2.15.0, numpy, soxr, onnxruntime 1.22.1, pyopenjtalk-plus, onnx, soundfile, sounddevice, tokenizers; jieba_fast has no wheel (as the file header says) and I compiled its sdist under Python 3.13 with gcc and with clang 17 on Linux: builds and imports. The install on a real Mac is NOT checked: see unchecked_claims.
- **B2 (amika-studio voice never used studio/.venv-voice)**: fixed. studio/voice.py default_python = --voice-python, else common.voice_venv_python(), else sys.executable; cli.py job_voice calls voice.default_worker_cmd(args.voice_python). Probe: a temp bridge dir with studio/.venv-voice/bin/python -> voice_venv_python returns it. Probe without the venv (voice.run with a stub fetcher): StudioError 'Genie could not convert her model with <python>: that python must have genie-tts and torch. Make the voice venv (docs/STUDIO.md): python3 -m venv studio/.venv-voice && ...'. bridge/fallback_voice.py uses the same two paths.
- **NB key colour applied to green parts of the look**: fixed. Probe: look with an opaque (40,180,90) region -> choose_key picks (255,0,255), clearance 226.8, alpha in that region 255, background 0. A look near all five candidates keeps green and run() prints a warning. despill added before encoding.
- **NB face_scores crash when the face box leaves the canvas**: fixed. Probe with the earlier reviewer's input (1024 px, face (300,6,400,400), frames shifted up 8 px): offsets (0,-8), scores 1.0, no exception; boxes pushed fully off score 0.0.
- **NB fallback not used when Lite answers**: fixed. Not wired, but now stated in docs/STUDIO.md section 1 and amika-watch-bridge/README.md (read).
- **NB motion venv lacks python-socketio; lipsync/all die with a traceback**: fixed. python-socketio==5.17.0 and aiohttp==3.14.5 are in both motion requirements files; lipsync.voice_server_voice turns ImportError into a StudioError (read). CLI probe `lipsync --source server:http://127.0.0.1:9` -> plain 'her voice server is not reachable', rc 2.
- **NB lipsync sent language 'ja'**: fixed. lipsync.py SERVER_LANGUAGE = 'Japanese' used in the tts_request_gateway payload (read). Still not measured against a real voice server.
- **NB WorkerClient timeout never used**: fixed. Read: reader thread + queue.get(timeout=timeout_s), kills the worker and raises StudioError; tests in tests/test_studio_review.py pass.
- **NB RoBERTa for Chinese not mentioned**: fixed. voice.run prints a note when language is Chinese; docs/STUDIO.md has the paragraph (read).
- **NB resume key omitted steps/size/guidance**: fixed. run() key now holds backend.settings; probe: MlxGenBackend(steps=40).settings != (steps=20).settings; Wan22Backend.settings has width, height, steps, guidance.
- **NB pickles in Genie's pack not documented**: fixed. docs/STUDIO.md section 1 step 2 names the three pickles (read).
- **NB 22 GiB free VRAM too strict**: fixed. cli.py: 20 GiB with offload, 22 with --no-offload; both labelled not measured.
- **NB FALLBACK_VOICE_* not in README/.env.example**: fixed. Both are in amika-watch-bridge/README.md and .env.example (diff read). Still read from os.environ, not the Bridge settings object.

## Blocking

None.

## Non-blocking

- The CI job 'Studio on a Mac' has never finished: run 46950073142 (push, 18801b3) was cancelled after 9 min with no step recorded, and its replacement 46951864423 (workflow_dispatch) was still queued when I stopped. docs/STUDIO.md says 'see its last run' for the Mac installs; there is no completed run to see. The docs are honest ('not measured: anything on a Mac'), so this is not a false claim, but the only evidence for the user's actual machine (D-52) is still missing.
- studio/cli.py job_motion (mlx): MlxGenBackend.find_tool() runs only inside generate(), after the 34.2 GB download. On a Mac without studio/.venv-motion (launcher falls back to the Bridge venv) `amika-studio motion` downloads everything, then stops with 'mlxgen-generate-wan was not found'. Probe: MlxGenBackend(...).command(...) raises that StudioError. Check the tool before fetcher(). Same pattern in voice: the missing voice venv is reported only after the 411 MB pack is downloaded.
- mlx-gen (0.41.1 source read from the PyPI wheel) keeps a prompt-embedding disk cache by default (prompt_embed_disk_cache unless --no-prompt-cache), outside ~/AmikaStudio. Only the fixed clip prompts go there, nothing private, but docs/STUDIO.md says jobs write only to the output folder; pass --no-prompt-cache or say so.
- preflight prints 'GPU: none found (nvidia-smi)' for voice and lipsync on a non-Mac although those jobs need no GPU (cosmetic; on a Mac it prints the Mac line).
- lipsync's default --source is still server:http://127.0.0.1:8002; on the user's Mac, where OpenAmika's voice server may not run (D-52 open), the working choice is --source fallback. Docs say so; consider making fallback the default when <out>/voice/voice.json exists.
- macOS app CI (run 46950072826) for 18801b3 is still queued: MotionManifest.swift has not been compiled on macOS on this branch. It passes swift test on Linux and swiftc -parse; it is plain Foundation logic.

## Claims not checked

- Installing studio/requirements-voice.txt and studio/requirements-motion-mac.txt on an Apple Silicon Mac: not run by the branch, by CI (no completed run) or by me. A cross-platform pip resolve from Linux is inconclusive for the full dependency tree (pip evaluates mlx-gen's sys_platform markers on the host).
- mlx-gen generating anything: never run. I confirmed from the 0.41.1 wheel that the entry point mlxgen-generate-wan exists, every flag the studio passes exists (--model, --image-path, --prompt, --negative-prompt, --width, --height, --frames, --fps, --steps, --guidance, --seed, --output, --quantize with 8 allowed, --low-ram), alias wan2.2-ti2v-5b maps to Wan-AI/Wan2.2-TI2V-5B-Diffusers, and its loader uses snapshot_download from the HF cache. Whether it accepts the symlinked snapshot offline, loads the 20 pinned files without needing others, and its speed, memory and quality: not measured (the docs say so).
- Mac memory figures (64 GB model card, 128 GB M5 Max timings, MPS 75 GB peak, PyTorch 2.15 VAE fix) and Wan's 4090 table: quoted from others, labelled so, not verified by me.
- Genie on Apple Silicon (speed, quality), anything on her real voice or look, lip-sync accuracy on her voice, real clip sizes against the 200 KB Watch budget, HEVC/packed-alpha playback on devices, amika-studio.cmd on Windows: not measured (stated in docs).
- Genie stand-in measurements (load 10.8 s, RTF 0.63, 39 % lip-sync held-out) and 'Python MFCC = Swift MFCC to 3.7e-13': not reproduced by me (no voice venv built here; the fixture test passes).
- The user's Mac chip and memory are unknown; docs/STUDIO.md says 'Apple Silicon assumed, not confirmed'. On a Mac under 64 GB the motion job refuses (probe on a faked 16 GiB Mac: plain message, rc 2), so the motion library (D-27) is likely not producible on the user's hardware.

## Merge notes

- Trial merge of the lead's LOCAL claude/epic-brown-wgr4lg (9d5d5f7) into 18801b3: automatic, no conflicts (memory/.records.jsonl auto-merged). On the merge result: Bridge pytest 1370 passed, 8 skipped; AmikaCore swift test 645 tests in 89 suites passed.
- Wait for 'Studio on a Mac' run 46951864423 before telling the user the Mac install works; if it fails at a pip step it is a B1-class defect on the user's only platform. The workflow triggers only when the two Mac-relevant requirements files or the workflow itself change, so after merging it will not rerun on the lead branch unless dispatched by hand.
- bridge/features.py: FEATURES.append("bridge.fallback_voice") sits after bridge.moments and before bridge.model_files / bridge.hardening in the merged file; keep hardening last.
- bridge/openamika_live.py: class attribute fallback_voice and _speak's except branch -> _speak_fallback. mac-brain (voice on the Mac) will touch _speak / TTS: keep both. fallback_voice.register does ctx.state.setdefault('tts', HourlyVoice(...)) and HourlyVoice calls the private ctx.openamika._speak: a rename breaks the hourly voice silently, and feature order decides who owns ctx.state['tts'] if mac-brain also sets it. No origin branch named mac-brain exists yet, so overlap not checked.
- Overlap with origin/claude/v15-alive-art-b and origin/claude/v15-mac-setup: only memory/.records.jsonl. mac-setup should create studio/.venv-voice with studio/requirements-voice.txt (needs Xcode command line tools for jieba_fast) and studio/.venv-motion with requirements-motion-mac.txt only on a 64 GB Mac.
- Open decision for the lead (stated in docs/STUDIO.md): if OpenAmika's voice server cannot run on the Mac, the Genie CPU voice is the only way to hear her own voice there, but today it is wired as a fallback only (LiveOpenAmika._speak failure and the hourly clip), not for Lite replies.
- New env vars FALLBACK_VOICE_DIR, FALLBACK_VOICE_PYTHON (.env.example, README). New authed route GET /voice/fallback (no contract fixture, no Swift reader yet). tests/conftest.py autouse fixture sets FALLBACK_VOICE_DIR=off.
- No tables, migrations, entitlements, Info.plist keys or project.yml changes. Delete All does not remove ~/AmikaStudio; the Bridge README now says so. .gitignore gains the studio venv folders. Two workflows: studio.yml (Ubuntu) and studio-mac.yml (macos-15).
- Contract with alive-art: motion.load_look reads amika-alive/1 phone/manifest.json (base, canvas.width, regions.face, layers.mouth, layers.eyes.states); recheck against alive-art-b's final manifest. Runtime side: AmikaCore MotionManifest.swift + Fixtures/studio/motion_manifest.json; no player exists yet.
- Privacy/rules scan of the diff (memory/ excluded): no image, audio, video, model or base64 blob; no real person's name in prompts; no country or personal detail; no paid service (mlx-gen MIT, Wan Apache-2.0, Genie MIT); --out inside the repository is refused (probe: rc 2).
- Task text conflict: it said both 're-review, list every earlier finding' and 'first review, leave earlier_findings empty'; I followed the lead note and listed them.
