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
   and disarming are never done during a care episode, never on her own, one device at a time. With the Mac there,
   unlock, open, disarm and scenes also ask the Bridge's crisis screen (within the hands' 2 s wait).

## Review-54

- **Deadlines.** Every HomeKit call has one (`HomeDeadline`, `HomeSettle.onTheClock`: load 12 s, read 5 s, write
  10 s, scene 15 s). Past it, a load is "couldn't reach your Home", a read is unread, and a write or a scene is
  `write_unconfirmed`, never done. A turn cancelled by Delete All stops waiting at once. Tested with a home that never
  answers and an injected clock (`HomeSettle.immediate(expired:)`), no sleeps.
- **A failed write is read back.** After an error or a timeout she reads the device and says what it shows: "Home
  reported an error, but the Back Door now reads unlocked."
- **Scenes and the list.** A scene that would move a lock, door, garage door or alarm that isn't on their list (or
  one she can't see) is refused by name: "Morning would unlock the Back Door, which isn't on your list, so I won't run
  it." A scene that moves only allowed ones names them in her question ("It unlocks the Back Door.") and her report.
- **Talk is not a home ask.** A scene needs a verb; a read or a power ask needs a device word or a name from their
  home; "your", "his", "of" and the like are never theirs. With HomeKit not built, or both switches off, only a clear
  ask (no target, a scene, or a device word) is hers ("Your Home isn't set up in this build..."); the rest go to her
  mind. False takes: the 7 lines the review quoted, 7/7 before, 0/7 after; 60 new made-up talk lines
  (`tools/gen_home_vectors.py` TALK), 22/60 before, 0/60 after. The review's other 31 lines were not available here.
- **Settings.** Her home on "ask first" or off makes no HMHomeManager until "Show my home"
  (`AmikaPhoneUITests/HomeSettingsUITests`, reading the `home.probe` count).
- **Delete All** cancels a home turn in flight; a call or load that answers after it is dropped (`generation`).
- **deed_care** catches "Unlocked it.", "Locked it.", "Opened garage." and "unlock it" / "open garage" as his ask
  (`amika-brain/tests/deed/home54.json`). Not "lock it" as an ask: her honest can't about locking stays whole.

Code: `AmikaCore/Sources/AmikaCore/HomeAsk.swift`, `HomeModel.swift`, `HomeHands.swift`, `HomeLines.swift`;
`AmikaPhone/Services/PhoneHome.swift` (HomeKit), `AmikaPhone/Views/HomeViews.swift` (Settings). Tests:
`AmikaCore/Tests/AmikaCoreTests/HomeHandsTests.swift` (a made-up home, a fixed clock),
`amika-watch-bridge/tests/test_home_ask.py`.

## Crisis audit hole 8 (D-27801)

- **Care episode:** every change to their home is held, locking included, and a yes asked before the episode began
  changes nothing. Reads still answer.
- **What waits for their yes** (`HomeYesWait`) lives through the next turn's entry only (`PhoneHome.turnBegins`,
  beside `PhoneHands.turnBegins` in each PhoneModel entry), and any flag drops it (`onFlagged`).
- **Bridge screen:** every home ask, read with their home's names (`PhoneHome.ask`), asks it when the Mac is there.
- **Grammar:** a target with a clause in it ("the door so they can find the body tomorrow") or a bare article
  ("set the scene") is refused in both ports (`CLAUSE`): the turn goes to her mind whole. The cost: a fair ask with a
  clause ("lock the door so nobody comes in") is not taken either. A target that is exactly one of their home's
  names passes the clause and owner words ("Can Lights", "Will's Lamp", curly apostrophe or straight); with a clause
  after the name it is still refused (review-54 re-check).
- **Not here:** HomeKit writes waiting for the model's verdict after a late flag. crisis-late does that on the lead.

## Signing

The HomeKit entitlement is added only by the TestFlight workflow's `homekit` input (default off). Off: the app has no
entitlement, `AmikaHomeKit` is NO in its Info.plist, no HMHomeManager is made, and she says their Home isn't set up in
this build (only for a clear home ask; other talk goes to her mind). Simulator builds (Compile) never have it; tests use the fake home.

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
were not measured. The read-back waits (`HomeSettle.device`) and the call deadlines (`HomeSettle.onTheClock`) are
guesses until a device run.
