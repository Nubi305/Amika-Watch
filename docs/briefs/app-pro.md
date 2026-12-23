# app-pro (Fable): the iPhone app looks and feels like a top app, and Home is her

Branch `claude/v15-app-pro`, from `claude/v15-batch68`. One session. A design reviewer the lead starts (design-audit)
scores the result blind on pictures, with the same rubric it scores today's app.

## Why

The person, 2026-12-23: "let's try to improve the application as much as you can. Let's make this application look
amazing as well. Can actually work and function. We need to have this as a top quality application … Have another team
of experts look into that." (R-27810; R-27807: quality-check every release; R-019; D-27810.)

## What the lead saw on the person's real iPhone today (build 51, iPhone 17 Pro Max, a recorded session)

Pictures of the person's phone stay with the lead; these are the facts from them.

1. Home is one long scroll: her figure, the chat lines, the crisis card when there is one, the message field, a Setup
   card, a Morning card. After a message is sent her figure is scrolled away. With the keyboard up the only part of her
   on screen is the hem of her skirt: her face is never visible while they talk to her.
2. With the six-row crisis card showing, a send left the screen on the Setup card with the keyboard up: neither her
   reply nor the message field was on screen.
3. The Setup card (Her mind: Ready; Apple Watch: not answering, Try again; Mac (optional): Add my Mac; What she can do:
   Turn on everything; Hide) fills the lower two thirds of Home days after setup ended.
4. The Morning card read "Good morning. It's 8am." at ten past eleven.
5. After every send a pill "Amika 551 ms" appears over the top of the screen (a timing readout).
6. Five tabs: Amika, Chat, Digest, Camera, Settings. Digest shows made-up demo messages from invented people ("Demo,
   Made-up messages, to show how it works. Add your Mac in Settings"). Camera ("Eyes") shows "Camera denied - Open
   Settings", "Desk Mode, Coming in v2", "No photos taken". Two of five tabs are dead ends on a phone-first product.
7. Chat shows a "She learned" card with Keep and Forget buttons for every line she kept, the person's own questions
   among them: the history reads like a form.
8. "I didn't catch that - try again" stays under her last reply after a failed Talk.
9. Home repeats the last lines of Chat, in another style.

## What to build

**A. Home is her.** Her figure holds the top of the screen and her face stays in view at every moment of a
conversation: keyboard up, crisis card showing, largest text. The conversation's newest lines sit under her; the
message bar is pinned above the keyboard with Talk and Look in it; a send never moves the view away from her reply.
Setup, once her mind is ready, is one small row that leaves when nothing in it needs the person; what still needs them
(the Watch not answering, a permission) is a single tappable line, not a card. One quiet "today" strip is where she
shows what she has for them: her own line for the day (speaks-up writes it), the next reminder or timer, what needs
them. The timing pill shows only when Debug is on.

**B. Nothing dead on the screen** (the lead's ruling, D-27852). A tab or a row that cannot do anything real on this
phone as it is set up is not shown. Looking is something she does from Home (the Look button, the camera sheet), not a
tab; a denied camera is one line with the way to allow it, shown when they ask her to look. Digest appears when there is
something real in it (a Mac added, or what reach and her-messages bring on the phone alone), never demo people. "Coming
in v2" is not shown. Decide the tab set from that (the lead expects Amika, Chat, Settings) and move, do not delete, what
the hidden tabs hold.

**C. One design language, written down** (`docs/design/SYSTEM.md` and one Swift file of tokens every screen uses): type
scale, spacing, corner radii, her colours on dark and on light, materials (the system's glass where it serves reading,
never over her face), icons, haptics, motion (springs with one set of timings; her figure's reactions are alive-phone's
and motion-clips', you give them room), empty, loading and error states for every screen, the crisis card's place.
Dynamic Type through the largest accessibility size, VoiceOver order and labels, contrast: the repo's audits and
`AccessibilityOrderUITests`, `HomeCareLineUITests`, the DynamicType tests stay green.

**D. Chat reads like a conversation.** Bubbles grouped by time, her name once, a thing she learned as one quiet inline
line with a way to undo it (memory-max owns what is learned and its words, you own how it shows), search that works,
the newest line in view when the keyboard comes up.

**E. Settings a person can find things in.** Grouped by what they are for, searchable, each of her abilities with its
true state (on, needs a permission, not on this phone), About and Debug out of the way.

**F. First run and the Watch app** keep working and take the tokens; their redesign is a later step unless you have
room. Say what you left.

## Seeing your work

SwiftUI does not run here. You see the app on GitHub's Macs: a Compile probe on YOUR branch runs the UI tests you name
and prints their pictures into the log (`.github/workflows/compile.yml`, `docs/compile/REQUEST.md`: the last line's
`probe:` names, at most 16, at most 5 Watch tests; `.github/scripts/screens_from_log.py` decodes the pictures; the
`amika-ci` skill reads a run). For this visual work you may make up to 8 Compile requests on your own branch, one at a
time, never while the last one waits or runs (D-27852: an exception to this wave's rule). Write UI tests that take the
pictures you need (Home idle, keyboard up, a reply arriving, the crisis card showing, largest text, light and dark,
Chat, Settings, an empty first day), look at every picture yourself, and put the before and after pictures' names in
your report (R-27807). design-audit (a parallel session) is scoring today's app and collecting references; the lead
forwards its spec and rubric when they land. Build from the facts above until then.

## What is not yours

Her art (R-27806: only art the person approved shows; in CI a stand-in shows; never commit her art; R-27808: the drawn
Amika is the one look, no 3D). The crisis card's words, rows, order and timing, the fixed care lines, when the card
shows (R-022): you choose where it sits, every row stays reachable, the audits pass. What she says (her-voice), what
she says first (speaks-up), what she keeps (memory-max), her motion (motion-clips, voice-wire), widgets and Live
Activities (everywhere). Texts that state a limit or a privacy fact keep their meaning.

## Bars

- at three text sizes (default, large, the largest accessibility size), light and dark, with and without the crisis
  card: after a send with the keyboard up her face, her newest line and the message field are all on screen (a UI test
  measures frames, not a picture judged by eye);
- no tab, row or card that leads nowhere on a phone with no Mac, no Watch answering and the camera denied;
- design-audit's rubric: every screen at least 3 of 4 on every heuristic, and no screen lower than today;
- the repo's accessibility audits and UI tests green on a Mac for what you touched; launch and scrolling no slower
  (the product bar's hang rule: none at 2 s or more);
- full gate (`.github/scripts/check_all.sh`) exit 0.

## Rules

Take ideas, never code or assets, from other apps and repos (R-017); name what you took from where in `SYSTEM.md`.
Made-up people and lines in every test and picture (D-009). They/them for the person in docs (R-2201). Never weaken a
test or an audit to pass; a guard you add is shown to bite. Commit and push after every step (`[skip ci]` unless it
carries your Compile request; honest gate state in the subject). You cannot message the lead: your report is your final
text and your commit subjects.

## Your final text

The sha; the screens before and after by picture name; the bars' table; the tab set and where each hidden thing went;
what you took from where; the Mac tests to probe at the join (at most 10); what you left for a second pass.
