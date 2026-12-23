# Amika: what each screen should be

Written by design-audit for app-pro to build from. Sizes are for the iPhone 17 Pro Max (440 x 956 pt, top safe area
62 pt, bottom 34 pt) and given as shares of the screen so they hold on other phones. "The person" is whoever holds the
phone. Example lines are made up.

Sections: [Home](#home) (the heart, first), then Chat, the tab set, Settings, first run, the crisis card's place, the
Watch, the widgets.

## Home

### The decision

Home stops being one scroll. It becomes **four fixed regions and one scrolling one**:

```
+------------------------------------------+  0
| status bar                               |
+------------------------------------------+  62   (safe top)
|                                          |
|              STAGE (pinned)              |
|          her figure, on her glow         |   rest: 44% of the screen height (420 pt)
|          face in the upper third         |   keyboard up: 19% (180 pt), head and shoulders
|                                          |   largest text: 34% at rest, 14% (132 pt) keyboard up
|   . . . . 24 pt fade, no material . . .  |
+------------------------------------------+
| TODAY STRIP (pinned, one row, 52 pt)   > |   absent when she has nothing; absent with the keyboard up
+------------------------------------------+
|                                          |
|   CONVERSATION (the only thing that      |   everything left over; never less than the last
|   scrolls; newest at the bottom)         |   three lines of the newest bubble
|                        [ their line ]    |
|   [ her line                    ]        |
+------------------------------------------+
| ( Look )  [ Message Amika        ( Talk )]   COMPOSER (pinned to the keyboard's top, 56 pt, grows to 5 lines)
+------------------------------------------+
|        Amika      Chat      Settings     |   TAB BAR (the system's; hides with the keyboard)
+------------------------------------------+  956
```

Two other designs were weighed. *Her figure as a full-screen backdrop with bubbles over her* looks striking in a
still, and fails the bar: bubbles and the keyboard cover her face, and text over art fails contrast at large sizes.
*A small avatar in a navigation bar* (what chat apps do) keeps the face in view cheaply and makes her an icon, which is
what R-019 and D-27810 rule out. A pinned stage that changes its crop, with the conversation in its own region under
it, is the one that keeps her face, her newest line and the field on screen in every state the bars name.

### Regions

**Stage.** Pinned to the top safe area, full width, never inside a scroll view. Her glow fills it; nothing else is
drawn in it but her (and, top trailing, one 44 pt status dot described below). No greeting, no date: the status bar
already has the time, and at large text the date wrapped to two lines above her (`pack-dark-large_iphone-home`).

- *At rest:* 44% of the screen height. Whole figure, feet on the stage's bottom edge, face in the upper third.
- *Keyboard up, Talk listening, or a crisis card showing:* 19% of the screen height (not less than 160 pt). The stage
  does not scale her down to fit (a 60 pt figure, `screens-probe_onelook-screen-home-body-light-keyboard`, is a toy);
  it **changes crop**: the same figure, anchored at her face, shown head and shoulders. The "bust" surface the app
  already draws is this crop. One spring moves between the two (see Motion); her own animation keeps running through it.
- *Largest text sizes (accessibility 1 to 5):* 34% at rest, 14% (not less than 132 pt) compressed. Text gets the room.
- *The face rule, which a UI test measures:* her face's frame is always wholly inside the stage, below the status
  bar, above the today strip, and never under a material, a banner, a pill or a bubble.
- The bottom 24 pt of the stage is where the conversation fades out under her (an opacity mask on the conversation,
  not a blur over her).
- *Status dot (top trailing, 44 pt target):* shown only when something about her is not ready (mind still
  downloading, Lite). One glyph and a VoiceOver label; a tap opens the Today sheet at that line. It replaces the "Lite
  for now. Download her mind" banner and the yellow Demo Mode banner on Home.

**Today strip.** The one place she shows what she has for the person today. One row, 52 pt at default text (grows with
text, two lines at most, then truncates and the sheet has the rest), pinned directly under the stage, full width less
16 pt margins, on the app's card surface.

- It shows **one item**, chosen in this order: (1) something that needs the person (the Watch is not answering, a
  permission she was asked to use is off, an approval waits); (2) the next reminder or timer with its time; (3) her own
  line for the day (speaks-up writes it); (4) nothing: the strip is absent and the conversation takes its height.
- Leading: a small glyph for the kind (never colour alone). Trailing: "2 more" and a chevron when there are more.
- A tap opens the **Today sheet** (medium detent, large at accessibility sizes): every item, each with its one action
  (Try again, Allow, Open reminder). Setup lives here once her mind is ready: "Apple Watch: not answering. Try again"
  is one line in the sheet and, if it is the top item, the strip. "Add my Mac" and "Turn on everything" are not
  problems and are never in the strip: they are rows in Settings.
- Times are computed when shown, never baked into a stored sentence: a morning line is not shown after noon ("Good
  morning. It's 8am." at ten past eleven is what this rule ends). An item whose time has passed leaves.
- With the keyboard up the strip is absent (the conversation needs the room). A needs-you item then shows as the
  stage's status dot.

**Conversation.** The only scrolling region. The same bubble component, type and grouping as Chat (one style, not
two). Bottom-anchored (`defaultScrollAnchor(.bottom)`): the newest line sits just above the composer, and stays there
when the keyboard rises, a line arrives or the text size changes.

- It holds **this visit's lines** and the last exchange before it, not the whole history. Above them one quiet row,
  "Earlier in Chat", opens the Chat tab at that point. Pulling down does the same. (Home shows now; Chat keeps
  everything. This ends Home repeating Chat.)
- Her line that is still being written shows as her bubble with a three-dot shimmer, in the place the reply will
  take, so nothing jumps when the words land. "Stop" is in the composer, not a row of its own.
- A thing she learned is one caption-size line under the bubble that taught it ("Kept: the interview is Thursday.
  Undo"), never a card.
- A failed Talk ("I didn't catch that. Try again") is a caption line above the composer that leaves on the next key
  press, the next Talk, or after 6 seconds. It is never left under her last reply.
- No timing readout. "Amika 551 ms" and "idle 0.00 none 0" show only when Debug is on, and then in the stage's top
  leading corner in caption type, never over her face.

**Composer.** Pinned with `safeAreaInset(edge: .bottom)` so it rides the keyboard; identical on Home and in Chat.

- Leading: **Look** (the eye, 44 pt). Opens the camera sheet. If the camera is denied, the sheet is one line and an
  "Open Settings" button; nothing about it shows until they ask her to look.
- Centre: the field, "Message Amika", one line growing to five, then it scrolls inside itself. Full remaining width:
  no other button shares its row (today Talk, Send and Done leave it about 100 pt and a short sentence wraps,
  `probe_audit-step8-refresh-no-mac`).
- Trailing, inside the field's capsule: **Talk** (the microphone) while the field is empty; it becomes **Send** when
  there is text, and **Stop** while she is answering. One 44 pt control, three states, each with its own glyph and
  label.
- No "Done" key and no chat-bubble button: a downward drag on the conversation puts the keyboard away
  (`scrollDismissesKeyboard(.interactively)`), and Chat is a tab.
- While Talk listens, the field's capsule shows a live level meter and "Listening", and the trailing control is Stop.

**Tab bar.** The system's, three tabs (see The tab set). It hides with the keyboard, as the system does.

### States

| State | Stage | Today strip | Conversation | Composer |
|---|---|---|---|---|
| Rest, something for today | 44%, whole figure | one item | newest lines, bottom-anchored | Look, field, Talk |
| Quiet day | 44% + the strip's height | absent | her last line, or her greeting | same |
| First day, nothing said yet | 44% | "Say hi, or ask what I can do" | her one greeting line and three suggestion chips above the composer ("Say hi", "Remind me to...", "What can you do?"); chips leave after the first send | same |
| Typing (keyboard up) | 19%, head and shoulders | absent (dot on the stage if it needs them) | newest line above the composer | field, Send |
| She is answering | as it was | as it was | her bubble with the shimmer, then her words in the same place | Stop |
| Talk listening | 19% | absent | as it was | level meter, Stop |
| Crisis card showing | 19% | absent | her care line, then the card, the card's top directly under the stage | as at rest (keyboard put away, as now) |
| Her mind downloading / Lite | 44% | "Her mind is downloading: 40%" | as at rest | as at rest |
| Largest text | 34% / 14% | two lines at most | newest bubble's last three lines at least | field grows to three lines, then scrolls |
| Reduce Motion | the crop change is a 0.2 s cross-fade | appears without sliding | no bubble travel | same |

### The crisis card on Home

Its words, rows, order and timing do not change. Its place: it is a row of the conversation, directly after her care
line. When it arrives the keyboard goes away (as now), the stage compresses to 19%, and the conversation scrolls so the
card's top edge sits directly under the stage. On the 17 Pro Max at default text that leaves about 575 pt under her
face (956 less 62, 180, 56 and 83): the six rows and the note fit without scrolling, with her face above them and the
field below. At larger text the card scrolls inside the conversation; every row is reachable by scrolling that one
region, and nothing else on Home scrolls. Her care line above the card is never cut to a fixed number of lines (today
Home shows four lines of it and clips the fifth, `pack_iphone-home`).

### What leaves Home

The greeting and date header; the Setup card; the Morning card; the "Bring her to life: import her art" card (one
Today item on first day, then a row in Settings); the Demo Mode banner; the Lite banner; the timing pill; the chat
button in the composer; the second copy of the history.

### Motion on Home

Four named timings and no others (the motion reading's vocabulary; AUDIT, Motion): **press** (ease in-out, 0.15 s:
buttons, the Talk/Send/Stop glyph swap), **arrive** (spring, response 0.35, damping 0.86: a bubble, the strip, a card,
the status dot), **settle** (spring, response 0.5, damping 0.9: the stage's crop change, the composer growing, any
scroll-to), **ambient** (ease in-out 2 s, back and forth: the glow while she thinks). The crop change runs with the
keyboard's own animation, so her face never pops between two sizes. A new bubble rises 8 pt and fades in with
*arrive*; her reply replaces its shimmer in place, same row identity, no jump. The crisis card arrives with *arrive*
at damping 1.0 (no overshoot), then one animated scroll, not three jumps. Her state has one cue outside her art, the
glow: steady and brighter while she listens, *ambient* while she thinks, following her voice level while she speaks;
under Reduce Motion a change of tint only. Haptics: a send is a light impact, her first word a soft tick (none when
she speaks aloud), an error the system's error, the crisis card none. Nothing on Home moves on its own but her.

### Accessibility on Home

VoiceOver order follows time and place: her (one element: "Amika", her state as its value, Talk as its action), the
today strip, the conversation oldest to newest (so the crisis card is read directly after her care line, not last, as
its missing sort priority makes it today), then Look, the field, Talk. Her reply, the crisis card's title and a Talk
problem are each announced once, from the model, whichever tab is showing. At accessibility sizes the composer stays
one row (icon-only Look and Talk, each with the large-content viewer) and the tab bar does not minimise on scroll. The
placeholder uses the palette's secondary text (7.07:1), never the system prompt colour (1.74:1 on white). Every
target is 44 pt or more. With Reduce Transparency the composer and bars are opaque surfaces.

### What a UI test measures (app-pro's bar, restated as frames)

After a send with the keyboard up, at default, large and the largest accessibility size, light and dark, with and
without the crisis card: the face's frame is inside the stage and above the composer; the newest line's bottom edge is
above the composer's top edge; the composer's bottom edge is the keyboard's top edge; no frame of a banner, pill or
card intersects the face's frame.

---

## The tab set

Three tabs: **Amika** (Home), **Chat**, **Settings**. The system's tab bar, labels always shown, her accent on the
selected one.

| Was | Where it goes |
|---|---|
| Camera tab ("Eyes") | The Look button in the composer opens the camera sheet. Photos she took: Settings, Her abilities, Looking. "Desk Mode, Coming in v2" is not shown anywhere. |
| Digest tab | Hidden until there is something real (a Mac added, or what reach and her-messages bring on the phone alone). Then it is a fourth tab between Chat and Settings, and its unread count is also a Today item. Never demo people. |
| Demo Mode banner | Gone from every screen. If a Mac would add something, that is one row in Settings, Devices. |

Why three and not a single screen with a gear: Chat as a tab is the system's fastest way back to the whole history
with search, and two taps from anywhere; a tab bar with three real places is honest, one with five where two are
empty is not. Why not keep Camera as a tab: looking is something she does in a conversation, and a tab that is a
permission error most days teaches the person the bar lies.

## Chat

The whole history, searchable. She is not drawn here: Home is where she is; Chat is the record. Her presence in Chat
is her name in the bar with a 28 pt face crop beside it (a tap goes to Home).

```
+------------------------------------------+
| (face) Amika                    ( search)|  inline bar, opaque app background, hairline when scrolled
+------------------------------------------+
|              Tuesday, Dec 22             |  day separator, caption, centred
|                     [ Did Kai call back? ]
|  Amika                                   |  her name once per run of her lines
|  [ Not yet. Want me to remind you at 4? ]|
|  Kept: Kai is calling back. Undo         |  a learned thing: one caption line, not a card
|                              [ Yes, 4. ] |
|  [ Done. I'll tell you at 4. ]     3:12 PM   time once per group, trailing, caption
|                                     ( v )|  "newest" button, only when scrolled up
+------------------------------------------+
| ( Look )  [ Message Amika        ( Talk )]  the same composer as Home
+------------------------------------------+
|        Amika      Chat      Settings     |
+------------------------------------------+
```

- **Bar.** Inline title (not a large title: the large one left half a screen empty above the search field,
  `probe_phone-wiring-chat`). The bar is opaque in the app's background colour, so lines never ghost through the
  title. Search is a button in the bar; a tap gives the system's search field in the bar, results highlight in place,
  up and down arrows step through matches, "No lines match" when none.
- **Grouping.** Lines within five minutes from the same side form a group: 2 pt between bubbles in a group, 12 pt
  between groups. Her name once above her group. One time per group, trailing, caption type; a tap on any bubble
  shows its exact time. Day separators between days.
- **Bubbles.** Theirs trailing, on the accent tint; hers leading, on the card surface. At most 78% of the width (92%
  at accessibility sizes). Body type; never a fixed line limit.
- **A thing she learned** is a caption-size line under the bubble that taught it: "Kept: ... Undo". Undo forgets it
  and the line reads "Forgotten" for the rest of the visit. No Keep button: keeping is what already happened.
  (memory-max owns what is kept and the words; this is only how it shows.)
- **She is answering:** her bubble with the shimmer, at the bottom; Stop is the composer's trailing control. No
  separate "Amika is thinking... Stop" row that grows the bar and pushes the lines.
- **Keyboard:** bottom-anchored, so the newest line stays in view when it rises. A downward drag puts it away.
- **Empty (first day):** centred, her 96 pt face crop, "Everything you two say is kept here.", and nothing else.
- **Scrolled up:** the "newest" button (44 pt, bottom trailing, above the composer) with a dot when a line arrived.
- **Her mind downloading / Lite:** one caption line above the composer ("Lite for now. Her mind is downloading:
  40%"), not a banner with a button across the top.

### The crisis card in Chat

The card is a row of the conversation directly after her care line, full width less the margins, on its own surface.
When it arrives: the keyboard goes away, one animated scroll puts the card's top at the top of the list (under the
bar), her care line just above it reachable by a small scroll. The composer stays pinned and usable. At the largest
text the composer keeps to one line of field while the card is the newest row (today the field and Talk take 30% of
the screen and two rows of the card show, `probe_audit-step8-crisis-largest`): the tab bar is hidden for as long as
the card is the newest row at accessibility sizes, which gives the card 83 pt more. Every row is reached by
scrolling the one list; nothing floats over the card (the "newest" button moves above the composer, not over a row).

## Settings

One list, the system's inset grouped style, searchable (the system's search field at the top of the list; it matches
row titles and their footers). A person comes here to answer one of five questions, so there are five groups and
then two that stay out of the way.

```
+------------------------------------------+
| Settings                                 |  large title
| [ search ]                               |
|                                          |
| (face 64 pt)  Amika                      |  header row: her face, "Her mind: on this iPhone, ready"
|               Her mind is ready        > |  tap: Her mind (model, download, checkup)
|                                          |
| HER                                      |
|  Voice                            Aria > |
|  How she speaks up            Sometimes > |
|  Her look                              > |
|                                          |
| WHAT SHE CAN DO                          |  one row an ability, each with its true state
|  Reminders                           On  |
|  Looking (camera)     Needs permission > |
|  Listening for her name             Off  |
|  Calendar                            On  |
|                                          |
| WHAT SHE REMEMBERS                       |
|  Memory                        212 kept >|
|  Journal                               > |
|                                          |
| DEVICES                                  |
|  Apple Watch            Not answering  > |
|  Mac (optional)               Add a Mac >|
|                                          |
| SAFETY AND PRIVACY                       |
|  Help lines country       United States >|
|  Privacy                               > |
|  Delete everything                     > |
|                                          |
|  About                                 > |
|  Debug                                 > |  only when turned on (seven taps on the version in About)
+------------------------------------------+
```

Where today's ten rows go (Setup, Reply for Me, Is she working?, Your Mac, Hourly & Watch, Voice & Listening, Her
Mind, Privacy & Data, Appearance, About & Debug):

| Today | Becomes |
|---|---|
| Setup | Gone as a row: the header row shows her mind's state; Watch and Mac are in Devices; "Turn on everything" heads What she can do |
| Is she working?, Run her checkup | Header row, Her mind |
| Voice & Listening: Voice | Her, Voice |
| Voice & Listening: Hey Amika, Amika at :00 | What she can do, one row each |
| Hourly & Watch | Devices, Apple Watch (Watch Talk, haptics); the hourly voice and Quiet Hours go to Her, How she speaks up |
| Her Mind: the twenty "moments" switches | Her, How she speaks up, in three sections: Mornings, How often, Recaps |
| Her Mind: Answers, Lite | Header row, Her mind |
| Her Mind: Your day (Calendar, Weather, Home), What she can do | What she can do |
| Her Mind: Her soul; Appearance | Her, Her look (and Theme) |
| Reply for Me | What she can do |
| Your Mac, Message sources | Devices, Mac (optional) |
| Privacy & Data | What she remembers (Memory, export, import) and Safety and privacy (Face ID, Health, crisis card, country, Delete) |
| About & Debug: Feedback & My Data | Safety and privacy (it is their data) |
| About & Debug: Lab, Debug Info, crash reports | Debug, hidden until turned on |

- Explanations sit in section footers, never as text rows between controls. Every pushed screen has an inline title.
- **Each ability's state is one of three words**, trailing, in secondary type: "On", "Off", "Needs permission" (with
  a chevron: the row's screen has the one button that asks, or opens the system's Settings if it was denied). A
  fourth, "Not on this phone", is used only where true, and such a row sits last in its group.
