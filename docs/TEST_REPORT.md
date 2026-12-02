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

## Vision routes (2026-12-02)

- **pytest (Bridge):** 62 passed, coverage 98%. Covered: photo turned upright from EXIF, GPS and other metadata
  stripped, resized to 1024 px, too-dark check, the Ollama route (one image, English prompt, answer cleaned), the
  OpenAmika route (waits for a new description, resends every second, gives up after its timeout, sends the
  wipeable buffer itself), and the photo wiped after every path.
- **swift test:** 68 passed (the shared fixtures were regenerated with a real JPEG).
- **Not measured:** either route against a real Ollama or OpenAmika, how long they take, and the language
  OpenAmika answers in.

## M2, part 2 — app targets (2026-12-02)

- **Written, NOT compiled:** `AmikaWatch/`, `AmikaPhone/`, two UI test targets, `project.yml`. Linux has no
  SwiftUI, WatchConnectivity, AVFoundation or WatchKit.
- **Checked here:** every app source file parses (`swiftc -parse`). Both view models (`WatchViewModel`, `PhoneModel`)
  type-check against the real AmikaCore under Swift 6 strict concurrency, with small stand-ins for the
  Apple-framework services: 0 errors, 0 warnings.
- **swift test:** 71 passed. **pytest:** 70 passed.
- **Not run:** `xcodebuild`, the UI tests, anything on a device. The steps are in `docs/BUILD_ON_MAC.md`.
  `main` is not fast-forwarded past this code until they pass (D-07).

## First compile of the apps — macOS CI (2026-12-02)

Judge: GitHub Actions `macos-26` runner, Xcode 26.6, iOS 26.5 / watchOS 26.5 simulator SDKs (until D-61; from then on `macos-15`, Xcode 26.3, iOS/watchOS 26.2 SDKs)
(`.github/workflows/ci.yml`). Run 46805843172 on commit `1385435`:

- AmikaCore `swift test` on macOS (Apple's Foundation): **71 passed**. The Linux results hold on Apple's Foundation.
- `xcodebuild test -scheme AmikaPhone` (iPhone simulator): build succeeded; UI tests
  `testCameraTabShowsLookNow` and `testAllFiveScreensExist` **passed**.
- `xcodebuild test -scheme AmikaWatch` (Watch simulator): build succeeded; UI test
  `testTappingTalkShowsListening` **passed**.
- Bridge pytest on Ubuntu: passed.
- Not measured: anything on a real Watch or iPhone (speaker, haptics, mic, WatchConnectivity between real
  devices, battery). Simulator UI tests do not exercise WatchConnectivity between the two apps.
