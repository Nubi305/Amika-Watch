# Amika Studio

The heavy, private jobs that run on the user's own computer, decisions D-27 (Amika fully alive) and D-32 (her real
voice files used on that computer only). Code: `amika-watch-bridge/studio/`.

The user's computer is an **Intel Mac** (D-61: a 2019 MacBook, 6-core Core i7, x86_64, 16 GB, macOS 15; no NVIDIA
GPU, no Windows PC, not Apple Silicon). What that means for each job:

| Job | On the user's Intel Mac | On an Apple Silicon Mac | What it needs |
| --- | --- | --- | --- |
| `voice`: her voice as ONNX on the CPU (Genie-TTS) | **Runs on an Intel Mac, slower than speech.** Measured on GitHub's Intel Mac runner with a stand-in voice model (numbers below): the conversion with the last PyTorch for Intel Macs (2.2.2) works; speaking takes 1.5 to 3.8 s per second of audio and about 5.4 GB. Not run on the user's own Mac. | Yes, CPU only (never tried). |
| `lines`: fixed lines made ahead of time in her own voice (D-69) | **Yes, same voice, same speed**: made once, in the background, then played from files. Tested with a fake voice only; not run on any Mac. | Same. | The `voice` job's result, about 6 GB of free memory while it runs. | Her voice files from an OpenAmika install (`--openamika`), 3 GB free disk, Apple's command line tools for one package. |
| `lipsync`: her vowel profile | **Yes in principle**: numpy only, seconds. Never run on a Mac. | Same. | Her vowels: from the CPU voice above (`--source fallback`), from her voice server if one is running, or from WAV files. |
| `motion`: the motion library (Wan 2.2 TI2V-5B) | **No. It cannot run on this Mac**, and no switch changes that: the model needs a 24 GB NVIDIA card or an Apple Silicon Mac with about 64 GB; MLX does not exist for Intel Macs, PyTorch has no current Intel Mac build, and a CPU with 16 GB cannot hold a 34 GB model. The job says so and downloads nothing. | Only with a lot of memory: the job asks for 64 GB. | Hardware the user does not have. |

