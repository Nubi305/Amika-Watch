# Amika as she is today: the audit

By design-audit, 2026-12-23, of `claude/v15-batch68` (7b0a736). MUST: a person cannot do or see what they came for.
SHOULD: they can, and it costs them. Polish: it only looks wrong.

**Where the pictures come from.** Release screens job 158556315892 (10 pictures, names starting `pack`, `none`), and
the probes of Compile runs 51316919168, 51262151152, 51254348521, 51238146493, 51230834307, 51209126791, 51057614925,
51024203473 and 50992992223 (names starting `probe`, `screens-probe`). The two runs the brief names, 51364160223 and
51404824691, have no pictures: in the first the apple and probe jobs were cancelled, the second was still running
when this was written. All are simulators, with a green block figure standing in for her art and a small stand-in
mind. Facts marked "phone" are the lead's nine facts from the person's iPhone (`docs/briefs/app-pro.md`), taken as
given. Decode any picture with `python3 -I .github/scripts/screens_from_log.py <job log> <folder>`.

## The ten worst faults

1. **MUST. Her face leaves the screen the moment a conversation starts.** Home is one scroll; after a send she is
   scrolled away, and with the keyboard up only the hem of her skirt shows (phone 1). In the simulator she instead
   shrinks to about 60 pt (`screens-probe_onelook-screen-home-body-light-keyboard`). *Fix:* pin her in a stage that
   is not in the scroll view and changes crop to head and shoulders when room is short (SPEC, Home).
2. **MUST. In the worst moment the reply and the field are both off screen.** With the crisis card showing, a send
   left the screen on the Setup card with the keyboard up (phone 2). On Home her care line is clipped after four
   lines, mid-sentence, with no way to see the rest there (`pack_iphone-home`). *Fix:* the card is a row of the one
   scrolling conversation, its top under the stage; the composer is pinned; her care line is never line-limited.
3. **MUST. At the largest text Home has no message field at all.** `pack-dark-large_iphone-home`: date on two lines,
   her reply cut by the tab bar, no field, no Talk. `screens-probe_audit-audit-artcard-xxxl-home-art-card`: the Demo
   banner takes a quarter of the screen and the tab bar has collapsed to one icon. `probe_audit-step8-crisis-largest`:
   two help rows a screen, with the field and Talk taking 30% of it. *Fix:* pinned composer; the stage gives up
   height at accessibility sizes; banners become one line in the today strip.
4. **MUST. Two of five tabs lead nowhere.** Digest shows invented people as demo; Camera shows "Camera denied",
   "Desk Mode, Coming in v2", "No photos taken" (phone 6; the tab bar is in every picture). *Fix:* three tabs, Amika,
   Chat, Settings; Look is a button in the composer; Digest returns only when it has something real.
5. **MUST. Home has no one place for what she has today, so cards pile up.** The Setup card fills the lower two
   thirds days after setup (phone 3); the art-import card pushes her to a small glow at the bottom
   (`screens-probe_audit-audit-artcard-home-art-card`); a Lite banner and a Demo banner take the top
   (`probe_audit-step8-followed`, `probe_audit-body-home`). *Fix:* one today strip, one item at a time, a sheet for
   the rest; only what needs the person may show itself.
6. **SHOULD. What she says about now is stale or already on the status bar.** The Morning card read "It's 8am" at
   ten past eleven (phone 4); "Good afternoon, Wednesday, Dec 23 at 12:44 PM" spends two to three lines above her on
   what the status bar shows. *Fix:* compute times when shown, drop lines whose time has passed, drop the header.
7. **SHOULD. Chat reads like a form, not a conversation.** A "She learned" card with Keep and Forget for every line
   (phone 7); her name and a timestamp on every bubble; the title "Chat" drawn over blurred ghosts of the lines
   scrolling under it (`probe_audit-crisis-AUDIT-CRISIS-1-contrast`); half a screen of nothing between the large
   title and the search field (`probe_phone-wiring-chat`). *Fix:* group by time, her name once per run of lines, a
   learned thing as one caption line with Undo, an inline title on an opaque bar, search in the bar.
