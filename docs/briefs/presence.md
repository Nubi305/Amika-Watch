# Task: presence (branch claude/v15-presence)

On the user's Mac her reply takes about 8 s to start (gemma3:4b on an Intel CPU, measured on a runner). Eight silent
seconds do not feel like someone is there. Make the wait feel attended: within half a second of his message she
reacts, in her own voice, without pretending to have answered.

## What to build

1. A small fixed set of acknowledgments ("Mm.", "Okay.", "Let me think.", a soft breath in, a short hum; no words
   that answer anything), made ahead of time in her own voice as clips, the way the hourly clips are made and served
   (docs/VOICE.md, docs/HOURLY.md; docs/DECISIONS.md D-69 says her own voice is for lines made ahead of time).
   The Bridge lists them with hashes; the iPhone keeps them and hands the Watch its copies, like the hourly clips.
2. The rule that picks one, or none, in AmikaCore (plain logic, tested on Linux), from what the device knows at
   that instant, before any network: a question or a statement, how long he spoke, what she used last (never the
   same twice running), and how fast her replies have been lately (no acknowledgment when her first words have
   been arriving within about 1.5 s: Apple Silicon and Lite do not need it).
3. Never an acknowledgment: when the phrase backstop (AmikaCore CrisisBackstop.matches) flags his words (a
   cheerful "Okay." before a crisis card is wrong; stay silent, show she is listening); in quiet hours or Haptics
   Only; when replies are not spoken (D-57: only the device that will speak the reply plays it); when he stopped
   her; when Always Listening would hear her own clip as speech (use the same deafness rule as her other audio,
   D-56).
4. Her face while she waits: the thinking look is there (AliveDirector); add a visible "I heard you" beat when the
   clip plays (a nod or a blink, in the director, tested), and let her stay in motion through the wait.
5. Her streamed reply must start cleanly after it: no overlap, no cut-off clip (wait for the clip's end or fade it
   in under 150 ms when her first audio arrives).
6. A switch in Settings, on by default, with a line that says what it is.

## Files you own

New: AmikaCore/Sources/AmikaCore/Presence.swift and its tests, amika-watch-bridge/bridge/presence.py and its
tests, the app wiring in new files where possible. In shared files (PhoneModel.swift, WatchViewModel.swift,
StreamingRelay.swift) add calls only, never rewrite a region (F-voice-02).

## How it is checked

- AmikaCore tests for every rule in 2 and 3, including "never when the backstop matches" with the crisis vectors.
- Bridge tests for the clip list and hashes; Delete All removes the clips on every device.
- Time from the end of his message to her first sound, in the talk loop's lab (docs/LAB.md, docs/PERF.md), with
  and without presence: the number that counts. Not measured on devices: say so.
- AmikaCore `swift test`, Bridge pytest, `.github/scripts` pytest, bandit, lint_isolation.py, `swiftc -parse` on app
  files touched.
