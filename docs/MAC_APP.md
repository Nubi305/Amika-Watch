# Amika on the Mac

Decision D-52: the user has a Mac laptop and no Windows PC, so the desktop companion is a native macOS app. It is the
`AmikaMac` target in `project.yml` (SwiftUI and AppKit; for macOS Sequoia 15.0 and later with Xcode 26.3, D-61; App
Sandbox on). It talks to the Bridge on the same Mac directly through AmikaCore's `BridgeClient`; there is no web page inside it.

How to build and run it, for someone who has never used Xcode: [BUILD_ON_MAC.md](BUILD_ON_MAC.md), section 4.

**State (2026-12-03): it compiles and all 18 of its UI tests pass on a macos-15 runner (Xcode 26.3, macOS 15.8.2,
a 1024x768 screen): Mac app run 47052876123 at 37196ff on claude/v15-desktop-c.** That covers typing and talking, the
crisis card on Home, a flagged reply said to the desk window opening the full window with the card, the art pack
fetched from a stub Bridge and drawn then removed by Delete All, pairing, Bridge offline, the denied microphone, Yes
before a reply is sent, approvals, the hotkey rule, Delete All, the desk window, the menu bar extra, and Apple's
accessibility audit of every section (light and dark) and of the desk window. The audits follow D-050
(`AmikaMacUITests/MacAuditRules.swift`): three kinds of finding are ignored and logged as AUDIT-IGNORED (a
Parent/Child mismatch on an element with no frame or in the title bar; the system Touch Bar the runner simulates),
and a "Contrast failed" is ignored only when the element's own screenshot measures 4.5:1 or better (AmikaCore
ContrastMeter; the lowest in that run was 6.76:1). The rules in AmikaCore are tested on Linux. Nothing here has run
on the user's Mac. See "Not measured" at the end.

## What it is

| Face | What it does | Where |
|---|---|---|
| On the desk | She lives on the screen (desk life, below): a transparent borderless window with her whole figure that floats above other apps' windows (while her own full window is the active one, it lets that window come above her, so she never covers its buttons on a small screen). Her last words in a bubble above her head, a Talk button and her menu under her. Click her to talk, double-click for the full window, drag to move her, right-click for her menu (size, wander, pace, quiet, what she checks, take her off the desk). She does not appear over another app's full-screen space. Optional click-through. | `AmikaMac/MacDeskWindow.swift`, `MacDeskLife.swift` |
| Full window | Amika and the conversation (talk, type, chat history), Messages (NEEDS REPLY / WAITING), Approvals, Status (Bridge and OpenAmika, pairing), Settings. | `AmikaMac/MacMainView.swift`, `MacSettingsView.swift` |
| Menu bar | Show Amika, On the desk, Talk, Quiet until tomorrow, Settings, Quit. | `AmikaMac/AmikaMacApp.swift` |

The rules are not in the app. They are in `AmikaCore/Sources/AmikaCore/MacCompanion.swift` and tested on Linux
(`MacCompanionTests.swift`): where the desk window goes, what a hotkey may be, who speaks the hour, when a
notification appears and what it may say, pairing, the connection's status lines, what a press of Talk does, the
audio conversion, what Delete All removes.

## Desk life (docs/briefs/desk-life.md, R-27800)

She is not just an application: she is on the screen, moving around. What she does is `DeskLife` in AmikaCore
(`DeskLife.swift`, tested on Linux with a fixed clock and made-up screens in `DeskLifeTests.swift`); the Mac app reads
the world each frame and draws what it answers (`AmikaMac/MacDeskLife.swift`).

- **idle**: she breathes and blinks where she stands. **wander**: now and then a calm walk along the bottom of her
  display's visible frame (above the Dock), facing the way she goes, with a light bob and lean; the pack's `walk`
  clip loops while she walks if it has one, else she glides. The walk clip is drawn facing right and mirrored for a
  walk to the left (`DeskFrame.mirrored`); her front-facing idle figure is never mirrored. A walk clip with
  `own_head` (pack v9) gets no live head or mouth over it, so she stops where she is the moment she listens, thinks
  or talks, and sets off on no walk while she does (`DeskWorld.speaking`). **perch**: some walks end at a bottom corner.
  **look**: her eyes and head follow a nearby, moving cursor within the head's limits. **step aside**: the cursor
  rests on her for 4 s, or another window is dragged over her, and she moves a body's width away. **peek**: something
  new arrived, and she leans in with a bubble. **sleep**: 15 minutes with no input, or quiet hours ("Sleep at night"):
  she dims and breathes slowly. **hidden**: any window covers her whole display (a full-screen app, a presentation).
