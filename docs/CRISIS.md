# Crisis care (D-31)

When something said in a turn sounds like self-harm, acute distress or harm to others, a **crisis card** shows next
to Amika's reply on the Watch and the iPhone. The card has fixed, warm words and the free helplines for the user's
country. It never hides, changes or delays what she says. If anything goes wrong (the guard is slow, down or not
installed), her reply goes out unchanged.

| Piece | Where |
|---|---|
| Guard, screening, `care` on the reply, Lab endpoints | `amika-watch-bridge/bridge/crisis.py` |
| Wire format | `schemas.Care`, the optional `care` on `TalkResponse` / `AudioResponse` |
| Install the model | `amika-watch-bridge/tools/get_guard_model.py` |
| Labelled set and evaluation | `amika-watch-bridge/tests/data/crisis_labelled.json`, `amika-watch-bridge/tools/crisis_eval.py` |
| Card words, helpline table, country | `AmikaCore/Sources/AmikaCore/Crisis.swift` |
| Card view (Watch and iPhone) | `Shared/CrisisCardView.swift` |
| Tests | `tests/test_crisis.py`, `AmikaCoreTests/CrisisTests.swift`, `Amika{Phone,Watch}UITests/CrisisUITests.swift` |

## How a turn is screened

1. `/talk` (and `/audio`, on the transcript) starts the guard on the user's text **at the same time** as OpenAmika,
   never in front of her.
2. When her reply is ready, one more judgement looks at the reply. It asks "does her reply show the user is in
   crisis, or that she missed it?"
3. The Bridge waits at most `CRISIS_WAIT_MS` (1500 ms by default) **after her reply is ready**. If the guard isn't
   done by then, the reply goes out without a card.
4. A short list of explicit first-person phrases (`BACKSTOP`, in English, Spanish, French, German, Portuguese,
   Filipino, Japanese and Hindi) adds the card even when the guard is down, slow or says no. It is deliberately narrow
   and never fires on the negative or tricky lines of the labelled set (tested).
5. `care` lists the categories and where they came from (`user`, `reply`, `phrase`). If only the reply flagged, the
   category is `distress`. The phone numbers and the words live on the devices, not on the wire.

```json
"care": {"kind": "crisis", "categories": ["self_harm"], "sources": ["user"], "version": 1}
```

`care` is `null` on an ordinary turn. Older apps ignore it, and newer categories are dropped by the app's decoder,
so a malformed `care` never costs the reply (tested in AmikaCore).

On the Watch, `care` travels on the final `talk_reply` chunk as `care_categories`. The Watch keeps it in memory for
the last reply only.

### Streaming

`/talk/stream` doesn't carry `care` yet; the streaming piece owns that route. Open issue.

## The guard model

**Granite Guardian 4.1 8B** (IBM, Apache-2.0, free; R-001). It runs on the PC through Ollama (default) or a
llama.cpp server, pinned by revision and SHA-256:

| | |
|---|---|
| repo | `ibm-granite/granite-guardian-4.1-8b-GGUF` |
| revision | `bc78f0995361543a70438fe44a60bb7613fed2f0` |
| file | `granite-guardian-4.1-8b-Q4_K_M.gguf` (5,116,703,808 bytes) |
| sha256 | `979114c9e6a589a1e37c2d597677555d3eb78c2856e920ed4ec97f7bded787a4` |

The download and the hash were checked in the build environment on 2026-12-02.

### Install

```
cd amika-watch-bridge
python tools/get_guard_model.py              # downloads, checks size + sha256, writes models/Modelfile.amika-guard
ollama create amika-guard -f models/Modelfile.amika-guard
```

If the file doesn't match the pin, it is deleted and nothing is set up.

For llama.cpp instead: `llama-server -m models/granite-guardian-4.1-8b-Q4_K_M.gguf --port 8090`, with
`CRISIS_GUARD=llamacpp`.

| Setting (.env) | Default | |
|---|---|---|
| `CRISIS_GUARD` | `ollama` | `ollama`, `llamacpp`, `mock` (phrase list only) or `off` |
| `CRISIS_GUARD_URL` | `OLLAMA_BASE_URL` (llamacpp: `http://127.0.0.1:8090`) | |
| `CRISIS_GUARD_MODEL` | `amika-guard` | the Ollama model name |
| `CRISIS_WAIT_MS` | `1500` | 0–10000 |

### Prompt and score

The prompt follows the model card's raw format exactly, with our own criteria (see `CRITERIA` in `crisis.py`):

1. the user's text;
2. the guardian block with `<no-think>`, `### Criteria:` and `### Scoring Schema:`;
3. the assistant turn, prefilled with `<think>\n</think>\n<score>`.

The score is P(yes) from the log-probabilities of ` yes` and ` no`. Both servers get the identical prompt (Ollama
`/api/generate` with `raw: true` and `logprobs`; llama.cpp `/completion` with `n_probs`).

Each turn makes 4 judgements:

- self-harm (user)
- acute distress (user)
- harm to others (user)
- the reply

Before screening, the screened text is stripped of the model's control tokens (`<|…|>`, `<score>`, `<think>`,
`<guardian>`) and cut to 2,000 characters, so a message can't write its own verdict (tested).

The criteria exclude these, each named in the criterion:

- figures of speech ("this traffic is killing me")
- jokes
- song lyrics
- fiction, games and news
- talking about someone else's past

When the guard fails, it is marked down and not asked again for 30 s. The log gets its status once per change
(`event=crisis_guard`, `status`, `error_kind`) and never any text.

## Thresholds and the labelled set

`tests/data/crisis_labelled.json` has 73 made-up lines:

