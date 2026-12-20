# The Watch's network path (watch-link step 4)

Three sources compared: Apple's TN3135 ("Low-level networking on watchOS"), watchtalk's design (ideas only, R-017; no
code copied), and what `AmikaWatch/Services/WatchResilience.swift` did before this step.

## What TN3135 says

- High-level `URLSession` (data, download, upload tasks) works for every app, routed through the iPhone, Wi-Fi or
  cellular as the system chooses.
- Low-level networking (`NWConnection`, `URLSessionWebSocketTask`, `URLSessionStreamTask`, the Network framework,
  Bonjour) works only while the app streams long-form audio, during a CallKit VoIP call (watchOS 9 and later), or for a
  DeviceDiscoveryUI listener. Otherwise an `NWConnection` waits with `ENETDOWN`, and an `NWPathMonitor` stays
  `.unsatisfied`.
- BSD sockets never work. The simulator never enforces any of this. To test on a device, turn the iPhone's Wi-Fi and
  Bluetooth off in Settings, not in Control Center.

## What watchtalk does (ideas)

watchtalk streams talk over a socket, so it needs the low-level path. It keeps that path open with a CallKit VoIP call,
opens its socket only after the call's audio session is active, and uses plain data tasks outside a call. Its device
checklist tests the rule itself first (a socket outside a call must fail), then latency, wrist-down, failures and network
changes; those ideas go into `docs/WATCH_CHECK_16.md` (step 6).

## What Amika's Watch does

The Watch app does no networking of its own. Everything goes to the iPhone over WatchConnectivity (`sendMessage` with a
reply, then the RetryQueue and `transferUserInfo`), and the iPhone does the network (R-021: no Bridge between them).
The Bridge API key never leaves the iPhone (Keychain, ThisDeviceOnly, RT-12), so the Watch could not talk to the Bridge
directly even where TN3135 allowed it.

The one thing TN3135 touched was the Watch's own `NWPathMonitor`. `WatchResilience` read it to say why the iPhone was out
of reach: an unsatisfied path meant "not connected", Wi-Fi meant "iPhone off - Amika offline", cellular meant "iPhone
far - Amika offline", any other interface meant "Open iPhone app to reconnect". On a real Watch, outside audio streaming or
a call, the monitor stays unsatisfied whatever the radios do, so that reading said "no network" when it could not know.

## Built in this step

- `WatchNetworkRule` (AmikaCore, `Resilience.swift`): TN3135 as a rule. `lowLevelAllowed(simulator:longFormAudio:voipCall:
  deviceDiscovery:)`, `pathReadable(simulator:)` (false on a real Watch: Talk is a playAndRecord/voiceChat session, not
  long-form audio and not a CallKit call), and `bannedInWatchApp`, the low-level calls the Watch app must never make.
- `WatchOwnPath.of(_:readable:)`: an unsatisfied path that cannot be read is `.unknown`, not `.none`. The Watch passes
  `readable: WatchNetworkRule.pathReadable(simulator:)`. The banner text is the same for both ("iPhone not connected"),
  so what changes is only that the Watch no longer claims to know there is no network.
- `WatchNetworkTests`: the rule; the reading; the banner on a real Watch away from its iPhone; a scan of `AmikaWatch/`
  and `Shared/` that fails if a banned call appears; a check that `WatchResilience` reads the path through the rule; and a
  check that the scan's words catch each banned call as written.

What the Watch needs when the iPhone is out of reach was already there and is kept: the RetryQueue holds requests (with
step 1's link ids, so nothing doubles when the iPhone comes back), the banner says the iPhone is not connected, and a
request that runs out of time says honestly whether it may have gone (step 3).

## Not built (proposals, each needs a decision first)

- Talk straight from the Watch to the internet when the iPhone is far. It would need the Watch's own route to a brain:
  the Bridge is out (its key stays on the iPhone, RT-12), and Amika's brain runs on the iPhone (R-021). A `URLSession`
  data task is allowed by TN3135, so this is a product decision, not a platform block.
- A CallKit call to keep a low-level path open, as watchtalk does. Amika does not stream over a socket, so it gains
  nothing, and a call UI for every Talk turn would be wrong for a companion.
- A crisis turn spoken while the iPhone is out of reach is held by the RetryQueue and screened when it arrives; the Watch
  does not screen on its own. The crisis card reaches the Watch with the reply (R-022). An on-Watch screen would be a
  separate task.

## Not measured (needs a real Watch)

- Whether `NWPathMonitor` really stays `.unsatisfied` for Amika on a device (watchOS 26/27) with the iPhone near, far and
  off. If it does, "iPhone far" and "iPhone off" never show on a real Watch; this step makes that the honest reading.
- Whether Amika's Talk audio session (playAndRecord, voiceChat) counts as long-form audio for TN3135. It is assumed not.
- WatchConnectivity's behaviour with the iPhone's Wi-Fi and Bluetooth off in Settings (the RetryQueue and link-id path
  are tested on the fake session only).