Nothing here was run on the user's own Mac. The Mac evidence there is comes from GitHub's Intel Mac runner
(macos-15-intel: Core i7-8700B, 4 cores given, 14 GB), with a stand-in voice model, never her voice: the install of
the Intel voice venv (workflow "Studio on a Mac") and the voice measurement (workflow "Studio voice measured on an
Intel Mac", run 46971494324). The user's Mac has 6 cores and 16 GB: not measured. Apple Silicon figures below are
someone else's published numbers, labelled so, or "not measured".

### Her CPU voice on an Intel Mac, measured (run 46971494324; stand-in model, 4-core runner)

| | Genie (her kind of voice), Japanese | Genie, English | Kokoro ONNX, English |
| --- | --- | --- | --- |
| Load | 35.6 s | 80.6 s | 1.6 s |
| First sound of a two-sentence reply (3 replies) | 8.0 / 6.9 / 1.9 s | 24.2 / 3.9 / 5.2 s | 1.3 to 1.5 s |
| Seconds of computing per second of audio | 2.28 / 1.77 / 1.54 (mean 1.86) | 3.8 / 1.63 / 1.91 (mean 2.45) | 0.64 to 0.86 (mean 0.74) |
| Peak memory | 5.29 GB | 5.49 GB | 0.54 GB |

Converting the stand-in GPT-SoVITS v2ProPlus model to ONNX with torch 2.2.2: worked, 8.6 s, 0.56 GB. Kokoro's 8-bit
model was slower (mean 1.76) at 0.25 GB and is not used. The first reply after a load is the slowest each time.
What this decides (D-69): on an Intel Mac live Talk replies are spoken by Kokoro, and her own voice is for lines
made ahead of time (`amika-studio lines`, section 1b), with a switch for live replies for who accepts the wait.
Not measured: her real model (the stand-in is GPT-SoVITS's own base model with a synthetic reference clip), the
user's 6-core Mac, and Genie's 5.4 GB running beside the brain's model (gemma3:4b) on 16 GB.

Without the motion library Amika still moves: the apps use her layered stills (blink, mouth, breathing) and a clip is
only played when its manifest is there. Getting the motion library would take someone else's computer (a 64 GB Apple
Silicon Mac or a PC with a 24 GB NVIDIA card) run by the user with their private look: the user's decision; no paid
cloud service is proposed (R-001).

## Install on the user's Mac (Intel)

Once, in Terminal (Homebrew from https://brew.sh; Xcode is already installed for the apps, docs/BUILD_ON_MAC.md):

```
xcode-select --install          # only if Xcode's command line tools are missing: one voice package is compiled
brew install python@3.12 ffmpeg
cd amika-watch-bridge
python3.12 -m venv .venv && .venv/bin/pip install -r requirements.txt              # the Bridge's venv, if not made yet

python3.12 -m venv studio/.venv-voice                                              # for `voice` and `lipsync --source fallback`
studio/.venv-voice/bin/pip install -r studio/requirements-voice-intel-mac.txt
```

Python **3.12**, not 3.13: the last PyTorch for Intel Macs (2.2.2, January 2024) has no 3.13 build.
`requirements-voice-intel-mac.txt` pins genie-tts 2.0.2, torch 2.2.2, numpy 1.26.4 (torch 2.2 needs numpy 1.x),
soxr 1.2.0; genie-tts brings onnxruntime 1.22.1, whose macOS build is universal (Intel included). PyTorch is only
used once, to convert her model; speaking afterwards is onnxruntime alone. Checked on GitHub's Intel Mac runner: the set
installs, Genie's converter works with torch 2.2.2 on a stand-in model, and Genie speaks (table at the top: slower
than speech). Her own model's conversion is not tried; if it fails, the job stops with "Genie could not convert her
model" and nothing else is affected: Amika keeps her other voice paths.

There is no motion venv to make on this Mac.

### On an Apple Silicon Mac instead (not the user's)

```
brew install python@3.13 ffmpeg
python3.13 -m venv studio/.venv-voice  && studio/.venv-voice/bin/pip install -r studio/requirements-voice.txt
python3.13 -m venv studio/.venv-motion && studio/.venv-motion/bin/pip install -r studio/requirements-motion-mac.txt   # 64 GB Macs
```

## Running the jobs

```
./amika-studio voice   --openamika ~/OpenAmika             # her voice as ONNX on the CPU: the Bridge's fallback
./amika-studio lines                                       # her acknowledgments and hourly time lines, made ahead of time
./amika-studio lines --lines my-lines.txt                  # ... plus your own fixed lines, one per row
./amika-studio lipsync --source fallback                   # her vowel profile, spoken by that CPU voice
./amika-studio motion  --alive ../art/out/alive/layers     # the motion library: NOT on the user's Intel Mac
./amika-studio all     --openamika ... --source fallback --alive ...   # all three (stops at motion on an Intel Mac)
./amika-studio --dry-run all                               # every job end to end on stand-ins (what CI runs)
```

`./amika-studio` runs the jobs with `studio/.venv-motion` when it exists, else the Bridge's `.venv` (enough for
`voice`, `lipsync` and `--dry-run`); the voice job starts Genie in `studio/.venv-voice` by itself (`--voice-python`
names another python). `python -m studio ...` from `amika-watch-bridge/` does the same.

