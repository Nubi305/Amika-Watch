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
  The app sends `turn_id` with each turn; a session whose app sends none can't show that a later call is a new turn,
  so once it has read outside text its actions are refused until Delete All.
- **After outside text, ask first** (docs/briefs/inject-guard.md). While anything other people wrote is in her context
  an action asks even when AGENT.md has it on, and so does a read that sends words out (`Tool.reaches_out`: a web
  address, a search), with exactly what goes out in the question; one longer than 300 characters is refused, never cut.
  - *The mark* (`bridge/hands/mark.py`) is one for all the person's devices. A tool's result sets it, and so does any
    turn whose prompt carries outside text (`bridge/outside_turns.py`: the mail digest, a calendar title, a sender's
    subject, a photo). It ends once 12 more of her turns have ended (what amika-brain gives her model) and 30 minutes
    have passed, or at Delete All. A clock alone never ends it, and a restart keeps it. With calendar context on, every
    turn carries titles, so it is always on. With OpenAmika it stays until Delete All (how much that keeps isn't known).
  - *No question* (`bridge/hands/theirs.py`) when every word is in the turn they just said, when a search of theirs is
    only worded another way or is the same search again, or when the Bridge itself finds the address in their words, with
    no model in between ("open the second one"; "read it to me" right after a search: its first result), with none of
    their numbers or mail addresses in it. An address opened before asks again. On the person's own turn also:
    - *a plain search*, on the web or on a site of `social_search`'s own list: 10 plain words at most, no address, no
      street address, no number they didn't say in this turn, and no word from their private context unless
      they said it in this turn or it was in the search just before, which they said or said yes to
      (`bridge/hands/private.py`: mail, messages, calendar titles, her memory's facts, their name and city, contact
      cards). When that context can't be known the search asks: no memory file, OpenAmika, and
      the 12 turns after a restart with the mark on.
      A number is one however it is written (`bridge/hands/numbers.py`): digits, words from zero to a million in the
      languages `bridge/orders.py` covers, joined or backwards, roman numerals of two letters or more. This year, last year and the
      next are excused. "44", "forty four" and "four four" are the same number. Two exceptions:
      a number of the search just before in the same session, once that search went out (on their words or their yes);
      and the 1 of "1 cup" when they said "a cup". So "iPhone 18 price" asks when they
      said "the new iPhone", and so do ordinary words that are number words somewhere ("mix", "once", "DC").
    - *the front page of a site they named*: https, nothing after the name or before it, plain letters.
    - *opening a file on this Mac* that a search found (`files_open`).
  - *What this gives up.* Text from others can make her run a search of ordinary words nobody asked for; the search
    service or that site sees it, never an address the text chose. Ordinary words can still hint at something. Not
    counted private: what the person said in earlier turns, a photo's content, names of one or two letters,
    a number hinted at in words that only sound like one ("for tea for") or in Latin letters for Japanese or Chinese.
  - She says what she looked up ("I looked up …") in the result of every search.
  - *A caller that is not them* (an MCP client) has no yes to give. Its outward reads with free text are refused while
    the person's mark is on. Once any such client has read outside text (a search's results count), they are refused for every
    client until Delete All: in a new session, with no session id, after a restart (an empty file beside AGENT.md,
    `hands-others-read-outside`). So an MCP client gets one web search, and then no more until Delete All.
  - The question names the host. A look-alike host is shown in plain letters (`xn--…`) with a warning
    (`bridge/lookalike.py`), and a search worded as a question from her is refused.
- **Her reply is read before it is said** (`bridge/reply_screen.py`) while the mark is on, on a flagged turn and in a
  care episode, on `/talk`, `/audio`, their streams, `/live` and what she says first. A sentence that orders, hands on an
  order or puts the person down (the iPhone's list, `SharedReply`; English) is neither written nor voiced. If nothing is
  left she says a fixed line. Her brain's own history keeps the reply as her model wrote it.
- **Two contacts that fit are asked about.** A card named or nicknamed "Sam" doesn't win over "Sam Rivera".
- **What others wrote can't pass for her question.** A subject or body inside an ask is one line, capped, between
  curly quotes that nothing in it can close (`quoted`); hidden and bidi characters are out of every read
  (`clean_read`).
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

## Not yet (measured on a Mac before it is claimed)

- No run on a real Mac yet: the AppleScript, `mdfind`, `shortcuts`, `screencapture`, ffmpeg and ioreg calls are
  exercised against stubs only. Mail's reply recipients (`to/cc/bcc recipients` of the built reply, closed unsaved),
  Mail's date parts, Messages' service choice (iMessage then SMS) and ffmpeg's
  avfoundation device 0 need checking on the person's Mac.
- Wiring into her brain's turn (tool calls chosen by the model, `/hands/answer` with the hold id at the start of
  `/talk`, the turn's id), the iPhone/Watch apps' presence reports and hold cards, the iPhone sending `turn_id`, and the iPhone's Look camera flow are the apps' and
  brain's side and not in this change.
