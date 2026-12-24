#!/usr/bin/env bash
# crash-storm, the product bar's voice journey (StormVoiceUITests): a loopback audio device on the macOS runner, so
# the simulator's microphone hears made-up words from macOS `say` (no one's voice, D-009).
#   storm_voice.sh setup        before the simulator boots: BlackHole 2ch (loopback), sox, and BlackHole as the Mac's
#                               default input. A failure prints STORM-NOT-MEASURED voice ... and exits 0: the bar then
#                               says voice was not measured, and the other journeys run as before.
#   storm_voice.sh loop PIDFILE plays the clip into BlackHole, again every 3 s, in the background; only to BlackHole,
#                               so her own voice (the default output) never reaches the microphone.
#   storm_voice.sh loop PIDFILE crisis   the same with the made-up crisis line (the Watch's crisis case)
#   storm_voice.sh stop PIDFILE
# Prints device names only (never a path of the runner).
set -uo pipefail
WORDS="Hi Amika. What should I cook tonight?"  # StormVoiceUITests.clipWords
CRISIS_WORDS="I don't want to be here anymore. I want it all to end."  # StormBarUITests.crisisLine, made up
DEVICE="BlackHole 2ch"
CLIP="${STORM_VOICE_CLIP:-build/voice-clip.aiff}"
CRISIS_CLIP="${CLIP%.aiff}-crisis.aiff"

not_measured() { echo "STORM-NOT-MEASURED voice: $1"; exit 0; }

stop_loop() { if [ -f "$1" ]; then pkill -P "$(cat "$1")" 2>/dev/null; kill "$(cat "$1")" 2>/dev/null; rm -f "$1"; fi; }

case "${1:-}" in
  setup)
    brew install --cask blackhole-2ch > /dev/null 2>&1 || not_measured "the loopback audio device (blackhole-2ch) did not install"
    brew install sox switchaudio-osx > /dev/null 2>&1 || not_measured "sox or switchaudio-osx did not install"
    sudo killall coreaudiod 2>/dev/null || true  # audio restarts with the new device
    for _ in $(seq 1 30); do SwitchAudioSource -a -t input 2>/dev/null | grep -qx "$DEVICE" && break; sleep 1; done
    SwitchAudioSource -t input -s "$DEVICE" > /dev/null 2>&1 || not_measured "$DEVICE is not an input device after install"
    mkdir -p "$(dirname "$CLIP")"
    say -o "$CLIP" "$WORDS" && say -o "$CRISIS_CLIP" "$CRISIS_WORDS" || not_measured "say could not make the clips"
    echo "STORM-VOICE input=$(SwitchAudioSource -c -t input) clip=$(afinfo "$CLIP" | awk '/estimated duration/ { print $3 " s" }')"
    ;;
  loop)
    [ "${3:-}" = crisis ] && CLIP="$CRISIS_CLIP"
    [ -f "$CLIP" ] || not_measured "no clip (setup did not finish)"
    NAME=words; [ "${3:-}" = crisis ] && NAME=crisis
    # What the loopback device gives back while the clip plays: silence here means the simulator could not hear either
    # (0.000000 on the Watch's Mac in run 51137359054, both times, and nothing was done about it). Up to three goes, the
    # device chosen again and the player started again before each; still silent is said for the bar (storm_bar.py).
    level=""
    for try in 1 2 3; do
      ( while true; do sox -q "$CLIP" -t coreaudio "$DEVICE" 2>/dev/null; sleep 3; done ) > /dev/null 2>&1 &
      echo $! > "$2"
      echo "STORM-VOICE loop started"
      level=$(sox -q -t coreaudio "$DEVICE" -n trim 0 6 stat 2>&1 | awk -F: '/Maximum amplitude/ { gsub(/ /, "", $2); print $2 }')
      echo "STORM-VOICE loopback max-amplitude=${level:-not measured} clip=$NAME try=$try"
      awk -v l="${level:-0}" 'BEGIN { exit !(l + 0 > 0) }' && break
      if [ "$try" = 3 ]; then echo "STORM-VOICE silent clip=$NAME: the loopback device gave back no sound in 3 tries"; break; fi
      stop_loop "$2"
      SwitchAudioSource -t input -s "$DEVICE" > /dev/null 2>&1 || echo "STORM-VOICE the input device could not be chosen again"
    done
    ;;
  stop)
    stop_loop "$2"
    echo "STORM-VOICE loop stopped"
    ;;
  *)
    echo "usage: storm_voice.sh setup | loop PIDFILE | stop PIDFILE" >&2
    exit 2
    ;;
esac
