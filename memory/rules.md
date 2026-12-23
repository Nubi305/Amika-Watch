---
title: Rules
type: rules
---
# Rules

Standing instructions and preferences from the user. Follow them unless the user says otherwise. Retired rules move to ARCHIVE.md.

## R-001 Free models only
"No paid models, only free models."

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code","person"]} -->

## R-002 Claim only what was checked
"Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-003 Every change gets passing tests before push
"Every change gets tests, and they pass before you push."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-004 Branch work; fast-forward main after tests; never force-push
"Work on your branch. Fast-forward main only once the tests pass. Never force-push."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-005 Don't change context-librarian; flag its mistakes
"One project at a time: don't change context-librarian from here. When the tool gets something wrong or misses something, record it with node .context-librarian/cli.mjs flag <what happened> and keep going."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-006 Ask only for the user's decisions; otherwise decide and report
"Ask me only when a decision is mine to make. Otherwise decide, and tell me what you chose and why."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-010 Do not push while a macOS run is in progress (lead's rule, as restated)
Per the lead's rule, as restated by the assistant at L456: never push during a macOS run, because a push cancels the running macOS job (the IPA archive was the case named). The lead's own words are not in this transcript; only this restatement is shown. Push after the running macOS run completes.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## R-011 macOS runner jam: limits on pushes and dispatches until the lead clears it
Until the lead says the macOS runners have cleared: put `[skip ci]` on intermediate pushes, dispatch ci.yml only for a deciding run, and use the Intel runner only for a measurement needed now. Linux workflows (character, amika-brain) are not affected. Keep the runs already queued.
Why: the lead's message: "the macOS runners are jammed. Only 2 macOS jobs are running ... Every code push to a claude/** branch adds a full ci.yml (apple + apple-watch, about 1 h each)."

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L6085 tool"],"by":["claude-code"]} -->

## R-012 Start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it p
The user, 2026-12-05: "From now on, start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it prints into the worker's first message."

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L29890 person"],"by":["agent"]} -->

## R-013 Use the Opus model; Fable 5.2 is also available, to review work or for anything else it's needed for
The user's words, 2026-12-05: "be unreasonably ambitious use as many agents as you need. Nothing is off limits let's make this an amazing companion nothing off Limits fable 5.2 is available it can review work or anything u might need it for". Opus stays the model for building (R-007); Fable 5.2 (claude-fable-5-2) may be used to review work, or for anything else it is needed for.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L31039 person"],"by":["agent"]} -->

## R-1900 A check that never ran goes to the system note or known-issues list, not a wider rule
Per the lead's direction, as restated by the assistant at L4731: when a deed-care check never ran because it did not recognise the user's request, that kind of failure goes to the system note or the known-issues list rather than to a wider rule. The lead's own words are not in this transcript; only this restatement is shown.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L4731 agent"],"by":["claude-code"]} -->

## R-014 Run the brief at the start of each day's work; open several notes with one show
The user, 2026-12-13: "From now on: run node .context-librarian/cli.mjs brief at the start of each day's work, and open several notes at once with node .context-librarian/cli.mjs show <ID> <ID>." Installed with it: context-librarian 0.2.0+ef00e06530 (from 0.2.0+897a37282d) by `update`, which changed .context-librarian/cli.mjs and AGENTS.md; workers get it when they next merge the lead.
Why: The user's instruction when the tool's new version was installed (2026-12-13)

<!-- librarian {"since":"2026-12-13","evidence":["ca86516d:L55593 person"],"by":["agent"]} -->

## R-97200 Test waits poll for their event, bounded at 600 s, never a few seconds (lead's rule)
Test waits poll for their event and never use a fixed few-second wait: each wait ends when the thing it waits for appears, bounded at 600 s. A test that waits on another thread or task must poll for the event and allow up to 600 s. Reason: CI runners can leave a task unscheduled for over a minute (F-ci-113). This is the lead's rule as restated by the assistant (L5538, L5862, L5877, L6887); the lead's own words are not in the transcript. Open point: a 3-second wait in the Dynamic Type test was left unchanged because it is a quick look inside a scroll that has its own time limit and asserts nothing; the lead may see it differently.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["01e77706:L5862 agent","01e77706:L5877 agent"],"by":["claude-code"]} -->

