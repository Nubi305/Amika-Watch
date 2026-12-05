# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: proxy

Run: proxy with cross-turn KV reuse: MindBench chat, a made-up 14-turn chat without then with reuse (one process
each, 1200 s limit each); per-turn first token, kept/read tokens, prefill tok/s, reply hashes, peak RSS, n_ctx, KV
bytes; tools/mind/chat_reuse_report.py checks the lead's three bars. app follows.
