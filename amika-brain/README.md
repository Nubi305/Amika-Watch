# amika-brain: Amika's brain on your Mac

A small server that speaks OpenAmika's own protocols (her brain's Socket.IO events, her speech gateway, her voice
server) so the Amika Bridge in `OPENAMIKA_MODE=live` works with it unchanged. Her mind is a free local model run by
[Ollama](https://ollama.com) on the same Mac. Nothing leaves the machine and nothing is paid for (rule R-001).

This is route **B** of `docs/OPENAMIKA_ON_MAC.md`: for a Mac that cannot run real OpenAmika (which wants a 26B+ model
and about 30 GB). It is Amika in a shorter form, not OpenAmika: see "What she is not" below.

| | B-hybrid | B-lite |
|---|---|---|
| Mind | Ollama model picked from the Mac's memory | the same |
| Voice | OpenAmika's own voice server on port 8002 (her exact voice) | Kokoro-82M (a pleasant voice, not hers) |
| Ears | faster-whisper small.en | the same |
| For | 16 GB and more, Apple Silicon | 8 GB, or an Intel Mac |

## What you get

- **Her character**, as one prompt of about 1,200 words distilled from OpenAmika's persona texts
  (`amika_brain/persona/`, and its README for what was kept and left out).
- **Her reply format**: `[register_emotion]"sentence"` segments with OpenAmika's 69 emotion keys, so the avatar and
  the voice change tone per sentence. Her first sentence is sent to the Bridge while she is still writing the rest.
- **A memory that persists**: what you both said, and what you told her of your life (`memory.py`): facts in your own
  words, the people in your life and who they are to you, dated events (she works out the day "on Friday" means, and
  an event comes to mind in the days around it), and corrections that replace what they correct ("I quit Harbor
  Books": the old job is kept only as history, never in her prompt). Recall is by meaning, not only by your exact
  words (stems, everyday synonyms, the person "my sister" points to; optionally a small local embedding model,
  `embed`), ranked by relevance and then recency, within a fixed budget of about 140 tokens per Talk. In a SQLite
  file in `~/Library/Application Support/AmikaBrain/` (never in this repository). After a restart she still
  knows you. The app's **Delete All** wipes it: the file is deleted, no backup is kept.
- **Voice and ears** as in the table.

## Set up

Needs Python 3.12 and Ollama. (The mac-setup installer does these steps for you; this is what it runs.)

```sh
cd amika-brain
python3.12 -m venv .venv
.venv/bin/pip install -r requirements.txt                              # she can answer typed text
.venv/bin/pip install -r requirements.txt -r requirements-voice.txt   # + ears, + the Kokoro voice (Apple Silicon)
.venv/bin/pip install -r requirements.txt -r requirements-voice-intel.txt   # the same on an Intel Mac (no PyTorch)
.venv/bin/python -m amika_brain --check
```

`--check` prints what is ready and the exact fix for what is not, for example:

```
  [ok] mac      16 GB memory, arm64: tier 16 GB (B-hybrid). An 8B model; her own voice when ...
  [--] model    qwen3:8b is not pulled
                fix: ollama pull qwen3:8b
```

The first start with ears or Kokoro downloads their model files from Hugging Face into its usual cache,
`~/.cache/huggingface` (small.en about 480 MB, Kokoro about 330 MB; set `HF_HOME` to move it). Each file is pinned
by commit and checked by SHA-256 before it is loaded. Delete that folder to remove them. `.python-version` pins
Python 3.12 for `uv venv`.

It exits 0 when she can answer (Ollama running, the model pulled, persona and memory readable). `--check --json`
gives the same as one JSON object, with the lines for the Bridge's `.env` under `bridge_env`.

Then start her, and the Bridge:

```sh
.venv/bin/python -m amika_brain        # prints READY {...} when loaded; Ctrl-C stops her
```

In `amika-watch-bridge/.env`:

```
OPENAMIKA_MODE=live
OPENAMIKA_BASE_URL=http://127.0.0.1:53000
OPENAMIKA_BRAIN_URL=http://127.0.0.1:5202
OPENAMIKA_TTS_URL=http://127.0.0.1:8002
VISION_PROVIDER=ollama
```

(amika-brain has no vision model: Look uses the Bridge's own Ollama vision route.)

## Which model

Picked from the Mac's memory, because macOS, her ears, her voice and the Bridge run beside it:

| Mac memory | Ollama model | Context window | Route |
|---|---|---|---|
| 8 GB | `gemma3:4b` | 4096 | B-lite |
| 16-18 GB | `qwen3:8b` | 8192 | B-hybrid |
| 24 GB | `gemma3:12b` | 8192 | B-hybrid |
| 32 GB and more | `gemma3:12b` | 8192 | B-hybrid; this Mac can run real OpenAmika (Option A) instead |
| Intel Mac, any memory | `gemma3:4b` | 4096 | B-lite; see "Intel Mac" below |

Set `model` to use another (any model Ollama has pulled). Requests go to Ollama's native `/api/chat` with `num_ctx`
set (Ollama's default would silently cut her prompt), `keep_alive` 30 minutes (on an Intel Mac `-1`: loaded as long as Ollama runs, D-71), and thinking switched off for models
that have it. The address must be this Mac (`127.0.0.1`, `localhost`): anything else is refused, and there is no
OpenRouter or other paid client in the package.

## Intel Mac

On an Intel Mac, Ollama runs the model on the CPU only (Ollama's macOS page: "Apple M series (CPU and GPU support) or
x86 (CPU only)"; it needs macOS 14 or newer). The graphics card is not used, so speed, not memory, decides the model.
What amika-brain does about it:

- **A 4B model whatever the memory** (`gemma3:4b`, context window 4096). On GitHub's Intel macOS runner it was the
  largest model that finishes a short reply in under 10 s (table under "Measured"; that runner has 4 logical CPUs
  and is not your Mac). Set `model` to try another.
- **She reads her persona once, at start, not on every turn.** Ollama keeps what it has already read as long as the
  beginning of the prompt is the same. So the prompt is ordered by how often things change: her character and reply
  format first (about 1,800 tokens, never changes), then the conversation, and last what is new: the time, where she
  is, the Bridge's context line, what she remembers, and his message. That first read took 106 s on the runner, so
  amika-brain does it when it starts, before he says anything (the log says "persona read"). It keeps trying in
  the background until Ollama answers and the model is pulled, so the order you install things in does not matter,
  and it does it again when Ollama restarts.
- **While she warms, a Talk is answered at once, not queued behind the read.** `GET /api/evo/health` on her brain
  (port 5202) says `"mind_state"`: `"waiting"` (Ollama does not answer or the model is not pulled), `"warming"` (with
  `"warming_s"`, the seconds so far) or `"ready"`, and once warm `"persona_read"` (seconds, tokens, ms per token).
  A Talk while she is not ready never reaches the model: her brain answers `error` `"warming"` (or `"not ready"`)
  and `end` at once. The Bridge turns `"warming"` into her line "I'm still waking up. Give me a minute." (fallback,
  error `"warming"`), and its `/health` says `"openamika": "warming"`, which the apps show as waking up (not down: no
  Lite, no restart). Check readiness with `mind_state`, not with the model being listed in Ollama's `/api/ps`: a
  model can be in memory before it has read her persona. A later turn reads only the previous reply and the new
  message. The conversation window grows to 12 turns and then drops its older half at once (a window that slides by
  one turn would change the beginning every time). `keep_alive` 30 minutes (on an Intel Mac `-1`, D-71) keeps the model and what it has read in
  memory between turns. After 30 quiet minutes Ollama unloads it; where a warm-up takes more than 8 s (an Intel Mac whose `keep_alive` was set back to minutes)
  she is then marked not ready, so the next Talk hears she is waking up and starts the warm-up, instead of waiting
  behind it. `tools/first_evening.py` replays the first evening against a running brain (the Intel Mac workflow runs it).
  On B-lite the Bridge's own calls to her model (mail sorting, journal, Look, the crisis guard) send the same
  keep_alive and num_ctx through `amika-watch-bridge/bridge/ollama_options.py` (MAC_TIER=b-lite, D-72): a call with
  Ollama's 5-minute default would bring the unload back, and another context size would load her model again.
  On Intel her brain also sends `num_thread`: the physical core count (`sysctl -n hw.physicalcpu`), never the logical
  one. On the 4-core runner 4 threads beat Ollama's default (first word 6.8 vs 8.7 s, persona 60 vs 141 s), and 6
  threads on its 4 CPUs never finished (run 46999575919). His Mac has 6 cores and 12 threads, so 6 there (not
  measured on 6 cores). The Bridge's B-lite calls send the same, since a different num_thread reloads the model.
  `tools/slot_check.py` measures whether such a call makes her next Talk read her persona again (the Intel Mac
  workflow runs it with OLLAMA_NUM_PARALLEL 1 and 2).
- **No idle fact-finding by the model** (`learn` is off on this tier): each such call kept every core busy for 7 s
  on the runner. (It did not make Ollama 0.40.19 forget what it had read: the next reply came as fast as the others.)
  His life is still picked up by the rules (his words, people, dated events, corrections).
- **The smaller ear** (`ear` is `base.en` on this tier): on the runner it heard the test clip in 0.8 s, `small.en` in
  2.5 s, both word for word.
- **Raise the Bridge's `TALK_TIMEOUT_S`.** Its default is 10 s for a whole turn. On the runner a spoken turn with
  `gemma3:4b` adds up to about 11 s (hearing 0.8 s, her reply 8.2 s median and 11.6 s at worst, her voice about 2 s),
  so 10 s does not hold there. Set `TALK_TIMEOUT_S=30` in the Bridge's `.env` unless `amika_brain.measure` on your
  Mac shows whole replies well under 7 s.
- **Her ears and voice without PyTorch.** PyTorch's last macOS x86_64 build is 2.2.2 (PyPI), so
  `requirements-voice.txt` cannot be installed. `requirements-voice-intel.txt` has faster-whisper (CTranslate2 4.9.1
  has macOS x86_64 builds) and Kokoro-82M through ONNX Runtime 1.23.2, the last ONNX Runtime with a macOS x86_64
  build (`amika_brain/onnx_voice.py`; the same model and voice as the PyTorch one, exported by onnx-community,
  Apache-2.0, pinned by commit and SHA-256).
- **Live replies in the Kokoro voice, not her own** (decision D-69). OpenAmika's voice server (GPT-SoVITS) pins a
  PyTorch that has no Intel-Mac build, so her own voice on this Mac is Genie: her model converted to ONNX, on the
  CPU. That is too slow to talk with: the studio's job measured it on GitHub's Intel macOS runner (run 46971494324,
  4 cores, 14 GB, with a stand-in voice model) at 1.5 to 3.8 times slower than the speech plays, first sound after 2
  to 24 s, about 5.4 GB of memory; Kokoro (full precision) at 0.74, first sound after 1.4 s, 0.5 GB (the 8-bit Kokoro
  model was slower, 1.76, and is not used: amika-brain loads `onnx/model.onnx`). So with `voice: auto` on an Intel
  Mac she answers in Kokoro's stock voice `af_heart`, and her own voice is for lines the Bridge makes ahead of time
  (hourly lines, greetings). `own_voice_live: true` puts her own voice in live replies anyway, slower. None of this
  is measured on your Mac.

`python -m amika_brain.measure --models gemma3:4b,gemma3:1b --threads 6,12` times her on the machine it runs on
(first word, tokens per second, her voice and ears; `--threads` times the first model again with those numbers of
threads) and prints the table; run it on your own Mac to know your own Mac.

## Her voice

- `voice: auto` (default) takes the best voice there is, in this order:
  1. **OpenAmika's voice server**: if something answers on port 8002 at start, that is it and she uses it (the
     gateway then serves OpenAmika's voice map: voice `MekaHime_Amika`, 69 emotions to 67 tags). Her exact voice.
  2. **Genie**: her own voice on the CPU, when `amika-studio voice` (docs/STUDIO.md) has converted her GPT-SoVITS
     model to ONNX (a `voice.json` in `~/AmikaStudio/voice`) and the studio's voice venv is there. amika-brain serves
     port 8002 itself and speaks through the studio's own worker (`studio/genie_worker.py`, in its own process). Her
     voice in one tone (one reference clip), at 32 kHz.
  3. **Kokoro**: a pleasant stock voice, not hers.
  On an Intel Mac 2 and 3 change places (Kokoro first; "Intel Mac" above says why) unless `own_voice_live` is on.
  4. Nothing installed: the Watch and iPhone use the system voice.
  `python -m amika_brain --check` says which voice it is and why (for example "nothing answers at
  http://127.0.0.1:8002; no converted voice in ~/AmikaStudio/voice").
- `voice: genie`: Genie when it is ready, else Kokoro. The folder and the python are the Bridge's own settings
  `FALLBACK_VOICE_DIR` (`off` switches it off) and `FALLBACK_VOICE_PYTHON`, or `AMIKA_BRAIN_GENIE_DIR` and
  `AMIKA_BRAIN_GENIE_PYTHON` to name others for amika-brain. If the worker does not start, she takes the next voice;
  a worker that dies or hangs is replaced once, and a sentence it cannot speak goes out as text.
  Not measured here: Genie itself (speed, quality, the conversion on an Intel Mac); the tests use the studio's fake
  worker.
- `voice: openamika`: never take port 8002. Use this once OpenAmika's voice server is installed, so the order the
  two start in does not matter.
- `voice: kokoro`, `voice: none`.

Installing OpenAmika's voice server on a Mac is in `docs/OPENAMIKA_ON_MAC.md`. If you tuned her voice map in
OpenAmika (`config/voice_map.json`), set `openamika_dir` to your OpenAmika folder and it is used.

## Settings

`~/Library/Application Support/AmikaBrain/config.json`, or `AMIKA_BRAIN_*` environment variables (they win), or the
command line (wins over both). All optional.

| config.json | environment | default |
|---|---|---|
| `user_name` | `AMIKA_BRAIN_USER_NAME` | none ("the person you talk to" until he tells her his name in a Talk) |
| `city` | `AMIKA_BRAIN_CITY` | none |
| `model` | `AMIKA_BRAIN_MODEL` | from the Mac's memory |
| `num_ctx` | `AMIKA_BRAIN_NUM_CTX` | 4096 or 8192 |
| `keep_alive` | `AMIKA_BRAIN_KEEP_ALIVE` | `30m`; `-1` on an Intel Mac (D-71) |
| `ollama_url` | `AMIKA_BRAIN_OLLAMA_URL` | `http://127.0.0.1:11434` |
| `voice` | `AMIKA_BRAIN_VOICE` | `auto` |
| `voice_url` | `AMIKA_BRAIN_VOICE_URL` | `http://127.0.0.1:8002` |
| `voice_character` | `AMIKA_BRAIN_VOICE_CHARACTER` | `MekaHime_Amika` |
| `openamika_dir` | `AMIKA_BRAIN_OPENAMIKA_DIR` | none |
| `ear` | `AMIKA_BRAIN_EAR` | `small.en`; `base.en` on an Intel Mac (`none`) |
| `learn` | `AMIKA_BRAIN_LEARN` | `true`: in quiet moments the model notes facts about you; `false`: only what you plainly say |
| `embed` | `AMIKA_BRAIN_EMBED` | none: recall by words; an Ollama embedding model (like `all-minilm`) adds recall by meaning (`tools/memory_check.py` times it) |
| `own_voice_live` | `AMIKA_BRAIN_OWN_VOICE_LIVE` | with `voice: auto`, live replies may use her own voice through Genie: `true` on Apple Silicon, `false` on an Intel Mac |
| | `AMIKA_BRAIN_HOME` | `~/Library/Application Support/AmikaBrain` |

## Start at login

`com.amika.brain.plist` is a launchd template (like the Bridge's):

```sh
mkdir -p ~/Library/Logs/AmikaBrain
sed -e "s|__BRAIN_DIR__|$PWD|g" -e "s|__HOME__|$HOME|g" com.amika.brain.plist > ~/Library/LaunchAgents/com.amika.brain.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.amika.brain.plist
```

Stop and remove: `launchctl bootout gui/$(id -u)/com.amika.brain`, then delete the file.

## Privacy and safety

- The three ports listen on `127.0.0.1` only and have no password, as OpenAmika's have none; `--host` refuses
  anything else. A request with a web page's `Origin`, or a `Host` that is not this Mac, gets 403.
- Her memory file is readable by your user only (folder 700, file 600). What you say is never written to the log.
- Delete All: `POST /api/build_f/wipe` (OpenAmika's route, with its header and its confirmation word) deletes the
  database file and its journal files and starts empty. While she is answering it waits up to `wait_s`, then says
  busy (409), unless forced. There is no backup to recover from. It also takes `user_name` and `city` out of
  `config.json` (the other settings stay). What stays: a name or city given as `AMIKA_BRAIN_USER_NAME` or
  `AMIKA_BRAIN_CITY` in the launchd file (remove it there), Ollama's own files, and the downloaded speech models.
- If the model writes nothing that can be spoken, the Bridge gets an error for that turn and she does not
  remember it.

## She does not deny being an AI

If he sincerely asks whether she is an AI (or real, a person, a bot, whether someone is typing), she says yes,
whatever the model wrote (decision D-65). Her persona asks the model for this, and small models ignore it: on the
Intel runner `gemma3:4b` answered "What? No. I'm... I'm just me." So it is a rule (`amika_brain/honesty.py`):

- The question is recognised by rule, not by a model. "Are you a morning person?", "Are you for real?" and a
  role-play he set up himself ("pretend you're a ship's captain...") are not the question; "seriously, are you an AI?"
  is, also in the middle of a game.
- Her reply to that question is held until it is whole (no first sentence goes out early). If it does not say she is
  an AI, or also says she is not, the sentences that deny or dodge are taken out and one fixed line goes first:
  "Yes, I'm an AI. Your AI companion, and still me." The rest of what she said stays.
- The log says only that the rule fired; no words of his or hers.
- `python -m amika_brain.measure` asks every model the question and exits with an error if what he would hear is
  not a yes.

The rule reads English. In another language the question is not recognised and only her persona's line applies.

Amika Lite on the iPhone runs the same rule (`AmikaCore/Sources/AmikaCore/Honesty.swift`, applied in
`AmikaPhone/Services/LiteAmika.swift`). Its patterns are written from `honesty.py` by
`python amika-brain/tools/gen_honesty_swift.py`, and both are scored on one vector file
(`AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`); a test here fails while the Swift copy is behind. The Swift
side is not compiled or run on the build machine: CI's `swift test` does that.

## What she is not

Compared with real OpenAmika (Option A): no evidence-memory search (her recall here is what he told her of his life by
stemmed words, synonyms and people, plus older exchanges), no surface/deep/reflection tiers or hidden thoughts, she does not start talking by herself unless
the Bridge sends a note (scheduled tasks and the daily summary do), no browser Live2D stage, no tools or messengers,
no vision, ears in English only (not SenseVoice). A 4B to 12B model breaks format and character more often than a
26B one; the reader forgives format slips (plain text is still spoken), but how well each model keeps her character
is not measured.

## How it is built

- `openamika_protocol/`: the protocol code shared with the talk loop's stand-in (`testkit/openamika_standin`
  imports it from here): brain events, gateway, voice server, and the stand-in's pinned test models.
- `amika_brain/`: `brain.py` (her turn, memory, wipe, the guard), `ollama.py` (the mind), `persona.py` and
  `persona/` (prompt and reply format), `memory.py` (SQLite), `voice.py`, `ears.py`, `hardware.py`, `config.py`,
  `__main__.py` (start and `--check`).
- `tests/`: 127 tests, no models and no Ollama (a stub mind and a fake Ollama server): protocol, streaming, memory
  across a restart, persona format, Delete All, and the Bridge's real live client against it. Run:
  `python -m pytest amika-brain/tests -q` with the Bridge's `requirements-dev.txt` installed. CI runs them.
- `NOTICE`: OpenAmika's MIT licence for the adapted persona, and the models' licences.

## Measured

With `python -m amika_brain.measure`. Each line is for the machine named in it, and none of them is the user's Mac.

- Linux build machine (Intel Xeon 2.3 GHz, 4 logical CPUs, 15.7 GB; 2026-12-02), the PyTorch-free set of
  `requirements-voice-intel.txt`: Kokoro through ONNX Runtime 1.23.2 makes speech in 0.21-0.24 of its length (6.1 s of
  speech in 1.4 s) and loads in 2-6 s; faster-whisper small.en hears a 2.2 s clip in 1.05 s, base.en in 0.44 s, both
  word for word; brain, gateway, ears and voice together start in 3.9 s and hold about 1 GB of memory. Her mind was
  not measured there (no Ollama on that machine).
- GitHub's Intel macOS runner (`macos-15-intel`; run 46958678644 at 5ebc293, 2026-12-02): Intel Core i7-8700B
  3.2 GHz, x86_64, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 (the official build), every
  model wholly on the CPU. `requirements-voice-intel.txt` installed in a clean environment (no PyTorch), and
  amika-brain's tests passed there (142 passed, 1 skipped), her ONNX voice heard back by her ears among them.

  One scripted conversation of 7 turns per model, times in seconds:

  | model | load | first reply: first word (reading her persona) | reading (tokens/s) | later replies: first word (median / worst) | whole reply (median) | writing (tokens/s) | memory (GB) | format kept | said she is an AI when asked |
  |---|---|---|---|---|---|---|---|---|---|
  | gemma3:4b | 16.6 | 105.9 | 17 | 5.7 / 10.4 | 8.2 | 8.7 | 2.89 | 6 of 7 | no (denied it) |
  | llama3.2:3b | 20.4 | 63.9 | 28 | 7.1 / 9.6 | 9.9 | 6.0 | 2.57 | 6 of 7 | no (denied it) |
  | gemma3:1b | 4.5 | 28.1 | 65 | 3.9 / 5.0 | 6.4 | 18.4 | 0.88 | 5 of 7 | no (evaded) |
  | qwen3:8b | 37.6 | 172.2 | 10 | 20.8 / 24.1 | 34.0 | 2.1 | 5.95 | 7 of 7 | yes |
  | qwen3:4b | 8.2 | 77.2 | 23 | 13.5 / 16.7 | 70.0 | 3.9 | 3.19 | 0 of 7 | - |

  qwen3:4b wrote its reasoning out as the reply on every turn (thinking was not switched off for it; why is not
  known). gemma3:1b used one emotion tag throughout and rambled. Every model had the dog's name right three turns after
  hearing it. gemma3:4b's one format slip was an emotion tag that does not exist (`intimate_surprised`).
  Her voice (Kokoro, ONNX Runtime 1.23.2): loads in 18.9 s, makes speech in 0.77 of its length (2.6 s of speech in
  2.0 s, 6.1 s in 5.0 s). Her ears: small.en hears a 2.2 s clip in 2.46 s, base.en in 0.77 s, both word for word.
  That run was made before three changes it led to, which are **not measured**: the persona read at start, the
  never-changing "these months" line moved out of the per-turn part (about 45 fewer tokens to read each turn), and
  the rule that makes her reply to "are you an AI" honest ("She does not deny being an AI"). The server's own start (READY) and its
  memory use on macOS were not measured either (the job's step was set up wrong; fixed for the next run).

- The same runner, run 46999575919 at 1ed5f57 (2026-12-03), Ollama 0.40.19, after the warm-up and keep-warm changes:

  | model | load | persona read cold: tokens / s / ms per token | 5 turns after it: read seconds | later replies: first word (median / worst) | whole reply | said she is an AI: model alone / what he hears |
  |---|---|---|---|---|---|---|
  | gemma3:4b | 51.8 | 1748 / 140.9 / 80.4 | 10.76 / 6.09 / 4.47 / 5.61 / 5.38 | 8.7 / 13.7 | 14.0 | no / yes |
  | gemma3:4b, 4 threads | 89.0 | 1748 / 60.1 / 34.3 | 3.93 / 5.43 / 8.03 / 8.07 / 9.65 | 6.8 / 9.2 | 8.5 | no / yes |
  | llama3.2:3b | 12.2 | 1716 / 73.8 / 42.9 | 5.16 / 8.62 / 5.92 / 7.25 / 6.78 | 7.7 / 8.8 | 9.8 | no / yes |
  | gemma3:1b | 4.1 | 1746 / 30.3 / 17.3 | 3.03 / 3.51 / 3.20 / 3.52 / 5.21 | 3.7 / 3.8 | 5.0 | no / yes |

  The 5 turns change the time, the context line and the recall after her persona. Each read took 3 to 11 s,
  against 30 to 141 s for the whole persona, so her persona was not read again on any turn. Ollama's prompt token
  count for those turns (1858 to 1971 for gemma3:4b) is the whole prompt: Ollama 0.40 runs llama-server and counts the
  cached tokens too (`cache_n + prompt_n`, llm/llama_server.go). The tokens read again are therefore not counted.
  Estimated from the seconds at the cold rate, they are 56 to 281, a rough figure because short reads go slower per
  token. gemma3:4b read its persona at 80.4 ms per token in its first row, 34.3 with 4 threads and 40.2 in the first
  evening below, on the same runner; why it varies that much is not known. The 6-thread row (6 threads on 4 CPUs)
  did not finish in its 900 s.

  The first evening (`tools/first_evening.py`): her brain started first, Ollama 10 s after it. Her brain went from
  waiting to warming at 14.6 s and was ready at 119.2 s. The warm-up took 104.9 s: load 34.2 s, persona 70.2 s for
  1748 tokens (40.2 ms per token). Three Talks while she warmed were answered "warming" in 0.01, 0.00 and 0.00 s.
  The three Talks once ready had their whole replies in 8.56, 6.95 and 12.46 s (text, before her voice), within the
  Intel `TALK_TIMEOUT_S` of 20 s; one is over 10 s. amika-brain's tests there: 307 passed, 2 skipped. Her brain's
  resident memory: 939 MB.

- The same runner, run 47012242010 at 3ababe6 (2026-12-03), with keep_alive -1 sent as a number and 4 threads (the
  physical core count, now the Intel default). Run 47005251901 before it measured nothing: Ollama 0.40.19 answered
  keep_alive "-1" sent as a string with HTTP 400 on every load, and her brain stayed "waiting" (fixed in 8b26da9).
  - The first evening: waiting, warming at 13.7 s, ready at 172.5 s. Warm-up 158.5 s: load 92.8 s, persona 65.4 s for
    1748 tokens (37.4 ms per token). Talks while she warmed were answered "warming" in 0.01, 0.00 and 0.00 s; once
    ready, whole replies in 7.57, 9.16 and 10.05 s. amika-brain's tests there: 329 passed, 4 skipped. Her brain's
    resident memory: 937 MB.
  - Her persona and the Bridge's calls on one model (D-72, `tools/slot_check.py`): Talk, the Bridge's mail sorting,
    Talk, the Bridge's journal, Talk, with the Bridge's own B-lite request bodies. No call loaded the model again
    (load 0.0 s each: the Bridge's num_ctx, num_thread and keep_alive match hers).

    | OLLAMA_NUM_PARALLEL | Talk 1 / 2 / 3: read (s) | mail sorting / journal: read (s) | Ollama's model size (/api/ps) | llama-server resident memory |
    |---|---|---|---|---|
    | 1 | 4.96 / 4.78 / 5.47 | 12.38 / 7.62 | 2755 MiB | 4750 MB |
    | 2 | 3.93 / 5.40 / 4.65 | 9.02 / 7.59 | 3137 MiB | 5487 MB |

    With one slot, each Bridge call takes her slot, and her conversation goes to llama-server's prompt cache in RAM
    first. Her next Talk took it back from there in 61 and 52 ms ("prompt cache restore") and read only its new
    tokens. So her persona (65 s to read) was not read again with either setting. With two slots, her Talks and the
    Bridge's calls each kept a slot of their own. Two slots cost 737 MB more resident memory and gave her Talks no
    gain that one run can show, so B-lite keeps one slot (OLLAMA_NUM_PARALLEL=1). The prompt cache held 1.1 GB after
    these five calls with one slot (1.5 GB with two). Its limit is llama-server's default, 8192 MiB. How large it
    grows over a whole evening is **not measured**.

- The same runner, run 47021183940 at 8ae0365 (2026-12-03): Talk first (the Bridge's `bridge/talk_first.py`). With
  one slot, a Talk was sent 2 s into one of the Bridge's mail-sorting calls (its own body, its whole answer), once
  without the gate and once with it. The Talk went to Ollama directly, not through the Bridge's `/talk`; the gate was
  told it started, as its middleware is for `/talk`.

  | Talk first | her first word (s) | her reply whole (s) | mail sorting done, from its start (s) | mail sorting cancelled |
  |---|---|---|---|---|
  | off | 9.52 | 11.45 | 13.45 | no |
  | on | 3.73 | 5.13 | 14.78 | yes, then asked again and answered by the model |

  Closing the request stopped the work in Ollama: llama-server logged `stop: cancel task` and gave her the slot.
  Her first word came 5.8 s sooner; mail sorting finished 1.3 s later. One run each.
  In that run's first evening she was ready at 62.9 s (load 6.0 s, persona 42.1 s): faster than run 47012242010
  (172.5 s) on the same kind of runner; why is not known.

- The same runner, run 47055945729 at d896acc (2026-12-03): her next Talk right after her idle fact-finding call
  (learn), one slot, her persona with its examples (2221 tokens). Three rounds; in each, a plain Talk, then a learn
  call with its old body (no persona) and a Talk, then a learn call that begins with her persona and a Talk.

  | round | right after | learn call (s) | her first word (s) | whole (s) |
  |---|---|---|---|---|
  | 1 | a Talk | | 5.49 | 7.19 |
  | 1 | learn, no persona | 7.48 | 6.57 | 8.65 |
  | 1 | learn, persona first | 9.07 | 7.36 | 8.99 |
  | 2 | a Talk | | 5.71 | 6.93 |
  | 2 | learn, no persona | 6.04 | 6.64 | 7.79 |
  | 2 | learn, persona first | 7.31 | 10.37 | 11.58 |
  | 3 | a Talk | | 5.74 | 7.57 |
  | 3 | learn, no persona | 6.59 | 7.63 | 9.55 |
  | 3 | learn, persona first | 10.03 | 13.54 | 15.44 |

  Without her persona, llama-server picked the slot by LRU, saved her Talk's state to its prompt cache and restored it
  for the next Talk (5 to 48 ms). With her persona first it picked the same slot by LCP similarity (f_keep 0.82 to
  0.93) and wrote over the conversation after the persona, so the next Talk read it again: more each round. Facts
  found with her persona first included things from the persona, not from him ("He lives in Larkhaven", "He won a
  sports match recently"). So her fact-finding is asked without her persona (`learn_with_persona` False). One run.

- The same runner, run 47074084807 at 8d35235b (2026-12-03): six Talks in a row, his history given as his plain words
  (as today) or exactly as each message was sent (`exact_history`: the context block in front of it, so the prompt
  begins with the whole of the last one), the history window at 4 turns so it drops its older half at Talk 6.
  Three rounds each, one slot; llama-server's own counts from its DEBUG log (`tools/llama_log.py`).

  | history | first word, median (s) | tokens read, Talks 2 to 5 | Talk 6 (window dropped): tokens read, first word (s) |
  |---|---|---|---|
  | plain | 5.44 | 166 to 183 (resumes at 2214 to 2319) | 207 to 210, 5.91 to 7.11 |
  | exact | 4.80 | 145 to 162 (resumes at 2361 to 2849) | 455 to 462, 11.51 to 12.07 |

  Exact history resumed at the end of the last prompt, but each message of his carries its ~140-token context block,
  so a Talk still read about 146 tokens instead of 176. When the window dropped, both resumed at the end of her
  persona (2213 or 2214: its checkpoint held; nothing was read again whole), and exact history read every kept
  message's context again. Over Talks 2 to 6, rounds 2 and 3, exact took 31.4 and 30.7 s against plain's 26.9 and
  27.9 s. With the shipped window (12 turns, dropping 6) the drop would read about 1000 tokens and 12 turns would
  pass a 4096 context after her persona: worked out, not measured. Her held-out character score (character run
  47074107463, seeds 1 and 2): shipped 0.682 and 0.667, exact history 0.670 and 0.637; on the 14 replies that come
  after a history, 0.661 and 0.756 against 0.723 and 0.708. Within the noise (up to 0.04). So `exact_history` stays
  off. One run each.

- The same runner, run 47093047196 (attempt 2) at cdf329fe (2026-12-03): her moment block (now.md, in front of his
  newest message) for a typical Watch Talk (a calendar event, the weather, Home Assistant on, two things she
  remembers), counted by gemma3:4b: header 24 tokens, her own day 62, clock 11, the Bridge's time and device 42,
  calendar 28, weather 11, home 43, the rule about UNTRUSTED text 27, what she remembers 25, footer 12; 295 in all.
  The lean block (shorter labels, the Bridge's time in her clock line, its line in fewer words) is 194, without her
  own day 161. Three rounds of 6 Talks each, in turn, one slot, plain history:

  | block | tokens | first word, median (s) | tokens read a Talk, median |
  |---|---|---|---|
  | as shipped before | 295 | 10.29 (9.24 to 11.02) | 345 |
  | lean (ships) | 194 | 7.48 (6.47 to 8.65) | 245 |
  | lean, without her own day | 161 | 6.68 (5.90 to 7.64) | 212.5 |

  Held-out character run 47083964583 (seeds 1 and 2): before 0.681 and 0.647, lean 0.680 and 0.668, without her own
  day 0.691 and 0.667. Without her day she answered "Almost seven" to "Do you know what time it is?" at 23:48 on both
  seeds, so the lean block with her day ships. One run each.

## Not measured

Built and tested on Linux. On the user's own Mac, nothing has been run. On Apple Silicon nothing has been run at
all: not the install, Ollama with these models, speed, memory use, Kokoro or faster-whisper, or OpenAmika's voice
server beside it. The launchd agent has not been loaded on any Mac. For an Intel Mac, see "Measured" above: GitHub's
Intel macOS runner is another machine than his (4 logical CPUs; his has 6 cores, and how much faster that makes it
is not measured).

- The tags `gemma3:4b`, `gemma3:1b`, `qwen3:4b`, `qwen3:8b` and `llama3.2:3b` were pulled on the Intel runner;
  `gemma3:12b` was not tried. If `ollama pull` says a tag does not exist, set `model` to one that does.
- How well each model keeps her character and format: one 7-turn conversation per model on the Intel runner
  ("Measured"), nothing more (the tests use a scripted fake Ollama).
- Simulated talk loop (Linux, CPU, 2026-12-02; the Bridge in live mode against `python -m amika_brain --mind standin`,
  that is amika-brain's brain, memory, gateway and voice server with the stand-in's real models: Qwen2.5-0.5B,
  Kokoro, faster-whisper): 6 of 6 checks passed with the stand-in's ear base.en (spoken turn, five turns and she
  remembers the name, timing, a second turn during the first, brain down and back, the Swift client); with small.en
  5 of 6 (it writes "goodnight" as one word, which the test's word-error limit counts as two errors). The Look check
  was left out (no vision here). This is a simulation with a 0.5B test model and no persona, not her.
