# The rubric: ten heuristics a screen is scored on, from pictures

By design-audit, 2026-12-23. A screen is scored from its pictures alone, 0 to 4 on each heuristic. The same rubric
scores today's app (below) and app-pro's result, which is rescored without being told which pictures are new.

## How to score

1. Sort the pictures by screen (Home, Chat, first run, ...). A screen's pictures are all its states: at rest, keyboard
   up, crisis card showing, largest text, light, dark.
2. For each heuristic, **the screen's score is its worst picture's score**. A screen that is right at rest and broken
   with the keyboard up is broken.
3. Score what is in the picture. Do not credit what the code might do, and do not mark down the stand-in art (the
   green block figure, the pink glow) or the stand-in mind's words.
4. If no picture can show a heuristic (no large-text picture for H8; no picture at all of a screen), write "n/s" (not
   seen). An n/s is left out of the mean and listed as a gap; it is never a pass.
5. Count, do not feel: each level below names things a second reader can point at.

The general scale, which every heuristic's levels follow:

| Score | Means |
|---|---|
| 0 | Broken: the person cannot do or see what the screen is for. |
| 1 | One major fault: they can, with effort, or something on screen is plainly wrong. |
| 2 | Works, with faults anyone would notice. |
| 3 | Good: only polish is left. |
| 4 | Nothing to change; it would sit beside Apple's own apps unremarked. |

## The ten heuristics

**H1. One purpose at a glance.** Cover the picture for a second: what is this screen for, and what is the one thing to
do?
- 0: no element leads; or the largest element is a notice, a banner or a card that is not the screen's purpose.
- 1: the purpose is there and two or more other things are as loud (same size, weight or colour).
- 2: the purpose leads; one other thing competes.
- 3: the purpose leads, everything else is clearly second; at most one element could be quieter.
- 4: three levels and no more (the subject, its support, the chrome), each unmistakable.

**H2. She is here.** Her face, where she belongs: Home, first run, the Watch's main, Talk and tap screens, every
widget. On Chat and Settings what is scored is her mark (her face crop by her name). A utility sub-screen (a checkup,
a privacy page) is "n/a".
- 0: she belongs and is absent, or her face is off screen or covered.
- 1: present, but smaller than a 60 pt face on the phone (a quarter of the height on the Watch), or partly covered,
  or cut by an edge.
- 2: face fully visible and unobstructed, but she is pushed aside by something else (a card above her, a banner over
  her stage) or floats with no ground.
- 3: face fully visible, framed in a region that is hers, nothing drawn over that region.
- 4: as 3, and in every picture of the screen (keyboard up, card showing, largest text) her face is in the same
  place on the screen, so the eye never hunts for her.

**H3. The main action is at hand.** The field, the Talk button, Continue, the help lines' rows.
- 0: the main action is not in the picture, or is covered.
- 1: in the picture, but under 44 pt, unlabelled where a label is needed to tell it from its neighbour, or squeezed
  (a text field narrower than half the screen).
- 2: visible and big enough, in the wrong place (top of the screen, mid-scroll, moving between states).
- 3: visible, big enough, in the lower third or pinned to the keyboard, in the same place in every state.
- 4: as 3, and exactly one primary action; the others are visibly secondary.

**H4. Nothing dead, stale or backstage.** Count: tabs or rows that lead nowhere; made-up or demo data; "coming
soon"; debug readouts; times or greetings that are wrong for the clock in the status bar; an error still showing
after its moment; a notice that has been there since setup.
- 0: three or more. 1: two. 2: one. 3: none, but something on screen repeats what the status bar or another element
  already says. 4: none, and nothing repeats.

**H5. It reads well.** Type and the conversation.
- 0: text is clipped, cut by an edge or another element, or overlaps other text.
- 1: nothing clipped, but more than four type sizes in the picture, or a line limit hides the end of a sentence.
- 2: readable; every bubble carries its own name and time, or groups cannot be told apart, or lines run the full
  width.
- 3: at most four sizes; lines grouped; names and times once a group; comfortable line length (under about 60
  characters at default size).
- 4: as 3, and the order of importance is the order the eye takes without help from colour.