## R-73501 Do not edit phone-turn's or phone-mind's files from the crisis-reach session
Lead's instruction for round 4: 'If nothing does, propose the smallest change ... and send it to me; don't edit phone-turn's or phone-mind's files.' Send the lead the change; the lead decides and merges it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2944 tool","169e526f:L3191 agent"],"by":["claude-code"]} -->

## R-63900 Apple-only files with raw byte loads are not edited by phone-memory
From the lead, as relayed in a cross-session message: for the Apple-only raw loads at AmikaPhone/Services/WakeVerifier.swift:78 and AmikaWatch/Services/AudioManager.swift:703, the lead's words were 'do not edit them. Send me the exact replacement lines as a patch in a message.' The lead routes them to phone-amika and watch-real, which compile them on the Mac.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L7246 tool"],"by":["claude-code"]} -->

## R-2200 After a flagged turn Amika sends one fixed check-in, never written by her model
Rule as the assistant stated it at L1783 and L1951, crediting crisis-reach's rule and the lead's rule: after a flagged turn, Amika may say one fixed check-in, never written by her model. The exact line is `Thinking of you. I'm here whenever you want to talk.` It comes once per flagged stretch (from the first flag until a turn the full crisis screen reads as clear), at her morning slot after quiet hours and at least 8 hours after the flag; if that morning is too soon it waits for the next morning. It is not sent if the person talks to her after the flag (a booked one is cancelled with its notification), if her Morning line is off, or while a Mac is handling her moments. It counts toward her two lines a day. A second flag during the hold starts no second line. Delete All clears the hold. The lead's and crisis-reach's own words are not in this transcript; only the assistant's restatements are shown. Related decision: D-2204.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L1783 agent","e16b16d4:L1951 agent"],"by":["claude-code"]} -->

## R-015 Amika's look: drawn vector, following the private reference (D-009), alive with movement, expression, lip sync and blinking
Amika is a drawn vector character for now. "Drawn vector Amika for now (Recommended)" (L1053). Make her look more like the private reference the user chose (L1344; the reference stays out of git, D-009). Make her fully alive: "there are tons of ways we could make frames, so she blinks and she is fully alive" (L3516), so her frames should include blinking. She must be a full animation character that moves, with head movement, smile and lip sync: "We need her to have head movement, smile, lip sync, all the above" (L3745); "real movement or face expression or make your look more alive like a full animation character that can move" (L3929). Lip sync must be better, and she must not stay in the same position: "lip sync needs to be better, and for some reason she stays in the same position" (L4145). Requirement: her animation covers head movement, facial expression and smile, lip sync to speech, blinking, and motion, not a static pose.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-15","evidence":["ca86516d:L1053 person","ca86516d:L1344 person","ca86516d:L3745 person","ca86516d:L3929 person","ca86516d:L4145 person"],"by":["claude-code","person"]} -->

## R-016 Always-on display must be a switch the user controls
"Make it always on or a switch that I can have is always on" (L1186): the always-on behaviour must be a switch the user can turn on. This is about the display; the steal list still rules out always-on listening without explicit consent.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L1186 person"],"by":["claude-code"]} -->

## R-017 Steal ideas from the steal list, do not copy code; respect its do-not list
From the attached steal list (L1035): steal the idea and rebuild it for Amika, do not copy code. "Do NOT copy code. Steal the IDEA, rebuild it for Amika." (steal list header, attached at L1035). The do-not list also applies: no always-on listening without consent, no 8 separate bots, no cloud-only design, no multiplayer without invite and approval, no spammy proactive texts.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["claude-code"]} -->

## R-018 Apple builds run on GitHub's hosted Macs
Run Apple builds and tests on GitHub-hosted Macs, not a local machine. The user chose "No, keep GitHub's Macs (Recommended)" (L6744). The user has a Mac laptop (L6713), but the chosen runner stays GitHub's Macs.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L6744 person","ca86516d:L6713 person"],"by":["claude-code"]} -->

## R-019 Amika must work and feel like a real companion, visible to the user
Amika must be working, and it must feel like a real companion: "I need this to be working" (L6647), "it needs to feel like a real companion" (L6647). The user must be able to see and use it. The form (app or desktop application) is decided by the agent, which reports the choice and why (R-006). Be ambitious and use as many agents as needed (L6513).

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L6647 person"],"by":["claude-code"]} -->

## R-020 Check branches before continuing or restarting stopped work
Before continuing or restarting any stopped work, run `git fetch`, then `node .context-librarian/cli.mjs branches`, which lists every branch with commits not yet merged and whether they are on GitHub. Check that list before ordering anything redone ("Before you continue or restart any stopped work: run git fetch, then node .context-librarian/cli.mjs branches. ... Check it before ordering anything redone." (L10200)).

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L10200 person"],"by":["claude-code"]} -->

