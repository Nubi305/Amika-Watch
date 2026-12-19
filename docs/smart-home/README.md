# Smart home (Apple Home on the iPhone)

The brief: `docs/briefs/smart-home.md`. Ideas only from HomeClaw (MIT; R-017): no code was copied.

## How a turn goes

1. The crisis screen runs first. A flagged turn reads and changes nothing; her brain answers.
2. `HomeAskGrammar` (Swift) and `bridge/home_ask.py` (Python, the source) read a closed set of asks: reads (lights,
   power, temperature, locks, doors), lights and plugs on and off, brightness, scenes, thermostat target, lock, unlock,
   open, close, arm, disarm. `tools/gen_home_vectors.py` writes the vectors both ports are tested on.
3. AGENT.md: `home.read` (ask first by default) and `home.control` (off by default). Off asks iOS for nothing.
4. A change goes only to what their list in Settings > Her soul > Her home holds.
5. Every change is a dry run first (her read of the device now), then the write, then a read back:
   `verified`, `write_failed` or `write_unconfirmed`. Unconfirmed is said as a failure; she never says a light is off
   unless iOS read it back off.
6. Locks, doors, garage doors and security systems: an explicit yes on the next turn, within 2 minutes, every rule
   checked again at the yes; never from the Watch, Siri or a reminder; the iPhone must be unlocked; unlocking, opening
   and disarming are never done during a care episode, never on her own, one device at a time.

Code: `AmikaCore/Sources/AmikaCore/HomeAsk.swift`, `HomeModel.swift`, `HomeHands.swift`, `HomeLines.swift`;
`AmikaPhone/Services/PhoneHome.swift` (HomeKit), `AmikaPhone/Views/HomeViews.swift` (Settings). Tests:
`AmikaCore/Tests/AmikaCoreTests/HomeHandsTests.swift` (a made-up home, a fixed clock),
`amika-watch-bridge/tests/test_home_ask.py`.

## Signing

The HomeKit entitlement is added only by the TestFlight workflow's `homekit` input (default off). Off: the app has no
entitlement, `AmikaHomeKit` is NO in its Info.plist, no HMHomeManager is made, and she says Apple Home isn't set up in
this version yet. Simulator builds (Compile) never have it; tests use the fake home.

To turn it on:

1. developer.apple.com > Account > Certificates, Identifiers & Profiles > Identifiers.
2. Open the iPhone app's identifier, `<your prefix>.amikawatch` (not the Watch app's or an extension's).
3. Under Capabilities, tick **HomeKit**, then Save (confirm if it warns that profiles will be regenerated).
4. GitHub > Actions > TestFlight > Run workflow, with `homekit` set to `on`.
5. On the iPhone: Settings > Her soul > Her home, set Read my home (and, if wanted, Change my home), allow Home when
   iOS asks, then pick what she may change.

## Not measured

A real Home, the latency of reads and writes, and HomeKit's behaviour on a device (sleeping accessories, how long a
lock or a garage door takes to report its new state, the order of the permission prompt and the first home update)
were not measured. The read-back waits (`HomeSettle.device`) are guesses until a device run.
