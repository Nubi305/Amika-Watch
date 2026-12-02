# Plan

Goal: Amika Watch v1 as in `AMIKA_WATCH_SPEC.md`; done = spec section 13, checked on a real Watch + iPhone.

## Build order (spec section 9)

| Step | What | Where it is tested |
|---|---|---|
| **M0** | OpenAmika API discovery → `docs/OPENAMIKA_API.md` | Done from source. Running it (M0-2, M0-4) waits for the user's PC at M4. |
| **M1 (first, done 2026-12-02)** | Bridge skeleton (`amika-watch-bridge/`, layout of spec 25.1): config, auth + rate limit, no-PII logging, schemas (25.4), `/health`, `/talk`, `/hourly-digest`, `/reply`, `/look` returning mock data, OpenAmika down → `fallbackText` | `pytest` here, plus `uvicorn` and the curl checks of 25.7 |
| M2 (code written, waiting on Mac build) | Watch + Phone apps on the mock Bridge. Done and tested here: `AmikaCore` (71 tests), Bridge `/audio`, both vision routes. Written, not compiled: Watch + iPhone apps (XcodeGen `project.yml`), UI tests. Next: the user runs docs/BUILD_ON_MAC.md | `xcodebuild test` + simulator **on the user's Mac**. Shared logic (time formatting, digest sort, quiet hours, settings sync, audio chunking) kept in a plain Swift package so it has unit tests. |
| M2b | Look end to end | Needs the vision fallback approved (D-06); real iPhone |
| M3 | Complication + hourly | Real Watch |
| M4 | Real OpenAmika: Socket.IO talk, STT, TTS, avatar state | Bridge tests with a fake brain here, then the user's PC |
| M5 | Gmail + Outlook triage with Ollama, reply | Bridge tests with recorded fake API responses here, then the user's real Gmail |
| M6 | Health, settings sync, quiet hours, camera toggles | Bridge tests here, then devices |
| M7 | Polish, README, PRIVACY, sideload, spec section 8 checklist | Devices |

## How every change is tested

- **Bridge:** `pytest` (spec 25.7 asks for 80%+ coverage). No network: OpenAmika, Gmail and Ollama are faked.
- **Swift:** XCTest via `xcodebuild test`. These run only on a Mac with Xcode 26.3 or newer (D-61). Until the user runs them, they
  are reported as **not run**, never as passing.
- **Device-only checks** (speaker, haptics, battery, sideload): the user runs them. Each is reported as **not measured**
  until they do.
- Push only with all runnable tests passing. `main` is fast-forwarded only then. Never force-push.

## What done looks like

Spec section 13, all true on real hardware, plus `pytest` and `xcodebuild test` green. This container can finish M1
and the Bridge side of M4–M6. M2, M3 and the section 8.2 checks need the user's Mac, iPhone, Watch and PC.

## Waiting on the user

- **D-06:** which vision fallback (mimic OpenAmika's camera WebSocket, or a separate Ollama vision model).
- **OpenAmika's own models:** they default to paid ones. To keep the stack free, set its roles to Ollama models
  on its Setup page.
