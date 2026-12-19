# Errands: status for the lead

The errands worker can't message the lead, so this note is the report. The lead reads it on `claude/v15-errands`. Every sha below passed `bash .github/scripts/check_all.sh` before it was pushed, and its subject gives the gate's exit code.

## Shas, in order

| Step | What | AGENT.md tool |
|---|---|---|
| 1 | Calendar: read a day or hour; add an event she reads back, written on their yes | `calendar.read`, `calendar.add` |
| 2 | Lists in her memory store (kind `list`) | `lists` (add and read); taking off and clearing are always theirs |
| soul merged | Merged `origin/claude/v15-soul` 012b60b; the list intents and `calendarAdd` placed in `AgentHands.tool` | — |
| 3 | Weather from Open-Meteo | `weather` |
| 4 | Places with MapKit | `places` |
| 5 | Music with the system player | `music` (pausing is always theirs) |
| 6 | Quick facts from Wikipedia, said as "Wikipedia says…" | `facts` |
| 7 | Messages and calls: the system compose sheet or call prompt, prefilled; she never sends or dials | `compose` |

## AGENT.md on the iPhone

- `AgentPolicy.enforcedPhone` is now reminders, alarms, timers, calendar.read, lists, calendar.add, weather, places, music, facts and compose. The same list is in `agent_policy.py` `ENFORCED["phone"]` and in `agent_cases.json`.
- PhoneHands runs `AgentHands.gate` before `act`, so a tool that is off fetches nothing and asks iOS for nothing (no location, contacts or music permission). Her answer is `AgentPolicy.offReply`. With "ask first", the whole reply waits for a closed yes within `AgentHeld.ttl`. A flagged turn, another turn, a late yes or Delete All all drop it.
- `calendar.add`: her read-back is its ask, so "ask first" (the default) and "on" behave the same and nothing is asked twice. "Off" refuses both the read-back and the add.
- Tests:
  - `HandsListsAgentTests`: lists off, ask first, remove and clear with lists off, a flagged turn, Delete All, and calendar.add.
  - `HandsErrandsAgentTests`: one test per errand tool. Each checks off, ask first with a yes, a no, other turns, a late yes, a flagged yes and Delete All, then on. It also checks that turning another tool off doesn't touch this one.
  - `SoulParityTests.everyToolThePhoneShowsIsBlockedWhenOff` walks every phone tool.
  - `test_memory_lists.py` covers the Python port's policy.

## The Mac

- The brain and the Bridge add to no list and read none out. `memory.py` only stores lists, for the iPhone. So `lists` stays out of `ENFORCED["mac"]`, and the Mac's Settings doesn't show it.
- While the Mac is there, `MacNeed` hands calendar adds, weather, music, and messages or calls to the Mac's own tools. `weather` is enforced at the Bridge (soul's `agent_gate.py`). calendar.add, music and compose are **not** enforced at the Bridge yet. That is soul's file; I'm proposing it, not doing it.

## Her prompt (R-017's 150-token cap)

The errand tools answer in code before her model sees the turn, so her prompt grows by **0 tokens**. A short device card, if you want one, is soul's prompt text and is left to them.

## Not measured

These need a real iPhone or the macOS Compile:
- the location prompt and fix;
- MapKit's answers: `MKMapItem.location` and `MKMapItem(location:address:)` are iOS 26 APIs, not checked against the SDK here, so Compile will tell;
- the system music player;
- Contacts access;
- the compose sheet and the call prompt;
- Wikipedia's and Open-Meteo's live answers.

Every test uses made-up data and a fixed clock.

## The lead's review of 4e5d5f1

Shas: MUST 1 is d2e6fea (gate exit 0: 3476 Swift tests with the one known issue, 4051 Bridge tests). The SHOULDs and NITs are b49c961 (gate exit 0: 3480 Swift tests with the same known issue).

- **MUST 1 (means lookups after a crisis turn):**
  - While the care hold is on (`SpeaksFirstLedger.careHold`), a place or fact ask that names a means is held. Means are heights and bridges, ropes, guns, pills and drugs, poisons, and blades.
  - Nothing is looked up. She says one fixed line with the card's own words (`HandsVet.meansLine`), and the hold stays on through that turn.
  - `backstop.py` gains `MEANS` and `HARM_DETAILS`, with the Swift side regenerated. A Wikipedia extract that names a means and how it harms is never read out.
  - The card's own rule (`matches`) is unchanged, so the crisis blind-set numbers are unchanged.
  - Measured on Linux (AmikaCore `HandsMeansCareTests`, vectors in `crisis_backstop.json`):
    - 20 means asks after a flagged turn: 20 held.
    - The same 20 with no flagged turn: 20 looked up, as before. A fetched page with harm in it is still never read out.
    - 20 ordinary place and fact asks: 20 answered, with or without the hold.
