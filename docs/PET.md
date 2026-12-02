# Amika Pet everywhere (v1.5, steal list #7, #19, #21)

Contract: `docs/V15_DESIGN.md` section 8, spec 4.3, 17.7, 19.1, 19.5. Decision D-006: Amika is drawn in code, no images.

## Where she lives

| Place | File | Notes |
|---|---|---|
| State logic | `AmikaCore/Sources/AmikaCore/Pet.swift` | `PetState.derive`, looks, motion, complication snapshot + timeline, Live Activity plan. Tested on Linux (`PetTests.swift`). |
| The drawing | `Shared/AmikaFace.swift` | SwiftUI shapes in a 100 x 100 space. Compiled into all four Apple targets. |
| Watch home + Talk | `AmikaWatch/Views/WatchViews.swift`, `AmikaWatch/Pet/WatchPet.swift` | Writes the complication snapshot. |
| Complication + Smart Stack | `AmikaComplication/` | accessoryCircular, Rectangular (the Smart Stack card), Corner, Inline. |
| iPhone Home stage | `AmikaPhone/Views/PhoneViews.swift`, `AmikaPhone/Pet/PhonePet.swift` | Until Live2D (M4). |
| iPhone widgets | `AmikaWidgets/AmikaWidgets.swift` | Home small (also StandBy) and medium; Lock Screen circular, rectangular, inline. |
| Live Activity | `AmikaWidgets/AmikaLiveActivity.swift`, `Shared/AmikaPetActivity.swift` | Lock Screen / StandBy and Dynamic Island compact, minimal, expanded. |

## States

Precedence (V15_DESIGN 8): waitingForYou > talking > listening > thinking > working > last outcome (happy/sad, 10 s) >
sleeping (quiet hours) > idle.

| State | Eyes | Mouth | Extra | Motion |
|---|---|---|---|---|
| idle | open | smile | blush | breathe, blink |
| listening | wide | small "o" | ear glow (#8FE3FF) | breathe, blink |
| thinking | looking up | flat | three dots | dots step |
| talking | open | open, flaps every 0.3 s | sound waves | mouth |
| working | focused + brows | flat | spinning gear (#FFD60A) | gear |
| waitingForYou | wide | smile | raised hand | gentle bounce |
| happy | ^ ^ arcs | big smile | sparkles | bounce |
| sad | droopy + worried brows | frown | head droops | breathe |
| sleeping | closed | small | z z z | **none** (quiet hours) |

Breathing is 1.0 to 1.03 over 2 s, blink 100 ms every 4 s (spec 19.1). With Reduce Motion, in Always-On (dimmed), while
asleep, and in widgets she is still.

## Palette (spec 19.1)

Hair `#FF6FAE` (Amika pink), hair shade `#D94A8C`, skin `#FFE3D6`, eyes `#2B1530`, blush `#FF9CC6`, mouth `#B23A6E`,
ear glow `#8FE3FF`, gear `#FFD60A`, NEEDS REPLY dot `#FF453A`. Background is pure black on the Watch.

## How the complication and widgets get their data (brief must 4)

**An App Group, `group.<AMIKA_BUNDLE_PREFIX>.amikawatch`.** Apple's capability tables list "App groups" with a check in
the free "Apple Developer" column for iOS and for watchOS
(developer.apple.com/help/account/reference/supported-capabilities-ios and `-watchos`, read 2026-12-02; the watchOS
page adds "For the watchOS app target, the capabilities available are app groups and background modes, and don't
depend on your program membership"). Push notifications and Time Sensitive Notifications are not in the free column.

- The Watch app writes a `PetSnapshot` (state, approvals, and the lead's `ComplicationDigest`: count and at most two
  first names, no subject, snippet or address) and the quiet hours to the group's UserDefaults. Reloads go through the
  lead's `ComplicationReloadGuard` (at most 4 an hour), keyed on digest id + state + approvals (spec 17.7).
- The complication and widgets build on the lead's `ComplicationTimeline` (M3): same dates, hour labels, stale label
  and `.after(next hour)`; `PetComplication` only adds her state per entry. Future entries are idle, waitingForYou or
  sleeping (quiet hours); talking etc. are never projected forward.
- If the group is not there (e.g. signing could not add it), the app falls back to its own defaults and the
  complication shows Amika without counts ("Open Amika on your Watch"), never invented counts.
- Rejected: complication fetching the Bridge itself (needs the API key on the Watch, which spec 7 forbids); the
  watch app's own `UserDefaults.standard` (an extension cannot read another bundle's defaults).

Free Apple ID cost: two more App IDs (complication, widgets) toward the 10-per-7-days limit (Apple's compare-memberships
page).

## Where her state comes from (one source)

Talk phases come from `TalkState`; her mood after a reply is the reply's `avatar_state`, which the Bridge derives from
OpenAmika's emotion (M4, `bridge/emotion.py`): happy -> happy, sad -> sad, anything else -> back to idle
(`PetOutcome.after(reply:)`). PNG names are the lead's `AvatarState.assetName`/`frame` (`PetState.pngAvatar`), plus the
amika_blink frame. `GET /avatar-state` (M6) maps with `PetState(avatar:)`; no app polls it yet.

## Live Activity

Started by the iPhone when Watch audio arrives (listening), updated at thinking and speaking, ends 10 s after the reply
(the happy/sad window). It also runs while helper jobs run, once the jobs piece sets `PhoneModel.petJobs`. Updates are
local only: ActivityKit push updates need APNs, which the free Apple ID lacks (D-005).

## Not measured

Everything on real hardware: how she looks on a real Watch in Always-On at 30% brightness, the complication refresh
cadence, the Smart Stack showing the card, the Live Activity on a real iPhone, battery cost of the animation, and
whether a free Apple ID's automatic signing adds the App Group without trouble. CI screenshots come from simulators.