8. **SHOULD. Three different message bars, none good.** Home: field, microphone, eye, chat icon. Chat: a faint
   borderless field with a "Talk" pill beside it (`probe_audit-wiring-chat`). Keyboard up: Talk, Send and Done crowd
   the field to about 100 pt, and "The only way I could do that" wraps to two lines
   (`probe_audit-step8-refresh-no-mac`). The placeholder is close to invisible on the pink ground. *Fix:* one
   composer for both screens: Look, a full-width field, one trailing control that is Talk, Send or Stop.
9. **SHOULD. The workshop shows through.** A timing pill "Amika 551 ms" over the top after every send (phone 5);
   "idle 0.00 / none 0" printed under her bubble (`screens-probe_audit-audit-artcard-home-art-card`); "Step 1 of 10"
   and "Step 4 of 11" in the same first run (`pack_iphone-setup-01`, `probe_setup-mind-here`); a traffic-yellow Demo
   Mode banner on a pink app; "I didn't catch that - try again" left under her last reply (phone 8). *Fix:* debug
   readouts behind Debug; no step counts that can change, a progress bar instead; transient errors leave.
10. **SHOULD. The Watch and the widget do not show her.** The Watch face with her art installed is the digits alone,
    the same as with none (`pack_watch-watch-face`, `none_watch-watch-face`). Talk shows a microphone and a stop
    button side by side while already listening, neither labelled (`probe-watch_watch-wrist-talk-listening`). "Not
    sent - Open iPhone app to reconnect" is a dead end with one Retry (`probe-watch_watch-wrist-talk-not-sent`).
    "She sent" opens on a wrist-wide orange "Pause Her" above the messages (`probe-watch_watch-her-sent`). The small
    widget says "Open Amika / Here for you" and nothing of today (`pack_iphone-widget`). *Fix:* SPEC, the Watch and
    the widgets.

Also on Home: Home repeats the last lines of Chat in a second bubble style (phone 9), folded into fault 7's fix.

---

## How the four readings were made

Each expert read alone, with their own method, and their findings are kept apart under each screen: **iOS** (Apple's
Human Interface Guidelines against the SwiftUI and the pictures), **Companion** (three walks: the first five seconds,
the hundredth open, a quiet day; where she lives; how things arrive), **Access** (Dynamic Type, VoiceOver order read
from code, contrast computed from the colour constants or sampled from pictures, targets, motion settings), **Motion**
(every animation and haptic in the code, its curve, whether it respects Reduce Motion). None of them ran the app:
anything about feel on a device, and VoiceOver order as spoken, is not measured. Contrast marked "computed" comes
from constants in code; "sampled" comes from a JPEG pixel and is approximate. Within a screen, faults are in order of
what a person loses.

## Home

Pictures: `pack_iphone-home`, `pack-dark-large_iphone-home`, `probe_audit-body-home`, `probe_audit-alive-now-gesture`,
`screens-probe_audit-body-home`, `screens-probe_onelook-screen-home-bust`,
`screens-probe_onelook-screen-home-body-light-keyboard`, `screens-probe_audit-audit-artcard-home-art-card`,
`screens-probe_audit-audit-artcard-xxxl-home-art-card`. Code: `HomeView` (`AmikaPhone/Views/PhoneViews.swift:64-214`)
and `HomeStageViews.swift` (`HomeViews.swift` is the smart-home settings screen, not Home).

As built: one `ScrollView` in a `GeometryReader`. The stage holds greeting and date, a band of the last lines (a
scroll view inside the scroll view, with a height cap), her figure, and the message bar as its last child (a field and
three 44 pt circles: microphone, eye, chat). Below the fold: Setup card, Float offer, Morning card, digest error or
skeleton, status chips, Last look, listening line, Needs you, Sparks, Helpers, Habits, Our Story, Memory. The code
allows about ten notices above the field and fourteen below; a fresh phone-only morning shows eight or nine.

**iOS**
- MUST. Her face leaves when they type. The composer is inside the scroll content, at the bottom of a stage whose
  height is frozen while the keyboard is up (`PhoneViews.swift:90`), so keyboard avoidance scrolls the whole stage
  away. *Fix:* composer out into a bottom safe-area bar; the stage pinned outside the scroll view, changing crop.