## R-2201 Comments and docs refer to the person as they/them
Comments, docs and @Suite titles call the person they/them, as the lead asked: "comments and docs only, verbs agreeing". Identifiers, regex, test data and persona prompt text stay unchanged. Check the change with a diff against the merge base, then gate, push with [skip ci] and send the lead the sha.

<!-- librarian {"since":"2026-12-15","evidence":["e16b16d4:L7485 tool","e16b16d4:L7546 agent"],"by":["claude-code"]} -->

## R-021 Phone-first Amika; Mac becomes an optional bigger brain
Amika runs on the user's iPhone and Apple Watch first, and no Mac is required. Her brain, memory, voice and crisis screening run on the iPhone; the Watch talks to the iPhone directly, with no Bridge in between. The Mac path stays working and becomes the optional "bigger brain" later. Quotes: "New goal: Amika on iPhone + Apple Watch first, no Mac needed." (L24047); "Phone first: her brain, memory, voice and crisis screening run on my iPhone 17 Pro Max (iOS 27.2.1)." (L24047); "The Watch talks to the iPhone as it does now, with no Bridge in between." (L24047); "Keep the Mac path working. It becomes the optional \"bigger brain\" later, not required" (L24047).

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24047 person"],"by":["claude-code"]} -->

## R-022 On-device Amika meets the Mac bars; crisis screen has no regression
The on-device (iPhone) brain must meet the same bars as the Mac: held-out score within 0.04 of `gemma3:4b`, the week, follow-up, memory-long and crisis bars, and her first sound measured on an iPhone-class device or simulator. Anything only the user's real phone can show is reported as "not measured". Crisis-reach's screen (`bge-small` + LoRA) also runs on-device, with no regression from the Mac's screening. Quotes: "Same bars as the Mac: held-out score within 0.04 of gemma3:4b, the week/follow-up/memory-long/crisis bars, and her first sound measured on an iPhone-class device or simulator." (L24047); "crisis-reach's screen (bge-small + LoRA) should run on-device too. No regression from the Mac's screening." (L24047).

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24047 person"],"by":["claude-code"]} -->

## R-023 Easy install and pairing on iPhone and Apple Watch; Mac optional
Once Amika is complete, installing her on the user's phone must be very easy: "make it very easy for to install once everything is complete" (L36196). The install should connect to the phone, finish setup, and connect easily to the Apple Watch: "I want to easily install this in my phone so it connects it, gets it completed, and easy connection to my Apple Watch" (L36196). Connecting the Mac is optional: "maybe my Mac as well" (L36196). Requires: a simple install and pairing flow for iPhone and Apple Watch, with the Mac added only if the user wants it.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L36196 person"],"by":["claude-code"]} -->

## R-024 Tests never depend on the real date or hour
Lead's rule, as relayed to the workers on 2026-12-06 (L36786, L36917): nothing a test records or asserts may depend on the real date or hour; a clock is an input and tests pass fixed times. Recorded fixtures must pin their clock. Also: do not push on a check_all run with TZ changed.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L36786 agent","ca86516d:L36917 agent"],"by":["claude-code"]} -->

## R-025 Production grade: a real product, not a prototype
Amika must be built as a production-grade, real project and real product. The user asked: "this has to be production grade a real project a real product don't hold back" (L44859). Work to that quality bar on every change, and do not ship a demo-level build.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["claude-code"]} -->

## R-28900 Worker pushes: commit subject names the step and the gate exit code
Lead's instruction: "Since you can't message me, push each sha with a one-line commit subject saying what it is and the gate exit code. I read your branch." Worker sessions that cannot message the lead put the step and the gate exit code in the commit subject.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L551 tool"],"by":["claude-code"]} -->

## R-2800 Lead: push with [skip ci], then one Compile when at most one is running
The lead's instruction to workers: "Gate: check_all.sh takes over 30 min, so give it a long timeout. Push with [skip ci], then ONE Compile when at most one is running. End with your report as your final message."

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L3629 tool"],"by":["claude-code"]} -->

## R-41700 Crash lint must stay at 0 on alive-phone code
The lead's crash lint `.github/scripts/lint_crash.py` is now in the gate and must stay at 0 on the worker's code. The lead's words (26b92e056): "Its crash lint (`.github/scripts/lint_crash.py`) is now in the gate and must stay at 0 on your code."

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L926 tool"],"by":["claude-code"]} -->

