# Amika Studio

The heavy, private jobs that run on the user's own PC (the one with the NVIDIA GPU that runs OpenAmika), decisions
D-27 (Amika fully alive) and D-32 (her real voice files used on the PC only). Code: `amika-watch-bridge/studio/`.

```
cd amika-watch-bridge
./amika-studio voice   --openamika "C:\path\to\OpenAmika"     # her voice as ONNX on the CPU: the Bridge's fallback
./amika-studio lipsync                                       # her vowel profile, from her running voice server
./amika-studio motion  --alive ..\art\out\alive\layers        # the motion library and its manifests
./amika-studio all     --openamika ... --alive ...            # all three, in that order
./amika-studio --dry-run all                                  # every job end to end on stand-ins (what CI runs)
```

(`amika-studio.cmd` on Windows, `./amika-studio` elsewhere, or `python -m studio ...` from `amika-watch-bridge/`.)

## Privacy (D-009, absolute)

- Every job reads her look and her voice only from local paths the user gives, and writes only to the output folder,
  `~/AmikaStudio` by default. The CLI refuses an output folder inside the repository.
- Nothing is committed, uploaded or sent to any service. The only network use is downloading pinned model files
  (Hugging Face, exact revision and SHA-256 per file, studio/pins.py). Her voice server is reached on localhost
  only when a job is told to use it.
- The Genie worker runs inside the output folder (Genie writes a `Cache` folder into its working directory).
- This code was built and tested only on stand-ins: a drawn image (shapes, not a person), a synthetic source-filter
  voice, and the GPT-SoVITS v2ProPlus base model (MIT). No agent saw her look or her voice files.

## Before a job starts, resuming, estimates

- **Checks**: `nvidia-smi` (GPU name, free VRAM, driver), free disk at every folder the job writes (folders on one
  disk add up). Every problem is listed at once and the job does not start. `--force-vram` starts anyway; `--dry-run`
  turns GPU problems into notes.
- **Resume**: each job keeps `<out>/<job>/state.json`: each finished step with its settings and the SHA-256 of every
  file it wrote. A rerun skips a step only when its settings match and its files are intact. Files are written as
  `.part` and renamed; downloads resume with HTTP Range and are re-hashed. Ctrl+C prints how to resume.
- **Estimates**: measured on this PC only (the average of the steps this run timed). Before the first step finishes
  the estimate says "not measured yet" and may quote a published figure, labelled "Reference only (not measured here)".

## 1. Voice fallback (D-32)

`amika-studio voice` finds her voice where OpenAmika's `setup_tts.py` put it
(`vendor/tts-engine/Speakers/MekaHime_Amika`: `character.json`, the `.ckpt` GPT weights, the `.pth` SoVITS weights,
`references/emotions.json`), then:

1. checks both weight files against the size and SHA-256 in OpenAmika's own manifest (MekaHime/MekaHime_Amika
   revision a3934e5a). Genie's converter loads the `.pth` with `torch.load(weights_only=False)`, which can run code,
   so a file that does not match is refused unless the user passes `--allow-unpinned-voice` for a voice they trust;
2. downloads Genie's resource pack (High-Logic/Genie, 17 files, 411 MB, pinned);
3. converts with Genie-TTS 2.0.2 (`genie_worker convert`, in the voice venv) into `voice/onnx/`;
4. copies her `neutral1` reference clip and its line and writes `voice/voice.json`;
5. measures on this PC: model load, time to first audio, real-time factor, and speaker similarity (cosine of Genie's
   own speaker-encoder embeddings) of three test lines to her reference; `--compare-gpu-voice` also measures the same
   lines from her GPU voice server.

