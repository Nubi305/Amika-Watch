// Amika Lab: alive Amika's frame interval and CPU (D-27, docs/LAB.md "Alive Amika"). She talks for 10 s on a muted
// synthetic voice (AliveLabRun.testVoice) with lip-sync; every drawn frame and the process CPU time are recorded.
import Darwin
import SwiftUI
import AmikaCore

struct AliveLabRunner: View {
    let device: LabDevice
    var size: CGFloat = 120
    let done: @MainActor ([LabResult]) -> Void

    @State private var running = false
    @State private var box = AliveDirectorBox()

    var body: some View {
        VStack(spacing: 6) {
            if running {
                AmikaAvatar(state: .talking, size: size, box: box)
                Text("Measuring for \(Int(AliveLabRun.duration)) s...").font(.caption2)
            } else {
                Button("Run") { start() }
                    .accessibilityIdentifier("aliveLabRun")
            }
        }
    }

    private func start() {
        let recorder = AliveLabRecorder(device: device)
        let mouth = VoiceMouth.shared
        mouth.stop()
        mouth.begin(nod: false)  // the Lab measures her mouth and frame rate: no nod in the run
        mouth.append(AliveLabRun.testVoice())
        mouth.finish()
        let clock = ContinuousClock()
        let wallStart = clock.now
        let cpuStart = Self.cpuSeconds()
        mouth.playing(since: Date())
        box.onFrame = { t in recorder.run.frame(at: t) }
        running = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AliveLabRun.duration))
            let elapsed = clock.now - wallStart
            let wall = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            let cpuEnd = Self.cpuSeconds()
            let cpu: Double? = if let cpuStart, let cpuEnd { cpuEnd - cpuStart } else { nil }
            box.onFrame = nil
            mouth.stop()
            running = false
            done(recorder.run.results(cpuSeconds: cpu, wallSeconds: wall, at: Date().timeIntervalSince1970))
        }
    }

    /// User + system CPU time of this process (getrusage), seconds.
    static func cpuSeconds() -> Double? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return nil }
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}

@MainActor
final class AliveLabRecorder {
    var run: AliveLabRun

    init(device: LabDevice) { run = AliveLabRun(device: device) }
}
