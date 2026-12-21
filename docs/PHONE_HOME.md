# iPhone Home: Amika is the screen (phone-amika)

Spec 13: "the Phone app shows full Amika, full chat and camera view" (D-017: our own Amika by default, the Live2D
switch an option). Brief: `docs/briefs/phone-amika.md`.

## What Home shows

The first screenful is her page (`AmikaPhone/Views/HomeStageViews.swift`, `HomeStage`):

1. The greeting and date, and the link banners (Airplane Mode, No internet, PC asleep, public Wi-Fi, storage, Low
   Power) when one applies, padded as one group: the banners carry no modifier of their own, since a padding on a
   view that renders nothing still makes a box the audit fails (run 47296620287; guard
   `no_modifiers_on_views_that_may_be_empty` in `.github/scripts/check_guards.py`).
2. **Her**, alive (blink, breath, mouth, as before: `HomeAvatar` -> `AmikaAvatar` / the Live2D switch), in a square
   **0.62 of the window's height** at the default text sizes (593 pt on a 956 pt iPhone 17 Pro Max). On a portrait
   iPhone she is wider than the screen: cropped at the sides (at most 1.45 x the screen width; her drawn face, 0.19 to
   0.81 of the square, is never cut). Hold on her (0.35 s) to Talk, as the Talk button; VoiceOver has a "Talk" action.
3. **The words over her lower part**, starting at 0.90 of her square (below her chin at 0.88 and her hair at 0.90):
   his and her last lines as bubbles (her last Look counts as her line when newer), care notes beside her reply, then
   a messaging bar: the composer (the same draft and send as Chat's) and Talk, Look with me and Chat history as 44 pt
   round icon buttons, each named for VoiceOver. The composer's placeholder is a wrapping Text under the field, not the
   field's prompt, so it never clips at accessibilityXXXL (run 47296620287); the field reserves as many lines as the placeholder wraps to (measured), since run 47385559777 showed a one-line field (63 pt) under a two-line placeholder (125 pt). A Talk problem ("I didn't catch that") shows above the bar. At the
   accessibility text sizes the three are full buttons with words, one under another, above the composer.
4. **Look with me**: a small window over her top-right (her hair, not her face) with the live camera preview, Look,
   front/back and Close. The preview has its own capture session that runs only while the window is open and no shot
   is being taken; Look stops it, takes one still through `PhoneModel.lookNow` (sent to the Bridge, deleted after,
   never in Photos, spec 17) and starts it again. In Demo Mode no photo is taken and she says why
   (`LookWithMe.demoAnswer`). No camera (the simulator): a placeholder with the same identifier, `lookPreview`.

Her page is at least as tall as Home's visible area, so what follows starts under the tab bar at rest, never in the
faded band just above it (run 47296620287 named a status chip at y 769 over a bar at 791). Below her page, the rest
of Home as before (Our Story now in the card style of the approvals and Sparks buttons, not the system bordered
style, the likeliest cause of run 47329011475's unnamed clipped text at the largest size; not measured): the digest's error or waiting row, the status chips, Last look, Always
Listening, helpers (Sparks, approvals) and Our Story. The status chips are laid out once, stacked from text size xLarge up and side by side below it, not with ViewThatFits: its unchosen copy stays in the accessibility tree, and run 47437996197's bisect showed that copy holds the element-less clipped text at accessibilityXXXL (2 issues, 0 with only the chips hidden; check_guards `no_view_that_fits_on_iphone`). The bisect test is opt-in: `TEST_RUNNER_AMIKA_HOME_BISECT=1`.

## Accessibility

- Reduce Motion: her motion follows `AliveDirector` as before (still with Reduce Motion on).
- Dynamic Type at the accessibility sizes: she shrinks to 0.36 of the window's height (never wider than the screen),
  the words stack below her instead of over her, the buttons stack, and the Look window goes full width among them.
- VoiceOver order (AmikaCore `PhoneHomeOrder`, sort priorities): her state, her last line, his last line, Talk, Look,
  Chat history, the composer, then the greeting and the rest.

## Settings

Settings' root is a short list of groups that push their own screens, as iOS Settings does
(`AmikaPhone/Views/SettingsGroupViews.swift`): **Bridge & Pairing** (address, key, Save & Test, Pair Bridge, message
sources and Accounts), **Hourly & Watch** (hourly, quiet hours, Watch Talk), **Voice & Listening** (voice, voice at
:00, presence, Always Listening), **Her Mind** (Amika's art and Live2D, her mind, Lite, moments, your day; her mind's download card is the first row and opens on a screen of its own, "Her mind on this iPhone", so the audit never scrolls it under the top bars),
**Privacy & Data** (Health Context, Face ID Lock, crisis support, Feedback & My Data, Delete All), **Appearance** (theme)
and **About** (version, setup again, licenses, the Apple Watch link; in a TestFlight build, Developer: a switch, off by
default, that shows the Lab and Debug Info; an App Store build compiles Developer out, store-ready step 2). Each section is its own View, so it moves
between groups whole. The one long Form was about 30 screens at the largest text size (an estimate, not measured). UI tests open a group with
`SettingsNav.open` (`AmikaPhoneUITests/SettingsNav.swift`); `SettingsGroupsUITests` audits every group screen in
light and dark. The storage-full banner's Delete All opens Privacy & Data directly (`AppNavigator.openDeleteAll`,
the stack's path is `AppNavigator.settingsPath`); `ResilienceUITests` checks it lands on the Delete All row.

## The rules, tested on Linux

AmikaCore `PhoneHome.swift` (tests: `PhoneHomeTests.swift`): `PhoneHomeLayout.stage` (sizes and where words start),
`PhoneHomeLines.last`, `PhoneHomeOrder`, `LookWithMe` (closed / preview / looking / answered, front/back),
`PhoneTalk.startsOnHold`.

## The judge (macOS CI)

`AmikaPhoneUITests/PhoneHomeUITests.swift`: her face's frame at least 0.6 of the window height (prints `HOME-FACE`),
the words below her chin (`HOME-WORDS`), the status chips under the tab bar at rest (`HOME-CHIP`), Chat history opens Chat, typing on Home, Look with me shows `lookPreview` and
Look from it answers in Demo Mode with no photo logged (`HOME-LOOK`), the audit in dark with the window open, and at
accessibilityXXXL every part reachable with no text clipped (`AUDIT-HOME-AX5`, `AUDIT-DT-CLIPPED`). A clipped issue with no element
prints every text, field and button on screen with its frame (`AUDIT-HOME-ONSCREEN`) and a `fullres-home-ax5-` screenshot. After reaching the composer, Home is watched for 10 s with no audit running (`AUDIT-HOME-DRIFT`): it must not move by itself. `testBisectTheElementlessClippedTextAtTheLargestTextSize` relaunches once per Home section hidden (`-AmikaHideHomeSection <section>`, honoured only with `-AmikaUITest`; AmikaCore `HomeBisect`) and prints `AUDIT-HOME-BISECT <section> hidden … issues=<n> elementless=<n>`, to find the section holding the element-less clipped text of runs 47385559777 and 47417221050.
The test's prints start with `AUDIT-` so ci.yml's log grep keeps them.
`AliveBlinkCheck` and `ArtProofCheck` take a face frame clipped at both sides as centred on the real square.

## Not measured

On a real iPhone: the live preview, the front camera's mirroring, the hold gesture's feel, battery while the preview
runs. The macOS run of the UI tests above: not run by this branch (D-098: the lead's run decides).
