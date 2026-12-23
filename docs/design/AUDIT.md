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

*The screen-by-screen audit, with the four experts' findings kept apart, follows in the next commit.*
