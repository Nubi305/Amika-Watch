# Amika design system

How Amika's apps look and feel on iPhone (iOS 26) and Apple Watch (watchOS 26): spec 19 (design system,
interaction, empty/loading/error states, visual QA), 16.9 (accessibility), steal list #7 (presence) and #38 (themes).

| Where | What |
|---|---|
| `AmikaCore/Sources/AmikaCore/DesignTokens.swift` | Every value as plain Swift: palettes, contrast function, type, spacing, radii, motion, haptics, symbols. Tested on Linux. |
| `AmikaCore/Tests/AmikaCoreTests/DesignTokensTests.swift` | The contrast proof and the spec 19.1 values. |
| `Shared/AmikaDesign.swift` | The tokens as SwiftUI: `Color(RGB)`, `\.amikaPalette`, `.amikaTheme()`, `.amikaWatchStyle()`, `.amikaFont(_:)`, `Animation.amika(_:reduceMotion:)`, `.amikaHaptic(_:trigger:)`. |
| `Shared/AmikaComponents.swift` | `AmikaCard`, `StatusChip`, `AmikaButton`, `ChatBubble`, `Banner`, `EmptyState`, `SkeletonRow`, `Stage`, `AmikaSectionHeader`. |
| `Shared/DesignShowcase.swift` | Every token and component on one screen. Launch either app with `-AmikaDesignShowcase`. |

## Principles

1. **Warm, not a settings form.** Amika stands on a soft pink-glow stage at the top of the Home screens; her words
   sit in pink chat bubbles; cards and chips carry the content. Plain `Form`s stay only where they are the right tool
   (Settings, the Camera toggles, the reply field).
2. **Liquid Glass for controls only.** Apple's HIG (Materials): "Liquid Glass forms a distinct functional layer for
   controls and navigation elements" and "Don't use Liquid Glass in the content layer." So: the system tab bar (it
   minimizes on scroll, `tabBarMinimizeBehavior(.onScrollDown)`), secondary buttons (`.buttonStyle(.glass)`) and the
   Watch's Digest / Look / Settings row (`GlassEffectContainer` + `.glass`) are glass. Cards, bubbles, banners and the
   stage are solid surfaces. The main action (Talk, Look Now, Send) is a solid Amika pink capsule, because text on
   tinted glass can't be contrast-checked ahead of time and white on pink fails (2.58:1).
3. **Glanceable Watch.** Pure black (OLED, Always On), the time first on one line beside the date (28 pt,
   watchHomeTime), Amika next with her whole face, eyes to chin, on Home's first screen on every Watch from 40 mm to
   the Ultra, then one big Talk button (56 pt tall) and three 44 pt glass buttons. Her face is 120 pt where it fits
   and shrinks (not below 72 pt) to the height under the time on the smallest Watch (WatchHomeLayout.fittedAvatarSize);
   the stage keeps 12 pt around her for the glow and the motion piece's head turn (about 2 degrees about a neck
   pivot, 4.2 pt at 120 pt). The 48 pt time (watchTime) pushed her mouth below the first screen on the 40 mm Watch
   (art-proof run 46999081091), so her lip-sync could not be seen; the system clock is in the corner anyway. Status
   rows (banner, Demo Mode) go under her face. DesignUITests checks her face's frame ("homeFaceFrame", UI tests
   only) lies inside the screen on the 40 mm and the Ultra. Status pills are solid red / yellow / green with dark text, readable
   at a glance and when dimmed.
4. **Never colour alone** (spec 16.9). Every status is colour + word + SF Symbol (`StatusChip`).
5. **Every screen has its three states** (spec 19.4): `EmptyState` (icon or Amika, one sentence, the next step),
   `SkeletonRow` (never a spinner forever), `Banner` (what went wrong + Retry, never a blank screen).

