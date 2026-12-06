# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: proxy

Run: proxy, the learn call in a second sequence on the M1 runner (CPU, 2 threads): three runs (today, side, side with
learn calls), 8 chat turns each, her prefix restored; read tokens, peak RSS, the learn call's time and her next turn's
first token. A proxy for the iPhone, not the iPhone.