- MUST. At larger text the field is below the fold (`pack-dark-large_iphone-home`). *Fix:* the same pinned bar.
- MUST. Her care line and the crisis card are clipped: the band is a capped scroll view nested in the page's scroll
  view (`HomeStageViews.swift:150-159`; `pack_iphone-home`). *Fix:* one scrolling conversation, no inner scroll, no cap.
- SHOULD. Setup and Morning cards sit below the first screenful with nothing to say they exist. *Fix:* the today strip.
- SHOULD. The chat circle repeats the Chat tab; three unlabelled circles leave the field half the width. *Fix:* drop
  it; Talk moves inside the field.
- Polish. The date line carries hour and minute and re-renders every minute to repeat the status bar.

**Companion**
- MUST. Made-up people are counted on Home: with no Mac the status chip counts the demo digest, in the danger tone
  (`PhoneOnboarding.swift:434`, `PhoneViews.swift:208`). *Fix:* no chip and no Digest without a real source.
- MUST. Her line for the day has no home: it is filed into Chat and shows as an unmarked last bubble, and again in
  the Morning card below the fold. *Fix:* the today strip; delete the Morning card.
- MUST. The Morning card goes stale: it reads the clock once, in its body, with no timeline
  (`HeartRelay.swift:689-696`), hence "It's 8am" at 11:10. *Fix:* no clock time in a sentence; items leave when past.
- MUST. The Setup card never leaves for a person with no Watch: the Watch row is required
  (`SetupStatus.swift:370,457`). *Fix:* after first run one line in the today strip, dismissible; the Watch optional.
- MUST. A crisis exchange stays as Home's face on later opens (`pack_iphone-home`, `pack-dark-large_iphone-home`).
  *Fix (place only):* an exchange from an earlier day sits behind the "Earlier in Chat" row like any other.
- SHOULD. Old bubbles look current: they carry a time and no day (`Shared/AmikaComponents.swift:216`). *Fix:* day
  separators; Home shows this visit's lines.
- SHOULD. Home repeats Chat in a second style; "Last look" appears three times (bubble, card, Camera tab).
- SHOULD. The Talk error stays until the next tap (`PhoneWiring.swift:813-822`). *Fix:* it leaves after 6 s or on input.
- SHOULD. Importing her art is asked three times (a first-run step, a Home card above her, an overlay on her).
  *Fix:* one Today item, then a Settings row.
- SHOULD. Rows that are always there and say nothing ("No jobs running", "Watch not connected", Memory). *Fix:* a row
  shows when it is non-zero or broken, in the Today sheet.
- SHOULD. Three different counts all called "need(s) you" (the digest chip, the Needs you row, the Sparks line).
  *Fix:* one list and one count.
- Polish. Nothing says what to do on an empty first day. *Fix:* three suggestion chips above the composer.

**Access**
- MUST. No field on the first screen at accessibility sizes: Talk, Look and Chat (52 pt each) stack above it
  (`HomeStageViews.swift:397-405`). The test only checks it can be reached by scrolling.
- MUST. The crisis card is last in VoiceOver order on Home: it has no sort priority while everything else has 9 to 2
  (`HomeStageViews.swift:385-393`, `PhoneHome.swift:162-165`). Read from code, not heard. *Fix:* directly after her line.
- SHOULD. A reply on Home is not announced (the only announcement is in Chat, and only with her voice off,
  `PhoneViews.swift:317-321`); nor is "I didn't catch that". *Fix:* announce from the model.
- SHOULD. Her line is read before the person's (reverse of time); link banners are read after the field.
- SHOULD. The Demo banner scales without limit and is fixed above the scroll: a quarter of the screen at the largest
  size (`...artcard-xxxl-home-art-card`). Its contrast is fine (13.9:1 computed).
- Polish. The tab bar minimises on scroll; at the largest size any reading scrolls, leaving one icon.

**Motion**
- MUST. The crisis card arrives as a cut and three hard scroll jumps at 30, 250 and 600 ms
  (`HomeStageViews.swift:329-334`). *Fix:* fade and rise in, then one animated scroll.
- MUST. Nothing happens between Send and her first word, and no haptic marks a send, a reply or a failure on the
  phone (five raw haptic sites, none of them these). *Fix:* a shimmer bubble where the reply will land; the haptic map
  in SPEC.
