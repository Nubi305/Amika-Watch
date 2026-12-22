# Look as her turn

A Look used to be a describer's sentence read in the system voice. Now she answers: her brain sees the photo (or is
told what the describer saw), and her reply streams sentence by sentence in her voice, as a Talk reply does.

## The path

1. **Watch** (Look button) sends `lookRequest` to the iPhone. Until the iPhone answers, the Watch waits
   `LookTiming.phoneAnswer` (10 s); past that it says "Phone didn't respond - is it locked?" (spec 16.5), as before.
2. **iPhone** (`PhoneModel.lookAsHerTurn`) takes the photo, sends the Watch the `looking` note
   (`LookTiming.lookingNote`: not an answer, a sign of life) and posts `POST /look/stream`
   (`BridgeClient.lookStream`) with the photo and a session id. From the `looking` note the Watch waits
   `LookTiming.watchDeadline` (the longest Bridge `VISION_TIMEOUT_S` of every tier plus a 15 s margin) and never says
   "is it locked?": past it, `LookTiming.tooSlow`.
3. **Bridge** (`bridge/look_turn.py`) checks, turns, shrinks and strips the photo in RAM (`bridge/vision.py`
   `photo_in_memory`, `prepare`), then:
   - too dark: she is told, and says so in her words (`TOO_DARK_FOR_HER`);
   - her model can see (amika-brain's health says `sees`, from Ollama's `vision` capability): the photo rides on
     one `message` to her brain with `SEE_FOR_YOURSELF` (`route: her_eyes`);
   - it cannot (`sees: false`, or her brain answers `cannot see` before saying anything; OpenAmika on a PC; the
     mock): the describer looks within `VISION_TIMEOUT_S` and she is told what it saw (`TOLD_WHAT_IS_THERE`,
     `route: describer`). What it saw, writing in the photo included, is an `UNTRUSTED` field of her context line,
     never the turn's text: her brain learns from the turn's text, so a sign can't become a fact about the person.
   Her reply streams through the same events as `/talk/stream` (`bridge/streaming.py`): `status`, `text`,
   `sentence` with her voice, `done`, plus a first `look` event naming the route.
4. **amika-brain** puts the image on the newest user message only (`OllamaMind.messages`), never in history, memory
   or logs, and drops it when the turn ends.
5. **iPhone** relays her sentences to the Watch as `talkReply` chunks with the Look's id. The voice route and the
   charger rule are a Talk's (`LookVoice.phoneSpeaks` = `TalkVoice.phoneSpeaks`, D-57): a Look asked on the Watch is
   spoken on the Watch unless it is on its charger; one asked on the iPhone, on the iPhone. When the turn ends, the
   iPhone sends `answered_as_turn` with her words, and the Watch shows them as the Look's answer without speaking
   again.
6. **Watch** (`adoptLookTurn`) takes the first `talkReply` with the Look's id as her Talk turn: presence, lip-sync
   and her voice run as for any reply.

## The photo is never kept (spec 13.6)

- The received bytes are wiped once prepared; the prepared photo is wiped when the turn ends, however it ends
  (timeout, hang-up, error), and the log says `photo_deleted=true`. Tested in
  `amika-watch-bridge/tests/test_look_turn.py`.
- Chat history keeps `[Look]` and her words, never the photo or the instruction.
- amika-brain keeps the image on its `Turn` only during the turn (`tests/test_look.py`: the next turn and the
  memory files have no image).
- The iPhone never saves to Photos (unchanged camera code).

## Timeouts per tier

| Tier | Bridge `VISION_TIMEOUT_S` | Watch deadline after "looking" |
|---|---|---|
| Apple silicon / GPU (default, `.env.example`) | 10 s (not measured) | 135 s |
| Intel Mac (`setup-mac.sh`, `VISION_TIMEOUT_INTEL`) | 120 s | 135 s |

`amika-watch-bridge/tests/test_look_timing.py` checks the Swift numbers against `.env.example` and `setup-mac.sh`,
and that the Watch waits at least 5 s longer than the Bridge on every tier. The Intel value comes from the
measurement in docs/PERF.md ("Look on the Intel runner").

While she looks, the Bridge sends a `status` "Still looking... give me a moment." after 5 s instead of "Amika is
thinking...", and the Watch shows it. **Known gap:** that line is shown, not spoken in her voice.

## Measuring

`amika-brain/tools/look_check.py` times the describer and her own look on three generated images (shapes, objects,
text; no people, no photos) at several sizes. It runs in `.github/workflows/intel-mac.yml` (step "Look") and in
`.github/workflows/intel-look.yml` (on demand; dispatchable once that file is on the default branch).
`amika-brain/tools/eyes_check.py` times smaller vision models as her eyes (`LOOK_EYES=describer`). On the Intel
runner, the models that read the sign were slower than gemma3 looking for itself. So Intel keeps `LOOK_EYES=her`
(docs/PERF.md, "Smaller vision models as her eyes on Intel"; not measured on his Mac).

## Her first sound

Once the iPhone has the photo (the `looking` note), the Watch plays "Let me see." (presence clip `see`, AmikaCore
`LookPresence`) on the device that will say her answer (D-57). It plays "Hmm." until the Bridge has made "Let me see.".
Like the other clips, it is labelled `stock` until her own voice makes it (`amika-studio lines`). The presence rules
apply: the switch, Voice, haptics only, quiet hours, no repeat. A Talk turn never gets it. **Not measured:** the time
from the tap to this sound on a real Watch and iPhone.

