# AMIKA-WATCH — STEAL LIST
# Steal the best from Hermes Conduit / Herald / Sona / Flash / Muse / Claude Watch / Ask Watch AI
# Do NOT copy code. Steal the IDEA, rebuild it for Amika.
# Priority: P0 = steal in v1.5 (next), P1 = v2, P2 = v3 / nice to have, NO = do NOT steal

## TIER 1 — P0: STEAL NOW (v1.5) — Highest impact, low effort, Amika is missing these

### 1. Hermes Calls You When Job Is Done (from Hermes Conduit)
- **Steal from:** Hermes Conduit — "When a job is done, Hermes needs you, or a check is due, Hermes calls your iPhone or Apple Watch: a real call, even with phone locked"
- **Why:** Hourly digest is passive. A real CallKit call is impossible to miss.
- **Amika version:** When Bridge job finishes (e.g. triage done, long task done, reminder due), Bridge triggers CallKit call to Watch/Phone: "Amika calling — your code task is done". User picks up like normal call, hears Amika speak result, can say "Tell me more" or "Thanks".
- **Spec:** Add to Section 4 + 22. CallKit, not just local notification. Must respect Quiet Hours 11pm-7am (no calls, only notification). Must have Settings toggle: [Call Me When Done ON/OFF].
- **Effort:** Medium — CallKit on iPhone, Watch answers via iPhone.

### 2. Live Voice, Interruptible (from Hermes Conduit + Hermes V0.20 Herald)
- **Steal from:** Hermes Conduit "Talk naturally with two live voice engines: Gemini Live / GPT-Live — real-time speech with echo cancellation, not speak-wait-reply" + Hermes V0.20 "replies stream clause by clause, you can cut in mid-sentence and it stops to listen"
- **Why:** Current spec is speak-wait-reply. Feels robotic. Real conversation = interrupt.
- **Amika version:** Talk = full-duplex. Amika speaks, user can cut in mid-sentence, Amika stops instantly, listens. No "press Talk again". Echo cancellation so Amika doesn't hear herself.
- **Spec:** Update Section 3 Talk + 22.4. AVAudioSession must handle barge-in. Bridge must support streaming TTS + streaming STT in parallel, not sequential.
- **Effort:** Hard — needs streaming pipeline. Do in v1.5, not v1.

### 3. Approve Agent Actions From Watch — Wrist = Approval Button (from Muse + Hermes Conduit)
- **Steal from:** Muse "Your wrist just became the approval button — start tasks, read updates, approve actions: reservations, reminders, email, bookings" + Hermes Conduit "Approve agent actions"
- **Why:** This is THE killer Watch use case. Watch is not for typing, it's for Yes/No.
- **Amika version:** ANY risky action (send email, control PC, control home, spend money, delete) MUST show on Watch: "Send email to Sarah about dinner? [Approve] [Deny]" + haptic + 10s timeout. One tap approves. No approval = no action.
- **Spec:** Already in 18.3, upgrade to P0. Add Approval Card UI in Watch Home + Complication badge for pending approvals.
- **Effort:** Low — you already have confirmation flow, just make it the PRIMARY Watch UI.

### 4. Streaming Replies, Character-by-Character (from Sona)
- **Steal from:** Sona "Streaming AI Replies — Character-by-character response animation with natural punctuation pauses and a blinking cursor — feels like a real conversation"
- **Why:** Waiting 3s for full reply feels dead. Streaming feels alive.
- **Amika version:** Watch Talk text streams as Amika thinks, with blinking cursor. Phone Chat same. Voice starts after first clause, not after full reply.
- **Spec:** Update 22.2 TalkReply — text_chunk already exists, use it. Watch UI must render streaming, not wait for is_final.
- **Effort:** Low — protocol already supports it.

