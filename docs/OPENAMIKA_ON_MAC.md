# OpenAmika on the user's Mac laptop

Study by a research agent, 2026-12-02, reading OpenAmika at commit eaf2a641 (zeekk0/openamika). Nothing was run on a Mac;
see "Verified vs not measured" at the end. The user has a Mac laptop and no Windows PC (D-52); spec 17.4 ("Windows +
NVIDIA only") and the header of docs/OPENAMIKA_API.md are out of date.

## Short answer
- OpenAmika very probably runs on an Apple Silicon Mac: its setup scripts and voice server already have Apple Silicon
  paths, 205 of its 209 Python pins have macOS 14 arm64 wheels (checked), and no code is CUDA-only. Its authors call
  macOS untested.
- The limit is memory: OpenAmika's own parts need an estimated 7-9 GB, and its persona only holds on a 26B+ language
  model (another ~16-19 GB). Real OpenAmika needs a Mac with 32 GB or more (36/48 GB comfortable).
- 16-24 GB Mac (the likely case): **B-hybrid**: OpenAmika's own voice server (her exact voice) plus the project's
  OpenAmika-protocol brain (from testkit/openamika_standin) on Ollama with a small model and persistent memory.
- 8 GB Mac: **B-lite** (small Ollama model + Kokoro voice, not her voice). Intel Mac: OpenAmika's torch pins have no
  Intel-Mac wheels (vendor/tts-engine/README.md:342-345), so B-lite only.
- The Bridge, Watch and iPhone don't change between A and B: same protocol, same ports.

## Findings (component | needs | macOS status | evidence)
| Component | Needs | macOS | Evidence |
|---|---|---|---|
| Platform | Windows + NVIDIA 8 GB | "Linux / macOS: untested", paths exist | README.md:15, 209; vendor/tts-engine/README.md:24-25 |
| Core setup | Python 3.11, envs brain/speech/embed | has a "mac" device (PyPI torch 2.10.0) | scripts/setup_core.py:82, 466, 831; **bug**: settings.json is rewritten only for "cpu" (657-660), so a Mac keeps speech "cuda:0" and embedder "cuda"/fp16 |
| Voice setup | Python 3.11/3.12, macOS 14+, arm64 | explicit Mac path with preflight | scripts/setup_tts.py:89, 122, 595-636 |
| Launcher | one console | Windows bits guarded by os.name; POSIX branches | launch.py:101, 194, 354, 430-436 |
| LLM | default OpenRouter (**paid**, breaks R-001); free: Ollama, any OpenAI-compatible local server | Ollama runs on Apple Silicon | brain/f_ollama.py:26-28, brain/f_compat.py; 27B floor README.md:232-236; ~8,000-token Chinese prompts |
| STT | SenseVoiceSmall (funasr), 0.94 GB | CPU fallback, accepts "mps" (read in funasr 1.4.29) | speech/api.py:171, 179 |
| Memory embedder | bge-m3, 2.3 GB | set device cpu / fp32 by hand | brain/embed_server.py:85-87, 223 |
| TTS (her voice) | GPT-SoVITS (MekaHime build), torch 2.9.1, numpy 1.26.4 | "auto" = cuda > mps > cpu | vendor/tts-engine/main.py:954-969; upstream lists Apple silicon as tested |
| Her voice + Live2D files | Hugging Face MekaHime/MekaHime_Amika, 473 MB | platform-neutral; public, not gated; personal-use license (setup asks for "yes") | scripts/MekaHime_Amika.manifest.json |
| Live2D web UI | browser page | nothing OS-specific found; not measured on a Mac | ui/live2d-engine.js |
| Desktop pet | pywebview + Win32 | Windows only, optional | pet.py:186-331 |
| Vision | Qwen3-VL-2B | skipped without CUDA; not needed (the Bridge has its own vision route) | vision/vlm_service.py:121 |
| Memory/persona | plain files | platform-neutral | memory_f/, brain/*.txt |
| CUDA-only libraries | none found (no flash-attn, xformers, bitsandbytes, TensorRT, onnxruntime-gpu) | no blocker | grep |

## Memory (estimates from file sizes and OpenAmika's own figures; not measured on a Mac)
STT ~1.2-1.5 GB; embedder ~2.5-3 GB; voice server ~3-4 GB at fp32; processes ~0.5 GB: OpenAmika's own parts ~7-9 GB.
macOS ~4-6 GB. Language model: gemma4:26b QAT ~16 GB + ~1.5 GB context; an 8B at 4-bit ~5 GB; a 4B ~3 GB.
8 GB Mac: B-lite only. 16 GB: B-hybrid (~10 GB). 32 GB: real OpenAmika on paper (~30 GB), tight; 36/48 GB comfortable.
Speed on a Mac: not measured anywhere; a 26B model re-reading 8,000-token prompts may take tens of seconds per turn.

## Recommendation
Ship **B-hybrid** as the default Mac route; document **A** (real OpenAmika) as the upgrade for 32 GB+.
- B-hybrid keeps: her exact voice, her emotion tags, her character in a shorter form, the Watch/iPhone talk loop,
  free and fully local. Loses vs A: OpenAmika's evidence-memory recall (bge-m3), the surface/deep/reflection tiers, her
  speaking first when it is quiet, the browser Live2D stage (the apps draw their own avatar), tools, messengers.
- A needs only configuration (no source patches by reading): setup_core.py without --cpu (the Mac path uses PyPI;
  "--cpu" asks the PyTorch index for +cpu wheels that likely don't exist for macOS: not checked), speech and embedder
  set to cpu/fp32 in settings.json, the voice server with "--device cpu" first (then try mps), Ollama with a 26B
  model, brain/.env without an OpenRouter key (R-001). Risk: untested by its authors on macOS; slow on a laptop.
- Not recommended: real OpenAmika with a small model on 16 GB (her authors say she breaks character and format);
  OpenRouter's free tier (an account, her text in a cloud, daily limits).

## Built: amika-brain (route B)
`amika-brain/` is route B as a program (`amika-brain/README.md` has the setup): `python -m amika_brain` serves
OpenAmika's brain (:5202), speech gateway (:53000) and, for B-lite, voice (:8002) protocols on 127.0.0.1, so the
Bridge's `OPENAMIKA_MODE=live` works unchanged. `python -m amika_brain --check` says what is ready on this Mac.
- Mind: Ollama's native /api/chat on this Mac only (num_ctx set, keep_alive 30m, on an Intel Mac -1 (D-71), thinking off), model by memory:
  8 GB `gemma3:4b`, 16 GB `qwen3:8b`, 24 GB and up `gemma3:12b`; at 32 GB+ `--check` also points to Option A.
  Tags not checked against Ollama's library (not reachable from the build machine).
- Persona: a 1,200-word English distillation of OpenAmika's persona texts, committed under OpenAmika's MIT licence
  (its LICENSE allows adapting them; the character stays MekaHime's: `amika-brain/NOTICE`). Reply format
  `[register_emotion]"sentence"` and the 69-key voice map are OpenAmika's.
- Memory: SQLite in `~/Library/Application Support/AmikaBrain/`; the app's Delete All wipes it (OpenAmika's wipe
  route).
- Voice: `auto` uses OpenAmika's voice server when it answers on :8002 at start (B-hybrid, her voice), else Kokoro.
  Ears: faster-whisper small.en (SenseVoice not built: English only).
- Start at login: `amika-brain/com.amika.brain.plist` (a launchd template).
- Tested on Linux only (127 tests with a fake Ollama; a simulated talk loop with the stand-in's models, 6/6). Nothing
  run on a Mac: not measured.

## Intel Mac (the user's laptop, D-61): B-lite, CPU only
Checked 2026-12-02 (PyPI's file lists, Ollama's and GitHub's own pages); details and numbers in `amika-brain/README.md`.
- Ollama on an Intel Mac runs models on the CPU only, on macOS 14 or newer (Ollama docs/macos.mdx: "Apple M series
  (CPU and GPU support) or x86 (CPU only)"). The AMD graphics card is not used.
- PyTorch's last macOS x86_64 build is 2.2.2 (PyPI; 2.15.0 is arm64 only): no OpenAmika voice server, no `kokoro`
  package. ONNX Runtime's last macOS x86_64 build is 1.23.2 (macOS 13+). CTranslate2 4.9.1 and PyAV 19.0.2 have
  macOS x86_64 builds, so faster-whisper installs.
- So amika-brain on an Intel Mac: `gemma3:4b` with a 4096-token window; a prompt ordered so that Ollama reads her
  persona once (at start) and then only what is new each turn; no idle fact-finding by the model; faster-whisper
  base.en for her ears; Kokoro-82M through ONNX Runtime for her voice (`requirements-voice-intel.txt`, no PyTorch): a
  stock voice, not hers.
- Measured on GitHub's `macos-15-intel` runner (i7-8700B, 4 logical CPUs, 14 GB; run 46958678644; not his Mac):
  `gemma3:4b` reads 17 tokens/s and writes 8.7; reading her persona takes 106 s once; after that her first word comes
  in 5.7 s (median) and a short reply is whole in 8.2 s (worst 11.6 s). `qwen3:8b`: 34 s a reply. `gemma3:1b`: 6.4 s
  but weaker character. Kokoro makes speech in 0.77 of its length; base.en hears a 2.2 s clip in 0.8 s. A spoken turn
  is about 11 s there, over the Bridge's `TALK_TIMEOUT_S` of 10: set it to 20 on an Intel Mac. Full table:
  `amika-brain/README.md`, "Measured".
- Run 46999575919 on the same runner (2026-12-03). Started after her brain, gemma3:4b was warm in 104.9 s: load
  34.2 s, persona 70.2 s for 1748 tokens (40.2 ms per token; 34 to 80 ms across that run's rows, why is not known).
  Talks while she warmed were answered at once ("I'm still waking up"). Once ready, whole replies took 7.0 to 12.5 s.
  Turns after the warm-up read for 4 to 11 s and did not read her persona again. Table: `amika-brain/README.md`,
  "Measured".
- Run 47012242010 on the same runner (2026-12-03), with keep_alive -1 sent as a number and 4 threads: she was ready
  172.5 s after her brain started, and Talks once ready took 7.6 to 10.1 s. On one model (B-lite), the Bridge's mail
  sorting and journal calls between her Talks did not make her read her persona again with OLLAMA_NUM_PARALLEL 1:
  llama-server keeps her conversation in its prompt cache and restores it in about 60 ms. Two slots cost 737 MB more
  memory for no gain that one run can show, so B-lite uses one. Table: `amika-brain/README.md`, "Measured".
- Run 47021183940: with Talk first (the Bridge holds back and cancels its own mail sorting and journal while a Talk
  is answered), a Talk sent 2 s into mail sorting had her first word in 3.73 s, against 9.52 s without it. Mail
  sorting was asked again and finished 1.3 s later than it would have.
- Run 47055945729: her next Talk right after her idle fact-finding call had her first word in 6.6 to 7.6 s when that
  call was asked without her persona (5.5 to 5.7 s after a plain Talk), and 7.4, 10.4 and 13.5 s when it began with
  her persona: llama-server then reused the slot and wrote over the conversation. Her fact-finding is asked without it.
- Run 47074084807: giving her history exactly as each message was sent (with its context block) instead of his plain
  words cut what a Talk read from about 176 to 146 tokens (first word median 4.80 s against 5.44 s), but the Talk
  after the history window drops read 460 tokens (11.5 to 12.1 s against 5.9 to 7.1 s), and over a window it was
  slower. Her held-out character score was within the noise (character run 47074107463). It stays off.
- Run 47093047196: her moment block in fewer tokens (295 to 194 for a typical Watch Talk: shorter labels, the
  Bridge's line in fewer words) brought her first word from 10.3 s to 7.5 s (median) and what a Talk reads from 345
  to 245 tokens. Her held-out character score stayed within the noise (character run 47083964583). It ships.
- Her own voice on an Intel Mac (D-63): Genie, her GPT-SoVITS model as ONNX on the CPU. amika-brain's `voice: auto`
  takes OpenAmika's voice server if it answers, else Genie if the studio has converted her voice
  (`FALLBACK_VOICE_DIR`, the studio's voice venv), else Kokoro, else text; it speaks through the studio's worker.
  Tested against the studio's fake worker.
- D-69 amends that order on an Intel Mac: live replies take Kokoro before Genie (`own_voice_live` is off there; the
  studio's run 46971494324 on the Intel runner: Genie 1.5 to 3.8 times slower than speech, Kokoro 0.74). Her own
  voice stays for lines made ahead of time; `own_voice_live: true` uses it live too.
- D-65: asked sincerely whether she is an AI she says yes, by rule (`amika_brain/honesty.py`; the same rule in
  AmikaCore for Lite), whatever the model wrote.
- The judge: workflow "Intel Mac" on GitHub's `macos-15-intel` runner installs that set, runs amika-brain's tests and
  times the candidate models, her voice and her ears (nightly and by hand, never on a push). It is the nearest
  machine to his there is, and not his.

## When the laptop sleeps
Bridge, brain and voice stop; the Watch and iPhone fall back to Lite Amika; hourly clips must be pre-rendered while
the Mac is awake. After wake, Ollama may have unloaded the model (keep_alive 30 min; on an Intel Mac it stays loaded, D-71): the first reply
is slow (not measured). On the charger: System Settings > Battery > Options > "Prevent automatic sleeping on power adapter when the
display is off", or `caffeinate -s`.

## Verified vs not measured
Verified: the clone at eaf2a641 and every path/line above; macOS 14 arm64 / Python 3.11 wheels for 205 of 209 pins
(the 5 source-only packages need no compiler by reading their sdists); upstream GPT-SoVITS TTS.py matches OpenAmika's
pinned SHA-256; funasr's CPU fallback (read in the wheel); the voice repository is public and not gated today.
Read only: OpenAmika's VRAM/model figures and 27B floor; upstream's Apple silicon claim; that --cpu fails on a Mac.
Not measured: anything running on macOS (setup, launcher, gateway, embedder, voice server), MPS correctness and voice
quality, all memory and latency on Apple Silicon, the Live2D page in a Mac browser, Ollama tags and sizes.