The Bridge (`bridge/fallback_voice.py`) loads `voice.json` from `FALLBACK_VOICE_DIR` (default
`~/AmikaStudio/voice`; `off` disables it) and runs Genie in its own process (`FALLBACK_VOICE_PYTHON`, default the
studio's voice venv), so onnxruntime and torch never enter the Bridge and a crash there costs one line:

- a turn whose sentences her voice server cannot speak (down, error, bad audio) is spoken by the fallback
  (`bridge/openamika_live.py` `_speak_fallback`); if that fails too, the text goes out without audio, as before;
- the hourly clip asks her voice server first and the fallback when that fails (mock mode: the fallback alone);
- the worker starts on first use and stays warm; a caller that stops waiting (the hourly clip waits 8 s) does not stop
  a load in progress, so the next line finds it ready; a hung worker is killed after 20 s, a dead one restarted once;
- `GET /voice/fallback` (authed): available, language, running, uses, failures and the measured means. No text, no
  audio, nothing in the logs but `event=fallback_voice` / `mode` / `error_kind`.

Install (its own venv): `python -m venv studio/.venv-voice` then
`studio/.venv-voice/bin/pip install -r studio/requirements-voice.txt` (Windows: `studio\.venv-voice\Scripts\pip`).

## 2. Lip-sync profile

`amika-studio lipsync` calibrates the uLipSync profile AmikaCore's `LipSyncProfile` decodes (branch
`claude/v15-alive`): the mean 12-coefficient MFCC of each phoneme A I U E O N plus the means and standard deviations
the runtime standardises with. The MFCC is a numpy port of AmikaCore's `ULipSync.mfcc` (24 kHz pair-averaged to
12 kHz, 512-sample frames, 30 mel channels, Swift's rounding); a fixture computed by the Swift code itself checks it
(largest difference 3.7e-13).

Her calibration lines are held Japanese kana vowels ("ああああああ。", "あーーー。", ...), two per phoneme: one vowel per
line means no phoneme alignment is needed. Frames within 12 dB of the line's peak, middle 60 %, are kept. The report
(`lipsync_report.json`) gives held-out accuracy (calibrate on one line of each vowel, classify the other) and the
confusions.

Sources: `--source server[:URL]` her voice server (default `http://127.0.0.1:8002`, Socket.IO
`tts_request_gateway` as the Bridge calls it), `files:DIR` her own recordings (`a.wav`, `a_2.wav`, ... `n.wav`),
`synthetic` the stand-in. The runtime loads the profile as the private data asset `amika_lipsync_profile` (the alive
runtime's choice, its commit 7fc20d0).

## 3. Motion library (D-27)

`amika-studio motion` turns the locked look into ten clips:

| Clip | Kind | Plays in (PetState) / cue | Seconds | Mouth overlay |
| --- | --- | --- | --- | --- |
| idle_breath (breathing, hair motion) | loop | idle | 4 | yes |
| greet_wave | gesture | greeting | 3 | yes |
| laugh | gesture | happy / laugh | 3 | no (her own laughing mouth) |
| thinking | loop | thinking, working | 4 | yes |
| nod_yes | gesture | yes | 2 | yes |
| shake_no | gesture | no | 2 | yes |
| shy_look_away | gesture | happy / shy | 3 | yes |
| excited_bounce | gesture | happy / excited | 2.5 | yes |
| sleepy | loop | sleeping | 4 | yes |
| listening_lean | loop | listening, listeningForWakeWord | 3 | yes |

Input: the alive art's iPhone target (`--alive art/out/alive/<method>`: `phone/manifest.json`, `base.png`,
`regions.face`, `layers.mouth`; a manifest from before `regions.face` falls back to the eye and mouth patch boxes'
union, padded). Its base IS the rest pose, so the runtime can cut between the alive stills and a clip
without a jump. Or `--look IMAGE --face-box x,y,w,h` (without a box the upper middle is assumed, and the manifest's
report says so).

Per clip: **generate** (the rest image over chroma green, the clip's prompt, a fixed seed); **close the loop** (cut at
the frame after 60 % of the clip nearest the rest pose, smoothstep cross-fade of the last frames into it, first and last
frames exactly the rest image; `rest_seam` = the largest step between neighbouring frames in that tail, 0..1);
**measure** (the face is tracked by normalised cross-correlation and compared with the rest face by SSIM:
`face_similarity` min and mean; the tracked offset is `mouth_track`); **encode** per target.

