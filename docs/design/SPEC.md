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

One spring for layout (`response 0.35, damping 0.86`): the stage's crop change, the strip arriving or leaving, the
composer growing. It runs with the keyboard's own animation, so her face never pops between two sizes. A new bubble
rises 12 pt and fades in over 0.25 s; her reply replaces its shimmer in place. A send gives a light haptic; her
reply's first word a soft one; an error the system's warning. Nothing on Home moves on its own but her.

### What a UI test measures (app-pro's bar, restated as frames)

After a send with the keyboard up, at default, large and the largest accessibility size, light and dark, with and
without the crisis card: the face's frame is inside the stage and above the composer; the newest line's bottom edge is
above the composer's top edge; the composer's bottom edge is the keyboard's top edge; no frame of a banner, pill or
card intersects the face's frame.

---

*Chat, the tab set, Settings, first run, the crisis card in Chat, the Watch and the widgets follow in the next commit.*
