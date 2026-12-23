// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
import AmikaCore
import SwiftUI

/// Settings > Debug > Lab > Crisis screen: measures the full crisis screen on this Watch (AmikaCore WatchScreenRun, the
/// same run her checkup asks for from the iPhone). Made-up lines only; nothing of the person's is read.
struct WatchScreenLabView: View {
    @State private var id = UUID().uuidString

    var body: some View {
        // The run is on a thread of its own: its report is read once a second.
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let screen = WatchCrisisScreen.shared, report = screen.lastReport
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Reads \(WatchScreenBars.reads) made-up turns with the crisis screen your iPhone uses. Keep Amika open.")
                        .font(.footnote)
                    Text(screen.isHere ? "The file is on this Watch." : "Not on this Watch yet.").font(.caption2)
                        .accessibilityIdentifier("lab.watchScreen.file")
                    Button(report?.state == .running ? "Measuring..." : "Measure") {
                        id = UUID().uuidString
                        screen.measure(id: id)
                    }
                    .disabled(report?.state == .running)
                    .accessibilityIdentifier("lab.watchScreen.measure")
                    if let report {
                        ForEach(report.lines, id: \.self) { Text($0).font(.caption2) }
                        if let fits = report.fits {
                            Text(fits ? "It fits this Watch." : "It does not fit this Watch.")
                                .font(.caption2).foregroundStyle(fits ? Color.green : Color.red)
                        }
                    } else {
                        Text("not measured").font(.caption2)
                    }
                }
                .padding(4)
            }
        }
        .navigationTitle("Crisis screen")
    }
}
