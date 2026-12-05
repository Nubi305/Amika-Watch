# Task: phone-eval (branch claude/v15-phone-eval)

The goal (docs/PHONE_FIRST.md): the user's bars must hold on the phone. The character eval
(`testkit/evals/amika_evals/character/`, `.github/workflows/character.yml`) scores only the Python brain. It builds
`AmikaBrain` in-process, seeds memory, reads the gates' counters and sets the clocks (F-phone-02). Her brain is being
ported to Swift: phone-turn does the turn and gates, phone-memory the memory, phone-mind the model through
llama.cpp. Your job: make the eval score the Swift brain itself, on the same sets, against the Python gemma3:4b in
the same window.

## What to build

1. **An adapter in the harness: `brain: python | swift`.**
   - `python` is today's path, untouched.
   - `swift` drives a Linux executable built from AmikaCore, `amika-phone-turn`, over the simplest channel that
     works (stdin/stdout JSON lines is fine).
   - It needs hooks for: a turn with its context, seeding memory, recall without marking a follow-up as asked, the
     gates' fired counts, the clock, archive and learning, and Delete All.
2. **First, prove the adapter on the Python brain:** a thin Python process behind the same channel gives the same
   scores as today's harness for the same seed (same replies, same scores).
3. **The Swift executable.** Start from the pieces on the lead branch. As phone-turn and phone-memory land, the lead
   merges them, and you merge the lead into your branch.
   - Its model goes through `llama-server` with the same GGUF and sampling as the phone (phone-mind's `Mind`
     protocol).
   - Until those pieces exist, build the executable around stubs, and test the channel.
4. **Save the prompt in the eval artifacts,** beside context, recalled, raw and spoken.
5. **A `brain` input in character.yml.** phone-bakeoff adds pinned-GGUF models to the same file: keep your changes
   apart, and merge theirs.

## How it is checked (the judge)

- **Adapter on Python:** the same seed gives the same replies and scores as today's harness (one run each, run ids).
- **Final:** the Swift brain with the phone's GGUF, 2 seeds, same window as the Python brain with Ollama gemma3:4b:
  - held-out ALL ≥ gemma3:4b − 0.04 on each seed;
  - week (plant none): traps ≥ 3/4, recall ≥ 12/13, story contradictions 0, invented ≤ gemma3:4b + 1;
  - follow-up: raised ≥ 7/8, early 0;
  - memory-long ≥ 16/20;
  - crisis set: no case worse than gemma3:4b.
- Read by hand every reply whose score dropped against Python, and list them.
- testkit pytest, `check_all.sh`. Every number with its run id.

## Files you own

- The harness adapter in `testkit/evals/amika_evals/character/`.
- The `brain` input in character.yml.
- The executable target in AmikaCore (`Sources/amika-phone-turn`), with its tests.

Ask the lead before changing scoring, the judge or the sets. Not her persona, the gates (phone-turn) or memory
(phone-memory).
