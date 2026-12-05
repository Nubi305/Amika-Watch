# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: sim

Run: sim, MindBench built for the iOS simulator and run in it (simctl spawn): reusecost, reuse on vs off alternating
in one process, with medians. app follows.
