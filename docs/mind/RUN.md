# Mind workflow trigger

`.github/workflows/mind.yml` runs when this file changes on `claude/v15-phone-mind`; the line below names its jobs
(`ollama-ids`, `linux`, `proxy`, `app`). A change to this file alone does not start ci.yml (its paths-ignore
skips docs). At most one macOS job (`proxy`, `app`) at a time (R-010, R-011).

jobs: app

Run: app on the lead's ModelDownloads fix (a5ca805): launch and device build.
