---
title: Index
type: index
---
# Where to look

Maintained by context-librarian. Start with `STATE.md` for where things stand. This file lists every entry; don't read it whole. To find something, search: `node .context-librarian/cli.mjs search <words>` or the MCP tool `search_notes` (`--history`, or scope "history", searches what was said in past sessions), and open an entry with `node .context-librarian/cli.mjs show <ID>` or `read_note`. Entries keep their ids, so they can be referenced as `D-001` or `F-build-01`.

## Recent

- F-demo-01 The thread screen's reply path skipped the Demo Mode check (finding, demo, 2026-12-03)
- F-ci-04 Watch UI tests: a swipe from mid-screen does not scroll Home; the Digital Crown does (finding, ci, 2026-12-03)
- F-ci-03 The apple CI job runs on a push only for the lead and main (finding, ci, 2026-12-03)
- F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check (finding, ci, 2026-12-03)
- F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5 (finding, ci, 2026-12-03)
- F-build-01 Local test commands on this Linux box need the /opt/swift toolchain and the bridge's dev requirements (finding, ci, 2026-12-03)
- D-030 Reply flows run in UI tests on the existing Demo digest (iPhone) and a DEBUG-only seed (Watch) (decision, 2026-12-03)
- D-029 Demo-thread replies are refused in AmikaCore (ReplyOutcome.demo), not only in the app (decision, 2026-12-03)
- D-028 Send errors are logged, not swallowed (Lab and Watch) (decision, 2026-12-03)
- D-027 Guard rules narrowed for the lead's legitimate code; the code is not changed to fit the guards (decision, 2026-12-03)
- F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not (finding, voice, 2026-12-02)
- F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code (finding, voice, 2026-12-02)
- F-voice-01 Stale Watch report moved Talk replies to the iPhone (finding, voice, 2026-12-02)
- F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB (finding, mac, 2026-12-02)
- F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided (finding, mac, 2026-12-02)

## Every entry

- `STATE.md`: where we left off, goal, next steps, files changed, recent work, open questions, key context.
- `rules.md`: 6 rules
  - R-001 Free models only
  - R-002 Claim only what was checked
  - R-003 Every change gets passing tests before push
  - R-004 Branch work; fast-forward main after tests; never force-push
  - R-005 Don't change context-librarian; flag its mistakes
  - R-006 Ask only for the user's decisions; otherwise decide and report
- `decisions.md`: 24 decisions
  - D-001 Triage LLM is Ollama only; OpenRouter dropped
  - D-004 Look vision: build both routes, the user tries both
  - D-005 Alerts: free Apple ID; Bark in all three modes; CallKit/APNs designed but off
  - D-007 Always Listening: an opt-in switch the user can keep on
  - D-009 Amika's look follows a private reference photo; the likeness never enters the public repo
  - D-010 A green macOS CI run counts as the user's Mac: main fast-forwards to green commits
  - D-011 Spec-audit decisions: complication ID, no heart rate in logs, no extended session for Talk, bridge_status polling
  - D-012 Amika Lab: lab_* messages outside WCMessage; timings judged on the mean; clock offset from pings
  - D-013 Quick Ideas use an ack-based IdeaOutbox + transferUserInfo, not OfflineQueue
  - D-014 Always Listening built: Watch VAD relays snippets, iPhone verifies on-device
  - D-015 Amika speaks at :00 by herself; build every route that can make the Watch talk
  - D-016 Amika is fully alive: blinks, breathes, lip-syncs, from the locked look
  - D-017 The iPhone shows our own Amika by default; OpenAmika's Live2D model is an optional switch
  - D-018 Eight reuse decisions accepted: crisis card, her voice on the PC, no training on the look yet, Tailscale, no Prompt Guar
  - D-019 Spec-audit decisions D-39..D-45: hourly clips, Lite prompt, talk timers, mail tokens on PC, no private APIs, naming, iMe
  - D-020 Tailscale via tailscale serve, not tailscale cert
  - D-022 ipa.yml runs only by hand and on main
  - D-023 setup-mac.sh: one command sets up Amika on the Mac (B-hybrid default, A only on request)
  - D-025 voice-b: smart alarm not in this build (mindfulness keeps the one session type); wake detection deaf during her own voic
  - D-026 Our Story grounding v3: a sentence restates count facts in their own order or quotes the user whole
  - D-027 Guard rules narrowed for the lead's legitimate code; the code is not changed to fit the guards
  - D-028 Send errors are logged, not swallowed (Lab and Watch)
  - D-029 Demo-thread replies are refused in AmikaCore (ReplyOutcome.demo), not only in the app
  - D-030 Reply flows run in UI tests on the existing Demo digest (iPhone) and a DEBUG-only seed (Watch)
- `findings/art.md`: 1 finding
  - F-art-01 The private art pack is built and passes the Bridge and AmikaCore
- `findings/ci.md`: 7 findings
  - F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
  - F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
  - F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
  - F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
  - F-ci-03 The apple CI job runs on a push only for the lead and main
  - F-ci-04 Watch UI tests: a swipe from mid-screen does not scroll Home; the Digital Crown does
  - F-build-01 Local test commands on this Linux box need the /opt/swift toolchain and the bridge's dev requirements
- `findings/demo.md`: 1 finding
  - F-demo-01 The thread screen's reply path skipped the Demo Mode check
- `findings/guards.md`: 3 findings
  - F-crisis-01 Crisis backstop and guard gaps (review of 30a2801)
  - F-journal-01 Journal grounding still keeps recombined count facts
  - F-mail-01 Instruction regex misses 18 of 25 rewrites
- `findings/install.md`: 2 findings
  - F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art
  - F-installer-01 Bridge needs Python 3.12+, not 3.11
- `findings/mac.md`: 5 findings
  - F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
  - F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
  - F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
  - F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
  - F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm)
- `findings/moments.md`: 2 findings
  - F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
  - F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
- `findings/openamika.md`: 1 finding
  - F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
- `findings/voice.md`: 6 findings
  - F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
  - F-audio-01 D-47 upload rate travels in audio_format
  - F-perf-01 Latency lab: time to first voice (simulated, not measured on devices)
  - F-voice-01 Stale Watch report moved Talk replies to the iPhone
  - F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code
  - F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not
- `ARCHIVE.md`: 9 superseded or retired entries