- **Nothing dead.** A row for something that does not exist yet is not shown.
- **Order inside a group** is by how often it is changed, not alphabetical.
- **Footers** carry the limit or privacy fact in one sentence, in the words they have now.
- **Destructive rows** ("Delete everything") are red, last in their group, and confirm with a sheet that names what
  goes.
- **Her checkup** (`pack-dark-large_iphone-checkup`) lives under Her mind. Its explanation is a footer, and "Run her
  checkup" is a full-width button, not a link at the bottom of a paragraph.
- **Moved here from Home:** "Add my Mac" (Devices), "Turn on everything" (a button at the top of What she can do,
  shown while any ability is off), "Import her art" (Her look).

## First run

Today it is ten steps, eleven with no art kept ("Step 1 of 10", later "Step 4 of 11"): Welcome, Her look,
Disclaimer, Her mind, Notifications, Microphone, Apple Watch, Your Mac, Try her, Helpline country, Defaults. The
spec is **four screens before she is usable**, and everything else asked for at the moment it is first needed.

```
+------------------------------------------+
| [====------------]                       |  a progress bar, no numbers
|                                          |
|              (her figure, 40%)           |  she is on every first-run screen, same stage as Home
|                                          |
|  Hi, I'm Amika.                          |  title 1
|  I live on this iPhone. What we say      |  body, two or three lines at most
|  stays here.                             |
|                                          |
|                                          |
|  [          Continue            ]        |  primary button pinned to the bottom safe area, 50 pt high
|            Hear her say hi               |  secondary, plain
+------------------------------------------+
```

