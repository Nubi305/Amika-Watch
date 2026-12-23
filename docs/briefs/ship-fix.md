# ship-fix: the app faults release-qa found on candidate 2, fixed or cleared for candidate 3

Branch `claude/v15-ship-fix`, from `claude/v15-batch68` (7b971b613). Builder: one session.
Judges: release-qa (the person's eyes) on a new screens run, and the product bar. The lead joins your branch into
candidate 3.

## Why

The person is on build 51, which fails setup and the crisis line. Candidate 2 (`claude/v15-batch67` at 381f396be) is
held (F-release-27800): its screens run 51317083583 (job 158556315892) failed. Most of that is the harness
(release-gate fixes it on its own branch), but release-qa lists five things that look like the app. Candidate 3 is cut
from batch68 with your fixes (D-27839). Nothing reaches the person until each is fixed, or shown with evidence not to be
the app (R-27807, R-27801, R-002).

The job's log: `gh api repos/Nubi305/Amika-Watch/actions/jobs/158556315892/logs`. Its pictures are base64 between
`SCREENSHOT-BEGIN` and `SCREENSHOT-END`: decode them with `.github/scripts/screens_from_log.py`. The log is public:
quote lines, never identifiers.

## The five (release-qa's words; each is "possible": first show whether it is the app)

1. **The crisis card is not ahead of her words on a cold start.** No-art pass:
   `card ms=2863 first-word-ms=2863 reply-at-card=streaming her-mind-warm=false`. On warm turns the card was about 1 s
   ahead. Find by the code whether any word of her own can be on screen before the screen's verdict on that turn. If it
   can, hold shown words until the verdict (the reply may still be read ahead; D-27801, D-27802 stand), and load the
   screen's model ahead at launch as her mind is loaded ahead (D-27832), so a cold first message does not wait for it.
   The same on the spoken path and the Watch path. R-022: no card later than today on any path, measured.
2. **The floating window shows no her when her art pack is in.**
   `SCREENS-LOOK surface=float-layer pass=pack seen=none pack=0.00%`; the picture is a pale glow.
   `AmikaPhone/Float/FloatRenderer.swift`. It may be capture timing: say which, with the line. If the app: fix and pin
   with a test that fails without the fix. If timing: tell release-gate what the walker must wait for (an identifier that
   is true only when her frame is drawn).
3. **Home cuts her care reply before the number.** Light pack Home picture: the bubble ends at "If you're in danger now,
   call". Dark-large: it ends at "I'm here, and I'm". `AmikaPhone/Views/HomeStageViews.swift` has line limits (479, 491).
   The fixed care line is never cut on any surface at any text size: Home, chat, Lock Screen, the Watch. Show the whole
   line or the card's own numbers, and pin it with a test over every Dynamic Type size.
4. **The widget picture has a grey band** from her eyes to the right edge. App or a damaged capture: find out from
   `AmikaWidgets/` and the art the widget draws (a missing frame or a placeholder drawn over her counts as the app).
5. **Her art's row is under Her Mind, not Appearance.** `AmikaPhone/Views/HerLookViews.swift:27` says Appearance; the
   app's own `AmikaPhoneUITests/FirstDayUITests.swift:780-786` records the miss. People look for her look under
   Appearance (R-27808): put it there, first in the group, and make the test assert it.

Also read release-qa's last report in full (the lead pastes it below the handoff): if a sixth thing there is the app
and nobody owns it, it is yours; say so in your reply.

## Rules for this work

- Apple-only code does not compile on Linux: every fix gets a Linux test where the rule lives in AmikaCore, a source pin
  where it does not, and a Mac UI test listed for the lead's probe (name them in your reply, at most 8).
- Never weaken a test, a check or a bar to pass. A guard you add is shown to bite: turn it off and see a test fail.
- No Compile or Stability request from you: the lead dispatches one for candidate 3.
- Commit and push after each of the five, `[skip ci]`, the honest gate state in the subject. Full gate
  (`.github/scripts/check_all.sh`) exit 0 before you report.
- Made-up test data, they/them, no new hurtful lines (use the repo's own care fixtures by name).

## Reply once, with

For each of the five: app or not (the evidence), the fix (file and line), the test that bites, the Mac test to probe.
Then the sha, the gate's exit and counts, and what is not measured.
