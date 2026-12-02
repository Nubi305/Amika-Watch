# Review: mac-brain (claude/v15-mac-brain @ 5e15021), first review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. Base 6570d98.

**Verdict: fix.** The code is sound and all tests pass, but the voice and ears cannot be installed on an Intel Mac,
and an Intel Mac gets an 8B model by default instead of the brief's gemma3:4b.

## Blocking

### B1. amika-brain/requirements-voice.txt (and testkit/requirements.txt, which it includes)

Two pins have no macOS x86_64 wheel and no sdist, so `pip install -r requirements.txt -r requirements-voice.txt`
fails on an Intel Mac: torch==2.15.0 (only macosx_14_0_arm64 for cp312; the last torch with a macOS x86_64 cp312
wheel is 2.2.2) and onnxruntime==1.32.0 (a hard dependency of faster-whisper 1.2.1; arm64 only; the last with a
macOS x86_64 cp312 wheel is 1.23.2). Checked against PyPI's JSON file lists for all 110 `==` pins (cp312); every
other pin has an x86_64 macOS or pure-Python wheel. Failure: neither Kokoro nor faster-whisper installs, so B-lite
on an Intel Mac is typed Talk with the system voice only, while README line 15, hardware.tier_for's note and the
`--check` fix line promise otherwise. Fix: an Intel-Mac requirements file (or markers) with torch 2.2.2 and
onnxruntime<=1.23.2. Not checked: whether kokoro 0.9.4, transformers 5.25.0 and numpy 2.5.5 work with torch 2.2.2
(torch 2.2 was built against NumPy 1.x).

### B2. amika-brain/amika_brain/hardware.py tier_for

`tier_for(16, "x86_64")` returns qwen3:8b with num_ctx 8192 (run). D-61 says CPU only, a small model; the Bridge's
TALK_TIMEOUT_S default is 10 s (bridge/config.py:95); the system prompt is about 1,700 tokens and holds the clock
time before the format block, so part of it is re-evaluated every turn. Whether an 8B model on a 6-core Intel CPU
answers within 10 s: not measured. Fix: non-arm64 Macs get gemma3:4b / 4096, with a test that asserts the model.

## Non-blocking

- N1. Delete All leaves config.json (user_name, city) in the data folder (probe: wipe 200, fact deleted,
  config.json still held both). README says Delete All "wipes it": say what stays, or clear those two keys.
- N2. memory.py wipe(): if an unlink fails after close(), `_open()` never runs and `store.db` stays None; every later
  turn fails ("model failed: AssertionError") until restart while /api/evo/health says ok. Reopen in a `finally`.
- N3. The Kokoro voice server on :8002 (openamika_protocol/voice.py) has no Host/Origin guard: a foreign Host and
  Origin get 200 on /socket.io and /ping where brain and gateway give 403 (DNS rebinding could make it speak).
  Append `guard` in __main__.serve.
- N4. `--check` while amika-brain itself serves Kokoro on :8002 reports "OpenAmika's voice server (her own voice)"
  (read, not run).
- N5. `voice_url` is not loopback-checked (only ollama_url is); a non-local value would send her reply text off the
  Mac through the Bridge. User-set only.
- N6. Learned facts from `mind.facts()` go back into every system prompt, and the Bridge's `context` is inserted
  unframed between persona and format: a reply shaped by mail could become a lasting fact. Worth a hostile-context
  test.
- N7. CI runs amika-brain/tests with the Bridge's packages (python-socketio 5.17.0, Python 3.13), not amika-brain's
  pins (5.18.1, Python 3.12); the two requirement files together don't resolve.
- N8. Tests use the placeholders "Sam" and "Miami": use clearly fictional places.
- N9. An empty model reply keeps a complete, empty turn in session history (read).

## Checked and fine

Loopback-only Ollama URL (userinfo tricks resolve to the real host; proxies ignored); no OpenRouter, API key or other
transport in amika-brain; `--host` other than loopback refused; brain and gateway refuse a foreign Host or Origin;
Delete All through the Bridge's DELETE /data (memory files and -wal/-shm removed, waits while she answers, late
writes stopped); memory refuses a path inside the checkout, folder 0700, file 0600, logs carry error kinds only;
persona NOTICE carries OpenAmika's MIT text and copyright and says the character stays MekaHime's; no personal name
of the user in the branch or its history; the stand-in rename keeps imports working (26 tests); CI wiring.

## Claims not checked

Anything on a Mac (install, Ollama, speed, memory, launchd); Ollama tags and behaviours (fake server in tests);
the persona's faithfulness to OpenAmika at eaf2a641; the small.en SHA-256 pins; the README's simulated talk-loop
numbers; whether torch 2.2.2 + onnxruntime 1.23.2 run Kokoro and faster-whisper on Intel macOS.

## Merge notes

- Into the lead: conflicts only in memory/INDEX.md and memory/STATE.md. ci.yml auto-merges.
- talkloop-b e03952a on top: git follows the rename; its persona line lands in
  amika-brain/openamika_protocol/models.py; only memory/STATE.md conflicts.
- dayinlife on top: one conflict in the header comment of talkloop.yml (keep both); its job keeps
  `hashFiles('testkit/openamika_standin/models.py')`, a path that no longer exists: point it at
  amika-brain/openamika_protocol/models.py.
- After merging, no stale testkit/openamika_standin/{brain,gateway,models,voice,vision}.py may remain (they would
  shadow the shared code).

## Tests (5e15021, Linux, Python 3.13)

Bridge 1260 passed, 8 skipped; bandit clean; amika-brain/tests 127 passed (in the Bridge's environment, as CI runs
them); no Swift change.

## Lead's check of the fixes (140403e, merged a55aca46)

B1: amika-brain/requirements-voice-intel.txt has no torch line; ears are faster-whisper on CTranslate2 4.9.1 and the
voice is Kokoro through onnxruntime 1.23.2 (amika_brain/onnx_voice.py); the README's Intel section says nothing was
run on the user's own Mac. B2: hardware.py's INTEL tier is gemma3:4b / 4096 whatever the memory, with idle fact
learning off. The author reports N1-N9 done and D-63 (Genie as her voice) added. On the merged lead: Bridge 1964
passed, 15 skipped; amika-brain/tests 159 passed, 1 skipped (in the Bridge's environment). The talk loop's stand-in
persona line from talkloop-b survives the move to amika-brain/openamika_protocol/models.py; talkloop.yml's cache keys
now point there. Install and speed on an Intel Mac: the Intel run is pending (not measured yet).
