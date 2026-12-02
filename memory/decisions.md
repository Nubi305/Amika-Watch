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
