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

## D-012 Amika Lab: lab_* messages outside WCMessage; timings judged on the mean; clock offset from pings
Branch claude/v15-lab. Lab WC messages (lab_ping, lab_pong, lab_arm_talk, lab_talk_marks, lab_result) are a separate LabWire enum appended to WCMessage.swift; the connectivity managers hand lab_* to the Lab first. Timings judged on the mean (spec 23.2 '10 trials, average'), p95 shown. Cross-device Talk legs use an NTP-style offset from the tightest ping (error <= RTT/2); the total uses the Watch clock only. Battery drain = least-squares slope, >= 2 samples over >= 30 min, a charge => not measured; samples only while the app is in front, plus manual readings. Mic pass threshold -30 dBFS peak is ours, not the spec's. Rejected: new WCMessage cases (merge conflicts); estimates without samples.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-013 Quick Ideas use an ack-based IdeaOutbox + transferUserInfo, not OfflineQueue
Chose: Quick Ideas (#17) go Watch -> iPhone -> Bridge, each hop keeping the idea in an IdeaOutbox (capacity 200, persisted) until the next hop acknowledges it (quick_idea_ack, then the Bridge's 200/201). The Watch sends with WCSession.transferUserInfo (system-queued, delivered in the background). Why: the brief requires Quick Idea to work offline; transferUserInfo survives the iPhone being away and the app being suspended; ids make resends harmless (iPhone and Bridge drop duplicates). Rejected: OfflineQueue (5 items, memory only: would drop ideas) and a 30-minute refresh timer. Accepted by the lead (decisions 1-9).

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-014 Always Listening built: Watch VAD relays snippets, iPhone verifies on-device
What: opt-in Hey Amika (D-007). Watch energy VAD sends 0.5 s pre-roll + up to 2 s snippets (16 kHz PCM16, 9,600 B WC chunks, max 20/min, skipped when iPhone unreachable); iPhone checks with on-device SFSpeechRecognizer + WakePhraseMatcher and returns wake_result (matched only). Wake starts the turn through TalkModes startTurnFromWake; quiet hours drop reply audio (ReplyVoice); Listen on = iPhone still answers on the Watch. Why: watchOS has no Speech framework and recording must start from a tap; streaming all audio costs radio/battery. Rejected: mu-law snippets (unmeasured accuracy hit), one big message (>10 KB), streaming all audio, three new WCMessage cases. Details: docs/ALWAYS_LISTENING.md, review docs/reviews/v15-listening.md. Battery, false/missed wakes, latency: not measured. (Re-filed: was D-012 on claude/v15-listening, collided with the lead's D-012.)

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-015 Amika speaks at :00 by herself; build every route that can make the Watch talk
The hourly piece builds, behind Settings switches and measured in the Lab: (1) Companion Mode, a workout session that keeps the Watch app awake so she speaks at :00 through the Watch speaker (and Always Listening keeps working wrist-down); (2) a chained smart-alarm session as an experiment; (3) her voice from the iPhone or through AirPods when the Watch can't. Tap-to-hear stays as the fallback. Battery cost is measured, never assumed. Rejected: tap-to-hear only.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-016 Amika is fully alive: blinks, breathes, lip-syncs, from the locked look
Two ways are built and judged with numbers: layered sprites (the locked base image plus inpainted eye and mouth patches, composited live, with breathing and sway animated at runtime) and a posing model (Talking Head Anime 3: MIT code, CC BY 4.0 weights, credited). Tools are built and tested on a stand-in image; the private art is made only in the lead's private folder (D-009). One preview is shown to the user before the full set. Rejected: the 7 static frames.
Why: the user, 2026-12-02: "there are tons of ways we could make frames, so she blinks and she is fully alive".

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-017 The iPhone shows our own Amika by default; OpenAmika's Live2D model is an optional switch
iPhone Home shows our own animated Amika (the same living model as the Watch, larger). A Settings switch can load OpenAmika's Live2D model from the user's PC at run time; it is never bundled (personal-use license). Rejected: Live2D as the default.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-018 Eight reuse decisions accepted: crisis card, her voice on the PC, no training on the look yet, Tailscale, no Prompt Guar
Recorded in docs/DECISIONS.md as D-31..D-38. Crisis card (Granite Guardian beside each turn, never changes her reply); Genie-TTS CPU fallback and a lip-sync profile from her voice, on the PC only; no LoRA or THA4 student on the look for now; Tailscale for away from home; no Llama Prompt Guard; calendars via iPhone EventKit; weather via Open-Meteo with a rounded location; Home Assistant MCP only if the user runs it, every action needs a Yes on the Watch.
Why: the user, 2026-12-02, to the eight recommendations in docs/REUSE.md section 6: "Yes to all".

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-019 Spec-audit decisions D-39..D-45: hourly clips, Lite prompt, talk timers, mail tokens on PC, no private APIs, naming, iMe
Recorded in docs/DECISIONS.md D-39..D-45 on 2026-12-02. D-39 hourly clips are the one 'no audio stored' exception (kept until their hour, out of backups). D-40 Lite keeps its own on-device prompt. D-41 talk timers 10 s / 30 s. D-42 mail tokens stay on the Bridge (Fernet). D-43 degrade where Apple has no public API. D-44 storage.py, 0.3 s gap request, UserDefaults, v0.1.0, README stand-ins. D-45 iMessage switch hidden until a Mac Bridge. Rejected: the spec's literal values or names in each case (see each row). Open: steal-list changes made in sessions (audit 2.19 item 9) not yet reviewed by the lead.

Why: the spec audit (docs/SPEC_STATUS.md 2.19) listed deviations with no D-number; each is a technical trade-off the lead decides under R-006.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-020 Tailscale via tailscale serve, not tailscale cert
Away-from-home access (D-34) uses tailscale serve --bg <port>: the Bridge has no TLS; serve terminates and renews HTTPS itself and sets X-Forwarded-For to the tailnet caller (tailscale ipn/ipnlocal/serve.go), which uvicorn trusts only from 127.0.0.1, so the LAN guard (100.64.0.0/10) judges the real caller. Opt-in: install.sh --tailscale / install.ps1 -Tailscale; never installs Tailscale. Rejected: tailscale cert (Bridge TLS code + manual 90-day renewal).

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-022 ipa.yml runs only by hand and on main
Per the lead's CI rule (2026-12-02, macOS runners are the bottleneck): ipa.yml triggers are workflow_dispatch and push to main only, never claude/**; the gate job is gone. One branch run (e8c4be0) was already queued when the rule arrived and was left to finish as the only evidence before main.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-023 setup-mac.sh: one command sets up Amika on the Mac (B-hybrid default, A only on request)
setup-mac.sh (repo root, branch claude/v15-mac-setup, 2026-12-02) picks by chip/memory/macOS: Option A real OpenAmika only with --tier a on Apple Silicon 32 GB+ (macOS 14+); B-hybrid at 16 GB+ (her own voice via OpenAmika's setup_tts.py at eaf2a641, the user types yes to the license, never --accept-voice-license); B-lite under 16 GB, on macOS 13 or on Intel. Models follow amika-brain's hardware.py: <12 GB gemma3:4b, <20 GB qwen3:8b, else gemma3:12b; A gemma3:27b. Login items com.amika.bridge/.brain/.voice/.openamika/.awake; keep-awake is opt-in caffeinate -s (no pmset, no sudo). It never installs Ollama (prints the download steps). Bridge .env goes mock->live once. Tests: amika-watch-bridge/tests/test_setup_mac_sh.py (fakes on Linux). Rejected: making A the default at 32 GB (untested on macOS by its authors), pmset (needs sudo, changes system settings), installing Ollama with brew. Not measured: any run on a real Mac.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-024 setup-mac.sh on an Intel Mac: gemma3:4b on the processor, Xcode 26.3 check, device versions
On an Intel Mac setup-mac.sh picks gemma3:4b whatever the memory (Ollama is CPU only there; speed not measured; mac-brain may measure a better pick). Its health check now has an Xcode line (macOS below 15.6: update first; Xcode 26.3 from Apple's developer downloads on Sequoia, the App Store only on Tahoe 26.2+) and one line per iPhone/Watch that Xcode sees, by model and OS version, never by name. A device newer than Xcode is 'check ... not measured'. If her brain's speech packages do not install (Intel: PyTorch), the brain is installed for typed chat and the script says so. resideload.sh prints the Xcode and iOS versions and a PROBLEM block when Xcode refuses a build or install. CI job setup-mac-intel runs the real script on macos-15-intel. Rejected: failing the whole setup when Xcode is missing (the Mac side works without it).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-025 voice-b: smart alarm not in this build (mindfulness keeps the one session type); wake detection deaf during her own voic
2026-12-02, branch claude/v15-voice-b. (1) AmikaWatch/Info.plist keeps mindfulness, drops alarm: SmartAlarmPlan.inThisBuild=false, the chain never arms, Settings say 'Not in this build'; WatchSessionTypeTests ties plist and flag. Rejected: keeping alarm (breaks heart's breathing session), listing both (Apple: one type; behaviour not measured). Needs the lead's D-number; user may reverse. (2) B1: ListeningMachine .ownVoice(until)/.ownVoiceEnded, tail 3 s, cap 60 s; Watch and iPhone captures drop audio while her voice plays. (3) B2: VoiceHourLedger + VoiceLab.unaccounted record every Companion/smart-alarm hour as spoken, late (>10 s) or missed when the app next runs. (4) B3: SmartAlarmPlan.disarmReason re-checked on mute, settings, foreground, session start and :00. (5) AudioDisruptionPolicy named in the brief does not exist on the lead; SpeechRouteChange stays the one policy.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-026 Our Story grounding v3: a sentence restates count facts in their own order or quotes the user whole
bridge/journal.py grounded(): a kept sentence is only (1) count facts restated: the fact's words in the fact's order from its first word, whole, or stopped at the fact's own 'and N ...', or without a last 'in 1 conversation'; allowed differences are singular/plural, number words, 'her' for Amika, 'no' for 0, and the added words a/an/the/today/also/too/your; clauses need and/but/punctuation between them; after a you-clause the next may drop 'you'; (2) the user's quotes whole, in quotation marks, after 'you said|mentioned|told amika' / 'idea' / '... ideas:'; before the introduction only restated facts, after the quote only a separator and a clause that itself starts with 'you'. Rejected: in-order subsequence with skips (lets 'You asked Amika 2 times' through); be-forms as free words (passive flips roles). Limits: joining true clauses with 'but' or by order can suggest a link; a true quote can mislead. Price: nearly every free retelling is dropped; on the r3 review's listed true sentences 9 of 25 are kept. Real Ollama: not measured.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["person"]} -->

## D-027 Design: Watch secondary text is #AEAEB2, not the spec's #8E8E93
Decision: Watch textSecondary is #AEAEB2 (AmikaCore DesignTokens.swift). Spec 19.1's #8E8E93 is not used.
Why: #8E8E93 fails 4.5:1 on the pink wash and stage glow (3.1 to 4.1:1 in the contrast proof). The deviation is recorded in docs/DESIGN.md.
Rejected: the spec's #8E8E93.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L709 tool","a6386375:L712 tool","a6386375:L716 agent","a6386375:L748 agent"],"by":["claude-code"]} -->

## D-028 Design: pink text is #B3125A in light mode; #FF6FAE is for fills only
Decision: light-mode pink text uses #B3125A; the bright #FF6FAE is only for fills. Primary buttons are a pink capsule with dark text.
Why: white text on pink is 2.58:1, which fails 4.5:1; the first palette put pink text below 4.5:1.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L133 agent","a6386375:L138 tool","a6386375:L400 agent"],"by":["claude-code"]} -->

## D-029 Design: the design haptic map is named DesignHaptic
Decision: the design haptic map is DesignHaptic (AmikaCore DesignTokens.swift). M3's HapticEvent in AccessibilityText.swift keeps its name.
Why: after merging the lead branch, swift test failed with 'error: emit-module command failed with exit code 1' because the two HapticEvent types clashed.
Rejected: renaming M3's HapticEvent.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L363 tool","a6386375:L365 agent","a6386375:L371 agent","a6386375:L374 tool"],"by":["claude-code"]} -->

## D-030 Design: Digest state comes from ListScreenState; an error never shows as All caught up
Decision: AmikaCore ListScreenState (ScreenStates.swift) picks loading, error, empty or items for the iPhone and Watch Digest. On the Watch only offline or failed banners count as the error; Queued or Sent while nothing has loaded stays loading.
Why: review item B1 found an error shown as 'All caught up'; the CI screenshot showed 'Queued - will send when iPhone connects' as a red error with Retry.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L592 agent","a6386375:L599 agent","a6386375:L915 agent","a6386375:L926 agent","a6386375:L936 agent"],"by":["claude-code"]} -->

## D-031 Design: three themes (Amika Pink, Dark, Light) stored with @AppStorage
Decision: three themes, Amika Pink, Dark and Light, chosen in Settings and stored with @AppStorage("amikaTheme").
Why: steal list #38 (docs/DESIGN.md).

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L194 agent","a6386375:L401 agent"],"by":["claude-code"]} -->

## D-032 CI simulator picker takes the newest runtime first
Decision: pick_simulator.py chooses the newest runtime first, so the 40mm-class and Ultra screenshots use current devices.
Why: with a fake xcrun, the old script printed OLD-40 (watchOS-11-5) before NEW-46 (watchOS-26-5).

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L744 agent","a6386375:L745 tool"],"by":["claude-code"]} -->

## D-033 iPhone audits: ignore only Dynamic Type 'partially unsupported' and under-tab-bar contrast
Decision: the iPhone audits (light, dark, Lab) share AmikaPhoneUITests/AuditRules.swift and skip only two issues, each logged as AUDIT-IGNORED: the Dynamic Type 'partially unsupported' issue, and contrast on elements whose centre is under the tab bar (D-25). Everything else fails. DynamicTypeUITests checks the largest accessibility text size instead: each screen's key text is reachable and passes Apple's text-clipped audit with no ignores.
Why: the bisect (run 46856037649) showed the flagged rows fail with every Amika modifier off, so the warning is not from our styling; the lead decided (D-46) to stop failing on it and check large text directly.
Why: Apple's audit flags stock text styles too, so the 'Dynamic Type partially unsupported' warning is not specific to Amika's styling; this is the reason the lead's D-46 ignore was applied to it.
Why: the dark audit previously lacked the under-the-tab-bar contrast rule, which explains its Quiet Hours / Haptics only failures; one shared rule set for the light, dark and Lab audits fixes that.
Why: the bisect result holds because Camera with all modifiers off is effectively the same plain code as bc3537a, where it passed, and it still fails; a default-styled 'Look Now' button is still flagged as clipped.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L1100 agent","a6386375:L1286 agent","a6386375:L1296 agent","a6386375:L1465 agent"],"by":["claude-code"]} -->

## D-034 Camera screen is a ScrollView of cards, not a List
Decision: CameraView is a ScrollView of cards, like Home, instead of a List.
Why: after the vertical fixedSize fix, Apple's audit still reported the two List rows ('Amika hasn't looked yet - Tap Look Now' and 'Look Now') as text clipped (run 46932585760).

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L1552 agent","a6386375:L1613 agent"],"by":["claude-code"]} -->

## D-035 Demo Mode banner is set inside each screen, not on the TabView
Decision: .demoModeBanner(model.isDemoMode) is applied inside each screen's NavigationStack (Chat, Digest, Camera, Settings) and on Home's ScrollView, not on the TabView.
Why: on the TabView it covered 'Good morning' and failed contrast (lead's review). The accessibilityIdentifier demoModeBanner is unchanged.
Why: the Pair test only logs frames and doesn't check overlap, so moving the banner cannot break it; the pairing session confirmed the new placement works for them and needs no changes.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L1285 agent","a6386375:L1296 agent","a6386375:L1304 agent","a6386375:L1302 agent"],"by":["claude-code"]} -->