- Pacing: Calm wanders every 6 to 12 minutes, Lively every 2.5 to 5. She never moves while they type (a key in the
  last 3 s; a walk starts only after 10 s with no key) or hold a mouse button, and stops where she is the moment
  they start. No wandering in Low Power Mode, with Reduce Motion (a step aside is then a jump), in quiet hours or
  "Quiet until tomorrow". She stays on her own display, inside its visible frame.
- Her window is about a third of the display's visible height (Small, Medium, Large in her menu), at least 170
  points wide. Frames: 30 a second while she moves, 20 while she looks, 10 still, 5 asleep, one a second hidden.
- Read with no new permission: seconds since the last key and since any input (CGEventSource), the cursor, mouse
  buttons, other windows' bounds (CGWindowList without names). Not readable without an entitlement the app does not
  have: Focus (INFocusStatusCenter needs the Communication Notifications capability) and another app's screen
  sharing (no public API). Instead her window is left out of every screenshot, recording and shared screen
  (`sharingType = .none`), and quiet hours and "Quiet until tomorrow" keep her still and silent.
- Crisis: after a flagged turn (a crisis category on her reply, or the backstop's verdict on typed words) nothing she
  raises on her own shows: no bubble, and what waited is dropped (`DeskCareHold`: the care episode's hour, and until a
  later turn of theirs comes back clear, R-2200). A flagged reply said on the desk still opens the full window with
  the card. The hold is kept across a relaunch; Delete All clears it, her switches and her size.
- What is new (step 3): every few seconds the sources that are on and due (Calendar and Reminders every minute,
  Messages every 2, Mail every 5, Updates hourly, which the Bridge answers from a check kept for the day) are asked
  of the Bridge in one `POST /hands/desk` (docs/MAC_HANDS.md): only reads AGENT.md has **on**, counts and Contacts
  names, no content unless "Show previews" is on. `DeskInbox` (AmikaCore) keeps the ids seen and makes a glance only
  for something new; what was unread when she started is not brought. Glances wait 20 s to be batched (3 at most),
  then come as one silent bubble over her head, at most 4 an hour, not while they type, not in quiet hours or
  "Quiet until tomorrow", never in care. The bubble says who and how many ("2 new messages from Robin and someone
  else", "Your next event starts in 10 minutes"); clicking it offers **Hear it** (the line in her voice, because they
  asked), **Reply** (Mail and Messages: the full window with "Reply to Robin: " typed for them; a message she sends
  still waits for their yes), **Open** the app, and **Later**. Nothing about these is said on its own (D-27803). A flag takes a bubble that is showing
  away at once: a flagged turn on the Mac, or the Bridge's desk check answering `care` (a flagged Watch or iPhone turn
  through it, or a late flag, D-27801); "Hear it" says nothing during a care hold. Reply only types "Reply to Robin: "
  for them: what they send is a typed turn, through the same crisis screen and wait as any other. Mail,
  Messages and Updates are off until turned on (her menu, What she checks); Calendar follows the iPhone's Calendar
  switch and Reminders what she may do. Nothing of it is logged or kept on disk; Delete All forgets what was seen.
- Settings, **On the desk** (step 4): Wander, Pace (Calm or Lively), Sleep at night, Check for me (Mail, Messages and
  Updates switches, off until turned on; Calendar and Reminders shown with where they are set), and Show previews (off).
  Her menu offers the same.
