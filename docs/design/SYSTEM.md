# Amika's design language

Written by app-pro, 2026-12-23, for anyone who draws a screen of Amika after this. It is short on purpose: a rule that
is not here is not a rule. The numbers live in one Swift file, `AmikaCore/Sources/AmikaCore/DesignTokens.swift`
(colour, type, spacing, radius, motion, haptics, symbols, the conversation's gaps), and `Shared/AmikaDesign.swift` turns
them into SwiftUI. A screen uses a token's name, never its number. design-audit's `SPEC.md` (in this folder on
`claude/v15-design-audit`) says what each screen should become; this file says what every screen is made of. Where the
two differ today, "Not built yet" at the end says so.

"The person" is whoever holds the phone. Example lines are made up.

## What it should feel like

**She is the screen; the interface is her room.** Three levels and no more: her (her figure, her words), what supports
the conversation (the field, the person's own lines), and the chrome (tabs, bars, settings). Each level is quieter than
the one before. If a notice, a card or a banner is the loudest thing in a picture, the picture is wrong.

- **Calm.** Nothing moves on its own but her. No badge counts for things that are not real. No exclamation marks.
- **True.** Every word on screen is true at the moment it is read: a time is computed when shown, an error leaves when
  its moment has passed, a row for something that does not exist is not drawn, made-up people appear only under a
  label that says they are made up.
- **Hers.** One accent, her pink, and it means her: her name, her side of the conversation, the one main action.
  Status colours (red, amber, green) only ever carry a status, always with a word or a glyph beside them.
- **Close.** When room is short she is shown nearer (head and shoulders), never smaller. A face under 44 pt is a toy.

## Colour

`Palette` has ten roles; a view asks for a role, never a hex value. Light and dark, three themes (her pink, the
system's light, the system's dark), and the Watch's black. Every text role is at least 4.5:1 on every background it is
drawn on; `DesignTokensTests` checks the palettes in `AmikaPalette.all` on Linux.

| Role | For | Never for |
|---|---|---|
| `background` | the screen | a card |
| `surface` | cards, grouped rows, the person's bubble, the field | the whole screen |
| `text`, `textSecondary` | words; times, captions, placeholders | a control's fill |
| `accentText` | her name, links, a quiet action (pink on dark, deep rose on light: bright pink is 2.4:1 on white) | a fill |
| `accentFill` + `onAccent` | the one main action on a screen, the selected tab | text on the background |
| `danger`, `warning`, `success` | a status, as text or a chip tint, with a word or glyph | decoration |
| the wash (`accentFill` at `chipTintAlpha` over the background) | her bubble | anything of the person's |

Her glow behind her figure is the only gradient. No other shadows: depth comes from `surface` on `background`.
Materials (blur) are the system's own bars only; nothing of ours is drawn translucent over her face or over text.

## Type

Text styles, never fixed sizes: every `TypeToken` names the system style it scales with, and `.amikaFont(_:)` applies
it. At most four sizes in one picture.

| Token | Size at default | Used for |
|---|---|---|
| `phoneTitle` | 28 bold | a screen's one title, the greeting |
| `phoneHeadline` | 17 semibold | a row's title, a section header, a quiet action |
| `phoneBody` | 17 regular | conversation lines, the field, explanations |
| `phoneCallout` | 15 regular | a note beside the conversation, a row's value |
| `phoneCaption` | 13 medium | times, day separators, footers |
| `chip` | 12 bold | her name over her lines, a status chip |

No fixed line limit on anything she says. At the accessibility sizes a row restacks (label over value, buttons under
text) rather than truncating; it is decided by text size (`dynamicTypeSize.isAccessibilitySize`), not with
`ViewThatFits` (its unchosen copy stays in the accessibility tree and Apple's audit reads it as clipped; guard
`no_view_that_fits_on_iphone`).

## Space and shape

One scale: `AmikaSpacing` 2, 4, 8, 12, 16, 24, 32. The screen's side margin is `phonePadding` (20). Between cards on a
page: `l` (16). Inside a card: `l`. Between a label and its value: `xs` or `s`. Every target is at least `minTap` (44),
56 at the accessibility sizes for icon-only buttons.

One radius a kind: `chip` 8, `bubble` 20 (6 on the corner that points at its speaker), `card` 22, `stage` 34. Corners
are continuous.

## The conversation

One bubble (`ChatBubble`) on Home, in Chat and in first run.

- Hers lean leading, on the wash; the person's lean trailing, on `surface`.
- **Grouped** (`ChatGrouping`, tested on Linux): lines from one side within five minutes (`AmikaChat.groupWindow`) are
  a group. Her name shows once, over the group's first line. The time shows once, under its last. 2 pt between bubbles
  in a group, 12 pt between groups. The day is named once, centred, in caption type, where it changes. VoiceOver still
  hears "Amika:" or "You:" and the time on every line.
- What she learned is a **quiet note** under the conversation: callout type, a 3 pt rule in her colour at its leading
  edge, its actions in the quiet button style. Not a filled card. (What is kept, and the words, are memory-max's.)
- The crisis card is a row of the conversation directly after her care line. Its words, rows, order and timing belong
  to the crisis work and are not styled from here.
- An error about a moment ("I didn't catch that - try again") stays `PhoneTalk.problemStays` (8 s) or until the next
  send, whichever is first. An error about a state (the microphone is denied) stays until the person acts.

## Buttons

Three weights, and one primary on a screen.

| Weight | Looks like | Style | For |
|---|---|---|---|
| Primary | `accentFill`, `onAccent` label, full width or a 44 pt circle | `AmikaButton`, Send | the one thing the screen is for |
| Secondary | `surface` with a hairline, `text` label | `AmikaCardButtonStyle` | a choice inside a card |
| Quiet | no box, `accentText` label, 44 pt target | `AmikaQuietButtonStyle` | an action beside a note; "Undo", "Keep", "Forget" |

Destructive actions are `danger` text, last in their group, and confirm in a sheet that names what goes. An icon-only
button has an accessibility label and the large-content viewer.

## Lists and settings

The system's inset grouped list. A row is a title and, where there is one, its true current state trailing in
`textSecondary`. Explanations are section footers, never rows between controls. A pushed screen has an inline title.
A row that does nothing is not shown ("Desk Mode, Coming in v2" was removed for this).

## The tab bar

Three tabs: **Amika**, **Chat**, **Settings** (`PhoneTabs`, tested on Linux). A tab is a place that always works.
Digest is a fourth tab only while there is mail behind it (a Mac set up, a real digest) or in Demo Mode, whose banner
says the people are made up. Looking is an action in the conversation (the eye on Home); what the Camera tab held is
Settings > Camera & Eyes.

## Motion

Four named timings for the interface, and no other number in new interface code (`AmikaMotion`):

| Name | Is | For |
|---|---|---|
| `press` | ease in-out, 0.15 s | a button going down, a glyph swapping |
| `arrive` | spring, 0.35 s | something that comes: a bubble, a card, a row |
| `settle` | spring, 0.5 s | something that changes size or place: her page's crop, the bar growing, a scroll-to |
| `ambient` | ease in-out, 2 s, back and forth | the one slow loop: her glow while she thinks |

Her own drawing has its own timings (breathing, blinking, her mouth) and they are not for the interface. Under Reduce
Motion a loop stops and a transition is a fade of 0.2 s at most (`MotionToken.resolved(reduceMotion:)`, tested).
Always through `Animation.amika(_:reduceMotion:)`, so no view forgets the setting.

## Haptics

`DesignHaptic` names each event and what the phone and the Watch play for it: a send, a Look that worked and an
approval are the system's success; an error is the system's error; Talk starting and stopping is one medium tap. The
crisis card has no haptic of its own. Never a haptic for something the person did not do or ask for, except her hourly
tap on the Watch, which is a setting.

## Accessibility is part of the look

- A screen is drawn for the largest accessibility size first, then the default. If the main action is off screen at
  the largest size, the design is wrong at every size.
- Reading order follows time and place: her, then the conversation oldest to newest, then the field and its buttons.
- Nothing is told by colour alone, by motion alone or by position alone.
- A placeholder uses `textSecondary`, never the system's prompt grey (1.74:1 on white, by design-audit's reading).
- Apple's accessibility audit runs on every screen in light and dark in the UI tests; a new screen joins them.

## Where the ideas came from

Ideas only, never code or art (R-017). design-audit read these and wrote up what to take in `REFERENCES.md`; the ones
this file leans on:

- Apple's Human Interface Guidelines: Tab bars (a tab is a place that always works), Typography and Accessibility
  (text styles, restacking), Virtual keyboards and Text fields (the field rides the keyboard), Materials, Motion,
  Generative AI (make a wrong answer easy to undo).
- Apple's WWDC talks "Animate with springs" (2023) and "Designing Fluid Interfaces" (2018): a small set of named
  springs instead of per-view numbers.
- A language app's video call with a character (as written up on Rive's blog): the character holds the top of the
  screen and the words run under her; when room is short the framing changes, not her size.
- exyte/Chat (MIT) and Signal-iOS, Element X iOS (AGPL, read only): how a conversation is grouped (name once, time
  once, day separators), and a composer pinned to the keyboard.
- Ice Cubes (AGPL, read only) and Wikipedia iOS (MIT): settings as a few groups with current values.
- A meditation app's design-system write-up: slow, breath-paced ambient motion, calm by default.

## Set for you

What she has set for the person (each alarm, timer and reminder that has not rung) is on Home, always: one row under
the greeting, the next thing to ring or "Nothing is set", which opens the list. At the accessibility sizes the row is
under her page. The list shows each with its time in the words she says it in, soonest first, and one Cancel a row;
its footer says these ring from Amika and are not in the Clock or Reminders apps. It reads her hands' own ledger and
cancels by her hands' own cancel, so the list and her words cannot disagree. Her line in Chat that reports a booking
or a cancel carries "See what's set". Rules: AmikaCore `HomeBooked`; views: `AmikaPhone/Views/HomeBookedViews.swift`.
Not in the list: what the Mac's Bridge books when the Mac is her mind, and reminders at a place.

## Not built yet

So nobody reads this file as a description of the app as it is:

- Home is her page with her words under her and the message bar pinned (app-pro step 1). SPEC's pinned stage with no
  greeting, its Today strip and sheet, and Talk and Send as one control are not built.
- The Demo Mode and Lite banners are still banners; SPEC makes them a status dot and one caption line.
- Chat's title is inline and its lines are grouped; its search is still a field in the list, and her face crop beside
  her name is not there.
- Settings' root is still a flat list of ten rows plus Camera & Eyes; SPEC's five groups, true states on every row
  and search are not built.
- First run is still ten steps; the Watch and the widgets have not been restyled from this file.
- `arrive`, `settle` and `ambient` are defined and tested; existing views still use the older `appear` token and a
  few numbers of their own.