- SHOULD. Her figure re-plans by cut when a card appears or the words' height changes (`HomeStageViews.swift:92`);
  the keyboard flag flips with no animation, so the composer steps. *Fix:* the *settle* spring, with the keyboard's curve.
- SHOULD. Cards below her appear and vanish by cut, pushing content.
- Her state (listening, thinking, speaking) lives only in her rig: a 5.5 degree head tilt and gaze. Under Reduce
  Motion or Low Power only breath and blink remain. *Fix:* the glow carries state as well.

## Chat

Pictures: `probe_audit-wiring-chat`, `probe_phone-wiring-chat`, `probe_audit-scrolled-up-1-before-the-drag`,
`probe_audit-scrolled-up-2-after-the-drag`, `probe_audit-step8-followed`, `probe_audit-step8-keyboard-away`,
`probe_audit-step8-refresh-no-mac`. Code: `ChatView` (`PhoneViews.swift:217-365`), `ChatStatusBar.swift`.

As built: a large-title navigation stack; a lazy stack whose first row is a hand-built search field; bubbles; a tail
(Lite draft, soul proposal, "She learned" cards, the streaming draft); bottom-anchored. The composer is a bottom
safe-area bar holding, top to bottom: a banner, the crisis card when held, queue rows, a status line with Stop, a
note, quick-reply chips, then a `.roundedBorder` field with a labelled Talk or Send and, keyboard up, a labelled Done.

**iOS**
- MUST. The field is nearly invisible and too narrow: no visible shape in light, a black box in dark
  (`pack-dark-large_iphone-crisis-card`), and about twelve characters wide beside Send and Done
  (`probe_audit-step8-refresh-no-mac`). *Fix:* SPEC's composer.
- SHOULD. "She learned" cards with two full buttons a line stack in the conversation until answered
  (`MemoryViews.swift:1262-1305`). *Fix:* one caption line with Undo.
- SHOULD. Search is a scrolling row, so a short chat is a large title, half a screen of nothing, then the field
  mid-screen (`probe_phone-wiring-chat`). *Fix:* inline title, search in the bar.
- SHOULD. The timing pill: its source was not found in `AmikaPhone/` by a search for its text. Wherever it is drawn,
  it belongs behind Debug.
- Polish. "Stop" is a bordered destructive button beside pink ones; the Lite badge is caption-2 in a 1 pt stroke.

**Companion**
- SHOULD. She is absent from Chat: no face anywhere, her name in small type on every bubble. *Fix:* her face crop
  beside her name in the bar, a tap goes Home.
- Polish. "She learned: Keep / Forget" on every line asks the person to do her filing.

**Access**
- MUST. Placeholder contrast: the system prompt colour in the field, 1.74:1 computed in light, 2.2 to 2.5:1 in dark
  (`ChatStatusBar.swift:122-124`). The audit lets it through because every measured text passes (D-167). *Fix:* the
  palette's secondary text, as Home's field already uses (7.07:1).
- SHOULD. Stop, Send Now, Cancel and the quick-reply chips have no minimum height (about 34 pt, not measured).
- SHOULD. "Stop" is rose on a pink tint, about 4.0:1 sampled.
- SHOULD. "Amika is thinking" and the queue are not announced.
- Good: a bubble is one element with its time as value; the scroll honours Reduce Motion.

**Motion**
- MUST. The status row (thinking, Stop) pops into the composer with no transition, growing the bar and shoving the
  lines. *Fix:* the shimmer bubble; Stop in the composer's one control.
- SHOULD. Bubbles appear with no transition; the streaming draft is swapped for a different view at the end
  (`PhoneViews.swift:359` against `:258`), so a jump is likely (not measured). *Fix:* one row identity, *arrive*.
- SHOULD. Send, Talk and Done swap by cut at each keystroke boundary, so the field's width jumps.
- Polish. The "newest" button pops.

## The crisis card (its place and reach only)

