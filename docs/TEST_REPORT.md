# Test report

## M1 — Bridge skeleton (2026-12-02)

Where: the Linux build container (Python 3.13.18). Not on the user's PC, not over a LAN.

**pytest:** 47 passed, 0 failed. Coverage 98% (`bridge/` + `main.py`; spec 25.7 asks for 80%+).

**uvicorn + curl (spec 25.7), on 127.0.0.1:8000:**

| Check | Result |
|---|---|
| `GET /health` | 200 `{"status":"ok","openamika":"mock",...}` |
| `GET /hourly-digest` without key | 401 `{"error":"unauthorized"}` |
| `GET /hourly-digest` with key | 200, mock digest: 2 NEEDS_REPLY, 1 WAITING, 1 DONE |
| `POST /talk` "Hi Amika" | 200, mock text + base64 PCM |
| `POST /look` with a tiny JPEG | 200, `photo_deleted: true` |
| `python main.py` while port 8000 is taken | exit 2, "Port 8000 is already in use…" |
| API key in `bridge.log` | 0 occurrences |

**Not measured:** latency over a LAN or Tailscale, Bridge CPU and RAM, cold start on Windows (spec 16.11). Real
OpenAmika, Gmail and vision are not connected in M1.

## M2, part 1 — AmikaCore + contract fixtures (2026-12-02)

Where: the Linux build container, Swift 6.2.4 (swift.org release, signature checked), Python 3.13.18.

- **`swift test` (AmikaCore):** 68 tests in 10 suites passed. They cover: Bridge models and client (fake network),
  Watch↔iPhone messages (22.2), audio chunking and reassembly (22.3), spoken time 12h/24h, the hourly schedule across
  daylight-saving changes, quiet hours, the hourly voice/haptic rules, settings sync, screen and complication text, the
  avatar, the offline queue, Look phrases, and the Talk state machine.
- **Contract:** the Bridge writes its real responses to `AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/*.json`.
  `pytest tests/test_contract.py` checks they still match, and the Swift tests decode the same files.
- **pytest (Bridge):** 51 passed.
- **Two bugs found by these tests and fixed:** the fall-back night announced 1am twice (D-15), and the German
  locale was read as 12-hour.
- **Not run:** on Apple's Foundation (Xcode). Linux Foundation could differ, for example in calendar or locale
  behaviour. The user runs `swift test` / `xcodebuild test` on their Mac.
