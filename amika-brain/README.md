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
- **A memory that persists**: what you both said, and facts about you (your name, people, pets, work, likes), in a
  SQLite file in `~/Library/Application Support/AmikaBrain/` (never in this repository). After a restart she still
  knows you. The app's **Delete All** wipes it: the file is deleted, no backup is kept.
- **Voice and ears** as in the table.

## Set up

Needs Python 3.12 and Ollama. (The mac-setup installer does these steps for you; this is what it runs.)

```sh
cd amika-brain
python3.12 -m venv .venv
.venv/bin/pip install -r requirements.txt                              # she can answer typed text
.venv/bin/pip install -r requirements.txt -r requirements-voice.txt   # + ears, + the Kokoro voice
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

Set `model` to use another (any model Ollama has pulled). Requests go to Ollama's native `/api/chat` with `num_ctx`
set (Ollama's default would silently cut her prompt), `keep_alive` 30 minutes, and thinking switched off for models
that have it. The address must be this Mac (`127.0.0.1`, `localhost`): anything else is refused, and there is no
OpenRouter or other paid client in the package.

## Her voice

- `voice: auto` (default): at start, if something answers on port 8002, that is OpenAmika's voice server and she
  uses it (the gateway then serves OpenAmika's voice map: voice `MekaHime_Amika`, 69 emotions to 67 tags). Otherwise
  amika-brain serves Kokoro on 8002 itself; with neither installed, the Watch and iPhone use the system voice.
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
| `user_name` | `AMIKA_BRAIN_USER_NAME` | none (she says "him") |
| `city` | `AMIKA_BRAIN_CITY` | none |
| `model` | `AMIKA_BRAIN_MODEL` | from the Mac's memory |
| `num_ctx` | `AMIKA_BRAIN_NUM_CTX` | 4096 or 8192 |
| `keep_alive` | `AMIKA_BRAIN_KEEP_ALIVE` | `30m` |
| `ollama_url` | `AMIKA_BRAIN_OLLAMA_URL` | `http://127.0.0.1:11434` |
| `voice` | `AMIKA_BRAIN_VOICE` | `auto` |
| `voice_url` | `AMIKA_BRAIN_VOICE_URL` | `http://127.0.0.1:8002` |
| `voice_character` | `AMIKA_BRAIN_VOICE_CHARACTER` | `MekaHime_Amika` |
| `openamika_dir` | `AMIKA_BRAIN_OPENAMIKA_DIR` | none |
| `ear` | `AMIKA_BRAIN_EAR` | `small.en` (`base.en`, `none`) |
| `learn` | `AMIKA_BRAIN_LEARN` | `true`: in quiet moments the model notes facts about you; `false`: only what you plainly say |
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
  busy (409), unless forced. There is no backup to recover from.

## What she is not

Compared with real OpenAmika (Option A): no evidence-memory search (her recall here is facts plus word overlap with
older exchanges), no surface/deep/reflection tiers or hidden thoughts, she does not start talking by herself unless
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

## Not measured

Built and tested on Linux. On a Mac, nothing has been run: not the install, Ollama with these models, speed, memory
use, the launchd agent, Kokoro or faster-whisper on Apple Silicon, or OpenAmika's voice server beside it.

- The Ollama model tags and sizes in the table were not checked against Ollama's library (not reachable from the
  build machine). If `ollama pull` says a tag does not exist, set `model` to one that does.
- How well each model keeps her character and format: not measured (the tests use a scripted fake Ollama).
- Simulated talk loop (Linux, CPU, 2026-12-02; the Bridge in live mode against `python -m amika_brain --mind standin`,
  that is amika-brain's brain, memory, gateway and voice server with the stand-in's real models: Qwen2.5-0.5B,
  Kokoro, faster-whisper): 6 of 6 checks passed with the stand-in's ear base.en (spoken turn, five turns and she
  remembers the name, timing, a second turn during the first, brain down and back, the Swift client); with small.en
  5 of 6 (it writes "goodnight" as one word, which the test's word-error limit counts as two errors). The Look check
  was left out (no vision here). This is a simulation with a 0.5B test model and no persona, not her.