- Energy (step 4): she is drawn only while she can be seen. Her body draws no faster than desk life's rate (30 frames a
  second while she moves, 20 looking, 10 still, 5 asleep; `DeskFrameCap`) except while she talks, and not at all while
  her window is wholly covered (another window, the screen asleep or locked: `occlusionState`), when desk life looks
  once a second. No wandering in Low Power Mode. CPU is measured by the Mac UI test
  `testDeskLifeCPUOverAMinuteStillAndAMinuteWandering` on the hosted runner (`DESK-CPU` lines in the Mac app run's log):
  a minute standing still, then a minute with a walk every 3 s; it fails above 25 % of one core. The runner is
  sandboxed and may not read another process (`ps` and `proc_pid_rusage` refused), so under `-AmikaDeskCPUProbe` (UI
  tests only) the app answers its own `getrusage` through an accessibility value computed when read.

## Talking

- **Hotkey:** hold Control+Space (changeable in Settings), speak, let go. It is a Carbon `RegisterEventHotKey`: the
  one global hotkey API that needs no Accessibility permission and works in the sandbox. A letter, digit or Space
  needs Control, Option or Command; F1 to F20 may stand alone. If another app holds the hotkey, the next of
  Control+Space, Control+Option+Space, Control+Shift+Space, F9 is used and Settings says which.
- **Button:** press Talk once to start, once more to send (so it works with VoiceOver and Switch Control).
- **Typing:** the text field in the full window.
- The microphone is on only between press and release. Typing a message, unpairing or Delete All while she listens
  closes it and drops what it heard. The samples stay in memory, are sent to the Bridge on this
  Mac (`POST /audio`, 24 kHz 16-bit mono like the Watch on the lead branch) and dropped. A slip shorter than 0.3 s or
  silence is not sent. A held key is cut at 60 s.
- Her answer plays from memory; her mouth follows the loudness of her voice (Reduce Motion keeps it still). Talking
  over her stops her.
- macOS asks for the microphone the first time, with this text: "Amika listens only while you hold the hotkey or
  press Talk, and sends what you said to the Bridge on this Mac." If it is denied, the window says where to allow
  it and that typing still works.

## The hour: never both devices at once

The Watch stays the device that speaks the hour.

- The Mac may always **show** her hourly line: on the desk window, or as a notification when no Amika window is visible.
- The Mac **says** it aloud only when both are true: the shared settings say the Watch will not speak (Voice off,
  or Haptics only), and this Mac's own switch "Say the hour aloud on this Mac" is on (off by default).
- The shared settings have one owner, the iPhone (spec 16.8). It sends every change to the Watch and to the Bridge.
  The Mac reads the Bridge's copy and **cannot edit it**. So when the Bridge's copy is current, the Watch and the
  Mac decide from the same values and no combination lets both speak:
  `MacHourlyTests.neverBothDevicesSpeakTheSameHour` checks every combination against the Watch's own `HourlyPolicy`.
  The gap: if the iPhone changed Voice or Haptics only while the Bridge was unreachable, the Bridge's copy is old
  until the iPhone reaches it again, and in that time both could speak (only with this Mac's switch on).
- When the Watch is silenced for a reason only it knows (Focus, Theater Mode, a workout, off the wrist), nobody
  speaks that hour. That is the safe side of the rule.
- Quiet hours and "Quiet until tomorrow" silence the Mac entirely. A snooze or "mute today" chosen on the Watch
  does not reach the Mac (it travels only between Watch and iPhone, not through the Bridge): the Mac still shows the
  line that hour. Her hourly clip is played only when it is in her voice; the Bridge's chime is never played as
  her line (then the Mac only shows the words). "Quiet until tomorrow" lasts until the
  end of quiet hours the next morning (07:00 unless set otherwise); chosen between midnight and 04:00 it means the
  morning about to come.
- The line is announced only in the first 5 minutes of an hour: a Mac that wakes at :20 does not announce 3 o'clock.

To hear the hour on the Mac instead of the Watch: on the iPhone turn Voice off (or Haptics only on), then on the Mac
turn on "Say the hour aloud on this Mac".

## Notifications

Once per thing. Approvals and messages are announced unless the full window is visible (the desk window shows her
face and her line, not what waits). Her hourly line is announced only when no Amika window, desk or full, is visible.

| What | Text | Through quiet hours? | Through "Quiet until tomorrow"? |
|---|---|---|---|
| An approval is waiting | "Amika needs your Yes" + the approval's title (cleaned, at most 180 characters) | yes | no; announced when it ends |
| Messages need a reply | "2 messages need your reply". Never who wrote or what | no; announced in the morning | no |
| Her hourly line | "Amika" + the line | no | no |

Clicking one opens the full window on the right section. Nothing is ever approved or sent from a notification.

## Replies and approvals

A reply is sent only from the "Yes, send" button of the confirmation that names the recipient and shows the text.
"Not yet" sends nothing. An approval is decided only by its own Approve or Deny button. UI tests for both are written; they have not run yet.

## Crisis care (D-31, D-68)

The Mac streams its turns (intel-waits): `POST /talk/stream` for typed words, `POST /audio/stream` for spoken ones,
as the iPhone does (AmikaCore `MacStreamTurn`). Her voice plays sentence by sentence as it comes, so on a slow Intel
brain her first words come with her first sentence, not after her whole reply, and no request has to outlast it
(the Bridge sends a keep-alive every 5 s; `BridgeClient.streamIdleTimeout`). Talking over her or Stop leaves the
stream, which the Bridge takes as a Stop. The Bridge's verdict is the `care` of her finished line (`done`, or the
fallback line of an `error`): it goes on her chat line, and the full window shows the crisis card
(`CrisisCard.forReply`, numbers as buttons) and the medical note under that line, as on the iPhone. When a typed turn
fails before the Bridge answers, the phrase backstop reads the typed words on the Mac and the card sits under the
error line. With the card switched off in the shared settings, no card shows and the words are not read. The card is
never left behind a click: when a reply said to the desk window (or through the hotkey) carries a card, or the
backstop makes one, the full window opens on Home with the card showing (`MacCare.opensFullWindow`).

## Connecting

- The Bridge is expected at `http://127.0.0.1:8000` (changeable in Status).
- **Pair with the Bridge on this Mac:** the app asks `GET /pair/local` for a one-time pairing link, then trades it
  at `POST /pair/verify` for the key, like the iPhone after scanning the QR code. Nobody types the key.
  `/pair/local` answers only a program on the same computer and never a browser (any `Sec-Fetch-Site` header gets 403).
- The key is stored in this Mac's Keychain with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, not synchronised.
  A build signed with a team uses the data protection keychain; a build signed "to run locally" has no entitlement
  for that and falls back to the login keychain (still this Mac only).
- If the Bridge is not running: "Bridge offline" and one line: "The Bridge is not running on this Mac. In Terminal,
  go to the amika-watch-bridge folder and run: .venv/bin/python main.py" (docs/INSTALL.md has the installer that
  starts it at login).