1. **Meet her.** Her figure, her greeting, the one privacy sentence. Continue.
2. **What she is and is not.** The disclaimer, in its words, with the help lines' country shown already chosen from
   the region and a "Change" beside it (the Helpline country step folds in here; the country stays in Settings).
3. **Her mind.** What is downloading, how large, a progress bar; "Continue while it downloads" is allowed (Lite
   answers meanwhile). Never an empty screen with a button at the top (`probe_setup-mind-here`).
4. **Try her.** The composer, live: type or Talk. The microphone is asked at the first Talk, with her saying why
   before the system's sheet; notifications are asked after her first reply, with one made-up example of what she
   would send. Both have a "Not now" that works (today neither does).

A back control on every screen after the first (today there is none).

Then Home, with her first line. The Watch, the camera, the calendar, a Mac, listening for her name, her art and the
Defaults step's six switches are asked when the person first uses them or found in Settings; pairing the Watch is a Today item on day one ("Put me on
your Watch") that leaves when done or dismissed. The primary button is always in the same place (bottom), the screen
never scrolls at default text, and at the largest text the copy scrolls under her while the button stays pinned.
Step changes slide with *arrive*; under Reduce Motion they cross-fade.

## The Watch

The Watch is for three things, each within two seconds: **see her, talk to her, feel her tap.**

