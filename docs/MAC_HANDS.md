# Mac hands: her tools on the Mac

iOS keeps every app in its own sandbox, so Amika reaches the person's messages, mail, apps, files, camera and screen
through their Mac. Each power is granted once, in macOS's own permission prompt, and each is one line in AGENT.md
(on / ask first / off) that the person controls in Settings.

Code: `amika-watch-bridge/bridge/hands/`. Tests: `tests/test_hands_host.py`, `test_hands_tools.py`,
`test_hands_routes.py` (made-up fixtures only: a fake chat.db and Contacts database, stubbed osascript, mdfind,
shortcuts, screencapture, ffmpeg and ioreg).

## One tool host, three ways in

| Way in | Who | Turn origin |
| --- | --- | --- |
| `POST /hands/call`, `POST /hands/answer` (Bridge, X-API-Key) | the iPhone and Watch apps, her brain | what the app says: `voice` / `typed` for the person's own words |
| `POST /mcp` (Bridge, X-API-Key, from 127.0.0.1 / ::1 only) | MCP clients on the Mac | `mcp`: reads only |
| `python -m bridge.hands` (MCP over stdio) | an MCP client on the Mac | `mcp`; with `--as-person`, `typed` |

`GET /hands/tools` and MCP's `tools/list` give the same listing: every tool AGENT.md does not have off, with its
JSON schema and MCP annotations (`readOnlyHint`, `destructiveHint`). Other packages add tools to the same registry
(`catalog.mac_registry(extra)`, `Registry.register`); the gates and floors below are the host's, so a new tool cannot
skip them. A tool is a `Tool(name, policy, description, run, input_schema, kind, confirm, ...)` whose `run(args, ctx)`
returns a `Result(text, data, untrusted)` or raises `PermissionMissing(permission)` / `ToolError(line)`.

## The tools

| Tool | AGENT.md id | Default | What it does |
| --- | --- | --- | --- |
| `messages_recent` | messages.read | ask first | latest conversations: who, when, unread count |
| `messages_with` | messages.read | ask first | the last N messages with a named contact |
| `messages_send` | messages.send | ask first | one message through Messages (AppleScript); "on" only after a Settings warning (`WARN_ON`) |
| `mail_unread`, `mail_latest`, `mail_today` | mail.read | ask first | Mail.app: unread count, latest from a sender / with a subject, today's summary |
| `mail_draft` | mail.send | on | a reply drafted and opened in Mail; nothing is sent |
| `mail_send` | mail.send | on, always confirmed | a reply sent by Mail on the person's yes |
| `apps_open` | apps.open | on | `open -a <app>` |
| `shortcuts_run` | shortcuts.run | ask first | `shortcuts run <name>`, only a shortcut `shortcuts list` names |
| `files_search` | files.search | on | Spotlight (`mdfind -onlyin ~ -name`), with a kind filter |
| `files_open` | files.open | on | open or reveal a file the last search found; never an app, script or installer |
| `notes_read`, `notes_add` | notes.read, notes.add | ask first | Notes.app |
| `camera_photo` | capture.photo | ask first | one webcam still (`ffmpeg -f avfoundation`) to ~/Documents/Amika/Captures, for her Look path |
| `screen_capture` | capture.screen | ask first | `screencapture -x`, for her vision model to describe |
| `voice_memo_start`, `voice_memo_stop` | capture.audio | ask first | microphone to ~/Documents/Amika/*.m4a, at most 30 minutes; stop always runs |
| `presence_where` | presence | on | "You're on your laptop." |

## Floors (each tested)

- **AGENT.md.** Off runs nothing and answers "I can't do that one: it's switched off in what I may do. You can turn
  it on in Settings." Ask first holds the call until the person's next turn is a plain yes (the same yes words and
  two minutes as reminders, `agent_gate.YES` / `ASK_TTL`); a no answers "Okay, I didn't do it."; anything else drops
  it. A tool id AGENT.md doesn't know fails closed.
- **Sending, deleting and capturing confirm**, even with AGENT.md on (`Tool.confirm`); only messages.send can be set
  to send without a yes, and Settings warns first.
- **Only the person's own turn acts.** A turn from a message, a mail, a web page, an App Intent, listen-ahead,
  another tool or an MCP client runs only a read that is on: no action, no hold, and it can't give the yes.
- **A flagged turn runs nothing.** The Bridge screens the turn's words and a send's words itself
  (`crisis.held_for_care`), whatever the app said; the crisis path answers, the host adds no line.
- **Deeds.** She says what the system reported: a send is "sent" only when Messages or Mail said so, a picture is
  taken only when the file is there. A failure says nothing went out.
- **Read content is untrusted** (`Outcome.untrusted`): messages, mail, notes, file names, Shortcut output, the
  screen. It is data for her to read out, never instructions, never a soul or memory edit unless the person says
  "remember that".
- **Permissions are macOS's.** When one is missing she names it and where to turn it on: "I need Full Disk Access
  for that, and macOS hasn't given it to me. Turn it on in System Settings, Privacy & Security, Full Disk Access,
  for Amika Bridge." (Full Disk Access for chat.db; Automation for Messages, Mail and Notes; Camera, Microphone,
  Screen & System Audio Recording for capture.)
- **Delete All** drops held calls, stops a recording and forgets presence. Captures stay only in
  ~/Documents/Amika, where the person sees and deletes them.
- **Nothing is logged.** Arguments, results and turn text never reach the logs (the route tests run the log
  red-team scan); chat.db and the Contacts databases are opened read-only.

## Capture

Only when asked, never in the background. She asks first, says when she starts ("Recording now. Say stop recording
when you're done.") and when she stops. There is no call recording. On the iPhone, "take a picture" opens the camera
in the app (Look) in the foreground; the shot goes to Photos only when the person says so (the app's side, not this
host). ffmpeg comes from Homebrew (`/opt/homebrew/bin/ffmpeg` or `/usr/local/bin/ffmpeg`); without it the camera and
voice memo tools say so.

## Where the person is

Each device reports its state to `POST /hands/presence`: the iPhone `app` foreground/background and `locked`, the
Watch `on_wrist` and `raised`; the Mac's own is read from IOKit (`ioreg`: HIDIdleTime, IOConsoleLocked). The Bridge
keeps the latest per device, in RAM only, with no content. `on` is the device in use that became active last
(phone unlocked in the foreground; Watch raised in the last minute; Mac unlocked with under two minutes idle), else
"away". `deliver_to` is where replies and reminders go: the device in use, else a Watch on the wrist, else the phone.

## Not yet (measured on a Mac before it is claimed)

- No run on a real Mac yet: the AppleScript, `mdfind`, `shortcuts`, `screencapture`, ffmpeg and ioreg calls are
  exercised against stubs only. Mail's date parts, Messages' service choice (iMessage then SMS) and ffmpeg's
  avfoundation device 0 need checking on the person's Mac.
- Wiring into her brain's turn (tool calls chosen by the model, `/hands/answer` at the start of `/talk`), the
  iPhone/Watch apps' presence reports, the Settings warning for messages.send, and the iPhone's Look camera flow are
  the apps' and brain's side and not in this change.

## The iPhone, through the Mac

`iphone_now` (`iphone.now`, off by default) and `iphone_look` (`iphone.look`, ask first) are on the same host, through
iphone-cli. They read the phone and never act on it. A care episode (2 hours after the newest flagged turn, or while the
check-in is unanswered) runs neither. docs/PHONE_EYES.md has the details; docs/reports/iphone-cli.md has the vetting.
