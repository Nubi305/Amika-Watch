# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: proxy

Run: proxy, where reuse's prefill time goes: MindBench reusecost (A reuse, B restore, C forget, alternating in one
process, a line per part), then the 14-turn chat without and with reuse again. app follows.
