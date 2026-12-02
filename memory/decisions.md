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

## D-004 Look vision: build both routes, the user tries both
User's answer 2026-12-02 to D-002: 'Try both'. The Bridge gets VISION_PROVIDER = ollama (V2: one photo to a free local Ollama vision model, English prompt) or openamika (V1: feed the photo into OpenAmika's /ws/camera and read its vision service /api/latest), plus mock. The user compares them on their PC.
Why: the user chose to try both rather than pick one.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-005 Alerts: free Apple ID; Bark in all three modes; CallKit/APNs designed but off
User's answers 2026-12-02. (1) Free Apple ID for now: no APNs/PushKit/CallKit yet; the 'Amika calls you' path is designed behind a switch so it turns on with a paid account. (2) Bark as the ring channel while the app is closed, all three options supported and selectable: self-hosted Bark server next to the Bridge, Bark public server (api.day.app; alert text passes through it), and no third-party (app notifications only).
Why: the user chose 'Free Apple ID for now' and 'All' for Bark.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-007 Always Listening: an opt-in switch the user can keep on
User, 2026-12-02: "Make it always on or a switch that I can have is always on". Build an Always Listening switch for a wake phrase ("Hey Amika"), off until the user turns it on, with a one-time consent screen, a visible listening indicator, on-device detection where the platform allows, and a low-battery auto-off. Supersedes spec 16.4/16.16 (wake word v2, no always-on) for this feature, at the user's request. Engine design waits on a research pass of watchOS/iOS limits (background mic, Speech framework, workout sessions).
Why: the user asked for it directly.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-008 Amika art: generated with free local open models, one image first; vector Amika stays for complications
User, 2026-12-02, sent a verified list of truly free local alternatives to Higgsfield (Wan2GP, ComfyUI, Freefield, FLUX/Wan/LTX open weights; avoid 'fake-free' wrappers that bill Muapi/Higgsfield). Art is generated with free open-weight models only (first: Animagine XL 4.0, OpenRAIL++, with IP-Adapter using OpenAmika's official portrait docs/images/amika-avatar.png as the identity reference), in a dedicated cloud session, reproducible (script, seed, model revisions, licenses committed). ONE image first, shown to the user, then wait for the verdict before any more (user's standing preference). The code-drawn vector Amika stays for complications, widgets and as fallback. Video loops (Wan 2.2 / FramePack) need a GPU: they run on the user's PC later. Hugging Face download hosts were added to the Amika Watch environment (user approved).
Why: the user's new direction replaces D-006's vector-only choice.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-009 Amika's look follows a private reference photo; the likeness never enters the public repo
User, 2026-12-02: Amika's art should resemble a real private person from a photo the user provided. The photo and every image in that likeness stay out of git (the repository is public): generated only in the lead session's private scratch space, shown to the user directly, and added to the Xcode project by the user through a git-ignored private asset folder. Default style: Amika's anime illustration style with the reference's features (not photoreal), one small cherry-blossom hairpin kept as Amika's signature. ONE image first, then the user's verdict. Agents and briefs never receive the photo.
Why: the user's request; privacy of a real person in a public repository.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-010 A green macOS CI run counts as the user's Mac: main fast-forwards to green commits
User, 2026-12-02: "yes, let CI count as my Mac". The GitHub Actions macOS job (xcodegen, AmikaCore swift test on macOS, xcodebuild test for AmikaPhone and AmikaWatch with UI tests) plus the Ubuntu Bridge pytest job, all green on a commit, is the gate for fast-forwarding main to that commit (rule R-004). App code is still pushed to the work branch first; real-device checks (speaker, haptics, battery, WatchConnectivity between real devices) remain not measured until the user runs them.
Why: the user's answer replaces D-003's 'main waits for the user's own xcodebuild run'.

<!-- librarian {"since":"2026-12-02","evidence":[]} -->

## D-011 Quick Ideas use an ack-based IdeaOutbox + transferUserInfo, not OfflineQueue
Quick Ideas (#17) are kept in an IdeaOutbox (AmikaCore Ideas.swift, capacity 200, persisted) on the Watch until the iPhone sends quick_idea_ack, and on the iPhone until the Bridge answers POST /ideas 200/201. The Watch sends each idea with WCSession.transferUserInfo (system-queued, delivered in the background when the iPhone returns). The idea id makes resends idempotent (Bridge returns duplicate: true). Why: OfflineQueue holds 5 items in memory and drops the oldest, so an idea could be lost to a relaunch or a burst of digest requests. Rejected: OfflineQueue (brief's suggestion) and a 30-minute WKApplicationRefresh retry timer (transferUserInfo already retries in the background).

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-011 Spec-audit decisions: complication ID, no heart rate in logs, no extended session for Talk, bridge_status polling
2026-12-02, from a read-only spec traceability audit. (1) Complication bundle ID = <prefix>.amikawatch.watchkitapp.complication (Apple requires the containing app's prefix; spec 17.1's form would be rejected). (2) Heart rate never in bridge.log; spec 8.2's log check is done via authed /debug and the Lab report (spec 16.12/25.5 forbid health in logs; privacy wins). (3) Talk starts no WKExtendedRuntimeSession; foreground-started recording continues via the audio background mode. (4) iPhone polls /health every 5 min and pushes bridge_status to the Watch. docs/DECISIONS.md D-20..D-23.
Why: the spec audit found these as spec conflicts or likely device failures; each choice follows Apple's rules or the spec's privacy sections.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->