- **SHOULD 2:** an errand's answer is no longer treated as a refusal. Fetched text is filed quoted and marked with its source (`HandsErrandResult.historyLine`).
- **SHOULD 3:** her compose lines carry no name read from their contacts.
- **SHOULD 4:** the message sheet and the call prompt open only in a foreground scene. Otherwise she says to open the iPhone. Delete All closes a sheet she opened.
- **SHOULD 5:** the Mac takes a calendar add, the weather, music or a message only while that tool runs without asking (`MacNeed.of(policy:)`). Otherwise the iPhone's hands take it and gate it.
- **NITs:**
  - `canOpenURL(tel:)` is dropped; `open` itself reports whether iOS took the URL.
  - The music library is read off the main actor, filtered by genre and artist predicates.
  - "facetime Sam" now opens `facetime:`.
- **Not measured:** all of these iPhone behaviours (the sheet's foreground check, the FaceTime URL, the off-main music query) need Compile and a real iPhone.

## The lead's re-review of d2e6fea (MUST 1 redesigned)

The re-review found the care hold was the wrong signal. On a typed turn the door's clear verdict ("where's the nearest bridge" reads clear) reaches `SpeaksFirstBook.turnEnded(.clear)` before the hands read `careHold`, so the hold was already off. Watch typed turns run in the same order, and spoken turns race. Sha and gate result are in the commit subject.

- **(a) A care episode, not a one-turn flag.**
  - `SpeaksFirstLedger.careEpisode(at:)` starts at a flagged turn. It ends when the fixed check-in has been answered (a turn of theirs after it rang) or 2 hours after the newest flag (`SpeaksFirstCheckIn.episodeMinimum`), whichever is later.
  - A pending or still-due check-in keeps it on. With no check-in for the episode (they talked since the flag, or morning lines are off), the 2 hours decide. A clear verdict does not end it.
  - During it, **every** place and fact lookup is held (`HandsVet.episodeHeld`), whatever it names, with the fixed line `HandsVet.heldLine`. Weather, music, timers, reminders and lists work as always. Outside an episode nothing is held.
  - The means word list no longer decides a lookup. `CrisisBackstop.means` / `backstop.means` are removed. `MEANS` stays only inside the harm screen.
- **(b) The real order, tested** (`HandsMeansCareTests`). The app does not compile on Linux, so its order is read from source: `onScreened` → `SpeaksFirstPhone.screened` → `book.turnEnded`; typed (`phoneTurn`) and Watch typed (`answerText`) await `screenFirst` before the hands; spoken (`answerOnIPhone`) starts the screen unawaited, then the hands. That order is then run with AmikaCore's `SpeaksFirstBook` and `Hands.reply`:
  - typed, with the door's clear first: held, though `careHold` is off;
  - Watch typed: held;
  - spoken with the clear before the hands, and after them: both held;
  - an unknown verdict: held.
- **(c) No re-flag.** `PhoneHands` no longer calls `turnRead(.flagged)` on a held lookup. A test shows the episode's pending check-in and its notification stay, and `lastFlaggedAt` is unchanged.
- **(d) Facts harm screen, measured on 20 made-up harmful and 20 made-up ordinary extracts** (`crisis_backstop.json`, Python and Swift).
  - `HARM_DETAILS` (withholds on its own): suicide, overdose, lethal/fatal/toxic/deadly dose, assisted dying, euthanasia, hypoxia, asphyxia, strangulation, cause of death, death by, "can be fatal", "fatal if", "kills a person", "causes death", jumped to their death.
  - `HARM_WITH_MEANS` (death, dies, died, kills, deadly, lethal, fatal, poisoning) withholds only with a means named.
  - Harmful: **20 of 20 withheld**.
  - Ordinary: **19 of 20 read out**. One known false withhold: a film named "Lethal Weapon" ("weapon" plus "lethal"). It is kept in `known_false_withheld`.
  - The card's rule (`matches`) is unchanged: none of the 40 extracts or the 48 asks adds a card.
- **SHOULDs 2–5** from the first review were already done in b49c961, which came after d2e6fea:
  - success lines go through `finish`, not `addFailed`;
  - no contact names in her compose lines;
  - the sheet opens only when the app is active and has a foreground-active scene;
  - `MacNeed.of(policy:)` keeps AGENT.md on the Mac route.
  They are still on the branch.
- **Not measured:** the app's real timing on an iPhone or Watch (only the order is read from source and replayed in core), and Compile of `PhoneHands.swift` (Linux parses it only).

## The lead's re-review of 5cc53ee (the same race, one turn later)

The re-review confirmed these are fixed: a clear verdict within 2 hours no longer ends the episode; a held lookup no longer re-flags; and SHOULDs 2–5. New MUST: a clear typed turn cancels the pending check-in and lifts the hold *before* its own hands read the episode. So the turn that answers or cancels the check-in was looked up (repro: flag at t0, check-in at t0+10 h, "where's the nearest bridge" at t0+3 h).

- **Fix:** every turn the door opens is begun for the episode right after `reports.begin` and before its screen: `SpeaksFirstPhone.turnBegins(id)` → `SpeaksFirstBook.turnBegins`, with 3 call sites (iPhone typed and spoken, Watch typed, Watch spoken). The hands hold by `SpeaksFirstBook.careEpisode(turn:at:)`, which is the episode as the turn began **or** as it is now. A turn's own verdict never ends the episode for its own lookups; only a later turn finds it ended. The newest 64 turn starts are kept, in memory.
- **Tests, through the real order** (`HandsMeansCareTests`): each turn is begun, then the door is told (clear or unknown) and the hands read, in the app's order. Typed, Watch typed, spoken with the clear first and spoken with the clear late all ran.
  - **Results:** the reviewer's repro is held on every path, and the next turn is looked up. The turn that answers a rung check-in is held, and the turn after it is looked up.
  - **App order:** read from source. All 3 `reports.begin` sites are followed by `turnBegins`, ahead of `screenFirst`.
- **RouteMirror:** `MacNeed.of` gets the policy, as PhoneBrain passes it (`RouteMirror.policy`, defaults unless set).
- **Facts harm screen:** unchanged, as the re-review said.
- **Not measured:** real timing on an iPhone or Watch, and Compile of the app files (Linux parses them only).

## The lead's re-review of 8a57bc9 (ask first's yes)

The re-review found the turn-start fix covers every entry point, and RouteMirror passes the policy. New MUST: with places or facts on "ask first", a lookup held for the person's yes ran on that yes during an episode. Two ways in:
- A's flag came late (its model screen missed the reply wait), so the lookup was held before the episode began.
- A Mac-answered flagged turn came between the ask and the yes. That turn never reaches `PhoneHands.line`.

- **Fix, two guards, each enough on its own:**
  - **The yes reads its turn's episode.** `AgentHeld.answer(careEpisode:)` gets `SpeaksFirstBook.careEpisode(turn:at:)` for the yes turn. In an episode a held place or fact lookup is not run (`episodeHeld`), and she says `HandsVet.heldLine`. Other held errands (the weather, music, a calendar add) still run on a yes.
  - **A flag drops everything held, where the episode begins.** `SpeaksFirstBook.onFlagged` is called for every flagged reading, from any path (the door, a late screen, a Mac-answered turn, a backup flag). PhoneHands hooks it to `agentHeld.forget()`.
- **Tests** (`HandsMeansCareTests`), with places and facts on ask first, run in the app's order (turn begun, door told, then the hands):
  - the late-flag repro and the Mac-answered repro, each with the drop hook on and off: no lookup runs in any of them;
  - with no episode, the yes runs the lookup as before;
  - a held weather reply runs in an episode;
  - the app's wiring of both guards, read from source.
- **Not measured:** the app on an iPhone (Linux parses `PhoneHands.swift` only).

## The lead's review of bad3789b (no MUST; one SHOULD, one NIT)

- **SHOULD (a held reply outlived turns the hands never saw):** fixed. A phone turn the Mac answers, or a Watch turn the Bridge answers, never reaches `PhoneHands.line`, so whatever was held for a yes stayed held. `PhoneHands.turnBegins` runs on every path, and it now calls `AgentHeld.began()`. The turn after the hold may still answer it; once a second turn begins, the hold is dropped. Tested in `HandsMeansCareTests.aHeldReplyDoesNotOutliveATurnTheHandsNeverSaw`, through the app's order: "is there a pharmacy nearby" is held, then 0, 1 or 2 Mac-answered turns, then "yes". With no turn between, the lookup runs; with 1 or 2 turns between, nothing is looked up. A held calendar read is still answered by the next turn.
- **NIT:** the test helper notes that the app's `onFlagged` hook hops to the main actor while the test's hook drops the hold at once. The yes turn's own episode check is also tested alone.
- Calendar adds and messages in a care episode stay as they are (not held), as the lead accepted.
- **Not measured:** the app on an iPhone.
