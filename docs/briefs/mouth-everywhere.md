# Task: mouth-everywhere (branch claude/v15-mouth-everywhere)

Her mouth and nods follow her voice only on some paths (scouted on the lead at 5a20d898). The face reads
`VoiceMouth.shared` (Shared/AliveAvatar.swift:22) when `state == .talking || VoiceMouth.speaking`; nods come from
`AliveCue.nod()` (only PresencePlayer) and AliveDirector's settling nod (needs a voice track).
- **Lip-synced:** Watch Talk replies (`VoicePlayer.enqueue`, AudioManager.swift:156-185) and iPhone `PhoneVoice.say`
  with audio (Always Listening, the iPhone Talk button, the non-streamed off-wrist relay, onboarding).
- **Not:** iPhone streamed turns (`PhoneStreamVoice`, StreamingRelay.swift:13: the normal off-wrist path, only a
  flap on a timer); the system-voice fallback everywhere (flap at best); the Watch hourly (HourlyVoiceClips.swift:75,
  HourlyScheduler.swift:224, CompanionMode.swift HourVoice, SmartAlarmChain: mouth still, no nod); the Watch Look
  description (WatchViewModel.swift:543/549); the iPhone job-result speech (Notifications.swift:175).

## What to build

1. One feed for her mouth that every path uses: PCM she plays (an envelope and vowel shapes as now) and the system
   voice (AVSpeechSynthesizer's word callbacks to mouth shapes), with her talking state set while any of her audio
   plays and cleared when it ends.
2. Every path above wired to it; a nod at sentence ends and when a spoken note starts, on every path.
3. Art-proof's mouth tests prove real audio, not a forced state: the lead dispatches art-proof.yml (stage=art) on the
   lead when you're merged; you may dispatch it once on your branch.

## How it is checked (the judge)

- AmikaCore tests (Linux) for the feed: a made-up PCM clip opens and closes the mouth in time with its loud parts;
  a word-callback sequence gives vowel shapes; the state clears at the end; Reduce Motion keeps the mouth and drops
  the nod.
- UI tests like ArtProof testD/testE **without** `-AmikaPetState talking`: play a made-up hourly clip on the Watch and
  a made-up streamed reply on the iPhone (DEBUG launch switches) and sample her mouth: open in at least 3 of 10
  samples while audio plays, closed after it ends; same for a system-voice line.
- `check_all.sh` green (check_guards: the main-actor and redeclaration guards).

## Files you own

Shared/AliveAvatar.swift (VoiceMouth), Shared/LipSyncClock.swift, Shared/PresencePlayer.swift's cue, the audio paths
listed above (StreamingRelay.swift, AudioManager.swift speak, HourlyVoiceClips.swift, HourlyScheduler.swift,
CompanionMode.swift, SmartAlarmChain, Notifications.swift speech, WatchViewModel's Look speech), AmikaCore lip-sync
files and tests, the ArtProof mouth tests. Not HomeView's layout (phone-amika's).

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
