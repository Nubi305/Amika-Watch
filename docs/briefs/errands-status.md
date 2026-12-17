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
