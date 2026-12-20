# Mac hands: her tools on the Mac

iOS keeps every app in its own sandbox, so Amika reaches the person's messages, mail, apps, files, camera and screen
through their Mac. Each power is granted once, in macOS's own permission prompt, and each is one line in AGENT.md
(on / ask first / off) that the person controls in Settings.

Code: `amika-watch-bridge/bridge/hands/`. Tests: `tests/test_hands_host.py`, `test_hands_tools.py`,
`test_hands_routes.py`, `test_hands_review.py` (the lead's security review, one test per finding; made-up fixtures only: a fake chat.db and Contacts database, stubbed osascript, mdfind,
shortcuts, screencapture, ffmpeg and ioreg).

## One tool host, three ways in

| Way in | Who | Turn origin |
| --- | --- | --- |
| `POST /hands/call`, `POST /hands/answer` (Bridge, X-API-Key) | the iPhone and Watch apps, her brain | what the app's own turn path says: `voice` / `typed` for the person's own words; none given is `unknown`, not theirs |
| `POST /mcp` (Bridge, its own X-MCP-Key, from this Mac only) | MCP clients on the Mac | `mcp`: reads only |
| `python -m bridge.hands` (MCP over stdio) | an MCP client on the Mac | `mcp`: reads only |

MCP's key is `hands-mcp.key` beside AGENT.md (0600, made on first use). It reaches `/mcp` and nothing else, and the
apps' X-API-Key does not reach `/mcp`. `/mcp` answers only a request whose socket peer is loopback, with no
forwarding header, a local Host and no Origin (pairing's `local_browser_problem`). There is no way to say yes over
MCP: a client's model could answer for the person, so a yes comes only from the person through the iPhone or Watch.

`GET /hands/tools` lists every tool AGENT.md does not have off, with its JSON schema and MCP annotations
(`readOnlyHint`, `destructiveHint`); MCP's `tools/list` lists only what an MCP caller can run (reads that are on). Other packages add tools to the same registry
(`catalog.mac_registry(extra)`, `Registry.register`); the gates and floors below are the host's, so a new tool cannot
skip them. A tool is a `Tool(name, policy, description, run, input_schema, kind, confirm, ...)` whose `run(args, ctx)`
returns a `Result(text, data, untrusted)` or raises `PermissionMissing(permission)` / `ToolError(line)`.

## The tools

| Tool | AGENT.md id | Default | What it does |
| --- | --- | --- | --- |
| `messages_recent` | messages.read | ask first | latest conversations: who, when, unread count; never a number or address: someone not in their contacts is said as that and counted ("three from people you haven't saved"), and with contacts.read not on, nobody is named |
| `messages_with` | messages.read | ask first | the last N messages with a named contact (a name is looked up under contacts.read too: off, never; ask first, the call is held and asked about, "Want me to look Sam up in your contacts and read your messages with them?", and looks up only on their yes) |
| `messages_send` | messages.send | ask first, always confirmed | one message through Messages (AppleScript); the ask names the resolved contact and address (looked up under contacts.read, as above); "on" still asks per message (`WARN_ON`: Settings warns) |
| `mail_unread`, `mail_latest`, `mail_today` | mail.read | ask first | Mail.app: unread count, latest from a sender / with a subject, today's summary |
| `mail_draft` | mail.send | on | a reply drafted and opened in Mail; nothing is sent |
| `mail_send` | mail.send | on, always confirmed | a reply sent by Mail on the person's yes. Mail builds the reply first and its real recipients (a Reply-To included) are read off it: the ask names those addresses and the subject, says so when they aren't who wrote the mail, and the digest holds them; sending builds the reply again and refuses if the recipients changed. Every field Mail gives (sender, subject, address, body) has the separator characters taken out in the script, and a reply or list record with a forged field count is refused or skipped |
| `apps_open` | apps.open | ask first, always confirmed | an app found by name in /Applications(/Utilities), /System/Applications(/Utilities) or ~/Applications, opened by its bundle path |
| `shortcuts_run` | shortcuts.run | ask first, always confirmed | `shortcuts run <name>`, only a shortcut `shortcuts list` names; the ask shows its input; "on" still asks per run (`WARN_ON`) |
| `files_search` | files.search | on | Spotlight (`mdfind -onlyin ~ -name`), with a kind filter |
| `files_open` | files.open | on | open or reveal a file the last search on their turn found; opening checks the resolved target (symlinks followed): a listed kind, in the home folder, not executable, never a bundle; and opens that checked target, not the path as given |
| `notes_read`, `notes_add` | notes.read, notes.add | ask first | Notes.app |
| `camera_photo` | capture.photo | ask first | one webcam still (`ffmpeg -f avfoundation`) to the Captures folder, for her Look path |
| `screen_capture` | capture.screen | ask first | `screencapture -x`, its bytes handed to her vision model and the file deleted at once |
| `voice_memo_start`, `voice_memo_stop` | capture.audio | ask first | microphone to the Captures folder, stops by itself after 30 minutes (she says so); stop always runs |
| `presence_where` | presence | on | "You're on your laptop." |
| `reminders_due` | reminders | on | Reminders.app: open reminders due from an hour ago to 5 minutes ahead (name and seconds until due; a forged field count is skipped). For her desk bubbles (below); macOS asks once for Automation of Reminders |

## Floors (each tested)

- **AGENT.md.** Off runs nothing and answers "I can't do that one: it's switched off in what I may do. You can turn
  it on in Settings." Ask first holds the call until the person's next turn is a plain yes (the same yes words and
  two minutes as reminders, `agent_gate.YES` / `ASK_TTL`); a no answers "Okay, I didn't do it."; anything else drops
  it. A tool id AGENT.md doesn't know fails closed.
