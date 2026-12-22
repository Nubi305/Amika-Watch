# The iPhone as her mind (D-70)

His Intel Mac starts a reply after about 8 s; his iPhone 17 Pro Max has Apple's on-device model (Foundation Models,
free, R-001). When the iPhone is the faster mind it answers a live turn, as herself: with her memory, her rules,
her voice sentence by sentence, and a reply marked **on iPhone**. Lite Amika (docs/LITE.md) is still there for a
Mac that fails; this is not Lite.

Nothing here has run on an iPhone: the on-device model exists on no CI runner and no simulator. Every model in the
tests is a fake that hands out the snapshots a real one would. **Not measured**: the real model's first word, its
replies with her memory in the prompt, and the whole path on a device.

## Who answers (AmikaCore `BrainChoice.decide`, tested)

Settings > **Her mind**: **Auto** (default), **Mac**, **iPhone**.

1. A turn that needs the Mac always goes to the Mac, whatever the setting: a Look, mail and messages, approvals,
   anything her tools do (`MacNeed.of`, a word rule broad on purpose: in doubt the Mac, which can do all the iPhone
   can). A spoken turn is heard on the iPhone first (`LiteListener`, on device) so the rule can read it.
   **The Mac is away** and the turn needs it ("check my mail"): no mind here can do it, so she says so with a fixed,
   true line in her voice ("I can't reach your Mac right now, so I can't check your messages. Ask me again when it's
   back.", one per need, `MacAway`), never a model's answer, which could make one up. It goes out like any reply of
   hers here (voice, "on iPhone", the crisis card and the medical note on his words) and promises nothing, because
   nothing keeps the request for later. This is on the iPhone's path (Auto, iPhone). With the setting on **Mac**,
   such a turn goes to Lite Amika as before; Lite's instructions tell its model to say it will do it once the Mac is back.
2. Apple's model not available on this iPhone: the Mac.
3. **Mac**: the Mac. **iPhone**: the iPhone.
4. **Auto**: the iPhone when the Mac is already known to be away (Lite's switch is in lite before this turn; the
   turn never waits for a /health probe, which runs in the background), or when the median first word of the
   Mac's last 5 turns is over 3 s. Fewer than 3 measured Mac turns: the Mac (nothing is known yet).

While the iPhone answers for a slow Mac no turn of his measures the Mac, so the Bridge's **probe** does (lead's
change to the design): `POST /brain/probe` has her brain answer a fixed short prompt ("Say hello in one word.", no
history, no memory, nothing filed or spoken) and returns the time to its first token. Asked at most every 30
minutes, only under Auto, only when the Mac is reachable and no Talk runs on the iPhone; the Bridge says "talking"
when studio's talk marker (`bridge/fallback_voice.py` `TalkMarker`) is there, her brain says 409 while it answers
a turn or wipes. The number joins the speed memory marked as a probe. It times her brain only: no network, no
speech to text, no voice, so a probe is faster than a real turn of the same Mac.

The iPhone's model refuses or fails before a word went out: the **same turn** goes to the Mac (Watch turns and
the iPhone's own). The Mac is away too: Lite's error path (the text Lite shows when it cannot run), never a canned
refusal in her voice. Words already went out: the turn ends as `stream_broke`, as a broken Mac stream does.

## Her memory here

- **Recall** (`POST /brain/recall` {text}): the Bridge asks her brain (amika-brain `POST /api/build_f/recall`), which
  returns exactly what `MemoryStore.recall(message, max_turns)` gives her own turn (facts, moments, her brain's own
  block, no model call). The iPhone gives it 300 ms in all (the Bridge 250 ms). It also returns the core facts (his
  name, home, birthday, work) and `asks_ai`, her honesty rule on her whole conversation.
- **Cache** (`PhoneMemoryCache`): the core facts from the last answer her brain gave, kept on the iPhone like the
  persona summary. Late, unreachable or a brain without the route: the turn uses them. An empty answer from her
  brain empties the cache (her memory was wiped on the Mac).