| Target | Size | Encoding | Why |
| --- | --- | --- | --- |
| watch-40 ... watch-49 | 240-308 px square (the alive canvases) | HEVC (libx265, `hvc1`), 15 fps, opaque over black | the Watch face is black: alpha would cost bytes and show nothing; HEVC with alpha needs Apple's VideoToolbox encoder, not available to ffmpeg's x265 here |
| phone | 1024 px | H.264, 24 fps, packed alpha (colour left half, alpha right half) | plays everywhere; the player recombines colour and alpha |

Watch budget: all clips of one Watch target together within `budget_bytes`, by default spec 4.5's **200 KB**
(204800; the user's figure; `--watch-budget` changes it, and raising it is the user's decision). Over it, the target is
encoded again at CRF 34, then 38, and `within_budget` says whether it fits. Measured on the stand-in only: two clips at
260 px came to 23 KB (fake backend, not Wan output); real clips' bytes are not measured.

### The model

**Wan 2.2 TI2V-5B** (Wan-AI/Wan2.2-TI2V-5B-Diffusers, revision b8fff73, **Apache-2.0**, 34.2 GB, 20 files pinned
by SHA-256), through diffusers' `WanImageToVideoPipeline` with model CPU offload, 704 x 704, 40 steps, guidance 5.0,
24 fps, 4k+1 frames. Wan's own table: a 5 s 720P clip takes about 525 s on an RTX 4090 with 22.8 GB peak VRAM
(published, not measured here). The job asks for 22 GiB free (`--force-vram` to try with less; close OpenAmika first:
its LLM and voice use the GPU).

Checked and not chosen:

- **Wan 2.2 I2V-A14B** (Apache-2.0): better motion, but Wan's table puts it on 80 GB cards (41 GB peak at 480P on an
  A100); does not fit a 24 GB card.
- **Wan 2.1 FLF2V-14B** (first + last frame, Apache-2.0): would pin the end frame to the rest pose by itself, but 14B
  does not fit 24 GB without heavy offload; the loop closure above does the job on the 5B model. Worth trying if the
  seam is visible.
- **Wan 2.2 Animate-14B / Wan-Dancer-14B** (Apache-2.0, 2026): character animation from a driving video; needs a
  person's driving video per clip, and 14B.
- **LTX-Video** (Lightricks): its open-weights licence is free only for entities under $10M revenue (paid licence
  above): not a plain free licence (R-001).
- **FramePack** (on HunyuanVideo): HunyuanVideo's licence excludes some territories (EU, UK, South Korea): not a plain
  free licence.

### Lip-sync over the clips