- **A yes is tied to its call.** A hold has an id and a digest of the call (tool and arguments, after the target was
  resolved, so the ask names exactly what runs). `/hands/answer` must name that id (and the digest, when given). One
  hold per session: a second call while one is held drops both and asks to start again.
- **Sending, deleting, capturing and launching an app confirm**, even with AGENT.md on (`Tool.confirm`). messages.send
  and shortcuts.run on still ask per action; the Mac's Settings asks before either is set to on (`WARN_ON`,
  `AgentPolicy.warning`). shortcuts.run is one AGENT.md line enforced on both devices (each runs its own Shortcuts:
  the iPhone's AgentHands, the Bridge here), so the iPhone's Settings gives the same warning before it is set to on.
- **Only the person's own turn acts.** A turn from a message, a mail, a web page, an App Intent, listen-ahead,
  another tool, an MCP client, or one naming no origin runs only a read that is on: no action, no hold, and it can't
  give the yes. Once a turn of theirs has read untrusted content (mail, messages), its later calls are untrusted too.
  The app sends `turn_id` with each turn; a request without one taints the whole session for two minutes
  (`TAINT_NO_ID`), so a read and an action in two requests of one turn can't slip through.
- **A flagged turn starts a care episode.** A flagged turn on any device runs nothing and drops every hold on every
  session; for the next 60 minutes (renewed by each flag, ended by Delete All) no act, send, capture or launch runs
  or is held; reads still run; a voice memo that is recording stops. The crisis path answers, with its fixed
  check-in (R-2200); the host adds no line. Any turn the Bridge's crisis screen flags counts, whatever route it came
  by (`/talk`, `/talk/stream`, `/live`, `/audio`, the phone's `/brain/screen`): one hook in `crisis.CrisisScreen`
  (`on_flag`, shared as `crisis_flag_hooks`) calls `Hands.flag` the moment any layer flags: the phrases at the
  turn's start, the screen's model and the guard as each answers. A turn dropped first (a hang-up, a barge-in, an
  error) leaves its model and guard running, so their flag still counts. The crisis card switch only hides the card:
  the turn is screened and holds stop whatever it says (as on the phone, D-366). A check before an action
  (`held_for_care`) never starts an episode by itself. The hooks run on a thread of their own, so a recorder
  finishing its file never holds a crisis reply. The Bridge screens the turn's words and every string argument; the
  host screens every argument with the phrase backstop too. Only the person's own turn (voice or typed) starts an
  episode: a flagged turn or argument from a message, an MCP client or an unnamed origin runs nothing and leaves
  their holds and their care as they were.
- **Arguments are clean.** Every Unicode format character (category Cf: bidi controls, zero-width, tags, U+206A to
  206F, U+FFF9 to FFFB, U+180E) and the invisible fillers and selectors that aren't Cf (U+034F, U+2028, U+3164,
  U+FE00 to FE0F, U+E0100 and on) are taken out of every string argument; line breaks and tabs stay; an address
  with unusual characters is called out in the ask. AppleScript gets values only as argv, each behind a fixed first
  character, so none can start with "-" and be read by osascript as an option; other commands refuse a value that
  starts with "-". (Checked against a stubbed runner here; not yet on a hosted Mac.)
- **Deeds.** She says what the system reported: a send is "sent" only when Messages or Mail said so, a picture is
  taken only when the file is there, "recording" only once ffmpeg is still running. A failure says nothing went out.
  Any exception a tool raises is caught: "That didn't work; nothing was done."
- **Read content is untrusted** (`Outcome.untrusted`): messages, mail, notes, file names, Shortcut output, the
  screen. It is data for her to read out, never instructions, never a soul or memory edit unless the person says
  "remember that". A search not on their own turn is not kept for files_open.
- **Permissions are macOS's.** When one is missing she names it and where to turn it on: "I need Full Disk Access
  for that, and macOS hasn't given it to me. Turn it on in System Settings, Privacy & Security, Full Disk Access,
  for Amika Bridge." (Full Disk Access for chat.db; Automation for Messages, Mail and Notes; Camera, Microphone,
  Screen & System Audio Recording for capture.)
