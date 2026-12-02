---
title: Decisions
type: decisions
---
# Decisions

Each entry keeps its id. Superseded decisions move to ARCHIVE.md.

## D-001 Triage LLM is Ollama only; OpenRouter dropped
The Bridge's triage provider is local Ollama (TRIAGE_PROVIDER=ollama); config refuses anything else. Rejected: OpenRouter paid models (rule), OpenRouter free models (their hosts may log prompts, which would contain email snippets). docs/DECISIONS.md D-01.
Why: user rule R-001, "No paid models, only free models."

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-003 Swift: logic in AmikaCore tested here; app code pushed to branch, main waits for Mac xcodebuild
User's answer 2026-12-02. Swift 6.2.4 (signature verified) is installed in /opt/swift in the cloud container; AmikaCore (pure Foundation logic) is built and tested here with swift test before each push. App-target code (SwiftUI, WatchConnectivity, HealthKit, AVFoundation, WidgetKit) cannot compile on Linux: it is kept thin and pushed to the work branch marked 'not compiled yet'; main is not fast-forwarded past it until the user runs xcodebuild test on their Mac and says it passed.
Why: the user chose this over attaching their Mac or keeping code unpushed; it keeps R-003 for everything that can be tested here.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-004 Look vision: build both routes, the user tries both
User's answer 2026-12-02 to D-002: 'Try both'. The Bridge gets VISION_PROVIDER = ollama (V2: one photo to a free local Ollama vision model, English prompt) or openamika (V1: feed the photo into OpenAmika's /ws/camera and read its vision service /api/latest), plus mock. The user compares them on their PC.
Why: the user chose to try both rather than pick one.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-005 Alerts: free Apple ID; Bark in all three modes; CallKit/APNs designed but off
User's answers 2026-12-02. (1) Free Apple ID for now: no APNs/PushKit/CallKit yet; the 'Amika calls you' path is designed behind a switch so it turns on with a paid account. (2) Bark as the ring channel while the app is closed, all three options supported and selectable: self-hosted Bark server next to the Bridge, Bark public server (api.day.app; alert text passes through it), and no third-party (app notifications only).
Why: the user chose 'Free Apple ID for now' and 'All' for Bark.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-006 Amika art: code-drawn vector Amika with all pet states for now
User's answer 2026-12-02: drawn vector Amika (idle, listening, thinking, talking, working, waiting for you, happy, sad, sleeping), replaceable by real PNGs later. No image generation (Higgsfield not authorized). If image generation is used later: make ONE image, show it, wait for the user's verdict.
Why: the user picked the recommended option.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-007 Always Listening: an opt-in switch the user can keep on
User, 2026-12-02: "Make it always on or a switch that I can have is always on". Build an Always Listening switch for a wake phrase ("Hey Amika"), off until the user turns it on, with a one-time consent screen, a visible listening indicator, on-device detection where the platform allows, and a low-battery auto-off. Supersedes spec 16.4/16.16 (wake word v2, no always-on) for this feature, at the user's request. Engine design waits on a research pass of watchOS/iOS limits (background mic, Speech framework, workout sessions).
Why: the user asked for it directly.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-008 Quick Ideas use an ack-based IdeaOutbox + transferUserInfo, not OfflineQueue
Quick Ideas (#17) are kept in an IdeaOutbox (AmikaCore Ideas.swift, capacity 200, persisted) on the Watch until the iPhone sends quick_idea_ack, and on the iPhone until the Bridge answers POST /ideas 200/201. The Watch sends each idea with WCSession.transferUserInfo (system-queued, delivered in the background when the iPhone returns). The idea id makes resends idempotent (Bridge returns duplicate: true). Why: OfflineQueue holds 5 items in memory and drops the oldest, so an idea could be lost to a relaunch or a burst of digest requests. Rejected: OfflineQueue (brief's suggestion) and a 30-minute WKApplicationRefresh retry timer (transferUserInfo already retries in the background).

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