- After the Mac wakes it reconnects quietly (tries at 0, 2, 5, 10, 20 s), then reads settings, approvals and the
  digest again. Only when all tries fail does it say the Bridge is offline; then it checks every 30 s.

## Privacy

- App Sandbox with three entitlements: outgoing network, microphone, nothing else. No files are written.
- The conversation, the digest and her last words are held in memory only. UserDefaults holds this Mac's furniture
  (where she sits, the hotkey, the switches), the Bridge address, a random session id and the "quiet until" time.
- **Delete All My Amika Data** (Settings, type DELETE): asks the Bridge to delete everything including backups, then
  clears the Mac: memory, the session id, "quiet until", delivered notifications. The furniture and the pairing stay,
  as on the iPhone. If the Bridge cannot be reached the Mac is cleared anyway and says so.
  `DeleteAllTests` now also scans `AmikaMac/` for storing calls.
- Her face is the code-drawn one (`Shared/AmikaFace.swift`). No likeness or private art is in the app or the
  screenshots (D-009).

## CI

`.github/workflows/mac-app.yml`: builds `AmikaMac` and runs `AmikaMacUITests` on a `macos-15` runner (Xcode 26.3, the user's toolchain, D-61). It runs
only when started by hand (Actions > Mac app > Run workflow), never on a push: macOS runners run one job at a time.
The lead's CI apple job runs on the lead and on main. The UI tests launch the app with
`-AmikaUITest`: a pretend Bridge with made-up mail (`AmikaMac/MacStub.swift`), no Keychain, microphone, hotkey or
notifications. They run Apple's accessibility audit on every section of the full window (light, and Home and
Messages in dark) and on the desk window, and attach screenshots.

## Decisions (for the lead to number)