API availability was read from Apple's documentation data on 2026-12-02: `glassEffect(_:in:)`, `Glass`
(`regular`, `clear`, `tint`, `interactive`), `GlassEffectContainer(spacing:content:)`, `.glass` /
`.glassProminent` button styles, `backgroundExtensionEffect()` and `tabBarMinimizeBehavior(_:)` are iOS 26.0 and
watchOS 26.0; `sensoryFeedback(_:trigger:)` is iOS 17 / watchOS 10. Public SwiftUI only, no third-party UI
libraries (spec 17.2).

## Colour

Amika pink `#FF6FAE` is the brand **fill** (Talk button, tint washes, the stage glow). As **text** it is readable
only on dark grounds (8.1:1 on black, 2.58:1 on white; the CI audit's rendered measure said 2.4:1), so light mode writes pink text in deep rose `#B3125A`.

| Token | Watch (always dark) | iPhone light | iPhone dark |
|---|---|---|---|
| background | `#000000` | `#FFF4F8` Amika Pink / `#F2F2F7` Light | `#12080D` Amika Pink / `#000000` Dark |
| surface (cards) | `#1C1C1E` | `#FFFFFF` | `#24141C` Amika Pink / `#1C1C1E` Dark |
| text | `#FFFFFF` | `#1C1C1E` | `#FFFFFF` |
| textSecondary | `#AEAEB2` (not spec's `#8E8E93`, see below) | `#58585D` | `#AEAEB2` |
| accentText | `#FF6FAE` | `#B3125A` | `#FF6FAE` |
| accentFill | `#FF6FAE` | `#FF6FAE` | `#FF6FAE` |
| onAccent (text on pink) | `#1A0710` | `#1A0710` | `#1A0710` |
| danger (NEEDS REPLY) | `#FF453A` | `#B0121A` | `#FF6961` |
| warning (WAITING) | `#FFD60A` | `#8A5300` | `#FFD60A` |
| success (DONE) | `#30D158` | `#146C2E` | `#30D158` |
| chip / wash tint | 22 % (solid status pills) | 12 % | 16 % |

The Watch keeps spec 19.1's exact red, yellow, green and pink. The iPhone's light mode darkens them so they pass
as text on white. **Deviation:** spec 19.1's gray `#8E8E93` passes on black and on cards, but fails AA on the pink
wash and the stage glow (3.1 to 4.1:1), where the Watch draws bubble times and the stage caption; the Watch uses
`#AEAEB2` (iOS's secondary label grey). `watchPaletteFollowsSpec19_1` asserts both facts.

**Contrast proof.** `DesignTokensTests.everyTextColourPassesAAOnEveryBackground` checks every text/background pair
the components draw (`Palette.contrastPairs`: each text colour on the background and on cards; text, pink text
and secondary text (bubble times) on the pink wash; the stage caption on the stage glow at its strongest
(`Palette.stageGlowAlpha`, 30 %); each status colour on its own chip; the grey and pink chips on their tint; dark
text on solid pills and on the pink button) in all seven palettes (Watch, and 3 themes x light/dark on iPhone):
29 pairs each, 203 in all (both counts asserted by the tests), all at least 4.5:1 (WCAG AA for body text, so also
AA for large text). The lowest are 4.52:1 (secondary text on the stage glow over a card: Watch and the Dark theme)
and 4.55:1 (Watch: pink text on the pink wash and on its chip). The test fails if anyone adds a colour that doesn't pass. What it does not cover:
colours the system draws (tab bar, Form rows, glass buttons), which Apple's own `performAccessibilityAudit` checks
on CI in light and dark mode.

## Themes (steal list #38)

iPhone Settings > Appearance > Theme: **Amika Pink** (default; follows the system's light/dark with blush-tinted
backgrounds), **Dark** (always dark, neutral), **Light** (always light, neutral). Stored in `UserDefaults`
(`amikaTheme`), applied by `.amikaTheme()` at the root. The Watch is always its black palette.

## Type

SF Rounded everywhere. Sizes are spec 19.1's at the default text size and scale with Dynamic Type
(spec 16.9: on iPhone the system text style itself, which is what Apple's audit accepts; on the Watch spec 19.1's size through `@ScaledMetric`). Long text wraps (`fixedSize(horizontal: false,
vertical: true)`); the Watch time shrinks to fit at the largest sizes instead of clipping.

| Token | Size / weight | Scales like |
|---|---|---|
| watchTime | 48 bold | largeTitle |
| watchHomeTime | 28 bold | title2 |
| watchTitle | 17 semibold | headline |
| watchDigestName | 15 semibold | headline |
| watchAmika | 14 regular | body |
| watchSnippet | 13 regular | footnote |
| watchCaption | 12 medium | caption2 |
| phoneTime | 36 bold | largeTitle |
| phoneTitle | 28 bold | title |
| phoneHeadline | 17 semibold | headline |
| phoneBody | 17 regular | body |
| phoneCallout | 15 regular | subheadline |
| phoneCaption | 13 medium | footnote |
| chip | 12 bold | caption |

## Spacing, sizes, corners

4 pt grid: 2, 4, 8, 12, 16, 24, 32. Watch padding 8, 12 between sections (spec 19.1). iPhone side margins 20.
Minimum tap target 44 x 44 pt (Apple HIG "Minimum control size", spec 19.1); the Watch's Talk button is 56 pt tall.
Corners are continuous: chips are capsules, Watch cards 16, iPhone cards 22, bubbles 20 (6 on the tail corner),
the stage 34.

## Motion

| Token | Value | Under Reduce Motion |
|---|---|---|
| breathe | scale 1.0 to 1.03 over 2 s, easeInOut, repeating (spec 19.1) | off, still avatar |
| blink | 100 ms every 4 s | off |
| talkSwap | mouth frame every 300 ms | off |
| shimmer | skeleton pulse 1.4 s | off, static skeleton |
| appear | 0.35 s spring | 0.2 s linear |
| press | 0.15 s, button squeezes to 96 % | no squeeze |

`MotionToken.resolved(reduceMotion:)` decides (tested); `Animation.amika(_:reduceMotion:)` returns nil when there
should be no animation.

## Haptics (spec 16.9, 19.2)

| Event | Watch (`WKHapticType`) | iPhone / SwiftUI (`SensoryFeedback`) |
|---|---|---|
| hourly | notification | impact (heavy) |
| needsReply | alert (spec 19.2; WatchKit has no `alert`, so `WatchSystem.swift` plays `.retry`) | warning |
| sent, lookSuccess, approved | success | success |
| error | failure | error |
| talkStart | click (spec 19.2) | start |
| talkStop | stop | stop |
| denied | directionDown | decrease |
| selection | click | selection |

`DesignHaptic` in AmikaCore (DesignTokens.swift) holds the map and is tested to agree with the M3 `HapticEvent`
(AccessibilityText.swift) wherever both name an event; `.amikaHaptic(_:trigger:enabled:)` plays it and is silent when the user
turned haptics off. The Watch's existing player (`WatchSystem.swift` `Haptics`) keeps spec 19.2's names. Haptics
can't be felt on a simulator: **not measured** until a real Watch.

## Symbols (spec 19.1)

`mic.fill` Talk, `envelope.fill` Digest, `eye.fill` Look, `gearshape.fill` Settings, `checkmark.circle.fill` Done,
`exclamationmark.circle.fill` Needs Reply, `clock.fill` Waiting, `bubble.left.and.bubble.right.fill` Chat,
`sparkles` Amika, `wifi.exclamationmark` offline, `arrow.clockwise` retry, `arrow.up.circle.fill` send,
`applewatch` Watch, `camera.fill` camera, `stop.fill` stop (`AmikaSymbol`).

## Amika's art on the stage (D-009)

`Stage(art: "amika_idle") { fallback }` shows the private PNG (the Watch home asks for the current state's
frame, `AvatarState.assetName`, and VoiceOver hears "Amika, talking") when the build's asset catalog has it (the git-ignored
`PrivateAssets.xcassets`, which only the user's own builds have; the likeness never enters this repository) and the
fallback otherwise. The fallback today is the existing placeholder (Watch `AvatarView`, iPhone person symbol); the
pet piece's code-drawn `AmikaFace` / `AmikaAvatar` replace it when that branch is merged. CI never has the PNGs, so
CI screenshots always show the fallback.

## Screens

| Screen | Empty | Loading | Error |
|---|---|---|---|
| iPhone Home | Amika's bubble "Say Hi to Amika to start" | a `SkeletonRow` until the first digest | `Banner` with the error, last digest time, Retry |
| iPhone Chat | `EmptyState` "Say Hi to Amika to start" (no [Talk] button: Talk lives on the Watch; the iPhone types) | — (local) | — |
| iPhone Digest | `EmptyState` "All caught up", only for a loaded empty digest | 3 `SkeletonRow`s, after 10 s a Retry banner | `Banner` + Retry, never with "All caught up" |
| iPhone Camera | card "Amika hasn't looked yet - Tap Look Now" (a ScrollView of cards like Home, not a List: the audit flagged the List rows as clipped) | button reads "Amika is looking..." | the answer text |
| Watch Home | Amika's last line | — | `Banner`, coloured by `BannerTone` (Sent green, Queued pink, offline yellow, failures red) |
| Watch Digest | `EmptyState` "All caught up", only for a loaded empty digest | 2 `SkeletonRow`s on first run; else the cached digest + "Updated ... - Tap to retry" | `Banner` + Retry when nothing is cached and the problem is offline or a failure ("Queued" stays loading) |
| Watch Talk | "Tap to Talk" | Listening / Thinking / Speaking labels (TalkMachine) | failure message |
| Watch Look | "Look Now" | "Asking phone to look..." | failure text |

Which state a list is in is decided in AmikaCore (`ListScreenState.digest`, `BannerTone`, `HomeGreeting` in
ScreenStates.swift, tested on Linux), so "an error is never an all-clear" is a test, not a hope.

## Screenshots and checks (spec 19.5)

CI (`.github/workflows/ci.yml`) attaches screenshots that the log carries as base64
(`.github/scripts/screens_from_log.py`; `name_screens.py` gives them their test names):

- iPhone, every tab in light and dark (`AmikaPhoneUITests/DesignUITests`), the showcase in both, the theme picker.
- Watch, every screen on the smallest current Watch simulator (40/41/42 mm) and on an Ultra
  (`AmikaWatchUITests/DesignUITests`; names carry the screen width in points).
- Apple's accessibility audit on every iPhone tab, light (`LookUITests`) and dark (`DesignUITests`), and on Lab,
  all through one rule set (`AmikaPhoneUITests/AuditRules.swift`). It skips only "Dynamic Type partially
  unsupported" (D-46: Apple's audit reports it on stock system text styles too; only issues of type dynamicType)
  and contrast on an element whose centre is under the tab bar (D-25), logging each as AUDIT-IGNORED. Everything
  else fails. Before auditing, it waits until no skeleton row ("Loading") is left, so a row swapping in mid-audit
  isn't measured. `DynamicTypeUITests` replaces the skipped check: at the largest accessibility size each
  screen's key text (Home, Chat, Digest, Camera, Settings, Lab, Pair) must be reachable, and Apple's text-clipped
  audit runs on each screen with no ignore rules (AUDIT-DT-CLIPPED lines; failures say "not reachable" or
  "clipped").
- Settings > Delete All draws palette danger on the palette surface (not system red on the system cell), so it
  is covered by the "danger on surface" pair.
- The Home helpers buttons use `AmikaCardButtonStyle` (palette text on the opaque palette surface), not
  `.bordered`, so their colours are palette values covered by the contrast proof
  (`homeBannerAndHelperButtonsPassAAInEveryPhoneTheme`).
- Labels in List rows carry `.fixedSize(horizontal: false, vertical: true)`: without it the audit flags them as
  "Text clipped".

Not measured here: Always On dimmed legibility on a real Watch, haptics, the largest Dynamic Type sizes on device,
VoiceOver order by ear, and how the private PNGs look on the stage (only the user's builds have them).