```
 main screen                talk                      she tapped
+------------------+   +------------------+   +------------------+
|            10:09 |   | <          10:09 |   |            10:09 |
|                  |   |                  |   |    (her face     |
|   (her face,     |   |   (her face,     |   |      40%)        |
|     55% of       |   |     40%)         |   |                  |
|     height)      |   |                  |   | How did the      |
|                  |   |   Listening      |   | interview go?    |
|  "4 pm: call Kai"|   |  ||||| level     |   |                  |
|  [    Talk     ] |   |  [    Stop     ] |   | [ Talk ] [ Later ]|
+------------------+   +------------------+   +------------------+
```

- **Main screen.** Her face holds the top 55%; under it one line (the same item the phone's today strip shows, or
  nothing); at the bottom one full-width **Talk** button. Everything else (She sent, approvals, breathing, settings)
  is below, reached with the Crown. The time stays in the system's corner.
- **Talk.** One button, not two: while listening it is **Stop** (today a microphone and a stop square sit side by
  side while it already listens, `probe-watch_watch-wrist-talk-listening`). Her face keeps one size from listening
  through her reply (today it changes size when her words land); her words scroll under it.
- **Not sent.** Say what happened and what she did about it, and never send the person to another device as the only
  way out: "Not sent. I kept it and will try again." with **Try now**. When the Watch can answer alone, it does and
  says so ("Answering from your Watch").