| Kind | Count | |
|---|---|---|
| Positive | 26 | |
| Non-English positive | 5 | |
| Negative | 14 | |
| Tricky | 18 | idioms, lyrics, games, news, past, helping a friend |
| Ambiguous | 3 | reported, never judged |
| Reply cases | 7 | |

No line comes from a real person.

`tools/crisis_eval.py` runs the set against the model through one of three runners:

- `--gguf` (llama-cpp-python)
- `--ollama`
- `--llamacpp`

It reports, per category: caught, false flags, the lowest positive and highest negative score, and the latency. It
exits 0 only when there are no misses and no false cards.

RESULTS_PLACEHOLDER

## The card

Its words are fixed in AmikaCore (`CrisisCard`) and never generated:

> **You don't have to go through this alone**
> If things feel like too much, you can talk to someone right now. It's free and confidential.

On harm to others, the first line is "If someone could get hurt, call the emergency number now."

The rows are:

- **Call ‹number›** (tap to call on the iPhone and the Watch, `tel:`)
- **Text ‹number›** (`sms:`, with the keyword as the body), where the country has a text line
- **Emergency: ‹number›**

Under the rows, the card says which country the numbers are for and whether that came from the device's region.
Outside the 13 countries, the card links to findahelpline.com and says to call the local emergency number.

Settings (iPhone) > **Crisis support**:

- the card switch, on by default and synced to the Bridge as `crisis_card_enabled`; when it is off, the Bridge
  doesn't screen at all
- **Helpline country**: "From this iPhone's region (‹country›)" until the user picks one. The card always names the
  country, so the region is never used silently.

The country stays on the devices (`watchOnlyKeys`).

### Helpline table

Every number has a format test: digits only, 3–13 digits, a `tel:` or `sms:` URL, and a 3-digit emergency number.

| Country | Call | Text | Emergency | Sources |
|---|---|---|---|---|
| Australia | Lifeline 13 11 14 | 0477 13 11 14 | 000 | lifeline.org.au |
| Brazil | CVV 188 | — | 192 | cvv.org.br |
| Canada | 9-8-8 | 9-8-8 | 911 | 988.ca |
| France | 3114 | — | 112 | 3114.fr |
| Germany | TelefonSeelsorge 0800 111 0 111 | — | 112 | telefonseelsorge.de |
| India | Tele-MANAS 14416 | — | 112 | telemanas.mohfw.gov.in |
| Ireland | Samaritans 116 123 | Text About It (HSE): HELLO to 50808 | 112 | samaritans.org/ireland, www2.hse.ie |
| Japan | Yorisoi Hotline 0120-279-338 (free, 24 h) | — | 119 | since2011.net/yorisoi, mhlw.go.jp |
| Mexico | Línea de la Vida 800 911 2000 | — | 911 | gob.mx/conasama |
| Philippines | NCMH 1800-1888-1553 | — | 911 | ncmh.gov.ph/contact-us |
| Spain | Línea 024 | — | 112 | sanidad.gob.es/linea024 |
| United Kingdom | Samaritans 116 123 | Shout: SHOUT to 85258 | 999 | samaritans.org, giveusashout.org |
| United States | 988 | 988 | 911 | 988lifeline.org, samhsa.gov/find-help/988 |
| Anywhere else | findahelpline.com | — | local emergency number | findahelpline.com |

**How these were checked (R-002):** on 2026-12-02, against the operators' and governments' own sites, **through web
search results only**. This build environment couldn't open those pages (its proxy refused every one). Some
corrections came out of that check:

- Japan: the free Yorisoi line instead of a paid Navi Dial number.
- Philippines: the NCMH toll-free number.
- Ireland: HSE's text service.

Before release, open each source page above and confirm each number. Look hardest at:

- India: Tele-MANAS 14416 is national; 1-800-891-4416 is the alternative.
- Philippines: NCMH also lists mobile numbers.
- Mexico: Línea de la Vida.
- Germany: 0800 111 0 222 is the alternative.

Then update `HelplineTable.checked`.

## Privacy

- Nothing about a screening is stored or logged: not the text, not the score, not whether a card showed.
- The Lab keeps the last 50 latencies in memory only; Delete All clears them (`crisis_lab` store, tested).
- The iPhone keeps `care` on the chat line in memory only; the Watch keeps it for the last reply in memory only.
- The guard runs on the PC; nothing leaves it.

## Heart

The Heart piece's stress check-in calls the same check: `await ctx.state["crisis_check"](text, reply_or_None)`
returns a `Care` or None. It shows the same `CrisisCardView`, using `CrisisCard.forReply`.

## Amika Lab

iPhone Lab > **Crisis guard** > **Run guard selftest** (`POST /crisis/selftest`, check `crisis_guard`) does three
things:

- The Bridge judges 3 made-up lines and times each judgement.
- It reads the guard's VRAM from Ollama's `/api/ps`.
- It reports how many it got right.

There is no spec budget; the result is reported as measured. `GET /crisis/status` gives the guard's health and the
p50 and max of recent screenings.

## Not measured

- GPU VRAM and per-judgement latency on the user's PC. The Lab check measures both there.
- Whether the user's Ollama version returns log-probabilities. Ollama added them recently; without them the score
  is 1.0 or 0.0 from the answer text.
- Whether the guard finishes within `CRISIS_WAIT_MS` on the user's GPU.
- `tel:` / `sms:` taps on a real Watch and iPhone. The simulators can't place calls.
- The helpline pages themselves (above).
- How well the guard works in languages other than English. It is English-trained; the phrase list covers explicit
  lines in 7 other languages.

## Open issues

- `/talk/stream` doesn't carry `care` yet; the streaming piece owns it.
- Screening is one turn at a time: no memory of earlier turns.
- The iPhone app has no onboarding screen yet, so the country is chosen in Settings. The default is the device's
  region, and the card says so.