The runtime draws the alive mouth patches (amika-alive/1 `layers.mouth`, chosen by the lip-sync profile) on top of the
clip, moved each frame by `mouth_track` [dx, dy, scale]: dx, dy in the target's canvas pixels, scale about the mouth
patch's centre (agreed with the runtime); clips whose own mouth is the
point (`laugh`) set `mouth_overlay: false`. Not chosen: a lip-sync video model per spoken line (it would need the GPU
at speaking time and a new clip per line that the Watch cannot wait for; candidates' licences were not checked).
`scale` is always 1.0 for now (face scale is not tracked).

### The manifest: amika-motion/1

One `motion_manifest.json` per target next to its clips and `rest.png`. AmikaCore's `MotionManifest` decodes it,
refuses a manifest that breaks a promise (each clip starts and ends on rest, `mouth_track` has one row per frame,
plain file names, no alpha on Watch clips, `bytes_total` adds up), picks a loop by PetState and a gesture by cue, and
maps time to frame (loops wrap, skipping the duplicated rest frame; gestures hold the last frame). The fixture in
`AmikaCore/Tests/AmikaCoreTests/Fixtures/studio/` is written by `tests/test_studio_motion.py` (`UPDATE_FIXTURES=1`).

```json
{"schema": "amika-motion/1", "target": "watch-41", "canvas": {"width": 260, "height": 260}, "fps": 15,
 "rest": "rest.png", "background": "#000000",
 "model": {"id": "Wan-AI/Wan2.2-TI2V-5B-Diffusers", "revision": "b8fff73...", "license": "Apache-2.0"},
 "clips": [{"id": "nod_yes", "kind": "gesture", "states": [], "cue": "yes", "file": "nod_yes.mp4",
            "codec": "hevc", "alpha": "none", "fps": 15, "frame_count": 31, "duration_ms": 2000, "bytes": 9000,
            "sha256": "...", "starts_on_rest": true, "ends_on_rest": true, "rest_seam": 0.01,
            "face_similarity": {"min": 0.8, "mean": 0.9}, "mouth_overlay": true,
            "mouth_track": [[0.0, 0.0, 1.0], ...]}],
 "bytes_total": 9000, "budget_bytes": 204800, "within_budget": true,
 "credits": ["Motion: Wan-AI/Wan2.2-TI2V-5B-Diffusers (Apache-2.0)"]}
```

Install (its own venv, CUDA torch first): see the header of `studio/requirements-motion.txt`. ffmpeg (with libx265 and
libx264) must be on PATH.

## Licences

| Part | Licence | Where it stays |
| --- | --- | --- |
| Genie-TTS 2.0.2 (PyPI, wheel SHA-256 pinned) | MIT | the voice venv |
| Genie resource pack (High-Logic/Genie rev 52b1727) | MIT (the repository's tag) | `~/AmikaStudio/voice/GenieData` |
| Her GPT-SoVITS model and reference clips (MekaHime) | personal use: no redistribution, no training other models | her OpenAmika install and `~/AmikaStudio/voice` only |
| Wan 2.2 TI2V-5B weights | Apache-2.0 | `~/AmikaStudio/models` |
| diffusers, transformers, accelerate | Apache-2.0 | the motion venv |
| ffmpeg with libx264/libx265 | GPL (as built by most distributions) | a tool the user installs; not shipped |
| GPT-SoVITS v2ProPlus base (lj1995/GPT-SoVITS rev 8f88575) | MIT | used only as the stand-in voice when this code was measured |

## Measured, and not measured

Measured in this repository's cloud container (Linux, 4 CPU cores, no GPU), on stand-ins:

- Genie conversion of the GPT-SoVITS v2ProPlus **base** model (not hers): works ("Model Type: V2ProPlus").
- Genie on the CPU with that model and a 4 s synthetic reference: model load 10.8 s; three Japanese test lines
  (9-18 characters): time to first audio 1.0-2.7 s (mean 2.0 s; Genie returned each line as one chunk), real-time
  factor 0.56-0.68 (mean 0.63). Through the Bridge's own client: first line 13.9 s cold (load included), the next
  1.2 s for 1.9 s of audio.
- Lip-sync calibration: synthetic stand-in voice 100 % held-out over 828 frames (easy by construction); the Genie
  stand-in voice above 39 % over 1330 frames (6 classes, chance 17 %; E and O kept one usable line each; `U` and `N`
  were mostly confused with `A`/`O`). Whether that is the profile method or the base model's odd vowels with a
  non-speech reference is not known.
- Python MFCC = AmikaCore Swift MFCC to 3.7e-13 on 7 frames.
- Motion job on the fake backend and a drawn stand-in: loop closure, face tracking (a known 2-6 px shift is recovered
  exactly), SSIM, encodes (ffprobe checks codec, `hvc1` tag, size and frame count), manifests, resume.

Not measured:

- anything on her voice: conversion of her model, its speed on the user's PC, similarity to her reference, quality
  compared with her GPU voice; lip-sync accuracy on her voice; mouth timing on a device;
- Wan 2.2 TI2V-5B: never run here (no GPU): its time and VRAM on the user's card, motion quality, whether 704 x 704
  works as well as its 1280 x 704 training size, how well clips return to the rest pose, face similarity on real
  output, Watch bytes of real clips against the 200 KB budget;
- packed-alpha playback and HEVC playback on a real iPhone and Watch (the player is the runtime piece's);
- the Windows wrapper `amika-studio.cmd` (not run).