- **Filing** (`POST /brain/turns`): after the turn, his words and her reply (what he heard of it, after a Stop) go to
  the Bridge, which writes them to M4's chat history and has her brain file them as it files its own turns
  (amika-brain `POST /api/build_f/turns`: the transcript, the facts his words state, the quiet-moment learning; a
  known `turn_id` is skipped; `forgot` on a spoken "Forget that." names the turns that went on the iPhone, and they go there too). Her brain away (503): they wait in `PhoneTurnOutbox` (at most 50, oldest dropped, in
  the app's UserDefaults) and go when the Mac answers again. The Watch's `RetryQueue` holds 5 Watch messages with 2
  attempts each; turns need more room and no attempt limit, so the outbox has `LiteHistory`'s rules instead.
- Her model gets the memory in each turn's prompt, in her brain's own wording, never in the instructions.

## Her rules on this path (each tested with a fake model, `PhoneBrainRulesTests`)

- **Crisis card** (D-60, D-68): the Bridge screens his words in parallel (`POST /brain/screen`, the crisis guard and
  the medical rule through the same `start`/`finish` as /talk). Her words never wait for it: its verdict is taken
  after her last sentence, for up to 2 s. Without one (Mac away, late, a Bridge without the guard) the phrase
  backstop decides (`CrisisBackstop`, his switch respected).
- **Medical note** (spec 18.2): the Bridge's verdict, else `MedicalRule` (the lead's AmikaCore port of medical.py).
  It holds with the Mac away. The model is told too, on that turn and in its instructions.
- **Honesty** (D-65): the lead's AmikaCore `Honesty`. A sincere "are you an AI?" (`Honesty.holdsReply` on his
  messages here, or her brain's `asks_ai`) holds her reply until it is whole, then `Honesty.repaired` makes it honest.
- **Quiet hours**: in her instructions ("be brief and calm"); who speaks follows the same rule as the Mac's stream.
- **Who speaks** (D-57, seams' `TurnOrigin`): a Watch turn is said by the iPhone only while the Watch is on its
  charger; the iPhone's own turn by the iPhone (Voice on, not quiet hours).
- **Mail from strangers** (D-59): her prompt gets only the digest's summary line, marked UNTRUSTED; a question about
  mail is the Mac's.
- **Persona**: her own excerpts from the Bridge (`GET /persona/summary`), verbatim and first; they shrink before her
  rules do.

## Streaming

`PhoneBrainTurn.run` turns the model's growing reply into the events a Bridge stream is made of: text as it comes,
each sentence once it is whole (`PhoneReplyStream`: "Dr." and initials do not end one; a model that rewrites what
went out sends nothing wrong; at most 600 characters) with her voice for it (Kokoro, `LiteVoice`, 6 s per sentence,
else the system voice reads it), then `done` with the care. These go through the iPhone's `StreamingRelay.run`, the
same as the Mac's stream: the Watch gets the same `talk_reply` shapes, Stop and barge-in work as on the Mac's path.

## The label

`ReplyMode.phone` (wire `mode: "phone"`): **on iPhone** beside her line on the Watch and in iPhone Chat (VoiceOver:
"Amika, answered on your iPhone"), kept through a relaunch and when the Bridge's chat history holds the same words.
**lite** stays for a reply made on the iPhone because the Mac failed. An older Watch reads "phone" as a full reply.

## Delete All

The cache, the outbox, the speed memory, the probe time, his messages on this path and the model session are wiped
by Delete All and by Delete Lite Data; Delete All also sets the setting back to Auto. Their UserDefaults keys
(`amika.brainSetting`, `amika.brainSpeed`, `amika.phoneBrain.core`, `amika.phoneBrain.outbox`) are swept by
`DeleteAll.keysToRemove` too. An upload under way when Delete All starts is waited for. Her brain refuses filing
(409) while it wipes.

## The Lab

Settings > Debug > **Lab: her two minds** (docs/LAB.md check 13).

## Files

- AmikaCore `BrainChoice.swift` (all the logic above) and the `.phone` mode in `LiteMode.swift`; tests
  `BrainChoiceTests.swift`, `PhoneBrainRulesTests.swift`.
- iPhone: `Services/PhoneBrain.swift` (state, model, filing, probe), `Views/PhoneBrainViews.swift`; calls in
  `PhoneModel.swift` (`answerOnIPhone` at its end), the `mode` parameter of `StreamingRelay.run`, the badges.
- Bridge `bridge/phone_brain.py` (recall, turns, screen, probe); tests `tests/test_phone_brain.py`; fixtures
  `phone_*.json` in AmikaCore's bridge fixtures.
- amika-brain `amika_brain/phone_turns.py` (registered by one line in brain.py); tests `tests/test_phone_turns.py`,
  `tests/test_phone_turns_bridge.py` (the real Bridge in front of the real brain).