## R-27800 R-025 On the Mac she lives on the screen: moves around, checks updates and messages, a real assistant, not just an app
The user, 2026-12-20: "Remember, I need to also interactive like in my Mac that she's not just an application but she's actually on the screen, moving around maybe checking updates or messages or whatever, like a real companion or real assistant."

<!-- librarian {"since":"2026-12-20","evidence":["ca86516d:L86991 person"],"by":["agent"]} -->

## R-27801 Working product first: feature freeze until she works reliably on the iPhone and Watch
The person's words (2026-12-21): "We need first a working product". Until the product bar holds, only stability and crisis-safety work merges into the lead; no new features, looks, art or Mac work. The bar (the lead's reading): the core journeys pass end to end on the Release build in CI before every TestFlight upload, with 0 crashes: first launch and setup, her mind and voice download, texting her on the iPhone's own mind, talking to her by voice, a Watch message and her reply, the crisis card, background and back mid-reply, and Stop or a new message while she answers. Then the person's own day on the TestFlight build shows 0 crash reports. Paused: buddies (moods and picker), phone-look, desk-life, store-ready, tool-mind's merge; everywhere, ways-in and first-run fix only their open MUSTs.
Why: The person, 2026-12-21, after build 28 kept crashing when they texted her: "We need first a working product".

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L92918 person"],"by":["agent"]} -->

## R-27802 She texts on her own: replies to the people the person chose, sends messages herself, proactive
The person (2026-12-21): "I need her a lot better and smarter I need her able to text automatically and send a message herself. I need her to reply to incoming messages from people I selected. She should be able to see the messages and have an understanding what to send next. I shouldn't have to be involved in every step. I'm telling her what to do. She needs to be active, proactive". Lead's reading: built now alongside the stability work, shipped in the first build that passes the product bar (R-27801).
Why: The person's own words, 2026-12-21.

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L93152 person"],"by":["agent"]} -->

## R-27803 A proactive companion and assistant, very smart, with skills, MCP servers and command-line tools
The person (2026-12-21): "Remember, she has to be a proactive companion, a proactive assistant. She needs to be very smart. Maybe she needs to have available skills, MCPs to cli capabilities".
Why: The person's own words, 2026-12-21.

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L93202 person"],"by":["agent"]} -->

## R-92700 Render threads: no sleeping thread; use a timer-driven loop (lead's crash lint)
Lead, as relayed in a cross-session message: "A render thread that sleeps needs an ALLOWED entry with why it can't hang main, like MainStallWatch's, so prefer a CADisplayLink- or timer-driven loop." The crash lint (`.github/scripts/lint_crash.py`) must stay at 0 on worker code.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L634 tool"],"by":["claude-code"]} -->

## R-32900 Lead's crash lint must stay at 0 after a merge
After merging the lead's base, run `python3 .github/scripts/lint_crash.py`. It must report 0 crash classes outside the allow-list. The lead requires this in its own words: "keeping its new crash lint at 0" (relayed at L795). Last run: 0 in 463 files on 5642cbc2f.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L795 agent","065c717f:L811 agent","065c717f:L812 tool"],"by":["claude-code"]} -->

## R-32901 Lead's do-not: no wrist tap or wave during a care episode or the check-in window
Lead's rule, as relayed in a cross-session message: "Do-not: no wrist tap or wave during a care episode or the check-in window after a flagged turn." Add these after the current step, each gated (R-28900). Related: R-2200 (the fixed check-in).

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L795 agent"],"by":["claude-code"]} -->

## R-2400 Intent text: no Apple product names
Keep every new App Intent text free of iPhone, iPad, iPod, Siri, Apple, iOS, watchOS and macOS (intent titles, descriptions, parameter titles, requestValueDialog, phrases, shortTitle, display representations). Say "phone" and "watch" instead. Reason: Apple refuses Apple product names in App Intent text. `lint_intent_text.py` in check_all fails on them.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2353 tool"],"by":["claude-code"]} -->

## R-2401 Feature freeze while the working product is unfinished
The person said "We need first a working product", so there is a feature freeze (R-27801). While it holds, fix only the named MUST, add no SHOULDs and nothing new; run the gate and a Compile, push, and send the sha.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4708 tool"],"by":["claude-code"]} -->
