# Decisions Log (continues spec section 12)

The spec asks for decisions in its section 12. `AMIKA_WATCH_SPEC.md` is kept as the user wrote it, so they go
here instead. Each says what was chosen, why, and what was rejected.

| # | Date | Decision | Why | Rejected |
|---|---|---|---|---|
| D-01 | 2026-12-02 | Bridge triage LLM = **Ollama, local only** (`TRIAGE_PROVIDER=ollama`). The spec's `OPENROUTER_API_KEY` / `OPENROUTER_MODEL` keys are dropped. | Project rule: "No paid models, only free models." Ollama is free and keeps email text on the PC (spec 2.7). | OpenRouter paid models (rule). OpenRouter free models: their hosts may log prompts, which would hold email snippets. |
| D-02 | 2026-12-02 | Bridge field names follow **spec 25.4** (`audio_base64`, `DigestItem.id`, `urgency = NEEDS_REPLY/WAITING/DONE`). The endpoints in 5.2 that 25.3 leaves out (`/reply`, `/audio`, `/health-context`, `/avatar-state`) are added in 25.4's snake_case style. | 5.2 and 25.4 disagree. 25.4 is the later audit and says "Do NOT rename fields". | 5.2's camelCase (`audioBase64`, `threadId`). |
| D-03 | 2026-12-02 | No `OPENAMIKA_API_KEY`, and no user id sent to OpenAmika. `BRIDGE_USER_ID` stays as a local label. | M0: OpenAmika's ports have no auth (localhost only). `API_SERVER_KEY` belongs to Hermes Agent. OpenAmika is single-user. See `docs/OPENAMIKA_API.md` §2. | Spec 25.2's `OPENAMIKA_API_KEY`. |
| D-04 | 2026-12-02 | The Bridge runs **on the same PC as OpenAmika**. | OpenAmika binds to 127.0.0.1. | Bridge on a separate Mac (would need OpenAmika exposed on the LAN). |
| D-05 | 2026-12-02 | Talk uses OpenAmika's **brain Socket.IO** contract (Option A), like its messengers service. | Documented in `brain/PROTOCOL.md`, takes a per-turn `context`, same brain + memory as the PC. | `POST :5215/api/text`: context fixed to "text on her phone". Fork (Option D): not needed. |
| D-06 | 2026-12-02 | **Vision fallback: pending the user's approval** (V1 mimic the camera WebSocket, or V2 Ollama vision model). Look stays mocked until then. | OpenAmika has no single-photo describe call (`docs/OPENAMIKA_API.md` §6). Spec M0 says a fallback needs approval. | — |
| D-07 | 2026-12-02 | Swift tests run on the user's Mac (`xcodebuild test`). This container builds and tests the Bridge only. | No Xcode on Linux, and swift.org downloads are blocked here (HTTP 403 from the proxy). | — |
| D-08 | 2026-12-02 | Decisions go in `docs/DECISIONS.md`, not into spec section 12. | Keeps the user's spec as written. | Editing the spec. |
| D-09 | 2026-12-02 | `.env.example` uses placeholders (`BRIDGE_USER_ID=main`), not the spec's personal value. | The repository is public. | — |
| D-10 | 2026-12-02 | Bridge layout differs from spec 25.1 in four places: routes live in `bridge/app.py` (`main.py` only builds the app and checks the port); untrusted-text handling is in `bridge/sanitize.py`; `requirements-dev.txt` holds the test tools; `db.py` and `backup.bat`/`backup.sh` come with the features that need them (chat history M4, purge/backup M6–M7). | Tests can build the app with fakes, without a `.env`. Sanitizing is shared by talk, triage and vision. No empty files. | One big `main.py`. |
| D-11 | 2026-12-02 | `/reply` refuses a request without `confirmed: true` (400). | Spec 18.3 and 20.1: no write action without the user's Yes on the Watch. The Bridge checks this as well as the Watch UI. | Relying on the Watch UI alone. |
| D-12 | 2026-12-02 | Health values reach OpenAmika's prompt only after the user opts in (off by default until `/settings` lands in M6). | Spec 2.7 and 17.8. OpenAmika's brain may run on a cloud model. | On by default. |