**H6. It is laid out.** Margins, alignment, spacing, emptiness.
- 0: elements overlap, or content runs under a bar or the keyboard.
- 1: no overlap; an unexplained empty area larger than a quarter of the screen, or content ghosting through a bar.
- 2: sound; two or more different margins, radii or gaps for the same kind of thing.
- 3: one margin, one radius a kind, one spacing scale; at most one misalignment.
- 4: every edge lines up with another; empty space is clearly on purpose.

**H7. Colour serves.**
- 0: text that cannot be read against its ground (a placeholder or caption that disappears).
- 1: readable; a colour from outside the palette dominates (a traffic-yellow bar, an orange button), or the accent
  is on so many things that nothing is accented.
- 2: one palette; body text is clear, secondary text or a field's edge is faint.
- 3: one palette, clear at every level, the accent on the action and her name only.
- 4: as 3 in light and in dark, with pictures of both.

**H8. It holds at the largest text.** Scored only from a picture at an accessibility size; otherwise n/s.
- 0: the main action or her face is gone, or a notice fills a quarter of the screen or more.
- 1: everything is present, but under two full lines of the content they came for are visible, or bars have
  collapsed or been cut.
- 2: usable; chrome (bars, banners, the field's row) takes more than a third of the height.
- 3: content has at least half the height; nothing is clipped; rows stack instead of squeezing.
- 4: as 3, and it still looks designed, not merely enlarged.

**H9. It belongs on the system.** The current iOS and watchOS conventions.
- 0: a system convention is broken so that the person is stuck (no way back, no way to dismiss).
- 1: custom controls imitate system ones badly (a hand-built list, a field with no visible shape), or bars are
  stacked on bars.
- 2: system components, used unevenly (title styles differ, a tab's label and its title disagree, buttons in three
  styles).
- 3: system components used as intended; safe areas, the keyboard and the bars behave.
- 4: as 3, and the system's materials and bar behaviours are used where they help reading and nowhere else.

**H10. Its state is told.** Listening, thinking, sending, failed, empty, downloading: whatever state the picture is
in.
- 0: the state cannot be told from the picture, or an error gives no way forward.
- 1: the state is told in system-speak, or the way forward sends the person somewhere else ("open the other app").
- 2: told plainly; the control for it is ambiguous (two buttons, neither labelled) or in an odd place.
- 3: told plainly, in her voice or the app's, with one clear control.
- 4: as 3, and the state is told twice over (words and her or her glow), so it does not rest on colour or on reading.

**What the rubric does not score.** Motion and haptics (pictures are stills: they are checked against SPEC's motion
section from code and, when there is one, a recording), VoiceOver order and labels (the accessibility audits and
`AccessibilityOrderUITests` do that), and the frame bars in `docs/briefs/app-pro.md` (a UI test measures them).

## Today's scores (2026-12-23, `claude/v15-batch68` at 7b0a736)

Pictures are named in `AUDIT.md`. "phone" means the lead's facts from the person's iPhone; where a fact from the
phone is worse than any simulator picture, the score in brackets is what the phone would get.

| Screen (pictures) | H1 | H2 | H3 | H4 | H5 | H6 | H7 | H8 | H9 | H10 | Mean |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Home (`pack_iphone-home`, `probe_audit-body-home`, `probe_audit-alive-now-gesture`, `screens-probe_onelook-screen-home-body-light-keyboard`, `screens-probe_audit-audit-artcard-home-art-card`, `pack-dark-large_iphone-home`, `screens-probe_audit-audit-artcard-xxxl-home-art-card`) | 1 | 1 (0) | 0 | 0 | 0 | 1 | 1 | 0 | 2 | 1 | 0.7 |
| Chat (`probe_audit-wiring-chat`, `probe_phone-wiring-chat`, `probe_audit-scrolled-up-1-before-the-drag`, `-2-after-the-drag`, `probe_audit-step8-followed`, `-keyboard-away`, `-refresh-no-mac`) | 2 | 0 | 1 | 1 | 2 | 1 | 0 | n/s | 1 | 2 | 1.1 |
| Chat with the crisis card (`probe_audit-crisis-AUDIT-CRISIS-1-contrast`, `-1-other`, `-2-contrast`, `-2-other`, `probe_phone-chat-crisis-card`, `probe_audit-step8-crisis-default`, `-largest`, `pack-dark-large_iphone-crisis-card`, `-crisis-reply`) | 3 | 0 | 3 | 1 | 3 | 1 | 2 | 1 | 2 | 3 | 1.9 |
| First run (`pack_iphone-setup-01`, `probe_setup-mind-here`) | 3 | 0 | 2 | 2 | 3 | 1 | 3 | n/s | 2 | 2 | 2.0 |
| Her checkup (`pack-dark-large_iphone-checkup`) | 2 | n/a | 1 | 1 | 3 | 3 | 3 | 3 | 2 | 2 | 2.2 |
| Small widget (`pack_iphone-widget`) | 1 | 3 | n/a | 2 | 3 | 3 | 2 | n/s | 2 | 1 | 2.1 |
| Watch face (`pack_watch-watch-face`, `none_watch-watch-face`) | 3 | 0 | 0 | 3 | 3 | 3 | 3 | n/s | 2 | 1 | 2.0 |
| Watch Talk (`probe-watch_watch-wrist-talk-listening`, `-over-approval`, `-over-errand`) | 3 | 2 | 2 | 4 | 3 | 3 | 3 | n/s | 3 | 2 | 2.8 |
| Watch not sent / not sure (`probe-watch_watch-wrist-talk-not-sent`, `-not-sent-with-helplines`, `-not-sure`, `-helplines-close`) | 2 | 0 | 2 | 2 | 3 | 0 | 3 | n/s | 2 | 1 | 1.7 |
| Watch She sent (`probe-watch_watch-her-sent`) | 1 | n/a | 2 | 2 | 2 | 1 | 1 | n/s | 2 | 2 | 1.6 |
| Watch wrist tap (`probe-watch_watch-wrist-tap`, `-tap-check-in`) | 4 | 2 | 0 | 4 | 3 | 3 | 3 | n/s | 3 | 2 | 2.7 |

Why the lowest of them:

- **Home.** H3 0, H5 0, H8 0: at large text there is no field and her reply runs under the tab bar
  (`pack-dark-large_iphone-home`); her care line is clipped (`pack_iphone-home`). H4 0: two dead tabs, a debug readout
  ("idle 0.00"), a Demo banner, a date that repeats the status bar. H2 1: about 60 pt with the keyboard up in the
  simulator; on the phone her face is off screen (0). H1 1: at rest she and the bubbles and three icons are equally
  loud; with the art card, the card leads.
- **Chat.** H2 0: no mark of her but her name in small type. H7 0: the field and its placeholder all but vanish.
  H6 1: half a screen empty under the large title; lines ghost through the title. H3 1 and H9 1: the field is about
  100 pt wide beside Send and Done, and has no visible shape.
- **Chat with the crisis card.** H8 1: two rows a screen at the largest size. H6 1: the title ghosts. H4 1: dead
  tabs and the Demo banner frame the card.
- **First run.** H2 0: after the first screen she is replaced by an icon. H6 1: the "Her mind" step is 60% empty
  with its button near the top.
- **Watch face.** H2 0 and H3 0: digits only, no her, no Talk. (If this face is meant as a clock only, the main
  screen of the Watch app is not in any picture: a gap.)
- **Watch not sent.** H6 0: with help lines, the card shows a line and a half under the message and above Retry,
  and in `-helplines-close` its text runs under the title and time. H2 0: she is gone when something fails.
- **Watch wrist tap.** H3 0: her line and no action in the picture.

**Not seen, so not scored:** Settings and every screen under it but the checkup; Memory; Digest and Camera (their
tab icons only); first-run steps 2, 3 and 5 to 11; the Watch app's main screen, approvals, timers, breathing and
first run; the medium and Lock Screen widgets on a Home Screen; Live Activities in place; any picture from a real
device; anything moving. App-pro's pictures should include Settings (root and one group), Chat's empty state, each
first-run screen, the Watch's main screen, and Home in the six states its bar names.

**The bar for app-pro** (its brief): every screen at least 3 on every heuristic, and none lower than in this table.
