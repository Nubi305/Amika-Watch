# Privacy (phone-first draft)

> **Draft, not in force.** `PRIVACY.md` describes the Mac-first app and stays until the person answers the two
> **OPEN** points below; then the lead swaps this file in. Written from the code on the lead branch (head 06c417fc);
> each row names the file it was read from. Rows marked "as PRIVACY.md today" were not re-read for this draft.

Amika is a personal app with no server of its own and no company behind it. She lives on your iPhone: her mind (a
language model), her memory of you, her voice and her crisis screen all run there. Your Apple Watch talks to your
iPhone. A Mac is optional: if you pair one, it becomes a bigger brain, and the Mac section at the end applies too.

## What leaves your iPhone

- **Nothing, in normal use.** There is no analytics, no advertising, no tracking and no crash-reporting service; the
  build fails if one is added (`.github/scripts/check_guards.py`, `no_remote_packages_or_analytics`).
- **One download, with your consent:** her mind's model file, from Hugging Face (`huggingface.co`, the only host the
  download list allows: `PhoneModels/phone_models.json`), a plain download of a public file at a pinned version.
  Nothing of yours is sent with it.
- **What you choose to share:** a crash report or a memory file goes only where you send it with the share sheet.
- **Apple's on-device services** that iOS provides to the app (speech recognition, the Watch link) follow Apple's own
  privacy terms.

## Where each kind of data lives (iPhone and Watch)

| Data | Where | How long | How to delete |
|---|---|---|---|
| Her memory of you: what you said and her replies (each kept up to 4,000 characters), and the facts she learned | iPhone: `Application Support/Memory/memory.sqlite3`, excluded from backups, readable after the first unlock (`AmikaPhone/Services/PhoneHerMind.swift`; `AmikaCore/Sources/AmikaCore/MemoryStore.swift`) | The newest **5,000 turns** and up to **2,000 facts** (`MemoryStore` defaults, used by `HerMemoryFiles`) | Settings > Privacy & Data > Delete All My Amika Data |
| A turn the crisis screen flagged | **OPEN, see below** | | |
| Chat on the iPhone screen | iPhone app files, excluded from backups (`AmikaCore/Sources/AmikaCore/PhoneWiring.swift`, `ChatCache`) | The newest 50 lines, at most 7 days | Delete All |
| Your voice when you talk | Memory on the Watch and the iPhone for one turn; **OPEN, see below** for the Watch | One turn | Nothing is kept |
| Crash and hang reports | iPhone: `Application Support/Diagnostics`, Apple's MetricKit reports as they came, excluded from backups (`AmikaPhone/Services/DeviceDiagnostics.swift`) | Until you delete them | Settings > Debug Info > Delete Diagnostics, or Delete All. They leave only when you tap Share Diagnostics. |
| Model files (her mind, voice, VAD, crisis screen): nothing about you | Inside the app, or app storage excluded from backups | Until deleted | As PRIVACY.md today ("Keep downloaded model files") |
| Reminders, timers, alarms she sets; your calendar when you ask | As PRIVACY.md today | | |
| Watch: the latest digest, her last line, complications | As PRIVACY.md today | | |

## OPEN 1: words from a crisis-flagged turn

Today the code keeps the words of a flagged turn in her memory's transcript like any other turn
(`MemoryStore.addTurn`); it only never learns a fact from it (`BrainLearn.swift`, `clearOwed`). Settings said:
"Nothing about it is saved." (`AmikaPhone/Views/SettingsGroupViews.swift`), which was not true of the words; since
2026-12-12 it says only what holds under both choices: "She learns nothing from that message." One of these
becomes true:

- **(a) Not kept:** "If something you say sounds like you're in crisis, a card with free helplines shows beside her
  reply. When the conversation ends, the words of that turn are removed from her memory; she learns nothing from
  them." *(needs a code change: remove the flagged turn's words after the conversation.)*
- **(b) Kept:** "If something you say sounds like you're in crisis, a card with free helplines shows beside her
  reply. The words stay in her memory like the rest of the conversation, so she can remember you were struggling;
  she learns no facts from them. Delete All removes them." *(needs the Settings line changed.)*

## OPEN 2: a temporary audio file on the Watch

Today the Watch keeps what you say in memory only, for one turn; no file of your voice is written (read from
`AmikaWatch/`: the only audio files it writes are her own hourly voice clips). If the real Watch's microphone proves
silent through the in-memory path, one of these becomes true:

- **(a) No file:** "Your voice stays in memory on the Watch and the iPhone for one turn and is never written to a
  file."
- **(b) A file for one turn:** "On the Watch, your voice may be written to a temporary file for the length of one
  turn, so the system can record it; the file is deleted as soon as the turn is sent, and never backed up."

## If you pair a Mac

Everything in `PRIVACY.md`'s Bridge rows applies to what goes to the Mac: chat history in `bridge.db`, mail you
connect, OpenAmika's own memory, the Bridge log. Without a Mac, none of it exists.

## Delete All

Settings > Privacy & Data > Delete All My Amika Data (type DELETE) wipes this iPhone (her memory, Chat, diagnostics, reminders she set) and tells the Watch, and,
only if a Mac is paired, asks the Mac to delete too (`AmikaCore/Sources/AmikaCore/DeleteAll.swift`: "No Mac is
paired, so there is nothing else to delete").
