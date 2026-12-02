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