### 5. Wake Word — "Hey Amika" On-Device (from Herald + Hermes V0.20)
- **Steal from:** Herald "On-device 'Hey Herald' wake word, voice notes and read-aloud" + Hermes "on-device wake word ('hey Hermes', or any phrase you pick) starts it hands-free" + "wake word detected on your device, your own Hermes transcribes the rest"
- **Why:** Tap Talk is friction. Wake word = hands-free.
- **Amika version:** On-device wake word "Hey Amika" (customizable: "Hey Amika" / "Amika" / "Hey Mika"). Detected on Watch via on-device model (no audio sent to cloud until wake). After wake, Talk starts, rest transcribed by Bridge/OpenAmika. Must have Settings toggle + battery guard: wake word OFF by default if battery <20%.
- **Spec:** Add to Section 3 + 16. Wake word = v1.5, not v1. Must NOT listen always-on without consent — onboarding must say "Wake word listens on-device only".
- **Effort:** Medium — use Apple Voice Trigger / on-device keyword spotting.

### 6. Three Voice Modes (from Ask Watch AI)
- **Steal from:** Ask Watch AI "THREE VOICE MODES: Voice Chat — hands-free continuous, Dictate AI — tap, speak or type, Speak AI — push-to-talk. Hold to speak, release for response"
- **Why:** Different moments need different modes. Driving = hands-free. Meeting = push-to-talk.
- **Amika version:** Watch Talk has 3 modes in Settings:
  - Voice Chat (continuous, interruptible) — default
  - Dictate (tap, speak, read answer)
  - Push-to-Talk (hold Talk button to speak, release for response) — best for noisy / public
- **Spec:** Add to Settings + Talk UI. Push-to-Talk is easiest to build first.
- **Effort:** Low.

### 7. Amika Pet — Animated Mascot Reacts To What Agent Is Doing (from Herald Hermes Pet)
- **Steal from:** Herald "Hermes Pet on Dynamic Island, Lock Screen, StandBy, Apple Watch and CarPlay" + Hermes "Petdex Mascots — Adopt an animated mascot that reacts to what agent is doing — idle, thinking, running a tool, finishing, failing"
- **Why:** Amika already has avatar. Pet makes it alive everywhere, not just in app.
- **Amika version:** Amika Pet = mini Amika avatar that lives in: Watch Complication, iPhone Dynamic Island, Lock Screen Live Activity, StandBy widget, CarPlay. States: idle (breathing), thinking (???), running tool (typing), waiting for you (jumping), done (happy jump), failed (sad). No new character — reuse Amika PNGs.
- **Spec:** Add to Section 5 + 19. Live Activities + WidgetKit. Must respect Quiet Hours (Pet sleeps 11pm-7am, no jumping).
- **Effort:** Medium — WidgetKit + Live Activities.

### 8. Bots Home — Portraits, Drag To Reorder, Drop To Group Chat (from Hermes Conduit)
- **Steal from:** Hermes Conduit "Bots Home shows your bots as portraits: tap one for its Bot Chat, drag them into your order, or drop one on another to start a group chat"
- **Why:** Amika v1 is single bot. v2 will have helpers (Hermes, nanoMuse, etc.). Need a home for them.
- **Amika version:** Phone Home has "Amika + Helpers" row: Amika (main), Hermes (tasks), nanoMuse (code), etc. Each as portrait. Tap = chat with that bot. Drag = reorder. Drop one on another = group chat with both.
- **Spec:** Add to Phone Home v2. Watch shows only Amika (primary), not helpers — Watch stays simple.
- **Effort:** Medium.

## TIER 2 — P1: STEAL FOR v2

### 9. Background Jobs By Voice — Start / List / Cancel (from Hermes Conduit)
- **Steal from:** "Run Hermes background jobs entirely by voice — start, list, and cancel — with results folded back into conversation"
- **Amika version:** "Amika, start a job to summarize my emails" -> Amika starts Bridge job, says "Started, I'll call you when done". "Amika, list my jobs" -> Amika lists jobs + status. "Amika, cancel job 2" -> cancels.
- **Spec:** Bridge needs /jobs endpoint (start/list/cancel/status). Watch Talk must handle job commands.

