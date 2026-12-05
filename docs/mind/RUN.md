# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: linux,proxy

Run: proxy with the first-token breakdown (one cold turn, then 5 restored: restore ms, tokens read, prefill tok/s,
first token, decode), each repack with its own time limit; linux for the engine's timing test. app follows.
