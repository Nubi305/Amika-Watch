# Presence: "Mm." while she thinks

On an Intel Mac her reply takes about 8 s to start (gemma3:4b on a CPU, measured on a runner, not on the user's
Mac). Eight silent seconds do not feel like someone is there. With presence, the device that will speak her reply
plays one short acknowledgment in her voice as soon as his message ends, and her face nods. It never answers
anything: only "Mm.", "Hmm.", "Okay.", "Let me think." or a breath in, made ahead of time.

## The clips

| id | words | where it can come from |
|---|---|---|
| `mm` | Mm. | file, made line, TTS |
| `hmm` | Hmm. | file, made line, TTS |
| `okay` | Okay. | file, made line, TTS |
| `think` | Let me think. | file, made line, TTS |
| `see` | Let me see. (a Look's only: AmikaCore `LookPresence`, docs/LOOK.md; "Hmm." until made) | file, made line, TTS |
| `breath` | (a breath in) | **file only**: there is no synthetic breath |

The Bridge (`bridge/presence.py`) takes each clip from the first source that works:

1. `PRESENCE_DIR/<id>.wav` (default `~/AmikaStudio/presence`; `PRESENCE_DIR=off` turns files off): recorded or made
   by hand, any WAV rate or channels (converted to 24 kHz mono).
2. A line made ahead of time in her own voice, `amika-studio lines` (`ctx.state["premade_lines"].get(text)`), for the
   exact words above.
3. Her TTS (`ctx.state["tts"]`, else the live client's `synthesize`), as the hourly clip does.

A clip over 3 s is not an acknowledgment and is left out. `GET /presence/clips` lists them with SHA-256, size,
length and `voice`: `own` (a file or a made line) or `stock` (a TTS the Bridge cannot vouch for).
`GET /presence/clip/{id}` serves the WAV. Rendered clips live in memory only (a RAM store: Delete All forgets them).

The iPhone fetches the list after each good health check, downloads what is new or changed, checks every hash, and
hands the Watch its copies (`transferFile`, `PresenceWire.clip`). Delete All removes them on both devices
(`DeleteAll.Store.presenceClips`, `PresenceFiles.wipe()` in both wipes, and `presence_delete` to the Watch).

## The rule (AmikaCore `Presence.choose`)

Decided on the device at the instant his message ends, before any network.

- **Spoken** turns (his words are not known on the device): only "Mm." or the breath; the breath first when he spoke
  4 s or more. Under 0.5 s: nothing.
- **Typed** turns: a question gets "Hmm." (or "Let me think." when long); a statement "Mm." or "Okay." (or "Let me
  think." when long). A question never gets "Okay." (it could sound like yes).
- Never the same clip twice running; if only that one is left, silence.

Never a clip:

- when the phrase backstop (`CrisisBackstop.matches`) flags what he typed: she stays silent and shows she is
  listening (tested on every `card` line of the shared crisis vectors). Spoken words are not on the device, which is
  why spoken turns only ever get "Mm." or a breath;
- in quiet hours, in Haptics Only, with her voice off;
- when the other device will speak the reply (D-57: a Watch turn while the Watch is charging);
- when he stopped her (the turn after his Stop; Stop also silences a clip that plays);
- when Always Listening on the **other** device would hear it (D-56). The device that plays the clip reports it as
  her own voice (`ownVoice(until:source: .reply)`), so its own wake detection is deaf to it;
- on the very first turn after pairing or after Delete All;
- on a turn that becomes a Look (typed "Amika, look", "What do you see?"; a Look started on the Watch stops a clip);
- when she has been fast: the median first sound of the brain that answered last (AmikaCore `BrainSpeed`, kept by
  PhoneBrain on the iPhone; the Watch is told `fast` with `PresenceWire.pace`) is 1.5 s or less. No samples yet:
  not fast.

## Her face and her reply

The clip's start calls `AliveCue.nod()` (the motion piece's cue; this piece animates nothing): every face on screen
nods once, and the thinking look carries on through the wait. When her reply's first audio arrives (her voice, or
the system voice reading her text), the clip fades out over 120 ms (`Presence.fadeOut`) and stops: they overlap at
most that long, and the clip is never cut without a fade.

## The switch

Settings > "While she thinks", on by default, with the line `AmikaSettings.presenceExplanation`. A device
preference (`presence_enabled`, in `watchOnlyKeys`), synced to the Watch, not stored by the Bridge.

## Measured, and not

- **Simulated, not measured on devices:** the latency lab (`AmikaSim --presence`, docs/PERF.md) with Intel-like
  delays: her first sentence p50 8,119 ms without, the clip decided and opened in under 1 ms with (output
  latency not modelled). Table in docs/PERF.md, "Presence".
- **Not measured:** how soon a Watch or iPhone speaker actually sounds after `AVAudioPlayer.play()`; whether the
  nod reads as "I heard you"; real clips in her voice (none are on the PC yet: `PRESENCE_DIR` is empty until she
  records or `amika-studio lines` makes them); battery cost of the extra clip.
- **Not built:** a clip on the iPhone for a Watch turn the iPhone speaks because the Watch is charging; a clip for a
  spoken turn that the Bridge turns into a Look plays before the Look is known (it is short and stops when the Look
  starts on the Watch).