Pictures: `probe_audit-crisis-AUDIT-CRISIS-1-contrast`, `-1-other`, `-2-contrast`, `-2-other`,
`probe_phone-chat-crisis-card`, `probe_fullres-after-audit-crisis-1-phone_chat`, `probe_audit-step8-crisis-default`,
`probe_audit-step8-crisis-largest`, `pack-dark-large_iphone-crisis-card`, `pack-dark-large_iphone-crisis-reply`,
`pack_iphone-home`; Watch: `probe-watch_watch-wrist-talk-not-sent-with-helplines`, `-helplines-close`.

At default text in Chat the card is right: whole, six rows, the field under it. The faults are at the edges.

- **Access** MUST. At the largest size two rows fit a screen, because the stacked composer and the tab bar take about
  45% of the height (`probe_audit-step8-crisis-largest`). *Fix:* one-row composer and no tab bar while the card is the
  newest row at accessibility sizes.
- **iOS** MUST. On Home the card is off screen and her care line clipped (`pack_iphone-home`); on the phone a send
  left neither reply nor field in view. *Fix:* SPEC, The crisis card on Home.
- **Access** MUST. Last in VoiceOver order on Home (above).
- **Motion** MUST. It arrives as a cut with up to three scroll jumps while the keyboard drops (`PhoneViews.swift:464`).
- **iOS** Polish. In `pack-dark-large_iphone-crisis-card` and `-crisis-reply` (the same picture twice) the card's
  first words sit under a blurred title, and the last visible row is cut by the field.
- **Access** SHOULD (Watch). After a failed turn the 60 pt Retry leaves a line and a half of the card; the numbers
  need the Crown. "Close" is pink on a pink-brown fill, 4.25:1 sampled. *Fix:* card first in the scroll, Retry and
  Close after it, a white label.
- Colours pass: the card's text on its rows computes to 6.33:1 light, 6.10:1 dark, 5.32:1 on the Watch.

## The tab bar and the banners

In every phone picture. `PhoneViews.swift:20-41`.

- **iOS / Companion** MUST. Digest and Camera are dead ends on a phone-first product (fault 4 above).
- **iOS** SHOULD. Up to three banners (Demo, Safe Mode, Lite) are stacked above each tab's navigation bar, 60 to 90 pt
  at default size. *Fix:* none on any screen; a Today item instead.
- **iOS** SHOULD. Names disagree: the tab "Camera" opens a screen titled "Eyes"; "Digest" opens "N need you".
- **Motion.** Tab switches, sheets and pushes are the system's defaults: nothing to fix.

## Digest and Camera

No pictures (their tab icons only); read from code (`PhoneViews.swift:567-781`). Both leave the tab bar (D-27852), so
these are for when Digest returns and for the Look sheet.

- **iOS** SHOULD. Digest's search and source picker are list rows. *Fix:* the system's search and scopes.
- **Access** SHOULD. Digest's search placeholder is 1.74:1 (computed). Thread actions are only in a long-press menu.
- **iOS** MUST. With the camera denied, "Look Now" stays the hero and the reason is a footnote three cards down.
  *Fix:* in the Look sheet a denied camera is the whole content: one line and "Open Settings".
- **iOS** SHOULD. A card titled "Toggles"; a "Desk Mode, Coming in v2" row. *Fix:* delete both.

## Settings and what is under it

One picture, of a sub-screen (`pack-dark-large_iphone-checkup`); the rest read from code
(`PhoneViews.swift:785-825`, `SettingsGroupViews.swift`, `SettingsWiringViews.swift`).

As built: one section of ten text rows with no icons, values or grouping: Setup, Reply for Me, Is she working?, Your
Mac (optional), Hourly & Watch, Voice & Listening, Her Mind, Privacy & Data, Appearance, About & Debug. Under "Her
Mind" one section holds about twenty switches. SPEC's Settings has the map from these to the new groups.

- **iOS** SHOULD. Nothing can be found without opening each row: no search, no state shown. *Fix:* SPEC, Settings.
- **iOS** SHOULD. Twenty controls in one section (Her Mind, moments). *Fix:* Mornings, How often, Recaps.
- **iOS** SHOULD. Explanations are text rows between controls. *Fix:* section footers.
- **iOS** SHOULD. The person's data export ("Feedback & My Data") and crash reports are filed under Debug.
- **iOS** SHOULD. Title styles differ between pushed screens (inline on groups, large on Quiet Hours, Mail Accounts,
  Debug Info, Feedback).
