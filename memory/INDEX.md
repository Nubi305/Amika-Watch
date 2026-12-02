---
title: Index
type: index
---
# Where to look

Maintained by context-librarian. Start with `STATE.md` for where things stand. This file lists every entry; don't read it whole. To find something, search: `node .context-librarian/cli.mjs search <words>` or the MCP tool `search_notes` (`--history`, or scope "history", searches what was said in past sessions), and open an entry with `node .context-librarian/cli.mjs show <ID>` or `read_note`. Entries keep their ids, so they can be referenced as `D-001` or `F-build-01`.

## Recent

- F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB (finding, setup, 2026-12-02)
- F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided (finding, setup, 2026-12-02)
- F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO (finding, openamika, 2026-12-02)
- F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused) (finding, merge, 2026-12-02)
- F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02) (finding, listening, 2026-12-02)
- F-installer-01 Bridge needs Python 3.12+, not 3.11 (finding, installer, 2026-12-02)
- F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art (finding, install, 2026-12-02)
- F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign (finding, hourly, 2026-12-02)
- D-020 LipSync vowels: uLipSync port at 12 kHz/512, synthetic default profile; timings path (decision, 2026-12-02)
- F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5 (finding, ci, 2026-12-02)
- D-022 ipa.yml runs only by hand and on main (decision, 2026-12-02)
- D-020 Tailscale via tailscale serve, not tailscale cert (decision, 2026-12-02)
- D-019 Spec-audit decisions D-39..D-45: hourly clips, Lite prompt, talk timers, mail tokens on PC, no private APIs, naming, iMe (decision, 2026-12-02)
- D-018 Eight reuse decisions accepted: crisis card, her voice on the PC, no training on the look yet, Tailscale, no Prompt Guar (decision, 2026-12-02)
- D-017 The iPhone shows our own Amika by default; OpenAmika's Live2D model is an optional switch (decision, 2026-12-02)
- D-016 Amika is fully alive: blinks, breathes, lip-syncs, from the locked look (decision, 2026-12-02)
- D-015 Amika speaks at :00 by herself; build every route that can make the Watch talk (decision, 2026-12-02)
- D-014 Always Listening built: Watch VAD relays snippets, iPhone verifies on-device (decision, 2026-12-02)
- D-013 Quick Ideas use an ack-based IdeaOutbox + transferUserInfo, not OfflineQueue (decision, 2026-12-02)
- D-012 Amika Lab: lab_* messages outside WCMessage; timings judged on the mean; clock offset from pings (decision, 2026-12-02)
- D-011 Spec-audit decisions: complication ID, no heart rate in logs, no extended session for Talk, bridge_status polling (decision, 2026-12-02)
- D-010 A green macOS CI run counts as the user's Mac: main fast-forwards to green commits (decision, 2026-12-02)

## Every entry

- `STATE.md`: where we left off, goal, next steps, files changed, recent work, open questions, key context.
- `rules.md`: 6 rules
  - R-001 Free models only
  - R-002 Claim only what was checked
  - R-003 Every change gets passing tests before push
  - R-004 Branch work; fast-forward main after tests; never force-push
  - R-005 Don't change context-librarian; flag its mistakes
  - R-006 Ask only for the user's decisions; otherwise decide and report
- `decisions.md`: 17 decisions
- `decisions.md`: 18 decisions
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
  - D-020 LipSync vowels: uLipSync port at 12 kHz/512, synthetic default profile; timings path
  - D-020 Tailscale via tailscale serve, not tailscale cert
  - D-022 ipa.yml runs only by hand and on main
- `findings/ci.md`: 1 finding
  - F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
- `findings/hourly.md`: 1 finding
  - F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
- `findings/install.md`: 1 finding
  - F-install-01 No-Mac install: AltStore/SideStore can't install Watch apps; CI-built app has no private art
- `findings/installer.md`: 1 finding
  - F-installer-01 Bridge needs Python 3.12+, not 3.11
- `findings/listening.md`: 1 finding
  - F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
- `findings/merge.md`: 1 finding
  - F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
- `findings/openamika.md`: 1 finding
  - F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
- `findings/setup.md`: 2 findings
  - F-setup-01 The user has a Mac laptop and no Windows PC; OpenAmika's host is not decided
  - F-setup-02 OpenAmika on a Mac: probable on Apple Silicon; full persona needs 32 GB+; B-hybrid for 16-24 GB
- `ARCHIVE.md`: 4 superseded or retired entries