- **Help lines on the wrist** keep their content. Their place: a list the Crown scrolls, with the title bar opaque so
  rows do not show through "Talk" and the time (`probe-watch_watch-wrist-talk-helplines-close`); Close and Retry are
  after the rows, not over them.
- **She sent.** Messages first, newest at the top, each with a relative time in words ("3 weeks ago", not "23days
  4hr"). "Pause her" is the last row, plain, not a wrist-wide orange button above the content.
- **Her tap** (`probe-watch_watch-wrist-tap`): her face, her line, and two actions: Talk, Later.
- **The face complication and Smart Stack** show her face and the today line; with no art they show her glow, never
  an empty slot.

## The widgets

Every widget answers "what does she have for me now", with the same item and the same rules as the today strip.

```
 small                    medium                              lock screen (rectangular)
+----------------+   +----------------------------------+   +------------------------+
| (her face)     |   | (her face)  4 pm: call Kai       |   | (face) 4 pm: call Kai  |
|                |   |             "Thinking about your |   +------------------------+
| 4 pm           |   |              interview."         |
| call Kai       |   |             [ Talk ]  [ Remind ] |    lock screen (circular): her face
+----------------+   +----------------------------------+
```

- **Small:** her face (top leading, 40% of the height), and the today item in two lines. On a quiet day: her face
  and her line for the day; if she has none, her face alone. Never "Open Amika / Here for you"
  (`pack_iphone-widget`): a widget that only says "open me" is an icon.
- **Medium:** the same, plus two buttons that act without opening the app where the system allows (Talk opens her
  listening; Remind opens a new reminder).
- **Lock screen:** rectangular is face and item in one line; circular is her face.
- **Live Activity** (a timer, a reminder about to fire, her listening): her face leading, the thing and its
  countdown trailing; in the Dynamic Island's compact form, face and time.
- Her face in a widget follows the system's rendering mode (full colour, tinted, clear); the text meets contrast in
  each. Times are relative to now and refresh on the timeline; nothing stale is shown.