### 10. Sparks — Background Agents You Can See / Approve / Pause (from Flash)
- **Steal from:** Flash "Sparks. See what each background agent's doing and which ones need you. Approve what one's waiting on, run it now, pause it, or start a chat with it."
- **Amika version:** Phone has "Sparks" / "Jobs" screen: list of background jobs (Hermes tasks), each with status: Running / Waiting for you / Done / Failed. Tap = chat with that spark, Approve / Pause / Cancel.
- **Spec:** Same /jobs endpoint as #9, plus Sparks UI.

### 11. Group Chats Where Bots @Mention Each Other (from Herald + Conduit)
- **Steal from:** Herald "Group chats where bots @mention each other" + Conduit "Group chats with @mentions, a lead bot or everyone answering, and a status for each bot"
- **Amika version:** Phone group chat: Amika + Hermes + nanoMuse in one room. User: "@Hermes search web for X" -> Hermes answers, Amika summarizes. Or "Everyone, plan my day" -> each bot answers, lead bot (Amika) summarizes.
- **Spec:** Chat must support @mentions + per-bot status under title. Watch does NOT need group chat — too small.

### 12. Teams / Org Chart — Sparks Report To Lead, Roll Up (from Flash)
- **Steal from:** Flash "Any spark can report to a lead. Its reports roll up to the lead, and the lead tells you what matters, so you read one report instead of six. Each team is drawn as a live org chart, with reports flying up as comets."
- **Amika version:** Amika is lead. Hermes + nanoMuse report to Amika. Hourly digest = Amika's roll-up report, not 6 separate reports. Phone has Org Chart view (Amika at top, helpers below) — nice to have, not critical.
- **Spec:** Digest already does roll-up. Org Chart is v2 visual.

### 13. Multiplayer — Your Bots + Friend's Bots In One Room (from Hermes Conduit)
- **Steal from:** "Multiplayer, your bots and a friend's in one group chat" + "your bots and a friend's in one room, set up in Settings > Multiplayer"
- **Amika version:** v2: "Amika, invite Sarah's Amika to chat" -> group chat with two Amikas + users. Fun, but privacy risk — must have explicit invite + approval.
- **Spec:** v2 only. Must have invite approval flow, never auto-join.

### 14. CarPlay — Hands-Free, Reads Answers Aloud (from Hermes Conduit + Muse)
- **Steal from:** "CarPlay opens your chats hands free. Hermes reads its answers aloud" + Muse "CarPlay" + Herald "Hermes Pet on CarPlay"
- **Amika version:** CarPlay app: Big Talk button, Amika reads answers aloud, shows digest as cards. No typing while driving. Must use CarPlay template (no custom UI).
- **Spec:** Add CarPlay as v2. Watch + Phone first.

### 15. They Text First — Check In When Thinking Of You (from Sona Companion)
- **Steal from:** Sona "They text first: every conversation opens in their own voice, and they check in when they're thinking of you (never during quiet hours)" + "Real personalities: opinions, moods, boundaries and a past"
- **Amika version:** Amika proactively texts (notification, not call) 1-2x/day max: "Hey, you haven't talked in a while, want to check your messages?" or "You have a workout in 30 min, want me to remind you?" Must respect Quiet Hours + max 2/day + Settings toggle [Proactive Check-ins ON/OFF]. Never spam.
- **Spec:** Add to Hourly + Notifications. Must have rate limit.

