# Task: phone-amika (branch claude/v15-phone-amika)

Spec 13: "the Phone app shows full Amika, full chat and camera view" (D-017: our own Amika by default, Live2D an
option). Today (scouted on the lead at 5a20d898) she is a 220 pt avatar in a 240 pt `Stage` card
(AmikaPhone/Views/PhoneViews.swift:47-66, Shared/AmikaComponents.swift:416) on the "Amika" tab of a 5-tab TabView, on an
iPhone about 874-956 pt tall: a quarter of the screen. Chat and Camera are separate tabs; there is no live camera
preview anywhere (no AVCaptureVideoPreviewLayer; AVCaptureSession only in PairingScanner and photo capture). Renderer:
`AmikaAvatar` (Shared/AmikaFace.swift:482) draws the alive pack, else private PNG frames, else the drawn `AliveFace`
(what CI shows).

## What to build

Her home on the iPhone, with her as the screen, not a card:
1. She fills the screen (at least 60% of its height), alive as now (blink, breath, mouth), hold on her to talk.
2. The conversation over her: his and her last lines as bubbles over the lower part, a composer to type, a way into
   the full chat history; her words never cover her face.
3. "Look with me": a live camera preview in a small window over her, Look from it (the photo still deleted after,
   spec 17), front or back camera. On the simulator (no camera) a placeholder with the same identifier.
4. Works with Reduce Motion, Dynamic Type up to AX5 (the text moves, she shrinks, nothing clipped), VoiceOver order:
   her state, her last line, Talk, Look, chat.

## How it is checked (the judge)

- iPhone UI tests (run by the lead's deciding run: you can't dispatch ci.yml, so be precise and run check_guards):
  her face's frame at least 0.6 of the window height on the iPhone 17 Pro Max simulator; the camera preview element
  exists and Look from it works in Demo Mode; the chat overlay shows the last line; at the largest text size
  everything is reachable; the accessibility audit passes under the audit rules (D-122, D-167, D-168, D-174).
- AmikaCore tests for any layout or state logic you move there; `check_all.sh` green.

## Files you own

AmikaPhone `HomeView` and its parts (PhoneViews.swift Home, a new camera preview view), `Live2DStage.swift`'s
HomeAvatar sizing, the Stage component if you change it (Shared/AmikaComponents.swift: the Watch uses it too: keep
the Watch's look), new AmikaPhoneUITests files and the Home parts of existing ones. Not VoiceMouth or the audio paths
(mouth-everywhere's), not the reply handling (watch-reply's).

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