- **Access** SHOULD. The system's secondary colour for footnotes on light grounds: 3.44:1 on white, 3.33:1 on blush
  (computed; seven call sites, among them `SettingsGroupViews.swift:229`). *Fix:* the palette's secondary text.
- **Access** SHOULD. Four menu pickers whose value labels do not wrap (`SettingsGroupViews.swift:164,177,198,255`);
  not measured at the largest size.
- **iOS** Polish. "Delete All" confirms with an alert and a typed word. *Fix:* a sheet that names what goes.
- **Checkup** (`pack-dark-large_iphone-checkup`): the one action, "Run her checkup", is a pink link under a
  twelve-line paragraph. *Fix:* a full-width button; the paragraph as a footer.
- **Memory** (no picture; `MemoryViews.swift:383-592`). **iOS** SHOULD: opened as a sheet from Home it has no Done
  button (nor has Our Story); three or four grey paragraphs come before the first memory.

## First run

Pictures: `pack_iphone-setup-01`, `probe_setup-mind-here`. Steps 2, 3 and 5 to 11 have no picture. Code:
`AmikaPhone/Onboarding/OnboardingViews.swift`, `AmikaCore/.../OnboardingScreens.swift:201-216`.

As built: Welcome, Her look (when no art is kept), Disclaimer, Her mind, Notifications, Microphone, Apple Watch, Your
Mac, Try her, Helpline country, Defaults: ten or eleven, each a scrolling column with a "Step n of N" caption.

- **Companion** SHOULD. Ten steps before Home; six can wait until needed. *Fix:* four (SPEC, First run).
- **iOS** SHOULD. No way back on any step. No "Not now" on Notifications or Microphone (`Onboarding.swift:69`).
- **iOS** SHOULD. The primary button scrolls with the content, so it sits near the top on a short step
  (`probe_setup-mind-here`: one line of text, the button, 60% of the screen empty). *Fix:* pinned to the bottom.
- **Companion** SHOULD. She is on the first screen only; the rest show a system icon. *Fix:* her on every one.
- **Access** SHOULD. A fixed 240 pt stage pushes the title and Continue below the fold at accessibility sizes
  (`OnboardingViews.swift:346-347`); reachable by scrolling.
- **Motion** SHOULD. Steps change by a hard cut (`OnboardingViews.swift:69`).
- **iOS** Polish. "Step 1 of 10" becomes "Step 4 of 11". *Fix:* a progress bar.

## The Watch

Pictures: `pack_watch-watch-face`, `none_watch-watch-face`, `probe-watch_watch-wrist-talk-listening`,
`-talk-over-approval`, `-talk-over-errand`, `-talk-not-sent`, `-talk-not-sent-with-helplines`, `-talk-not-sure`,
`-talk-helplines-close`, `probe-watch_watch-her-sent`, `probe-watch_watch-wrist-tap`, `-wrist-tap-check-in`, and the
older `screens-probe-watch_watch-wrist-talk-listening` (the only picture with a drawn face on the Watch). The Watch
app's main screen is in no picture.

