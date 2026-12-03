---
title: Index
type: index
---
# Where to look

Maintained by context-librarian. Start with `STATE.md` for where things stand. This file lists every entry; don't read it whole. To find something, search: `node .context-librarian/cli.mjs search <words>` or the MCP tool `search_notes` (`--history`, or scope "history", searches what was said in past sessions), and open an entry with `node .context-librarian/cli.mjs show <ID>` or `read_note`. Entries keep their ids, so they can be referenced as `D-001` or `F-build-01`.

## Recent

- F-art-proof-01 Art-pack proof on simulators: what run 46999081091 showed, and two test traps (finding, art-proof, 2026-12-03)
- F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not (finding, voice, 2026-12-02)
- F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code (finding, voice, 2026-12-02)
- F-voice-01 Stale Watch report moved Talk replies to the iPhone (finding, voice, 2026-12-02)
- F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB (finding, openamika, 2026-12-02)
- F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided (finding, openamika, 2026-12-02)
- F-perf-01 Latency lab: time to first voice (simulated, not measured on devices) (finding, voice, 2026-12-02)
- F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO (finding, openamika, 2026-12-02)
- F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns (finding, merge, 2026-12-02)
- F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused) (finding, merge, 2026-12-02)
- F-mail-01 Instruction regex misses 18 of 25 rewrites (finding, safety, 2026-12-02)
- F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm) (finding, mac, 2026-12-02)
- F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app (finding, mac, 2026-12-02)
- F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most (finding, mac, 2026-12-02)
- F-logging-01 AmikaCore's noPrintInTheApps test fails on any print call in app sources (finding, ci, 2026-12-02)

## Every entry

- `STATE.md`: where we left off, goal, next steps, files changed, recent work, open questions, key context.
- `rules.md`: 7 rules
  - R-001 Free models only
  - R-002 Claim only what was checked
  - R-003 Every change gets passing tests before push
  - R-004 Branch work; fast-forward main after tests; never force-push
  - R-005 Don't change context-librarian; flag its mistakes
  - R-006 Ask only for the user's decisions; otherwise decide and report
  - R-007 Use the Opus model
- `decisions.md`: 26 decisions
  - D-001 Triage LLM is Ollama only; OpenRouter dropped
  - D-004 Look vision: build both routes, the user tries both
  - D-005 Alerts: free Apple ID; Bark in all three modes; CallKit/APNs designed but off
  - D-007 Always Listening: an opt-in switch the user can keep on
  - D-008 Amika art: generated with free local open models, one image first; vector Amika stays for complications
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
  - D-024 setup-mac.sh on an Intel Mac: gemma3:4b on the processor, Xcode 26.3 check, device versions
  - D-025 voice-b: smart alarm not in this build (mindfulness keeps the one session type); wake detection deaf during her own voic
  - D-026 Our Story grounding v3: a sentence restates count facts in their own order or quotes the user whole
  - D-027 art-proof: a made-up pack proves the path on simulators; the Watch takes it through a DEBUG switch
  - D-028 art-proof: the Watch half runs first, on its own Bridge
  - D-029 art-proof: each Bridge fully stops before the next; the no-pack phase must see a 404
  - D-030 art-proof stage 2: pairing without the camera
- `findings/art.md`: 1 finding
  - F-art-01 The private art pack is built and passes the Bridge and AmikaCore
- `findings/art-proof.md`: 1 finding
  - F-art-proof-01 Art-pack proof on simulators: what run 46999081091 showed, and two test traps
- `findings/ci.md`: 5 findings
  - F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
  - F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
  - F-ci-03 GitHub: a dispatch-only workflow on a branch is not listed and dispatch returns 404 until it has run once
  - F-logging-01 AmikaCore's noPrintInTheApps test fails on any print call in app sources
  - F-ci-04 a failed iPhone build step skips the later Bridge steps; the Watch tests then run with no pack
- `findings/heart.md`: 1 finding
  - F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
- `findings/install.md`: 2 findings
  - F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art
  - F-installer-01 Bridge needs Python 3.12+, not 3.11
- `findings/journal.md`: 1 finding
  - F-journal-01 Journal grounding still keeps recombined count facts
- `findings/mac.md`: 3 findings
  - F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
  - F-mac-04 Installing on the user's iPhone (iOS 27) from Xcode 26.3: unknown; no free tool installs the Watch app
  - F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm)
- `findings/merge.md`: 2 findings
  - F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
  - F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
- `findings/openamika.md`: 3 findings
  - F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
  - F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
  - F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
- `findings/safety.md`: 2 findings
  - F-crisis-01 Crisis backstop and guard gaps (review of 30a2801)
  - F-mail-01 Instruction regex misses 18 of 25 rewrites
- `findings/voice.md`: 5 findings
  - F-audio-01 D-47 upload rate travels in audio_format
  - F-perf-01 Latency lab: time to first voice (simulated, not measured on devices)
  - F-voice-01 Stale Watch report moved Talk replies to the iPhone
  - F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code
  - F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not
- `findings/watch.md`: 2 findings
  - F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
  - F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
- `ARCHIVE.md`: 6 superseded or retired entries
