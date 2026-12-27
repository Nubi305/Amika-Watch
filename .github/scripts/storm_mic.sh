#!/usr/bin/env bash
# crash-storm: can a program that is not Amika hear the loopback on these simulators? The proof storm_bar.py asks for before it
# says a Watch microphone that never started is the simulator's fault (release-qa, 2026-12-23: the app's own audio errors are not
# one, a broken audio session of the app's gives the same words).
#   storm_mic.sh IPHONE_UDID WATCH_UDID      while storm_voice.sh plays the clip, and with no app holding the microphone
# One small program, built for each simulator from the same source and started with simctl spawn, takes the input for 10 s:
#   STORM-MICCONTROL where=iphone permission=granted rate=48000 started=true frames=480000 peak=0.745 error=none
#   STORM-MICCONTROL where=watch permission=granted rate=0 started=false frames=0 peak=0.000 error=no-input-format
# The iPhone's line is the control of the control: a program that cannot hear there either proves nothing about the Watch.
# Made-up words only (storm_voice.sh); it keeps no sound. Exits 0: a control that did not run excuses nothing.
set -u
DIR="$(mktemp -d)"; ID=storm.miccontrol
trap 'rm -rf "$DIR"' EXIT
cat > "$DIR/main.swift" <<'SWIFT'
import AVFoundation

final class Heard: @unchecked Sendable { var frames = 0; var peak: Float = 0 }

let heard = Heard()
let session = AVAudioSession.sharedInstance()
var rate = 0.0, started = false, why = "none"
let engine = AVAudioEngine()
do {
    try session.setCategory(.playAndRecord, mode: .default)
    try session.setActive(true)
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    rate = format.sampleRate
    if rate > 0, format.channelCount > 0 {
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
            heard.frames += Int(buffer.frameLength)
            guard let samples = buffer.floatChannelData?[0] else { return }
            for i in 0..<Int(buffer.frameLength) { heard.peak = max(heard.peak, abs(samples[i])) }
        }
        engine.prepare()
        try engine.start()
        started = true
        RunLoop.current.run(until: Date().addingTimeInterval(10))
        engine.stop()
    } else {
        why = "no-input-format"
    }
} catch {
    why = "\((error as NSError).domain)/\((error as NSError).code)".replacingOccurrences(of: " ", with: "-")
}
let permission = switch AVAudioApplication.shared.recordPermission { case .granted: "granted"; case .denied: "denied"; default: "undetermined" }
print("STORM-MICCONTROL where=\(CommandLine.arguments[1]) permission=\(permission) rate=\(Int(rate)) started=\(started) "
      + "frames=\(heard.frames) peak=\(String(format: "%.3f", heard.peak)) error=\(why)")
SWIFT
cat > "$DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>$ID</string><key>CFBundleName</key><string>$ID</string>
<key>NSMicrophoneUsageDescription</key><string>Checks that this simulator has a microphone.</string></dict></plist>
PLIST

hear() {  # WHERE UDID SDK TARGET
  local out
  if ! xcrun --sdk "$3" swiftc -swift-version 5 -target "$4" "$DIR/main.swift" -o "$DIR/$1" \
      -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$DIR/Info.plist" > "$DIR/$1.log" 2>&1; then
    echo "STORM-MICCONTROL-NONE where=$1: did not build: $(grep -m1 -o 'error: .*' "$DIR/$1.log" | cut -c1-160)"; return
  fi
  codesign -s - -f "$DIR/$1" > /dev/null 2>&1
  xcrun simctl privacy "$2" grant microphone "$ID" > /dev/null 2>&1 || echo "STORM-MICCONTROL-NOTE where=$1: microphone not granted by simctl"
  # At most 60 s: a simulator that does not answer must not take the next case's time.
  out=$(perl -e 'alarm 60; exec @ARGV' xcrun simctl spawn "$2" "$DIR/$1" "$1" 2>/dev/null | grep '^STORM-MICCONTROL ')
  echo "${out:-STORM-MICCONTROL-NONE where=$1: it ended without a line}"
}

hear iphone "$1" iphonesimulator arm64-apple-ios18.0-simulator
hear watch "$2" watchsimulator arm64-apple-watchos11.0-simulator
exit 0