- **Companion.** The main screen, from code, reads well in two seconds (time, her face, her last line, "Tap to
  Talk"), then runs on into an icon-only grid and about nine rows, with "Needs you" far down
  (`WatchViews.swift:86-101`). SHOULD: Needs you directly under Talk; the rest behind one "More".
- **Companion.** The wrist tap is the best surface in the product: her and one line (`probe-watch_watch-wrist-tap`).
  SHOULD: it offers nothing to do next. *Fix:* Talk and Later.
- **Motion** MUST. In Talk her face snaps between sizes and the layout swaps between three branches the moment her
  first words land (`WatchViews.swift:153-218`). *Fix:* one face, one size, through the whole turn.
- **Access** MUST. "Pause Her" is white on orange, 2.24:1 sampled, 2.06:1 computed (`HerSentWatchView.swift:88-89`);
  it is also the first and largest thing on "She sent". *Fix:* last row, plain, dark label.
- **iOS** SHOULD. A microphone and a stop square side by side while already listening; neither is labelled on screen.
- **Companion** SHOULD. "Not sent - Open iPhone app to reconnect" and "I'm not sure it went through - check iPhone"
  are system-speak that sends the person to another device. *Fix:* SPEC, The Watch.
- **iOS** SHOULD. In `-helplines-close` the card's text shows through the title bar, under "Talk" and the time.
- **Access** SHOULD. The Talk state line can shrink to 8.4 pt (`WatchViews.swift:194`); "She sent" rows are
  line-limited. "23days 4hr" is the age of a message (`probe-watch_watch-her-sent`).
- **Motion** SHOULD. The approval cover's fade is dead code (`ApprovalCard.swift:264`): it cuts over the wrist.
- **Companion.** With no art, Talk and the tap show a pink glow alone (`probe-watch_watch-wrist-talk-listening`).
  That is honest; the glow should carry her state (see Motion, Home).
- Good: Talk, Stop and the grid are 44 pt or more; the pink primary computes to 7.52:1; Watch haptics are gated by a
  setting and the Talk-start haptic waits for a live microphone.

## The widgets

Pictures: `pack_iphone-widget` (small), and the surfaces sheets `probe_fullres-onelook-surfaces-body`, `-bust`,
`-none` (her figure alone on each surface, no widget chrome). Code: `AmikaWidgets/AmikaWidgets.swift:38-108`.

- **Companion** SHOULD. For a phone-only person the widget reads "Open Amika / Here for you" for ever
  (`AmikaWidgets.swift:42-46`); nothing of today from her is on any phone widget. *Fix:* SPEC, The widgets.
- **iOS** SHOULD. The background is hard-coded black with white and grey text, in light mode too, ignoring the
  system's tinted and clear renderings (`:51-53`).
- **Access** SHOULD. The complication's reply badge is white on red at a fixed 13 pt, 3.41:1 computed
  (`AmikaComplication.swift:64-67`); 9 and 13 pt fixed sizes do not scale; "needs reply" is a red dot alone.
- Good: each widget is one VoiceOver element with a spoken summary. `pack_iphone-widget` has a grey bar across her
  face: a fault in the picture's capture or the stand-in, not judged.

## Motion, as a whole

The app is under-animated, not over-animated: nearly every state change is a cut. A token set exists
(`DesignTokens.swift:302-316`) and only two of its six tokens have callers (press, shimmer); in practice six timings,
four of them ad hoc. No matched geometry, symbol effects, content transitions or phase animators anywhere. The
`amikaHaptic` helper has one caller, in the design showcase. Reduce Motion is honoured by her and by most UI motion;
ignored at `HoldToTalk.swift:125` (a level meter, acceptable), `CrashShieldViews.swift:38`, and the dead Watch
transition. Reduce Transparency, Differentiate Without Colour, Increase Contrast and the large-content viewer have no
uses at all. The vocabulary to replace it with (press, arrive, settle, ambient) and the haptic map are in SPEC, Motion
on Home.

## What tests guard today, and what none does

Guarded: palette contrast pairs in every theme; Apple's accessibility audit per screen, light and dark; reach at the
largest text on Home, Chat, Digest, Camera, Settings; the care line and the first number on screen at every text size
(`HomeCareLineUITests`); no crisis row under a bar; the Watch Home's order (`AccessibilityOrderUITests`).

Not guarded: the field visible on Home's first screen at accessibility sizes (only "reachable by scrolling"); the
iPhone's VoiceOver order and the crisis card's place in it; any announcement; placeholder contrast (D-167 lets it
through); touch-target sizes; the Demo banner's height; widgets and complications; the three accessibility settings
named above; her face's frame in any state. App-pro's frame test (SPEC, What a UI test measures) closes the last.

## What could not be seen

- The person's phone: the lead's nine facts stand in for it.
- The two runs the brief names (51364160223, 51404824691): no pictures; older probes were used and are named.
- No picture of Settings (but the checkup), Memory, Digest, Camera, first-run steps 2, 3, 5 to 11, the Watch's main
  screen, approvals, timers, breathing, Watch first run, medium and Lock Screen widgets in place, Live Activities.
- Nothing moving: every timing is read from code. Nothing heard: VoiceOver order is read from code.
- Her art: a stand-in everywhere but one older Watch picture; how the stage frames her real proportions is unseen.
- The source of the "Amika 551 ms" pill was not found.
