# Resilience: network, WatchConnectivity and failure states

The piece from the spec audit (docs/SPEC_STATUS.md 2.9). Rules and texts live in AmikaCore (`Resilience.swift`,
`RetryQueue.swift`, `CrashMarker.swift`), tested on Linux; the apps feed them what the system reports
(`Shared/NetworkMonitor.swift`, `AmikaPhone/Services/PhoneResilience.swift`, `AmikaWatch/Services/WatchResilience.swift`).
**Nothing here has run on a real Watch or iPhone**, and until a macOS CI run on this branch finishes, the app code
has not been compiled or UI-tested either: its judges so far are the AmikaCore tests, source scans and `swiftc -parse`
(see "Not measured"). Reviewed in docs/reviews/v15-resilience.md.

## What the user sees

| State | iPhone | Watch |
|---|---|---|
| No interface at all | "Airplane Mode - Amika offline" on Home; no retry timer | "Airplane Mode - Amika offline" (+ last digest age), from the iPhone's report |
| Interfaces but no route | "No internet" on Home; no retry timer; the Bridge is asked at once when the network returns | ErrorMatrix's "iPhone Wi-Fi off" line, from the iPhone's report |
| Bridge unreachable on the home Wi-Fi | "PC asleep - Wake PC to talk to Amika" | "Bridge sleeping - last digest X ago", or the PC asleep line when there is no digest |
| Bridge unreachable elsewhere | the digest's own "Bridge offline" banner, as before | as before |
| Plain HTTP on a Wi-Fi that is not home | "You are on public WiFi - Use Tailscale or VPN, not HTTP" on Home and in Settings > Bridge; requests are held back | - |
| Low Power Mode | "Low Power - hourly digest only"; automatic digest fetches at most hourly | same line |
| iPhone nearly out of space, or a save failed for space | "Storage full - Delete old chats" + [Delete All] (opens Settings) | - |
| iPhone unreachable, Watch on its own cellular | - | "iPhone far - Amika offline" (+ last digest age) |
| iPhone unreachable, Watch on its own Wi-Fi | - | "iPhone off - Amika offline" |
| iPhone unreachable, Watch online through the iPhone | - | "Open iPhone app to reconnect" |
| WatchConnectivity activation failed | Settings > About > Apple Watch: "WatchConnectivity failed - restart both apps" and the error code; also rows for paired, Watch app installed, reachable | the same line as a banner |
| The app ended in front without leaving | "Amika crashed last time - Send report?" [Send] [Dismiss] | same |

## Decisions

