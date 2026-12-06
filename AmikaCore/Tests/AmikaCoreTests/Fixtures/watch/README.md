# Watch <-> iPhone wire fixtures (WatchConnectivity)

Dictionaries as `WCMessage.dictionary()` writes them and `WCMessage(dictionary:)` reads them, in JSON. A `Data` value
(`audio_chunk`) is written here as base64; the test turns it back into `Data` before decoding. Every value is made up.

- `talk_interrupted_heard.json`: the Watch's Stop with `heard_words` (round 10): how many of her words had begun to
  play on the Watch.
- `talk_interrupted_old.json`: the same Stop from a Watch build before round 10: no `heard_words` (the iPhone keeps
  her first sentence).
- `talk_reply_sentence_start.json`: an audio chunk that begins one of her sentences, with `sentence_words` (round 10).

Read by `WatchWireRound10Tests` (AmikaCoreTests/PhoneTurnRound10Tests.swift).