Where her voice files come from: OpenAmika's own `setup_tts.py` downloads them into
`vendor/tts-engine/Speakers/MekaHime_Amika` of its install. Whether OpenAmika itself runs on the Mac is still open
(D-52's feasibility study); the voice job only needs that folder to exist, not OpenAmika running. If OpenAmika's voice
server cannot run on the Mac at all, this CPU voice is the only way to hear her own voice there: the lead decides
whether the Bridge should then use it as her main voice (today it is a fallback only).

On a PC with an NVIDIA GPU (not the user's setup; kept working): `amika-studio.cmd`, `python -m venv`, and
`studio/requirements-motion.txt` (its header has the CUDA torch line) instead of the Mac file.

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

- **Checks**: the computer (`nvidia-smi`: GPU name, free VRAM, driver; on a Mac `sysctl`: chip and memory), free disk
  at every folder the job writes (folders on one disk add up). Every problem is listed at once and the job does not
  start. `--force-memory` (the same switch as `--force-vram`) starts anyway; `--dry-run` turns them into notes.
  `voice` and `lipsync` ask for no GPU and no particular memory.
- **Resume**: each job keeps `<out>/<job>/state.json`: each finished step with its settings and the SHA-256 of every
  file it wrote. A rerun skips a step only when its settings match and its files are intact. Files are written as
  `.part` and renamed; downloads resume with HTTP Range and are re-hashed. Ctrl+C prints how to resume.
- **Estimates**: measured on this computer only (the average of the steps this run timed). Before the first step finishes
  the estimate says "not measured yet" and may quote a published figure, labelled "Reference only (not measured here)".

## 1. Voice fallback (D-32)

`amika-studio voice` finds her voice where OpenAmika's `setup_tts.py` put it
(`vendor/tts-engine/Speakers/MekaHime_Amika`: `character.json`, the `.ckpt` GPT weights, the `.pth` SoVITS weights,
`references/emotions.json`), then:

1. checks both weight files against the size and SHA-256 in OpenAmika's own manifest (MekaHime/MekaHime_Amika
   revision a3934e5a). Genie's converter loads the `.pth` with `torch.load(weights_only=False)`, which can run code,
   so a file that does not match is refused unless the user passes `--allow-unpinned-voice` for a voice they trust;
2. downloads Genie's resource pack (High-Logic/Genie, 17 files, 411 MB, pinned). Three of its files are pickles
   (`polyphonic.pickle`, `engdict_cache.pickle`, `namedict_cache.pickle`) that genie_tts loads with `pickle.load`,
   which can run code like the `.pth` does: they are accepted only with the pinned SHA-256;
3. converts with Genie-TTS 2.0.2 (`genie_worker convert`) into `voice/onnx/`. Genie runs in `studio/.venv-voice`
   when that venv exists (the job prints which python it uses); without it the job stops and says how to make it;
4. copies her `neutral1` reference clip and its line and writes `voice/voice.json`;
5. measures on this computer: model load, time to first audio, real-time factor, and speaker similarity (cosine of Genie's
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

What the fallback does not cover: when OpenAmika is off altogether, Lite Amika answers on the iPhone or Watch in its
own on-device voice (Kokoro, docs/LITE.md); nothing on the Bridge speaks Lite's replies, so this voice is not used
then. (The brief's "Lite on the PC" has no Bridge-side reply path to attach it to.)

### 1b. Lines made ahead of time (D-69)

On an Intel Mac her CPU voice is too slow to talk with (table at the top), so `amika-studio lines` renders lines
whose words are known beforehand, once, into `voice/lines/<SHA-256 of the text>.wav` (24 kHz mono) with
`lines/index.json` (hashes and lengths only, no text). Built in, 52 lines: first her four short acknowledgments
("Mm.", "Hmm.", "Okay.", "Let me think.", and a Look's "Let me see."), which the presence piece asks for by these exact texts on every turn,
then the hourly time line for every hour in the two forms the iPhone uses, "It's 3pm." and "It's 15:00.". `--lines FILE` adds your own, one per row (a
greeting, the wind-down); `--language` says what language the lines are in (default English; her reference clip
keeps its own language).

The Bridge plays a made line when the hourly clip, or any piece that asks `ctx.state["premade_lines"]` (the
acknowledgments), asks for exactly that text (white space aside): no voice runs,
the answer is immediate. Any other text, e.g. "It's 3pm. You have 2 that need you: ...", goes to her voice server.
On an Intel Mac (B-lite) that is Kokoro: the clip comes back now, labelled `stock`, never `amika`, and her own voice
(the Bridge's Genie worker) then renders the same line in the background (bridge/own_voice.py; the answer says
`own_voice_pending` and `retry_after_s`). The iPhone asks again before the hour and gets her clip, labelled `amika`.
Presence clips made by a stock TTS are replaced the same way. Greetings and the wind-down are worded on the devices
and reach the Bridge only if an app asks `/hourly/clip` for them. `GET /voice/fallback` counts the lines made, how
often one was played, and (`own_lines`) the background renders: how many, their real-time factor, the last one's
length and render time. They are kept in memory only, at most 48, for 3 hours, and Delete All forgets them; none
starts while he talks to her.

What the job keeps to:

- one line at a time, through the same worker process the Bridge uses;
- never while a Talk turn runs: the Bridge keeps `voice/talk.busy` while it answers `/talk`, `/audio`, their
  streamed forms, or while a `/live` conversation is open. The job then stops its worker at once (a line in the
  making is dropped and made again later, the 5 GB go back to the conversation) and waits for a full minute without
  Talk before loading the voice again. After 15 minutes of waiting it stops; run it again later;
- memory: it does not start with less than 6 GiB available (`--force-memory` overrides) and stops between lines when
  macOS reports memory pressure;
- run it again any time: finished lines are kept; a changed voice makes them all again.

Tested with a fake voice worker (every rule above) on Linux. Not measured: the job on any Mac, how English lines
sound from her Japanese model, and its memory beside the brain's model on 16 GB.

A Chinese-language voice: Genie's optional RoBERTa model (`GenieData(Optional)/RoBERTa` in High-Logic/Genie) is not
pinned or fetched by this project; without it Genie feeds empty BERT features, which changes Chinese prosody. The job
says so when the voice is Chinese. Japanese and English do not use it.

Install: "Install on the Mac" above. The requirements file is pinned by version without `--hash` (one hashed line
makes pip demand hashes for every package, which is what broke the first version of this file); the genie-tts wheel's
SHA-256 is recorded in `studio/pins.py`. A worker that stops answering during the measurements is stopped after
5 minutes instead of blocking the job.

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

Sources: `--source server[:URL]` her voice server (the default, `http://127.0.0.1:8002`, Socket.IO
`tts_request_gateway` as the Bridge calls it, language `Japanese`: the lines are kana), `fallback[:DIR]` the CPU voice
`amika-studio voice` made (default `<out>/voice`; no voice server and no GPU needed: the choice on a Mac where
OpenAmika's voice server is not running), `files:DIR` her own recordings (`a.wav`, `a_2.wav`, ... `n.wav`),
`synthetic` the stand-in. A profile calibrated on the CPU voice fits the CPU voice best; how well it fits her GPU
voice is not measured. The runtime loads the profile as the private data asset `amika_lipsync_profile` (the alive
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

Per clip: **generate** (the rest image over a flat key colour, the clip's prompt, a fixed seed; the key is chroma
green unless the look itself has colours near it (green hair, eyes, clothes), in which case the candidate farthest
from the look's colours is used and the job says so; if none is far enough it warns that parts may turn transparent); **close the loop** (cut at
the frame after 60 % of the clip nearest the rest pose, smoothstep cross-fade of the last frames into it, first and last
frames exactly the rest image; `rest_seam` = the largest step between neighbouring frames in that tail, 0..1);
**measure** (the face is tracked by normalised cross-correlation and compared with the rest face by SSIM:
`face_similarity` min and mean; the tracked offset is `mouth_track`); **encode** per target (the key colour is taken
out of soft edge pixels first, so the packed-alpha colour half carries no green fringe).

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
by SHA-256), 704 x 704, 40 steps, guidance 5.0, 24 fps, 4k+1 frames. One pinned copy of the weights, two ways to run
it (`--backend auto` picks by the computer):

**On the user's Intel Mac: neither.** The job stops at its first check and says why (table at the top).

**On an Apple Silicon Mac: `mlx`**, through **mlx-gen 0.41.1** (MIT, PyPI; it runs the model with MLX, Apple's array
framework, and reads this same Diffusers repository). The studio starts mlx-gen's `mlxgen-generate-wan` once per clip
with the rest image as the first frame, offline (`HF_HUB_OFFLINE=1`) and pointed at a Hugging Face cache folder that
is only a link to the pinned copy, so mlx-gen uses the hashed files or stops; the weights are quantized to 8 bits as
they load (`--mlx-quantize`), `--low-ram` passes mlx-gen's low-memory mode. The studio then reads the video's frames
back with ffmpeg and carries on as for any backend.

- Written from mlx-gen 0.41.1's source (the CI job "Studio on a Mac" checks the flags against the installed tool's
  `--help`); **never run by this project** to generate anything.
  Whether mlx-gen accepts the linked cache folder, its speed, its memory, and the quality at 704 x 704: not measured.
- Memory, published by others, not verified here: a model card for an 8-bit MLX conversion says a **64 GB** Mac runs
  1280 x 704, 41 frames, 20 steps in about 15 min and "32 GB+ recommended" (no measurement given for 32 GB)
  (huggingface.co/Anes1032/Wan2.2-TI2V-5B-mlx-q8); mlx-gen's own 8-bit package reports 216 to 262 s for 17 frames at
  1280 x 704, 20 steps on an M5 Max with 128 GB, MLX peak about 54 GiB
  (huggingface.co/AbstractFramework/wan2.2-ti2v-5b-diffusers-8bit). The job therefore asks for 64 GiB and says so
  plainly on a smaller Mac; `--force-memory --low-ram --size 480` is the thing to try there, with no promise.
- Ten clips at 40 steps: by those figures, hours on a 64 GB Mac. The first clip measures the real time.
- Not chosen on a Mac: **diffusers on the Mac's GPU (PyTorch MPS)**. Community tests report it running out of memory
  on this model (about 75 GB peak; a run killed on an M3 Max), and PyTorch 2.15 only just fixed a 270 GiB peak in the
  Wan VAE decode (huggingface.co/blog/mps-pytorch-2-15); not verified here. **Blaizzy/mlx-video** (MIT) also runs
  TI2V-5B but is not on PyPI under that name (the PyPI package `mlx-video` is a different project) and its docs
  disagree on the module path.

**On a PC with an NVIDIA GPU: `wan22`**, through diffusers' `WanImageToVideoPipeline` with model CPU offload. Wan's own
table: a 5 s 720P clip takes about 525 s on an RTX 4090 with 22.8 GB peak VRAM (published, not measured here). The job
asks for 20 GiB of free VRAM with offload on and 22 GiB with `--no-offload` (neither measured; `--force-vram` to try
with less; close OpenAmika first: its LLM and voice use the GPU). The user has no such PC.

A rerun reuses a clip's frames only when the backend, seed, prompt, size, steps, guidance and quantization are all
the same.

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

Install: "Install on the Mac" above (`studio/requirements-motion-mac.txt`); on an NVIDIA PC the header of
`studio/requirements-motion.txt` (CUDA torch first). ffmpeg with libx265 and libx264 must be on PATH (Homebrew's has
both).

## Licences

| Part | Licence | Where it stays |
| --- | --- | --- |
| Genie-TTS 2.0.2 (PyPI, wheel SHA-256 pinned) | MIT | the voice venv |
| Genie resource pack (High-Logic/Genie rev 52b1727) | MIT (the repository's tag) | `~/AmikaStudio/voice/GenieData` |
| Her GPT-SoVITS model and reference clips (MekaHime) | personal use: no redistribution, no training other models | her OpenAmika install and `~/AmikaStudio/voice` only |
| Wan 2.2 TI2V-5B weights | Apache-2.0 | `~/AmikaStudio/models` |
| mlx-gen 0.41.1 (PyPI) and MLX | MIT | the motion venv on the Mac |
| diffusers, transformers, accelerate | Apache-2.0 | the motion venv on an NVIDIA PC |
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
- The Mac path, on Linux with stand-ins: the preflight on a faked Apple Silicon Mac (16, 64, 128 GiB), the mlx
  backend against a fake `mlxgen-generate-wan` (the command line, offline mode, the linked cache, frames read back
  from a real H.264 file), the whole motion job through it.
- The Intel Mac pins (`requirements-voice-intel-mac.txt`) install and import together on Linux x86_64 with Python
  3.12 (torch 2.2.2, numpy 1.26.4, onnxruntime 1.22.1, onnx 1.23.2, pyopenjtalk-plus, jieba_fast compiled); each
  except jieba_fast has an Intel macOS wheel for Python 3.12 on PyPI.
- Packages: both voice and NVIDIA motion requirements files resolve with pip on Linux; every package of the voice
  file except `jieba_fast` (compiled on install on every platform) and mlx, torch, opencv, av for the Mac motion file
  have Apple Silicon wheels for Python 3.13 on PyPI (pip `--platform macosx_15_0_arm64`, 2026-12-02).

Not measured:

- **anything on the user's own Mac**, and anything on an Apple Silicon Mac (mlx-gen has not generated a single
  frame for this project). On GitHub's Intel Mac runner, with a stand-in voice: measured (table at the top);
- `amika-studio lines` on any Mac; Genie's memory beside the brain's model on a 16 GB Mac;
- anything on her voice: conversion of her model, its speed on the user's Mac, similarity to her reference, quality
  compared with her GPU voice; lip-sync accuracy on her voice; mouth timing on a device;
- Wan 2.2 TI2V-5B: never run here (no GPU, no Mac): its time and memory, motion quality, whether 704 x 704
  works as well as its 1280 x 704 training size, how well clips return to the rest pose, face similarity on real
  output, Watch bytes of real clips against the 200 KB budget;
- packed-alpha playback and HEVC playback on a real iPhone and Watch (the player is the runtime piece's);
- the Windows wrapper `amika-studio.cmd` (not run); the key-colour choice and edge clean-up on real model output
  (tested on drawn shapes only).
