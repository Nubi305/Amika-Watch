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

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-009 Amika's look follows a private reference photo; the likeness never enters the public repo
User, 2026-12-02: Amika's art should resemble a real private person from a photo the user provided. The photo and every image in that likeness stay out of git (the repository is public): generated only in the lead session's private scratch space, shown to the user directly, and added to the Xcode project by the user through a git-ignored private asset folder. Default style: Amika's anime illustration style with the reference's features (not photoreal), one small cherry-blossom hairpin kept as Amika's signature. ONE image first, then the user's verdict. Agents and briefs never receive the photo.
Why: the user's request; privacy of a real person in a public repository.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-010 A green macOS CI run counts as the user's Mac: main fast-forwards to green commits
User, 2026-12-02: "yes, let CI count as my Mac". The GitHub Actions macOS job (xcodegen, AmikaCore swift test on macOS, xcodebuild test for AmikaPhone and AmikaWatch with UI tests) plus the Ubuntu Bridge pytest job, all green on a commit, is the gate for fast-forwarding main to that commit (rule R-004). App code is still pushed to the work branch first; real-device checks (speaker, haptics, battery, WatchConnectivity between real devices) remain not measured until the user runs them.
Why: the user's answer replaces D-003's 'main waits for the user's own xcodebuild run'.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-011 Spec-audit decisions: complication ID, no heart rate in logs, no extended session for Talk, bridge_status polling
2026-12-02, from a read-only spec traceability audit. (1) Complication bundle ID = <prefix>.amikawatch.watchkitapp.complication (Apple requires the containing app's prefix; spec 17.1's form would be rejected). (2) Heart rate never in bridge.log; spec 8.2's log check is done via authed /debug and the Lab report (spec 16.12/25.5 forbid health in logs; privacy wins). (3) Talk starts no WKExtendedRuntimeSession; foreground-started recording continues via the audio background mode. (4) iPhone polls /health every 5 min and pushes bridge_status to the Watch. docs/DECISIONS.md D-20..D-23.
Why: the spec audit found these as spec conflicts or likely device failures; each choice follows Apple's rules or the spec's privacy sections.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-012 Always Listening built: Watch VAD relays snippets, iPhone verifies on-device
What: opt-in Hey Amika (D-007). Watch energy VAD sends 0.5 s pre-roll + up to 2 s snippets (16 kHz PCM16, 9,600 B WC chunks, max 20/min, skipped when iPhone unreachable); iPhone checks with on-device SFSpeechRecognizer + WakePhraseMatcher and returns wake_result (matched only). Interruptions pause with a Tap to resume notification; battery floor 20 (0 = never), Low Power Mode pauses, quiet hours text+haptic, 2 s cooldown. The four settings keys also join the Bridge's /settings mirror (one key set everywhere). Why: watchOS has no Speech framework and recording must start from a tap; streaming all audio costs radio/battery. Rejected: mu-law snippets (unmeasured accuracy hit), one big message (>10 KB), streaming all audio, three new WCMessage cases (one .listening case instead). Details: docs/ALWAYS_LISTENING.md. Battery, false/missed wakes, latency: not measured.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
