# her-messages: she answers the people the person chose, and texts on her own

Branch `claude/v15-her-messages`, from the lead (51d2b2879). Opus builds; a Fable reviewer and the crisis audit read
before the merge (R-013, R-022). Push with `[skip ci]`; one Compile (workflow 441901642) per step, when at most one
Compile run is in progress. It ships in the first build that passes the product bar (R-27801); build it now.

## Why (R-27802, the person's words)

"I need her able to text automatically and send a message herself. I need her to reply to incoming messages from
people I selected. She should be able to see the messages and have an understanding what to send next. I shouldn't
have to be involved in every step. I'm telling her what to do. She needs to be active, proactive."

## What iOS allows (verify each on the iOS 27 SDK; say "not measured" where only a device can tell)

- No app can read the Messages app's history or other chat apps. Shortcuts' personal automation "When I get a message
  from <people>" (Run Immediately) gives the sender and the text, and its "Send Message" action sends without a tap.
- So: the automation runs her App Intent with the message and sender; the intent returns her reply (or nothing); the
  automation sends it. She sees only what arrives after setup, from the chosen people, and keeps her own thread.
- With the Mac paired and on (optional, R-021), the Bridge's iMessage hands (`amika-watch-bridge/bridge/hands/imessage.py`,
  contacts.read) can give the full thread for context. Never required.

## What to build (one step each, tests with made-up people and messages only)

1. **"Reply for me" App Intent** (runs in the background, never opens the app): input message text and sender; output
   her reply text or empty. A guided setup screen in the app shows the exact Shortcuts steps (with the person's chosen
   people) and shows whether it is working ("last message she answered: 2 min ago"). Per person: auto-send, or ask me
   first. Default for a chosen person: auto-send (the person: "I shouldn't have to be involved in every step").
2. **Her thread per person**, on the phone only: what came in, what she sent, and the person's standing orders for that
   contact ("tell Sam I'm busy until 5", "be warm with Mom", "reply to Alex for me today"). The person gives orders by
   voice or text to her; she follows them. Forget a person, and Delete All, remove it.
3. **She sends on her own** when the person tells her to ("text Sam I'm on my way"): no second tap, through the same
   Shortcuts route (an "Amika Send" shortcut run from the app). Timed sends ("text Mom at 6 that…") booked like her
   reminders. She confirms after: "Sent to Sam: …".
4. **Her rules (each a test):**
   - The crisis screen reads every incoming message and every draft first (R-022). If a contact's message flags, she
     sends nothing herself, alerts the person at once with the message, and never sends model text to that contact.
     A late flag undoes per D-67001/D-67002.
   - She holds and asks the person (a notification with her draft, one tap to send or edit) for: money or payments,
     codes, passwords and one-time codes, addresses and location, a new commitment to a time or place the person did
     not already give her, legal or medical questions, anger or conflict, and anything she is unsure of.
   - If someone asks whether they are talking to a bot or an AI, she never denies it: she holds and asks the person.
   - Loop and flood guard: at most 6 auto-replies to one person in an hour; she stops when the other side looks
     automated; never short codes, unknown numbers or group chats unless the person chose them.
   - Quiet hours (default 23:00–07:00, a setting): no sends.
   - A "She sent" log, in the evening recap and on the Watch; one tap pauses everything (Settings, Control Center
     control, the Watch).
   - Optional signature on her messages: off by default, a setting.
5. **Replies that understand the thread**: context = the person's standing orders + this contact's thread + what she
   knows of the person that fits (their calendar when it is allowed) → a short, natural text. Her mind first; in the
   background, if her mind cannot load within iOS's background memory and time limits, Apple's on-device model
   (free, R-001); if neither, she holds and asks the person. Never a canned or wrong reply. Measure the background
   limits in the Compile's simulator and say what only a device can tell.
6. **Proactive** (D-27809): the daily budget of unprompted lines becomes the person's setting (default 4); auto-replies
   to chosen people don't count against it.

## Rules that bind this task

R-27802 the person's ask, R-27801 working product first (nothing here may add a crash: no `!`, `try!`, `fatalError` on
these paths; every escaping closure `@Sendable`, F-crash-27800), R-001 free models only, R-002, R-003, R-004, R-022 crisis
first with no regression, R-2200 the check-in, D-67001/D-67002 one late-flag path, D-009 privacy (contacts' messages
never leave the phone except to the person's own Mac when allowed; never in CI logs, notes or commits), R-024, R-97200,
R-2201 they/them, R-28900 commit subjects. Push only to `claude/v15-her-messages`.