| What | Why | Rejected |
|---|---|---|
| The hourly rule above: the Mac shows, and speaks only when the shared settings silence the Watch and its own switch is on. | "Never both" holds whenever the Bridge's copy of the settings is current, with no new Bridge state and no clock race. | A Bridge "who speaks this hour" claim (new route, and a race at :00); the Mac speaking whenever its window is in front (both speak when the Watch is on the wrist). |
| Shared settings are read-only on the Mac. | The iPhone is their source of truth and never reads them back from the Bridge (spec 16.8); the Watch gets them from the iPhone. An edit from the Mac would split the devices and break the hourly rule. | Editing them on the Mac through `BridgeSettingsSync`. |
| New Bridge route `GET /pair/local`. | `/pair` and `/pair.txt` only show the QR drawing; the Mac app needs the link itself to pair without typing. | Reading the key from `.env` (the sandbox forbids it, and it would be typing by another name); scanning the QR from the screen. |
| The main and desk windows are AppKit windows hosting SwiftUI; the only SwiftUI scene is the menu bar extra. | They must be opened from places with no SwiftUI environment: the hotkey, a notification click, a double-click on the desk. | SwiftUI `Window` scenes with `openWindow`. |
| The Talk button is press-to-start, press-to-send; only the hotkey is hold-to-talk. | Hold gestures are hard with VoiceOver and Switch Control. | Hold-to-talk everywhere. |
| Resampling to 24 kHz is done in AmikaCore (average when going down). | Tested on Linux; no `AVAudioConverter` state on the audio thread. | `AVAudioConverter`. |
| From `Shared/` the target takes `AmikaFace.swift`, `AmikaDesign.swift`, `AmikaComponents.swift` and the alive runtime they draw with (`AliveAvatar.swift`, `ArtPackDisplay.swift`, `LipSyncClock.swift`, `PetStore.swift`). Two edits there for macOS Sequoia (D-61): the glass button style falls back to bordered below macOS 26, and the scroll edge effect is skipped on macOS. iOS and watchOS get the same code as before. | The rest is WidgetKit, the App Group and the Live Activity. | Compiling all of `Shared/`. |

## Her art (the art pack)

The Mac talks to the Bridge itself, so it fetches her art pack itself, like the iPhone: `GET /art/manifest`, then
`GET /art/file/phone/<name>` for what changed (`MacArtPack.sync` in AmikaCore, on `ArtPackStore`: every file is
checked against its SHA-256, a pack is kept whole or not at all, and art taken off the Bridge goes after two checks).
It asks when it connects and then at most every five minutes, off the window's path. The pack is kept in the app's own
Application Support folder (`ArtPack`), excluded from backup. The players (`Shared/AliveAvatar.swift`) draw it as on
the iPhone; the images are decoded with AppKit (`AmikaPlatformImage` in `Shared/ArtPackDisplay.swift`). With no pack,
or one whose base image does not decode, she is the drawn face. Status shows which under "Amika's art". Delete All
removes the pack from the Mac.

## Not built yet

- The hourly clip is not analysed for lip-sync: her mouth flaps gently for it.
- **Our Story, calendar, weather:** the lead's Bridge has no routes for them; the window says so.
- **Jobs, ideas, scheduled tasks, Look:** not in this piece.

## Not measured

Nothing below has been tried; each needs the user's Mac, except the first, which needs a finished macOS CI run.

- The audits on another screen size, a real Touch Bar Mac, or with VoiceOver by hand (the runner's 1024x768 is measured).
- What a `tel:` or `sms:` row of the crisis card opens on a Mac (FaceTime, Messages, or nothing).
- A real art pack on the Mac: the UI test uses three made-up flat-colour images, so how her real art looks and how
  heavy the sprite player is on an Intel Mac are not measured.
- How the windows look on macOS Sequoia (no Liquid Glass there), and how heavy the drawn face is on an Intel Mac.

- The real microphone, the recording quality and the 24 kHz conversion by ear.
- The global hotkey: that Control+Space registers, that hold and release arrive, and what happens when macOS's own
  "Select the previous input source" uses the same keys (the build guide says what to do).
- Notifications: the permission prompt, banners, clicking through to the right section.
- Launch at login (`SMAppService`).
- The Keychain on a team-signed build and on a "run locally" build.
- The desk window by hand: dragging, resizing a borderless window by its edges (the menu's sizes are the sure way),
  staying off full-screen apps, several displays, unplugging one.
- Pairing against a real Bridge on macOS, and wake from sleep.
- Her real voice from the Bridge with the mouth following it; the hour spoken on the Mac.
- Battery and CPU use of the 30 fps face on the desk.
