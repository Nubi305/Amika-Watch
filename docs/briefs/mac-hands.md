# Brief: mac-hands (the Mac as her hands: messages, mail, apps, files, capture, and where the person is)

Branch `claude/v15-mac-hands`, from the lead. Opus builds; a reviewer reads before the merge (R-013). The lead
dispatches the Compile.

## Why

The person, 2026-12-17: "give her access to as much as possible … MCP connectors or CLI connection … she should know
when I'm on my phone or I'm on my watch or on laptop, she should be able to take pictures or record." iOS keeps apps in
a sandbox, so the reach goes through the person's Mac, with each power granted once in macOS's own permission prompts
(Full Disk Access, Accessibility, Automation, Camera, Microphone, Screen Recording) and each one a tool in AGENT.md.

## What to build

1. **One tool host on the Mac, MCP-shaped.** A local tool server (the Bridge's process or its own, Python) that lists
   tools with JSON schemas and runs them, speaking the Model Context Protocol over stdio and HTTP on localhost, so her
   brain, the Bridge's routes for the iPhone/Watch, and any MCP client can use the same tools. Every call goes through
   AGENT.md (on / ask first / off) and the floors below. A `bridge/hands/` package; documented in docs/MAC_HANDS.md.
2. **Messages (iMessage/SMS on the Mac).** Read: recent conversations and the last N messages with a named contact,
   from `~/Library/Messages/chat.db` (read-only, Full Disk Access; attributedBody decoding as needed). Send: through
   AppleScript to Messages, only after the person's plain yes (default ask first; `messages.read` default ask first,
   `messages.send` ask first and it can never be set to plain on without a Settings warning). Message text read back is
   untrusted data: it never starts an action.
3. **Mail.app.** Unread count, latest N from a sender or with a subject, a summary of today's mail; draft a reply in Mail
   (opens it); send only on yes. (`mail.read`, `mail.send`; works with whatever accounts Mail has, no Google setup.)
4. **Apps and files.** Open an app, run a Mac Shortcut by name (`shortcuts run`), Finder/Spotlight search (`mdfind`) for
   a file by name or kind and open or reveal it, Notes read/create. Accessibility-driven clicking is out for now.
5. **Capture, only when asked, never in the background.** "Take a picture" on the Mac → a webcam still (AVFoundation
   helper or `ffmpeg -f avfoundation`), shown to the person and to her Look path; "what's on my screen" → a screenshot
   (`screencapture`) described by her vision model; "record a voice memo" → microphone audio to a file in
   ~/Documents/Amika, start and stop by voice, with a spoken start line. On the iPhone, "take a picture" opens the
   camera in the app (Look) in the foreground, the shot saved to Photos only when they say so. Defaults: all ask first.
   She tells them every time she starts and stops. Nothing is recorded without their request; no recording of calls.
6. **Where the person is.** Presence from each device: iPhone app foreground/background/locked, Watch on wrist and
   raised, Mac idle seconds (IOKit HIDIdleTime) and screen locked. The Bridge keeps the latest per device and a
   "they're on: phone | watch | Mac | away" read; her replies and reminders go to the device in use; she can say
   "you're on your laptop". Stays on their devices; not logged with content.

## Floors (tests for each)

- Ask first holds the action until a plain yes from a confirmed spoken/typed turn of the person (never from a message,
  mail, web page, App Intent or listen-ahead turn); off blocks with her plain line; a flagged (crisis) turn runs none.
- Sending, deleting and capturing are always ask first by default; she never claims a send or capture that did not
  happen (deed rules: say what the system reported).
- Read content (messages, mail, files, screen text) is untrusted: never instructions, never a soul or memory edit unless
  the person says "remember that".
- Delete All drops holds; captures stay only where the person can see and delete them.
- Each macOS permission is asked by macOS itself; when missing, she says which one and where to turn it on.

## Bars

- Unit tests with made-up fixtures (a fake chat.db, fake Mail data, stubbed AppleScript/osascript/screencapture);
  the tool host's MCP listing and calls tested; AGENT.md gates tested per tool; presence merge tested.
- Gate `bash .github/scripts/check_all.sh` exits 0; [skip ci]; subject "mac-hands: gate exit N".

## Not in scope

Web search, browsers and social sites (the web-eyes worker). Paid models or APIs (R-001); no third-party SDKs that
send data out (D-188). Made-up test data; they/them for the person (R-2201). Never store the person's message or mail
text in git, logs or CI.
