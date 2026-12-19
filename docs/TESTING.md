# Testing: what each check guards and how to run it

Spec 23 asks for tests at every layer. This page lists the checks that run on every push and what each one proves.
"Not measured" below means no check covers it yet (rule R-002).

| Layer | Where | Runs on | Command |
|---|---|---|---|
| Bridge (Python) | `amika-watch-bridge/tests/` | `bridge` job, ci.yml | `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (CI adds `--cov-fail-under=80`) |
| AmikaCore (Swift logic) | `AmikaCore/Tests/` | Linux sessions; `apple` job (macOS); `swift-coverage.yml` | `cd AmikaCore && swift test` |
| Swift coverage gate | `.github/scripts/swift_coverage.py` | `swift-coverage.yml` (Linux, `swift:6.2` container) | see below |
| Static guards | `.github/scripts/check_guards.py`, `lint_plists.py` | `bridge` job: `pytest .github/scripts`, `lint_plists.py` | `python3 .github/scripts/check_guards.py` |
| App UI tests | `AmikaPhoneUITests/`, `AmikaWatchUITests/` | `apple` job (macOS simulators) | `xcodebuild test -scheme AmikaPhone` / `-scheme AmikaWatch` (docs/BUILD_ON_MAC.md) |

## Static guards (`check_guards.py`)

The spec's "true by inspection" rules, as checks. Each reads Swift source through a small lexer that drops comments
and keeps string literals apart, so a comment that names a banned API is fine and a string that holds one is caught.
`test_check_guards.py` copies the repository to a temp folder, plants one violation per guard and expects it caught;
it also expects the real repository to pass. A guard that fails names the file, the line and the spec rule.

| Guard | Spec | Fails when |
|---|---|---|
| `no_camera_on_watch` | 2.1, 1.4, 16.16 | `AVCapture*`, `UIImagePickerController` or `DataScannerViewController` in `AmikaWatch/`, `AmikaComplication/` or `Shared/` (Shared is compiled into the Watch) |
| `no_network_on_watch` | 2.2, 22.1-a | `URLSession*`, `NWConnection`/`NWBrowser`/`NWListener` (`NWPathMonitor` is allowed: it only reports whether the device is online), a WebSocket task, AmikaCore's `BridgeClient`/`URLSessionTransport`/`Pairer`, or an `http(s)://` string in a Watch target. The Watch talks only through WatchConnectivity. AmikaCore itself holds the iPhone's network code and is linked into the Watch, so the guard checks what the Watch targets *use* |
| `no_keys_on_watch` | 7, 13.12b, 20.4 | `apiKey`/`api_key`, `X-API-Key`, `SecItem*`, `kSec*` or `Keychain*` in a Watch target |
| `no_keys_in_wc_messages` | 7, 20.4 | Any `WCMessage` case, or any AmikaCore type it carries (walked recursively), has a field or wire key named like a key, token, secret, password, credential, bearer or cookie |
| `no_remote_packages_or_analytics` | 17.2, 16.12-c | A `url:` package in `project.yml` or `.package(url:` in a `Package.swift` not in `ALLOWED_REMOTE_PACKAGES` (by URL: FluidAudio only, Lite's voice behind `AmikaVoiceKit`, docs/LITE.md) or not pinned with `exact:`, an analytics or crash SDK name (Firebase, Crashlytics, Sentry, Mixpanel, ...) in project.yml, Package.swift or a Swift `import`, or one in the Bridge's requirements |
| `no_push_entitlement` | 18.6, D-005 | `aps-environment` in any `.entitlements` file or project.yml |
| `wc_send_has_error_handler` | 22.5-g | A `.sendMessage(` / `.sendMessageData(` call with no error handler, `errorHandler: nil`, or an empty one (`{ _ in }`); an empty `onError` to the Watch's `connectivity.send` (it goes straight to `sendMessage`; log with `AmikaLog.sendFailed`) |
| `wc_channels` | 22.1-d/e | `digest_push` handed to anything but `transferUserInfo`, settings to anything but `updateApplicationContext`, `updateApplicationContext` carrying anything but settings, or the iPhone's digest/settings send no longer found |
| `non_goals` | 1.4, 16.16-b, 18.2, 26 "never" | A DM source (WhatsApp, Telegram, Instagram, Messenger, Discord, WeChat, Snapchat) in Swift or the Bridge, a mail `Literal[...]` with more than gmail/outlook, Desk Mode itself (a `desk_mode` key; a `"continuous"` mode string in Swift, or in the Bridge unless `/look` still refuses it 400 `not_in_v1`; spec 24.1's disabled "Desk Mode" placeholder is fine), or a persona prompt ("You are Amika", `LanguageModelSession`) outside the documented files (`LiteMode.swift`, `LiteAmika.swift`, the Bridge's `persona_cache.py`; docs/LITE.md; and the iPhone's mind, `PhoneBrain.swift`; D-70, docs/PHONE_BRAIN.md) |

`lint_plists.py` (run by the `bridge` job) checks the plists and entitlements:

- the permission strings spec 17.1 requires are present and long enough to explain why;
- no key appears twice in one `<dict>` (Info.plists and entitlements);
- spec 17.1 / D-011: the five targets' bundle IDs nest under the iPhone's (`.watchkitapp`, `.watchkitapp.faces`,
  `.widgets`, `.share`), each Info.plist uses `$(PRODUCT_BUNDLE_IDENTIFIER)` and the same `AmikaAppGroup`, each entitlements file
  has exactly that App Group, project.yml wires each target to its own plist and entitlements, and the Watch's
  `WKCompanionAppBundleIdentifier` is the iPhone app's;
- spec 16.15: every `NSHealthShareUsageDescription` (the Health permission prompt) says "not medical advice".

What these can't see: code reached through a string at run time, what a remote package brings in, Swift the lexer
misreads (regex literals), and the built binary (no private-API symbol scan yet, 16.13-d: not measured).

## Swift coverage (`swift-coverage.yml`)

`swift test --enable-code-coverage` for AmikaCore on a Linux runner, then `swift_coverage.py` counts line coverage of
`Sources/` only (tests and `.build` left out) and fails under **60%** (spec 23.1-e, 24.5). The per-file table goes to
the run's summary. Code behind `#if canImport(<Apple framework>)` is not compiled on Linux, so it is neither covered
nor counted there.

Locally:

```sh
cd AmikaCore && swift test --enable-code-coverage
python3 ../.github/scripts/swift_coverage.py "$(swift test --show-codecov-path)" --fail-under 60
```

Measured 2026-12-02 by `swift-coverage.yml` (run 46986651680, Linux, `swift:6.2`), 1,168 tests: **93.8%** (12,506 of 13,326 lines). The app targets' own code
(AmikaPhone, AmikaWatch, Shared) has no coverage number: not measured.

## UI flows added by ci-guards

Each lives in its own file and uses the existing launch arguments. A flow the app can't reach yet ends in `XCTSkip`
naming the SPEC_STATUS row, not a red test; the skip text says what is missing.

| File | Flow | Spec | State |
|---|---|---|---|
| `AmikaPhoneUITests/DigestReplyUITests.swift` | Demo Mode digest -> thread -> Send asks for a confirmation; Cancel sends nothing; Send Reply on a Demo thread says "Demo Mode - nothing was sent" | 23.1-j, 13.4, 18.3, 16.2 | Runs (Demo Mode: no Bridge key under `-AmikaUITest`) |
| `AmikaPhoneUITests/DynamicTypeUITests.swift` | (design's, D-46, replaced ci-guards' version) every screen's key text reachable at default and largest text size, one test per size; each reach gives up within 90 s (`testAReachForAMissingIdentifierGivesUpWithinTheBudget`); Apple's text-clipped audit fails on any issue | 16.9, 21.7, 23.1-k | Runs |
| `AmikaPhoneUITests/SettingsGroupsUITests.swift` | Settings' root list opens each group; Apple's audit on every group screen in light and dark with the shared AuditRules (Look and Design audit only the root now) | 16.9, 4.2 | Runs |
| `AmikaPhoneUITests/ReduceMotionUITests.swift` | With Reduce Motion on, two pictures of Amika 1.5 s apart are identical | 21.7 | Skips unless the simulator has Reduce Motion on (no launch argument turns it on) |
| `AmikaWatchUITests/WatchReplyUITests.swift` | Digest -> thread -> suggested reply -> Send -> "Yes" -> "Queued - will send when iPhone connects" | 23.1-j, 13.4, 18.3 | Runs with `-AmikaSeedDigest` (DEBUG only: AmikaCore's Demo digest; the Watch otherwise gets its digest only from the iPhone) |
| `AmikaWatchUITests/TalkStopUITests.swift` | Talk -> Listening -> Stop -> "Tap to Talk" -> Back -> Home | 13.10, 4.6 | Runs |
| `AmikaWatchUITests/PhoneUnreachableUITests.swift` | Without `-AmikaUITest` (no iPhone): Look Now says the phone is needed | 16.10, 22.5 | Skips: without `-AmikaUITest` the Watch first run (16.2) covers Home and no launch argument skips only it |
| `AmikaWatchUITests/AccessibilityOrderUITests.swift` | VoiceOver order on Home: time, Talk, Digest, Look, Settings; Home at the largest text size, scrolled with the Digital Crown (a swipe from mid-screen lands on the hold-to-talk area) | 16.9, 19.5, 21.7 | Runs |

Not covered by a UI test yet: no internet and a hung Bridge (iPhone-side states with no launch seam), the
complication, widget and Live Activity rendering (lead, SPEC_STATUS 2.18), the Watch `.app` size (installer's
`.ipa` checker owns it).
