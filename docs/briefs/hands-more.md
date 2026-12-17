# Brief: hands-more (more she can do for the person, each behind AGENT.md)

Branch `claude/v15-hands-more`, from the lead (which has soul's AGENT.md and errands steps 1-7 after batch43). Opus
builds; a reviewer reads before the merge (R-013). The lead dispatches the Compile.

## Why

The person, 2026-12-17: "what next to do to make her better, more access to do things". Errands gave her calendar,
lists, weather, places, music, quick facts, and messages and calls through the system sheets. This round adds the
next most useful doors, each one a tool in AGENT.md (on / ask first / off, enforced in code where the tool is called,
default stated below), each one closed-grammar, each one honest about what it did (the deed rules).

## What to build (iPhone first; Mac where it applies)

1. **Run their Shortcuts** (`shortcuts.run`, default ask first): "run my Morning shortcut", "start my Driving
   shortcut". She reads the shortcut name from a closed grammar, asks "Run Morning?" (ask first), and on their yes opens
   `shortcuts://run-shortcut?name=...` (URL-encoded). She says she opened it, never that it ran or what it did (iOS
   does not tell her). No list of shortcuts is read (iOS does not allow it): an unknown name just fails in Shortcuts.
2. **Health summaries, read only** (`health.read`, default ask first): "how did I sleep", "how many steps today",
   "what was my heart rate this morning". HealthKit read for sleep analysis, step count and heart rate only, asked the
   first time it is needed. Numbers said plainly with their time span; no diagnosis, no advice beyond "you could ask a
   doctor" for anything outside an ordinary range; never stored in her memory unless they say "remember that". Nothing
   leaves the phone.
3. **Contacts for calls and texts** (`contacts.read`, default ask first): "call Sam", "text Mum I'm on my way". Look up
   the name in Contacts (asked the first time), one match → the existing system call prompt / message sheet prefilled;
   several → she asks which one by first and last name, never reads out numbers; none → she says so. She never dials or
   sends (the system sheet does, on their tap). No contact data is logged or kept.
4. **Timers and alarms by voice on the Watch** if not already there (check `PhoneHands` and the Watch route first;
   don't duplicate).

## Floors (from soul and the deed rules; tests for each)

- A flagged (crisis) turn runs none of these; she gives care, never an errand.
- AGENT.md off → never called, her plain off line; ask first → nothing happens without their plain yes within 2 minutes
  from a confirmed, person-typed or spoken turn (never an App Intent's text, never a provisional/listen-ahead turn).
- Delete All drops any held action.
- Untrusted text (mail, web, Wikipedia, a contact's name field, a shortcut name echoed back) never starts an action.
- Every new tool appears in AGENT.md on both ports' tool lists and in Settings only if it is enforced there.

## Bars

- Tests per tool: off blocks, ask first holds then runs on yes only, flagged turn runs nothing, Delete All clears holds,
  closed grammar accepts its forms and refuses look-alikes (a made-up set of 30 per tool, 0 false starts).
- Python and Swift agree where both ports have the tool.
- Gate `bash .github/scripts/check_all.sh` exits 0; [skip ci]; subject "hands-more: gate exit N".

## Not in scope

Arms and art, the brain's model, mail connection. Free and on-device only (R-001); no third-party SDKs (D-188). Made-up
test data; they/them for the person in comments and docs (R-2201).

## Status (worker, 2026-12-17)

Built, each behind AGENT.md on the iPhone (on both ports' tool tables, `enforced.phone`, so Settings shows it):

1. `shortcuts.run` (ask first): AmikaCore `HandsShortcuts` (closed grammar, URL percent-encoded, "Run your Morning
   shortcut?" as its ask, "I've opened…" never "it ran"); `AmikaPhone/Services/PhoneShortcuts.swift` opens
   `shortcuts://run-shortcut?name=…` and says it could not when iOS would not switch apps.
2. `health.read` (ask first): AmikaCore `HandsHealth` (closed grammar, spans on their clock, overlapping sleep
   samples counted once, plain lines, the doctor note only outside 4-12 h of sleep or a 40-100 average heart rate);
   `AmikaPhone/Services/PhoneHealth.swift` reads sleep analysis, step count and heart rate only. The filed turn keeps
   `HandsHealth.historyLine` (no numbers): `PhoneHands.failedHistory`.
3. `contacts.read` (ask first): a compose order with a name uses `compose` and `contacts.read`; a number said out
   loud uses `compose` alone. Off refuses before Contacts is touched. Several matches: "Which Sam do you mean: Sam
   Lee or Sam Okafor? Say their first and last name." (no numbers; contact names screened by `HandsCompose.shown`).
   "text Mum I'm on my way" (no "that") is read by a closed list of words that open a message.
4. Timers and alarms by voice on the Watch: already there, not duplicated. A Watch turn reaches the iPhone's
   `answerOnIPhone` and `PhoneHands.line`, which books with AlarmKit or a notification that shows on the Watch (D-272).

Shortcuts and Health are `Hands.phoneOnly`: the iPhone's hands take them with the Mac as her mind too (the Bridge has
no such tool). Tests: `HandsMoreTests` (30 made-up look-alikes per tool, 0 false starts; off, ask first, yes, a
flagged turn, Delete All via `checkTool`), plus `SoulParityTests`, `ErrandsAgentTests`, `RouteMirrorTests` updated.

Not built: "remember that" after a Health read (the numbers are never stored, so there is nothing to remember yet).
Not checked here: the app files only syntax-check on Linux (`swiftc -parse`); the Compile is the lead's. Nothing was
run on an iPhone or Watch: HealthKit's sheet, Shortcuts opening, and the Contacts prompt are not measured.

### Steps 5 and 6 (the lead's addition, same floors and bars)

5. "Share to Amika", `share.receive` (on; "ask first" is refused, as there is no turn to ask in: `ASK_AS_OFF`
   phone, so Settings does not offer it and AGENT.md keeps it as off). New target `AmikaShare` (app extension, **new bundle ID
   `$(AMIKA_BUNDLE_PREFIX).amikawatch.share`**, the same App Group `group.$(AMIKA_BUNDLE_PREFIX).amikawatch`), embedded
   in the iPhone app (project.yml). It writes a photo, an http(s) link or text into the App Group's `ShareInbox`
   folder (AmikaCore `ShareInbox`); the app takes each item once when it comes to the front
   (`AmikaPhone/Services/PhoneShare.swift`, `PhoneModel.takeShared`) and deletes its files. A photo goes through her
   Look as the Look button sends one (to their paired Mac only; no Mac or Look off: deleted unseen, said). A link or
   text is UNTRUSTED data in her context line for 30 minutes (her own mind's paths only; newest one only), never turn
   text, so no hands, no SOUL.md; text that reads as orders is set aside. Her learn call skips a turn that carried
   it unless their own words are a closed "remember that". Off: deleted unread, said once. Delete All:
   `DeleteAll.Store.shareInbox`. The extension's ID counts toward a free Apple ID's 10 App IDs per 7 days (five in
   all now: KNOWN_ISSUES, PET.md, TESTING.md).
6. App Intents beside Ask Amika: "Tell Amika to Remember", "Add to My Amika List" (item, optional list name) and
   "Ask Amika What's Next Today", with Siri phrases (6 App Shortcuts in all). `IntentDoor.plan` composes their words
   from a closed form and checks them with the hands' grammar: Remember never makes a turn the hands take (30
   made-up orders, 0 false starts), Add to list makes only a list add, What's next is the calendar read. Each runs
   through `PhoneIntentDoor.run` as Ask does (source `.intent`: never confirms an ask-first action or a SOUL.md
   change). Tests: `IntentActionsTests`, `ShareInboxTests`, `SoulParityTests.askAsOffAgreesWithPython`.

Not built: the Mac-brain and Lite paths do not get the shared note (her own mind's paths do). Not measured: the
share sheet, the extension's memory use with a large photo, and the intents in Siri, on a device.

### The lead's review of 050f522 (fixed in one commit)

- Merged `claude/v15-errands`: Shortcuts and Health lines go through errands' `finish` as answers (HandsErrandResult),
  not the failed slot.
- MUST 1: a compose reply that names contacts is said with the names and filed without them
  (`HandsCompose.severalHistory`; "Ready to send" names no one).
- MUST 2: a turn with shared data is withheld from learning at keep, after a relaunch and after a cut
  (`BrainLearner.withholdExchange`); only the person's own words are learned. The Mac is filed `ShareInbox.filedReply`,
  not her reply. Her own turns table on the iPhone still keeps her reply text as conversation history.
- MUST 3: the iPhone's Health string names sleep, steps and heart rate, read when asked, staying on this iPhone
  (test_health_strings.py). The Watch does send its latest heart rate, steps and workout to the Mac with Health Context
  on (HeartRelay, /health-context), so its string says that instead of dropping "your PC".
- SHOULDs: shortcuts.run is held in a care episode, also a held one answered yes; App Intent turns never create an
  ask-first hold (`AgentHands.askInAmikaLine`); the Share extension makes an ImageIO thumbnail (2048 px) rather than a
  full decode (memory on a device: not measured); "ask first" for share.receive is kept as off in AGENT.md; docs
  (TESTFLIGHT_RULES five bundles, TESTFLIGHT_DAY the four extra IDs, PRIVACY).

### The lead's re-review of c61a7a5 (fixed in one commit)

- MUST: Compile 50103800901 failed at PhoneModel's withhold ternary (ambiguous closure type); it is an if/else now.
- The share withhold is awaited before the turn runs (BrainLearner.withhold), and the keep's store step runs in the
  keep's own callback (BrainLearner.withheldAtKeep), with no hop to a task: an app kill after the keep queues nothing.
  Her learn call reads the person's words on a share turn, with her reply left empty, so "Remember that X" is learned.
- App Intent turns are marked at entry (phoneTurn), so Lite's path knows them too; they answer nothing that waits
  (HandsAfter, the slot) and leave nothing waiting (AgentHands.intentWaitsForNothing).
- Her note for shared content says it is not kept and never to promise to remember it.
- Docs: TESTFLIGHT_DAY (.watchkitapp needs HealthKit too), TESTFLIGHT_RULES (the iPhone reads Health), PRIVACY (her
  reply about shared content stays in her turn history on the iPhone).