### 16. Expert Personas — One Tap Away (from Sona)
- **Steal from:** Sona "Eight expert personas: Chef, Coder, Fitness Coach, Tutor, Translator, etc." + "Eight personas, streaming replies, voice input"
- **Amika version:** Amika stays ONE persona (don't split her). But add "Modes": Amika as Chef / Coder / Coach / Tutor — same Amika voice + personality, different expertise prompt. User: "Amika, chef mode — what can I cook with eggs?" -> Amika answers as chef, still Amika.
- **Spec:** Add Modes to Talk context (mode: chef/coder/coach/tutor). Do NOT create 8 separate bots.

### 17. Ember — Watch App That Feeds Ideas To Agent, Background Retry (from Flash Ember)
- **Steal from:** Ember "Apple Watch app, small Python server, Flash extension. Queryable by AI agent. watchOS wakes app about every half hour to retry in background, so notes go up even if you never open it."
- **Amika version:** Watch has "Quick Idea" button: tap, dictate 5s idea, saves to Bridge, Amika can search it later. "Amika, what were my ideas today?" -> Amika lists ideas. Background retry every 30 min if offline.
- **Spec:** Add Quick Idea to Watch Home (one button). Bridge /ideas endpoint.

### 18. Projects — Chats Grouped By Repo / Branch (from Hermes app)
- **Steal from:** "Projects — Chats grouped by repo and branch, worktrees included, and a composer that starts in right folder"
- **Amika version:** For coding: Phone Chat has Projects: "amika-watch", "zombie-game", etc. Each project has its own chat history + repo context. Amika knows which project you're in.
- **Spec:** v2 for coding users. Bridge /projects endpoint.

### 19. Widgets + Live Activities + Spotlight + Siri (from Hermes Conduit)
- **Steal from:** "Calls, notifications, widgets, Siri, Spotlight and CarPlay reach every dashboard's chats" + "widgets and Live Activities"
- **Amika version:** iPhone: Lock Screen widget (digest count), Home Screen widget (Amika Pet + next meeting), Live Activity during Talk (waveform + text), Siri Shortcut "Hey Siri, ask Amika..." , Spotlight search "Amika — Sarah dinner" -> opens Thread Detail.
- **Spec:** Add to Phone v2. Watch Complication already in v1.

### 20. Install Skills / Plugins From Phone (from Hermes Conduit)
- **Steal from:** "Install skills and plugins"
- **Amika version:** Phone Settings has "Skills" store: list of Bridge skills (Gmail, Outlook, Calendar, Smart Home, etc.), toggle ON/OFF. Each skill = Bridge plugin. User can add custom skill by pasting URL.
- **Spec:** Bridge /skills endpoint. v2.

## TIER 3 — P2: STEAL FOR v3 / NICE TO HAVE

### 21. Animated Character Per Agent On Watch (from Chums)
- **Steal from:** Chums "each agent shown as animated character" on Watch
- **Amika version:** Already have Amika avatar. v3: Helpers also get mini avatars (Hermes = robot, nanoMuse = code bot). Watch shows only Amika, Phone shows all.

### 22. Always-On Wearable AI — Listens / Sees All Day, Summarizes (from Owl)
- **Steal from:** Owl "always-on open source wearable AI. Listens to (and will soon see) everything, all-day long. Supports Apple Watch"
- **Amika version:** DO NOT do always-on listening in v1/v2 — privacy + battery killer. v3 ONLY with explicit opt-in + on-device processing + LED indicator + "Amika is listening" banner. For now, steal the IDEA of daily summary: "Amika, summarize my day" at 9pm (from digest + ideas + workouts).
- **Spec:** Daily Summary at 9pm, not always-on.

### 23. Voice Notes + Read-Aloud For Every Reply (from Herald)
- **Steal from:** "voice notes and read-aloud"
- **Amika version:** Phone Chat has [Play] on every Amika reply (TTS), even if you didn't use Talk. Watch has [Read Aloud] toggle: "Read every reply aloud" vs "Read only when I tap".

### 24. 20 Free Messages / Day Model (from Sona)
- **Steal from:** "20 free messages every day"
- **Amika version:** Amika is self-hosted, so no limit. But steal the IDEA for cloud: If user uses OpenRouter (paid), show "You used 12 / 20 free today" to avoid surprise bill. Show cost in Settings.

## DO NOT STEAL — Anti-Patterns

- **DO NOT steal:** Always-on listening without consent (Owl v1) — privacy nightmare, battery killer, Apple will reject.
- **DO NOT steal:** 8 separate bots with different personalities (Sona) — Amika is ONE persona, don't split her.
- **DO NOT steal:** Cloud-only (Muse) — Amika is self-hosted, keep it local-first.
- **DO NOT steal:** Multiplayer without approval (Conduit) — must have invite + approval, never auto-join.
- **DO NOT steal:** Spamming proactive texts (Sona if abused) — max 2/day, respect Quiet Hours, toggle OFF by default if user is annoyed.

## How To Add This To Spec (For Claude)

1. Copy this file to `docs/STEAL_LIST.md` in repo.
2. Add P0 items (1-8) to Spec as Section 26 — "v1.5 Steal List" — with same titles.
3. Update Spec Sections:
   - Talk (Section 3) += Live Voice Interruptible (#2) + Three Voice Modes (#6) + Wake Word (#5)
   - Approval (Section 18.3) += Wrist = Approval Button (#3) — make it PRIMARY Watch UI
   - Pet (Section 5) += Amika Pet (#7)
   - Notifications (Section 4) += Hermes Call When Done (#1) + They Text First (#15)
   - Streaming (Section 22.2) += Streaming Replies (#4)
   - Helpers (Phone Home) += Bots Home (#8)
4. Do NOT build P1/P2 now. Just design API so they can be added without rewrite (e.g. /jobs, /ideas, /skills already in steal list).

## Final Ranking — If You Only Steal 3, Steal These

1. **Wrist = Approval Button** (#3) — This is why Watch exists. One tap Yes/No.
2. **Hermes Calls You When Done** (#1) — Impossible to miss, feels like magic.
3. **Hey Amika Wake Word + Amika Pet** (#5 + #7) — Hands-free + alive everywhere.

If you steal those 3, Amika feels 10x better than any Hermes / Sona / Muse app.


---

## AUDIT — What Was Missed On First Steal List (Second Check, Dec 1 2026)

Checked against: Hermex, Redde Agent, HermesPilot / Mercury, Chums, Owl, Petey, Agent Sonic, Owll, Apple Watch Audio Intelligence (Series 12 / Ultra 4). These were missing or under-rated in v1 of steal list. Adding them now — do NOT skip.

### MISSED P0 — Should Have Been Tier 1

#### 25. Steer / Stop A Run Mid-Flight + See Thinking + Tool Calls (from Hermex)
- **What we missed:** Hermex lets you "follow streamed responses, tools, and reasoning as they arrive. Queue, steer, or stop an active run" + "watch responses stream in real time with thinking and tool-call detail" + "Steer or stop a run mid-flight".
- **Why it matters for Amika:** Amika will run long jobs (triage, code, search). User must be able to see what she's doing and stop her, not just wait.
- **Amika version:** Phone Chat shows: Amika thinking (…), tool call chips: [Searching Gmail...] [Reading file...] [Calling Hermes...]. Watch shows simplified: "Amika is searching Gmail..." + [Stop] button. Tap Stop = Bridge cancels job, Amika says "Stopped, what else?"
- **Spec add:** Bridge /talk must stream `thinking` + `tool_call` events, not just final text. Watch Talk has [Stop] + [Steer] ("Do it differently...").

#### 26. Hold Screen To Talk, Let Go — Push-To-Talk As Primary (from Chums)
- **What we missed:** Chums core interaction: "Hold the screen, say what you want, let go. Each agent is a character that acts out what it's doing."
- **Why:** We listed Push-to-Talk as one of 3 modes, but Chums proves it should be THE default on Watch. Tap is fiddly, wake word drains battery, hold-to-talk is reliable + private + no accidental triggers.
- **Amika version:** Watch Home: Hold anywhere to talk, release to send. This becomes DEFAULT mode. Wake word + tap become options. Add haptic on hold-start (1 tap) + release (1 tap).
- **Spec add:** Update Talk Section — Hold-to-Talk = default, not option.

#### 27. Hold Card To Allow, Tap X To Deny — Approval Gesture (from Chums + Redde)
- **What we missed:** Chums: "When agent wants permission — say, to run `git push` — you hold the card to allow or tap × to deny, right there on watch." Redde: "Approve its commands from the Lock Screen".
- **Why:** Our approval was tap Approve/Deny buttons. Hold-to-allow is safer (no accidental tap) + faster on Watch.
- **Amika version:** Approval Card: Hold card 0.8s to Approve (progress ring fills), tap X to Deny. Same on Lock Screen notification: Long-press notification = Approve, swipe = Deny. Must have haptic when ring completes.
- **Spec add:** Update Approval Card UI in Section 18.3 + Watch Home. Add Lock Screen approval.

#### 28. Review File Edits As Diffs + HTML / SVG / Mermaid In Chat (from Hermex)
- **What we missed:** Hermex: "Review file edits as diffs, browse workspace files, send photos and files, and dictate" + "HTML reports your agent sends show right in chat, and SVG and Mermaid code blocks open as pictures and diagrams" + "Switch between Bots and Sessions, manage Kanban boards".
- **Why:** Amika will help with code / game dev (zombie game). User needs to see what she changed before approving.
- **Amika version:** Phone Chat: When Amika edits a file, show diff: red/green, [Approve] [Revert]. When Amika sends HTML, render it inline. When she sends Mermaid/SVG, render as diagram. Watch: show only "Amika changed 3 files — see Phone to review" + [Approve on Phone].
- **Spec add:** Phone Chat needs diff viewer + HTML/Mermaid renderer. Bridge /talk response must include `file_diffs` array.

#### 29. Reply Straight From Notification + Inline Replies (from HermesPilot / Mercury / Hermes Mobile)
- **What we missed:** Hermes Mobile: "Reply straight from notifications" + "notifications support inline replies" + "notifications you can act on, one view of everything agent is doing".
- **Why:** Amika hourly + approval + job-done all arrive as notifications. If user has to open app to reply, they won't.
- **Amika version:** Every Amika notification is actionable:
  - Digest: notification has [Reply] (dictate) + [Mark Done] buttons
  - Approval: [Approve] [Deny] in notification
  - Job done: [Hear Result] + [Open]
  - Idea: [Save] + [Discard]
  Must work on Watch + Lock Screen, not just in app.
- **Spec add:** All notifications must have actions. Test on real Watch.

#### 30. Pair By QR Code (from HermesPilot)
- **What we missed:** HermesPilot: "Pairing by QR code or manual pairing code" + "Local-network access when available, with relay fallback" + "Keeps multiple Links / machines manageable".
- **Why:** Our Bridge setup is manual IP typing (192.168.1.10:8000) — painful, breaks when IP changes, user will hate it.
- **Amika version:** Phone Settings -> [Pair Bridge] -> Phone camera scans QR code shown on PC Bridge page (http://localhost:8000/pair). QR contains: Bridge URL + API key + Tailscale URL (encrypted, expires in 5 min). Phone auto-connects, saves to Keychain, Watch syncs via ApplicationContext. No typing IP. Manual IP remains as fallback.
- **Spec add:** Bridge must have /pair page (QR) + /pair/verify. Add to M1 Bridge. This is P0 for onboarding.

#### 31. Composer Status Bar + Queued Message Controls (from HermesPilot)
- **What we missed:** HermesPilot: "Composer status bar: Live agent status, connection state, background work, and subagents" + "Queued message controls".
- **Why:** User types while Amika is still thinking — message gets lost or out of order.
- **Amika version:** Phone Chat composer shows status bar above keyboard: "Amika is thinking... (2 jobs running)" + queued messages: "You queued 1 message — [Send Now] [Cancel]". Watch Talk shows "Amika is busy — your message is queued" if Talk while job running.
- **Spec add:** Phone Chat UI + Bridge must support message queue.

### MISSED P1 — Should Have Been Tier 2

#### 32. Kanban Boards (from Hermex + Redde)
- **What we missed:** Hermex: "manage Kanban boards" + Redde: "run its bots, Kanban board and schedules".
- **Amika version:** Phone has Jobs / Kanban: Columns: To Do / Doing / Waiting for You / Done. Each card = job (Hermes task). Drag card to Done = cancel/complete. Tap card = chat with that job's bot. Watch shows only count: "3 jobs, 1 needs you".
- **Spec add:** Phone Jobs screen = Kanban, not just list. Bridge /jobs must have status + board position.

#### 33. Cron / Scheduled Tasks + Scheduled Requests (from Hermex + Hermes AI)
- **What we missed:** Hermex: "Run scheduled Tasks" + "Cron/Skills/Memory viewers" + Hermes AI: "scheduled requests" + "Project context".
- **Amika version:** Phone Settings -> [Scheduled Tasks]: "Every day 8am, summarize my emails" / "Every Monday 9am, plan my week" / "Every hour, check for urgent emails". Each task has cron + prompt + enabled toggle. Amika runs them via Bridge cron, delivers via hourly / call / notification.
- **Spec add:** Bridge /scheduled-tasks CRUD + cron runner. This is how hourly digest should be built — hourly is just one scheduled task.

#### 34. Leave-By Alerts (from Redde)
- **What we missed:** Redde: "Leave-By Alerts work out from your calendar and Apple Maps when to go."
- **Amika version:** Amika: "You have a meeting at 3pm, traffic is 35 min, leave by 2:20pm" — notification at 2:20pm on Watch with [Directions] + [I'm Leaving]. Uses Calendar + Maps. Must have Settings toggle, respect Quiet Hours.
- **Spec add:** v2, Calendar integration (already in v2 roadmap).

#### 35. Scroll Long Answers With Digital Crown + Send Answer To Phone (from Petey)
- **What we missed:** Petey: "Scroll long answers with the Digital Crown" + "Send an answer to your phone to use it in another app" + "Have answer read out loud".
- **Amika version:** Watch Talk / Digest: Crown scrolls long text (not just swipe). Every Watch answer has [Send to Phone] button — pushes full text to Phone Chat + clipboard. Every Watch answer has [Read Aloud] (already have, but make it explicit).
- **Spec add:** Watch UI must support Crown scrolling. Add [Send to Phone] to every Watch card.

#### 36. Character Soul — Change Personality By Talking To Watch, Then Save (from Chums)
- **What we missed:** Chums: "Each character's soul says what it does, what it hands off and how it talks. Change it by talking to the watch, then save."
- **Amika version:** Phone Settings -> Amika Soul: User says "Amika, be more funny" or "Amika, be more direct" -> Amika updates her soul prompt, shows diff: "Old: Amika is helpful... New: Amika is funny and direct..." + [Save] [Undo]. Soul stored in Bridge + OpenAmika memory. Watch can change soul by voice, Phone shows full soul editor.
- **Spec add:** Bridge /soul GET/POST + soul prompt in OpenAmika. This is how user customizes Amika without code.

#### 37. Local-First Hub On Mac/PC — Transcribe + Voice On Device (from Chums)
- **What we missed:** Chums hub: "runs on your Mac. It tracks sessions, routes what you say, holds approvals, transcribes speech (WhisperKit) and voices replies (Kokoro), all on the Mac."
- **Why:** This is EXACTLY Amika Bridge architecture, but Chums proves it works and is private. We under-sold it.
- **Amika version:** Bridge already does this — document it as feature: "All transcription + TTS happens on YOUR PC, not in cloud. No audio leaves LAN unless you use OpenRouter." Put this in README + PRIVACY as selling point.
- **Spec add:** No code change, just document in README/PRIVACY. Add to M1.

#### 38. Face ID Lock + Themes + Action Button (from Redde)
- **What we missed:** Redde: "Face ID lock, nine themes, iPad split view, iPhone Duo, and a native Mac app" + "Action Button".
- **Amika version:** Phone: Face ID lock for Chat (Settings toggle). Themes: Amika Pink / Dark / Light (v2). iPhone Action Button: Press = Talk to Amika (configurable). iPad split view: Chat + Digest side by side (v2).
- **Spec add:** Phone Settings: Face ID lock (P1), Action Button (P1), Themes (P2).

#### 39. Agent Sonic — Watch Face Shows Next Reminder / Event + Smart Stack (from Agent Sonic)
- **What we missed:** Agent Sonic: "Show your next reminder or calendar event on watch face and in Smart Stack" + "Set and receive reminders — 'remind me...'"
- **Amika version:** Watch Complication + Smart Stack: Show next Amika reminder / next calendar event / next job. "Amika, remind me at 3pm to call Sarah" -> Amika creates reminder, shows in complication. This is v2 calendar.
- **Spec add:** Watch Complication v2: not just count, show next event.

#### 40. Live Rewind — Double-Press Crown To Hear Last 15s (from Apple Audio Intelligence)
- **What we missed:** Apple Watch Series 12 / Ultra 4: "Live Rewind holds a rolling 15-second audio buffer inside Secure Exclave and only transcribes when wearer double-presses Digital Crown" + "Siri Recap generates high-level summary with title + key points".
- **Amika version:** v3, privacy-sensitive, opt-in ONLY: Double-press Crown = "Amika, what did she just say?" -> Amika transcribes last 15s from on-device buffer (never sent to cloud, never saved). Must have LED / banner "Amika heard last 15s" + Settings toggle OFF by default + onboarding consent. Do NOT build always-on listening.
- **Spec add:** v3 only, with explicit consent + on-device only. If user says no, skip.

#### 41. Owll / Flash — Record Audio, Summarize, Flashcards (from Owll)
- **What we missed:** Owll: "Record audio, generate intelligent summaries, and create flashcards, all without pulling out phone".
- **Amika version:** Watch: [Record] button: Record 30s meeting / idea, Amika summarizes to 3 bullets + creates flashcards if study mode. "Amika, summarize that meeting" -> Amika returns summary + flashcards in Phone Chat.
- **Spec add:** v2, Phone Chat has Flashcards view.

#### 42. Project + Branch Picking In Composer (from HermesPilot)
- **What we missed:** HermesPilot: "project and branch picking, in-app model provider setup".
- **Amika version:** Phone Chat composer has [Project: amika-watch ▾] + [Branch: main ▾] + [Model: Qwen ▾] pickers. User picks project before sending, Amika uses right repo context. Already in #18 Projects, but add branch + model pickers.
- **Spec add:** Composer pickers in Phone Chat v2.

### UPDATED FINAL RANKING — If You Only Steal 5 Now, Steal These

1. **Hold Card To Allow / Tap X To Deny** (#27) — Safer approvals, Chums/Redde proved it.
2. **Pair By QR Code** (#30) — Onboarding pain killer, HermesPilot proved it.
3. **Hold Screen To Talk** (#26) — Chums proved it's the best Watch interaction.
4. **Steer / Stop Run + See Thinking** (#25) — Hermex proved users need control.
5. **Reply From Notification** (#29) — HermesPilot proved notifications must be actionable.

Previous Top 3 (Wrist=Approval, Call When Done, Wake Word+Pet) still stand — these 5 are IN ADDITION, not instead. Total Top 8 = P0 for v1.5.

### What Was NOT Missed — Confirmed Complete

- Hermes Conduit live voice, CarPlay, widgets, multiplayer — already in v1 steal list
- Herald wake word, Pet, group chats — already in v1
- Sona streaming, personas, text-first — already in v1
- Flash Sparks, Teams, Ember — already in v1
- Muse approval button, complication, animated mascot — already in v1
- Ask Watch AI 3 voice modes — already in v1
- Owl always-on concept — intentionally NOT stolen (privacy), daily summary stolen instead — correct

**Audit result:** First steal list was ~70% complete. This audit adds 18 missed features (25-42). Steal list is now complete.