| # | Decision | Why | Rejected |
|---|---|---|---|
| R1 | "Home" is the Wi-Fi subnet (address and mask of `en0`) on which the Bridge last answered over plain HTTP. On another subnet, plain HTTP is public Wi-Fi: warned on every path change and **held back** (`PhoneModel.client()` throws the warning). HTTPS, a VPN interface (Tailscale) and cellular need no warning. Saving the connection forgets home. | Reading the SSID needs the Access WiFi Information entitlement and location permission; the subnet needs neither. The API key would otherwise cross a shared network in clear text (spec 20.1 threat 7). | SSID lookup; warning only (the key still leaks); asking the user to mark networks as trusted. |
| R2 | Airplane Mode is "the path is unsatisfied and the system lists no interface"; anything else unsatisfied is "No internet". | iOS has no public Airplane Mode API. | Private API (spec 16.13-d). |
| R3 | A Talk turn that failed for want of the iPhone is **dropped, not replayed**: the Watch says "iPhone is back - Tap Talk to say it again" once, if the iPhone returns within 5 minutes. | No audio is ever stored (spec 2.7), and a queue that survives an app kill would put speech on disk. | Keeping the recording in memory or on disk for a replay. |
| R4 | The retry queue holds at most 5 requests, never audio, in UserDefaults (`amika.retryQueue`, removed by Delete All). A failed send that finds the queue full is given up ("Not sent"). A Look lives 120 s, a reply or Send to Phone 24 h, the rest 1 h. Each request gets its first send and one retry (spec 22.5), then "Not sent". | A photo taken minutes after the user asked is a surprise, not an answer; a dictated reply is worth keeping for the day. | Unbounded queue; retry until it works; SwiftData. |
| R5 | The crash marker is set only while the app is in front and cleared when it goes to the background. The report is one fixed line of versions (app, version, build, OS, time sent) posted to the existing `/feedback`; the Watch hands it to the iPhone by `transferUserInfo`; the iPhone keeps up to 5 until the Bridge answers. Never offered in the simulator. | The system ends background launches without telling the app, so a flag there would cry crash every day. `/feedback` needs no new endpoint or schema; no message text leaves the device. Xcode and UI tests kill the app in front every time. | MetricKit (needs days and a paid account for most of it); a new Bridge endpoint; sending logs. |
| R6 | Bridge health checks back off 5, 10, 20, 40, 60 minutes after failures (ErrorMatrix's `bridgeDown` policy) and stop while offline; a network change asks at once. | Spec 16.10 "Retry every 5 min, backoff"; a fixed timer woke the radio for nothing in Airplane Mode. | Fixed 5 minutes. |
| R7 | On cellular or in Low Power, automatic digest fetches run at most once an hour; a tap (iPhone or Watch) always fetches. Background refresh is asked for with the cellular cadence (`BackgroundRefreshPlanner`). | Spec 21.4 and 16.3. | Blocking manual refresh too. |
| R8 | The Watch tells "iPhone far" from "iPhone off" by its own network path (own cellular = far, own Wi-Fi = off, path through the iPhone = open the app). | watchOS does not say where the iPhone is. A heuristic in the spec's words beats one generic line. | One line for all three. |
| R9 | Logging is `os.Logger` (`Shared/AmikaLog.swift`), subsystem = the app's bundle id; only message types, states, counts and error codes are public. A Linux test fails on any `print(` in app code and on any `sendMessage` without a logging error handler. | Spec 16.12, 21.1, 22.5. | Logging `localizedDescription` publicly. |
| R10 | When the iPhone's digest refresh gets "not modified", it sends the Watch a `digest_current` (digest id and time, about 100 bytes; `sendMessage` when reachable, else one queued `transferUserInfo`, older ones cancelled). The Watch counts the digest it holds as fresh again and replans its hourly lines; if it holds another digest or none it asks once, and a request from the Watch is answered with the whole digest even on a 304. | Day-in-life finding: with an unchanged inbox the Watch's 09:00 line said "Tap for your digest" although the same thread still waited. | Re-pushing the whole digest (10 items with snippets) twice an hour for nothing. |

## Limits of the public Wi-Fi hold-back (R1)

- With no home remembered (first set-up, after Delete All, after Save & Test Connection) and a Bridge URL by name
  or on the current subnet, the request goes out and the network that answers becomes home: saving the connection on a
  foreign Wi-Fi trusts that Wi-Fi.
- A network that uses the home subnet passes as home.
- A Tailscale address (100.64.0.0/10) or `*.ts.net` name is never held back; other VPNs count only if iOS reports
  the tunnel as an "other" interface (not measured), otherwise plain HTTP through them is held back on a foreign Wi-Fi.
- At a cold launch the verdict is made from the Wi-Fi address alone until the first path report, and the address is
  read again before every plain-HTTP request.
- On cellular or in Low Power an automatic digest fetch that is skipped confirms nothing, so after a skipped hour the
  Watch's digest can still age past 75 minutes (spec 21.4 wants the hourly cadence).

## Not measured

Everything on a device. In particular: what `NWPathMonitor` reports in Airplane Mode with Wi-Fi switched back on;
whether `en0` is the Wi-Fi interface on every iPhone (true on all known ones); a café that happens to use the home
subnet (it passes as home: the warning is then missing); the Watch's own-path heuristic (R8); whether a force-quit
from the app switcher always passes through the background first (if not, the crash question appears after it);
the storage threshold (20 MB free); delivery times of the queued link report and crash report.

## Open

- The Watch has no storage-full handling (its caches are a few KB of UserDefaults).
- A crash in the background is not seen (R5).
- A dictated reply waiting for the iPhone sits in the Watch's UserDefaults for up to 24 h (removed by Delete All).
- After Delete All the iPhone still holds unsent crash reports (versions only) in memory until the app restarts.
- The source-audit tests read text; they cannot see a runtime isolation trap like review B1.
- `OfflineQueue` in AmikaCore is no longer used by the Watch (replaced by `RetryQueue`); left in place for other branches.
