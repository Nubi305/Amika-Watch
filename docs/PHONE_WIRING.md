# Phone wiring

The iPhone screens for what AmikaCore and the Bridge already did (docs/SPEC_STATUS.md 2.6 and 2.10, brief
docs/briefs/phone-wiring.md). Rules and every text live in `AmikaCore/Sources/AmikaCore/PhoneWiring.swift`
(tests: `PhoneWiringTests.swift`); the app side is `AmikaPhone/Models/PhoneWiring.swift` and the
`*WiringViews.swift` files. UI tests: `AmikaPhoneUITests/PhoneWiringUITests.swift`.

## What is where

| Item | Screen | Rule in AmikaCore |
|---|---|---|
| Chat survives a relaunch, loads `/chat/history`, pull to refresh, search | Chat tab | `ChatCache` (50 lines, 7 days) |
| Home: "Tap to retry" after 10 s, spec empty-state text | Amika tab | `HomeDigestState`, `HomeText` |
| Talk on the iPhone | Amika tab | `PhoneTalk` |
| Digest: Reconnect or Retry banner, source filter, paperclip and invite badges, "N more - Open Gmail to see all", 50 items kept 7 days | Digest tab | `DigestProblem`, `DigestSourceFilter`, `MailLinks`, `DigestCache` |
| Thread: Mark Done, Snooze 1h, Mute Sender (thread screen and long-press); a failed reply keeps its draft and offers Retry | Digest > a thread | `ThreadAction`, `ReplyOutcome` |
| Reconnect: the Mac step (`python -m bridge.connect gmail`), Check Again | sheet | `MailReconnect` |
| Accounts: each account's address and state, Disconnect | Settings > Message sources > Accounts | `MailAccountRow`, `MailDisconnect` |
| Quiet Hours start and end | Settings > Hourly > Quiet Hours times | `ClockTime`, `QuietHours.note` |
| Mac clock warning, hints after a failed test, "Bridge moved? Re-scan", OpenAmika down in the spec's words | Settings > Bridge | `ConnectionTrouble`, `OpenAmikaStatus` |
| Debug info, Report Bug (copy, share) | Settings > Debug > Debug Info | `DebugSnapshot`, `DebugReport` |
| Send Feedback; Export My Data only when the Bridge offers it | Settings > Debug > Feedback & My Data | `FeedbackForm`, `ExportData` |
| Camera permission row with Open Settings; log capped at 50 entries, 7 days (the "Desk Mode, Coming in v2" line was removed by app-pro) | Settings > Camera & Eyes (was the Camera tab) | `CameraPermission`, `CameraLog` |
| Photo: capture size, upright, session stopped on every path, 300 KB target | `CameraManager` | `PhotoBudget` |

## Decisions (for the lead to number)

1. **Export My Data is shown only when `GET /debug` lists the capability `export`.** The Bridge derives the list
   from its registered routes (`bridge/ops.py` `CAPABILITY_ROUTES`), so the button appears by itself the day
   bridge-ops adds `GET /export`. Why not `/health`: a red-team test pins the public `/health` keys. Rejected: a
   greyed-out button; probing `/export` and reading a 404.
2. **Outlook Disconnect does not revoke at Microsoft.** Microsoft's OpenID metadata
   (`login.microsoftonline.com/common/v2.0/.well-known/openid-configuration`, read on 2026-12-02) lists token,
   authorize, device-code, end-session and userinfo endpoints and no revocation endpoint. The Bridge deletes its
   Outlook sign-in; the app tells the user to remove the app in their Microsoft account's app permissions.
   Microsoft's own documentation pages could not be opened from the build environment, so this rests on the
   metadata alone.
3. **Talk on the iPhone is tap to talk.** Tap, speak, she stops listening when you stop (1.5 s of silence, 10 s at
   most). It reuses the wake capture (`PhoneWakeCapture`, request mode) and the Bridge `/audio` turn. Why: VoiceOver
   and Switch Control cannot hold a button, and no second recorder is needed. The button is hidden while the
   iPhone's Always Listening holds the microphone. Rejected: hold to talk.
4. **Desk Mode is a labelled line, not a disabled switch.** A switch that does nothing misleads (the reason D-45
   hid the iMessage switch). Whether a greyed switch would also fail the contrast audit was not tried.
5. **Mail sign-in stays on the Mac (D-42).** Reconnect shows the command to run there and then checks again; the
   iPhone never opens a sign-in page.
6. **The UI tests use a Bridge inside the app** (`-AmikaUITestBridge`, AmikaCore `UITestBridge`, an
   `HTTPTransport`), so the real client code decodes every answer. Nothing a UI test shows is saved, except in the
   one relaunch test, which clears it again.
7. **Kept on the iPhone:** the last 50 chat lines, the last digest (50 items) and the camera log's times, each for 7
   days, in the app's UserDefaults domain, which Delete All already wipes.

8. **A muted sender can be unmuted** in Settings > Message sources > Accounts > Muted senders. Mute Sender itself
   stays one tap (its result line says where to undo it). Rejected: a confirmation on every mute.
9. **Chat history and the iPhone's lines are matched one to one, within an hour.** The two times come from two
   clocks, so a 5-minute window doubled every turn when the Mac clock was off. A matched line keeps its Lite label
   (the Bridge's history carries no mode).

10. **No suggested-reply chip for a sender never written to, or for a suspicious message** (D-53, D-59), even when
    an item carries one (`ReplySuggestion`). The thread screen shows the warning line (`DigestWarningText.note`).
    The source filter applies to the suspicious section too; the "N more" row and the problem banners are not
    shown for the Demo digest.

## Not measured

- Nothing here ran on a real iPhone. Photo orientation, the capture size the camera picks, the 300 KB result on a
  real scene, the Talk button's microphone and speaker path, and the share sheet are untested on a device.
- The Home "Tap to retry" row has no UI test (the test Bridge answers at once); its rule is tested in AmikaCore.
- Long-press actions on a digest row have no UI test; the same actions on the thread screen do.

## Not done

- The Talk button does not fall back to Lite Amika when the Bridge is unreachable.
- Look answers and Bridge error lines that land in Chat are kept with the rest of Chat for 7 days; the spec's Save
  Descriptions switch, which would turn that off, is not built.
- The UI-test Bridge is compiled into the app and switched on only by a launch argument, as the other UI-test
  switches are.

- Spec 2.10's 1-second preview, the Save Descriptions switch and Auto Look are not part of this piece.
- Feedback sends the two texts only: the Bridge's `/feedback` has no field for debug info.