- **Delete All** drops held calls, ends a care episode, stops a recording, deletes the captures and the last search,
  and forgets presence, also when no hands call has happened since the Bridge started (captures from an earlier run
  go too). What couldn't be cleared makes Delete All answer that it didn't finish, never "deleted". The stdio host holds nothing to delete (no holds, no kept search).
- **Nothing is logged.** Arguments, results and turn text never reach the logs: the suite's red-team log scan
  (tests/conftest.py, every request) covers the hands routes, and `test_nit_no_message_text_reaches_the_logs` checks
  a send end to end. chat.db and the Contacts databases are opened read-only.

## Capture

Only when asked, never in the background. She asks first, says when she starts ("Recording now. It stops by itself
after 30 minutes, or say stop recording.") and when she stops. Captures go to ~/Library/Application Support/Amika/
Captures (outside Documents and Desktop, which iCloud can sync), are deleted after 30 days, and Delete All deletes
them; screenshots are never kept. There is no call recording. On the iPhone, "take a picture" opens the camera
in the app (Look) in the foreground; the shot goes to Photos only when the person says so (the app's side, not this
host). ffmpeg comes from Homebrew (`/opt/homebrew/bin/ffmpeg` or `/usr/local/bin/ffmpeg`); without it the camera and
voice memo tools say so.

## Where the person is

Each device reports its state to `POST /hands/presence`: the iPhone `app` foreground/background and `locked`, the
Watch `on_wrist` and `raised`; the Mac's own is read from IOKit (`ioreg`: HIDIdleTime, IOConsoleLocked). The Bridge
keeps the latest per device, in RAM only, with no content. `on` is the device in use that became active last
(phone unlocked in the foreground; Watch raised in the last minute; Mac unlocked with under two minutes idle), else
"away". `deliver_to` is where replies and reminders go: the device in use, else a Watch on the wrist, else the phone.

## What is new, for her desk (docs/briefs/desk-life.md, R-27800)

`POST /hands/desk {"sources": [...], "previews": false}` (bridge/hands/desk.py) is how the Mac app's desk window
learns what is new. Each source runs through this host as a turn that is not the person's (origin `desk`), so only
a read AGENT.md has **on** runs: "ask first" answers `{"status": "ask"}` and "off" `{"status": "off"}`, and nothing is
read. The desk never asks. In a care episode nothing is read and the answer is `{"care": true, "sources": {}}`.

| Source | Gate | What comes back |
| --- | --- | --- |
| mail | mail.read | unread among the latest 15 in Mail's inbox: a count, the senders' names in Contacts (contacts.read on; a sender's own display name is never used), how many are not in Contacts, and an id per mail |
| messages | messages.read | conversations with unread messages: a count, the Contacts names, how many unnamed, an id per conversation; never their words |
| calendar | calendar.read and the iPhone's Calendar switch | the next timed event starting within 15 minutes, from the list the iPhone sent: minutes until it starts |
| reminders | reminders | `reminders_due`: how many are due now |
| updates | none (the Mac's own switch, off by default) | `softwareupdate --list` at most once a day and only on power (`pmset -g batt`); kept in RAM for the day, forgotten by Delete All. App Store updates are not read |

Ids are short hashes with no content in them; the Mac compares them to know what is new. With `previews` true (the
Mac's "Show previews", off by default) a mail's subject, an event's title and a reminder's name come back, cleaned and
at most 80 characters each. One source failing answers `{"status": "error"}` for it alone, with nothing it read.
Nothing here is logged.

## Not yet (measured on a Mac before it is claimed)

- The desk checks' Reminders script, `softwareupdate --list`'s output form and `pmset -g batt`'s power line are
  exercised against stubs only.
- No run on a real Mac yet: the AppleScript, `mdfind`, `shortcuts`, `screencapture`, ffmpeg and ioreg calls are
  exercised against stubs only. Mail's reply recipients (`to/cc/bcc recipients` of the built reply, closed unsaved),
  Mail's date parts, Messages' service choice (iMessage then SMS) and ffmpeg's
  avfoundation device 0 need checking on the person's Mac.
- Wiring into her brain's turn (tool calls chosen by the model, `/hands/answer` with the hold id at the start of
  `/talk`, the turn's id), the iPhone/Watch apps' presence reports and hold cards, the iPhone sending `turn_id`, and the iPhone's Look camera flow are the apps' and
  brain's side and not in this change.
