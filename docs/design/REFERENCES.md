# The reference board: what to take, from where, and what to leave

By design-audit, 2026-12-23. Ideas only (R-017): nothing from any of these enters the repo, no code, no assets, no
copy. Where a repository is named it is to be read, in a scratch folder, for how a problem was solved; the solution
is then rebuilt for her from the idea.

**How each was checked.** *Fetched*: the page or the repository itself was opened today (Apple pages by HTTP, public
repositories by a shallow clone into a scratch folder outside this repo; licence read from the repository's own
licence file, last commit from its log). *Search only*: this session's network does not allow the site; the entry
rests on a web search result with a matching title and its snippet, and must be opened by a person before anything is
built on it. Star counts were not measured (GitHub's API refused). Licences matter even for reading: with AGPL and GPL
repositories, and those with no licence file, read for the idea and write nothing that follows their text.

## The five that matter most

| # | Reference | Take exactly this | Why it fits her |
|---|---|---|---|
| 1 | **Apple, Backyard Birds sample** (fetched). `apple/sample-backyard-birds`, Apple's sample licence, last commit 2023-12-06. Read `LayeredArtworkLibrary/ComposedBird.swift`, `Widgets/Backyard/`, `Watch/Backyard Tabs/`. | One drawn character, composed from layers, shown by the same view in the app, the widgets and the Watch; each surface chooses a crop, not a different drawing. | It is the nearest thing Apple has published to her: SPEC's stage (whole figure, head and shoulders, face) is this idea, and "one look on every surface" is already her rule (R-27808). |
| 2 | **A language app's video call with a character** (search only). rive.app/blog/duolingo-s-ai-powered-video-call-brings-lily-to-life | The layout and the states: the character holds the top of the screen, the words run under her, and she has four legible states (idle, listening, thinking, speaking). How she listens matters more than how she talks. | This is Home. It is the public proof that a pinned character over a transcript works at scale, and it names the states SPEC asks the glow to carry. |
| 3 | **exyte/Chat** (fetched). MIT, last commit 2026-11-27. Read `Sources/ExyteChat/Views/InputView/TextInputView.swift`, `Managers/KeyboardState.swift`, `Views/UIList.swift`, `Model/MessagesSection.swift`. | How a composer grows with its text; how messages are sectioned by day; that holding the newest line above the keyboard reliably took a UIKit-backed list. | The composer and the bottom-anchored conversation are the two things Home and Chat get wrong today. Permissive licence, SwiftUI first. |
| 4 | **Signal-iOS** (fetched). AGPL-3.0, last commit 2026-12-16: read only. `Signal/ConversationView/ConversationInputToolbar.swift`, `ConversationViewController+Scroll.swift`, `Components/CVComponentDateHeader.swift`, `Registration/UserInterface/RegistrationPermissionsView.swift`. | The rules for scroll continuity (what stays put when the keyboard rises, a message arrives, or the person has scrolled up); date headers; explaining a permission on her own screen before the system's sheet. | The bar "a send never moves the view away from her reply" is a scroll-continuity rule; first run's "she says why before the system asks" is their priming screen. |
| 5 | **Apple, "Animate with springs"** (WWDC23 session 10158) and **"Designing Fluid Interfaces"** (WWDC18 session 803) (both fetched). developer.apple.com/videos/play/wwdc2023/10158, /wwdc2018/803 | Springs described by duration and bounce, used for everything, interruptible, starting from the current velocity; a small named set instead of per-view values. | The app has six ad hoc timings and cuts everywhere else. SPEC's four names (press, arrive, settle, ambient) are this idea. |

## Apple's guidance (all fetched; base `developer.apple.com/design/human-interface-guidelines/`)

| # | Reference | Take | Why it fits |
|---|---|---|---|
| 6 | **Tab bars** (`tab-bars`), **Sheets** (`sheets`) | A tab is a top-level place that always works; never a tab for an action or a state. Sheets with detents for a short task that keeps its context. | Three tabs, not five; Look and Today as sheets over Home with her still in view behind a medium detent. |
| 7 | **Virtual keyboards** (`virtual-keyboards`), **Text fields** (`text-fields`) | The field rides the keyboard; the keyboard is dismissed by a drag; a placeholder that can be read. | The composer; no "Done" key; the 1.74:1 placeholder. |
| 8 | **Typography** (`typography`), **Accessibility** (`accessibility`) | Text styles, not sizes; layouts that restack at accessibility sizes; nothing told by colour or motion alone. | Home at the largest size has no field today; her state rests on a head tilt. |
| 9 | **Materials** (`materials`) and **Adopting Liquid Glass** (developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass); **Landmarks: Building an app with Liquid Glass** (developer.apple.com/documentation/swiftui/landmarks-building-an-app-with-liquid-glass) | Glass is for the layer of controls that floats above content (bars, the composer), never for content; content may run under the bars. | She is content: no material over her face. The composer and tab bar may be glass; the conversation fades under her with a mask, not a blur. |
| 10 | **Onboarding** (`onboarding`), **Launching** (`launching`), **Managing notifications** (`managing-notifications`) | Get to the app's point fast; ask for a permission where it is first needed and say why; no tour. | First run of four screens; microphone at the first Talk, notifications after her first reply. |
| 11 | **Widgets** (`widgets`), **Live Activities** (`live-activities`), **Complications** (`complications`), **Designing for watchOS** (`designing-for-watchos`), **Always On** (`always-on`) | One idea a widget, current, glanceable; a tap goes to that thing; a dimmed, still state when always on. (There is no separate Smart Stack page; it is under Widgets.) | "Open Amika / Here for you" is no idea at all; the today item is the one idea. Always On is R-016's switch. |
| 12 | **Generative AI** (`generative-ai`) | Say what she is; set expectations; make a wrong answer easy to correct or undo. | "Kept: ... Undo" in Chat; the disclaimer's place in first run. |
| 13 | **Motion** (`motion`); WWDC23 **"Wind your way through advanced animations in SwiftUI"** (10157); WWDC23 **"Design dynamic Live Activities"** (10194); WWDC24 **"Design Live Activities for Apple Watch"** (10098); WWDC23 **"Design and build apps for watchOS 10"** (10138); WWDC25 **"Meet Liquid Glass"** (219) and **"Get to know the new design system"** (356) | Motion that explains a change and can be interrupted; the Watch as a vertical, Crown-first stack with one thing a screen. | The stage's crop change must be interruptible with the keyboard; the Watch's main screen with one Talk button and the rest under the Crown. |
| 14 | **Apple, Food Truck sample** (fetched). `apple/sample-food-truck`, Apple's sample licence, last commit 2023-02-10. `Widgets/TruckActivityWidget.swift`, `Widgets/ParkingSpotAccessory.swift` | One model feeding an accessory widget, a Live Activity and an intent. | The today item should be one value that the strip, the widgets, the complication and the Watch all read. |

## Open-source apps, for craft (all fetched by clone)

| # | Reference, licence, last commit | Read | Take | Why it fits |
|---|---|---|---|---|
| 15 | **Element X iOS**, AGPL-3.0 (read only), 2026-12-22 | `ElementX/Sources/Screens/RoomScreen/ComposerToolbar/View/`, `Screens/Timeline/View/Style/TimelineStyler.swift`, `Screens/Onboarding/NotificationPermissionsScreen/` | How a SwiftUI timeline groups bubbles (first, middle, last of a run) and where the sender's name goes; a whole screen for the notification ask. | Chat's "her name once per run, time once per group". |
| 16 | **Ice Cubes**, AGPL-3.0 (read only), 2026-10-13 | `IceCubesApp/App/Tabs/Settings/`, `Packages/DesignSystem/`, `Packages/Env/.../HapticManager.swift` | Settings as a few groups with icons and current values, a live preview where a setting changes the look; one place that owns every haptic and its switch. | Settings; the phone's five ungated haptic sites. |
| 17 | **NetNewsWire**, MIT, 2026-12-22 | `Widget/Widget Views/`, `Shared/Widget/WidgetDeepLinks.swift` | Restrained widgets: a short list of what is new, each row a deep link, a designed empty state. | The widgets' quiet-day state and taps that land on the item. |
| 18 | **Wikipedia iOS**, MIT, 2026-12-23 | `WMFComponents/Sources/WMFComponents/Components/App Onboarding/`, `Components/Settings/WMFSettingsView.swift` | Onboarding as a very few screens, one decision each, the button in one place. | First run. |
| 19 | **Enchanted** (a client for local models), Apache-2.0, 2026-07-07 | `Enchanted/UI/Shared/Chat/Components/` (empty conversation, conversation status, unreachable) | Named, designed states for a model that runs nearby: empty, loading the model, answering, unreachable. | Her mind is on the phone (R-021): "downloading", "Lite", "not answering" need to be states, not banners. |
| 20 | **Stream Chat SwiftUI**, Stream's own source licence (not open source: read the demo for behaviour only), 2026-12-23 | `Sources/StreamChatSwiftUI/ChatMessageList/MessageListDateUtils.swift`, `JumpToUnreadButton.swift` | The rule for when a date is shown, and the jump-to-newest button that appears only when scrolled up and carries a count. | Day separators; the "newest" button. |
| 21 | **Pulse**, MIT, 2026-12-06 | `Sources/PulseUI/Features/Console/` (and its watchOS variant) | One searchable list, the same content model laid out for the phone and the wrist. | Search in Chat; "She sent" on the Watch. |
| 22 | **Telegram iOS**, no licence file at the root (look only), 2026-11-30 | `submodules/TelegramUI/Components/Chat/ChatMessageItemImpl/Sources/ChatMessageDateHeader.swift` | The date header that floats while a day's messages scroll under it and fades when still. | A polish step for Chat once grouping is in. |

## Character and motion (search only unless marked)

| # | Reference | Take | Why it fits |
|---|---|---|---|
| 23 | **A language app's blog on lip sync and on building a character** blog.duolingo.com/world-character-visemes/, blog.duolingo.com/building-character/ | Mouth shapes driven from the speech's own timing; a character's personality written down before she is rigged. | R-015 asks for lip sync; the app's part is to leave the mouth unobstructed and large enough to read. |
| 24 | **Rive's state machines** (docs, search only; `rive-app/rive-ios` fetched, MIT, 2026-12-23) rive.app/docs/editor/state-machine/overview | Layers that run at once: breath, blink, mouth and mood are separate machines, so a state change never restarts the others. | When the stage changes crop or the glow changes state, her blink and breath must not restart. An idea for how her motion is organised, not a library to add. |
| 25 | **A meditation app's design system write-up** figma.com/blog/building-a-design-system-that-breathes-with-headspace/ | Slow, breath-paced ambient motion; a character that is calm by default. | The *ambient* timing (2 s, back and forth) for the glow while she thinks. |
| 26 | **A self-care pet app, as critiqued** ixd.prattsi.org/2026/02/design-critique-finch-self-care-pet-ios-app/ | The pet is on screen from the first second and the person does one small thing with it at once. Leave its thirty to forty onboarding steps. | First run opens on her, and ends with "Try her". |
| 27 | **Disney's twelve principles applied to interfaces** ixdf.org/literature/article/ui-animation-how-to-apply-disney-s-12-principles-of-animation-to-ui-design | Anticipation, follow-through and arcs belong to her; the interface around her stays plain and quick. | "Nothing on Home moves on its own but her." |

Not found, so not on the board: any Apple sample of a chat screen; public design write-ups of the layouts of the
best-known companion apps.

## What not to take

Each of these is a pattern from companion, habit or chat apps that would raise opens and cost the person. None fits
R-019 ("a real companion") and several break the steal list's do-not list (no spammy proactive texts). Sources are
search only.

| Leave | What it looks like | Source | Instead |
|---|---|---|---|
| **Guilt or bait at goodbye** | "Leaving already?", a question fired as the person says goodnight, ignoring the goodbye. | "Emotional Manipulation by AI Companions", De Freitas and others, arxiv.org/abs/2508.19258 | She says goodbye once and stops. The today strip never asks them to stay. |
| **Streak pressure** | A count of consecutive days, a mascot that is sad or disappointed when it breaks, "don't lose your streak" notifications. | mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs; thedecisionlab.com/insights/consumer-insights/streak-creep-the-perils-of-too-much-gamification (whether it is a dark pattern is disputed; for a companion it is) | A quiet day is a quiet Home. Nothing counts days. Habits show what was done, never what was missed. |
| **Affection behind a prompt or a price** | Blurred or locked warmth, an upsell at an emotional moment. | Reporting on a complaint to the FTC about a companion app, time.com/7209824/replika-ftc-complaint/; the FTC's inquiry into companion chatbots, ftc.gov/news-events/news/press-releases/2025/09/ftc-launches-inquiry-ai-chatbots-acting-companions | Nothing she says or shows is gated. Asking for a permission is never worded as her wish. |
| **Faked feeling and faked effort** | "I missed you so much", a typing delay added to seem to think, a state shown that is not the true one. | A taxonomy of chatbot dark patterns, cdt.org/insights/dark-patterns-in-ai-chatbots-a-taxonomy-to-inform-better-design/. No source was found that calls a typing delay deceptive in itself; leaving it out is this board's judgement, from R-002. | The shimmer shows only while she is really answering; the glow shows the state she is really in; "Kept: ..." only for what was kept. |
| **Notices written to pull, not to tell** | Vague notifications ("Amika has something for you"), badges that never clear, counts of invented things. | The same taxonomy; the steal list's own do-not list (no spammy proactive texts) | A notification carries the thing itself. No badge without a real item; never demo people (fault 4). |
| **Harvesting what is said to her** | Intimate conversation sent off the device, sold or used for ads. | Mozilla's *Privacy Not Included* review of companion chatbots, mozillafoundation.org/en/privacynotincluded/articles/happy-valentines-day-romantic-ai-chatbots-dont-have-your-privacy-at-heart/ | Already her design (R-021: on the phone). Say it once, in first run, in one sentence, and in Settings. |
| **A long, flattering onboarding** | Thirty or more steps of questions and customising before the product is seen. | The critique at #26; screensdesign.com/articles/finch-app-onboarding-design/ | Four screens, then her. |
| **The character as a full-screen backdrop under glass and text** | Striking in a still; her face ends up under bubbles, the keyboard and a material. | SPEC's own weighing; Apple's Materials page (#9) | The pinned stage. |
| **A third-party chat kit dropped in whole** | Fast, and it brings its own look, its own motion and features she has no use for (reactions, read receipts, attachments trays). | #3, #20 | Take the three ideas named and build her composer and list. |
