// bar-fix step 1 (docs/briefs/bar-fix.md): why her mind's download never moves on the simulator. Three transfers of the
// same pinned file, printed every 5 s: a default session, a background session, and a background session with
// the app's own Wi-Fi-only rules. Byte counts and error codes only. Not part of the app.
import Foundation
import Network
import UIKit

setvbuf(stdout, nil, _IOLBF, 0)

final class Transfer: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let name: String
    let lock = NSLock()
    var bytes: Int64 = 0
    var callbacks = 0
    var ended = "running"
    var session: URLSession!

    init(_ name: String, _ configuration: URLSessionConfiguration, _ url: URL) {
        self.name = name
        super.init()
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        session.downloadTask(with: url).resume()
        let asked = Date()
        session.getAllTasks { tasks in
            print("BARPROBE \(name) getAllTasks answered tasks=\(tasks.count) after=\(String(format: "%.2f", Date().timeIntervalSince(asked)))s")
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        lock.withLock { bytes = totalBytesWritten; callbacks += 1 }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        lock.withLock { ended = "finished" }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error as NSError? else { return }
        lock.withLock { ended = "error \(error.domain) \(error.code)" }
    }
    func urlSession(_ session: URLSession, taskIsWaitingForConnectivity task: URLSessionTask) {
        print("BARPROBE \(name) waiting for connectivity")
    }
    var line: String { lock.withLock { "\(name)=\(bytes / 1_000_000)MB/\(callbacks)cb/\(ended)" } }
}

let url = URL(string: CommandLine.arguments.last ?? "")!
let monitor = NWPathMonitor()
monitor.pathUpdateHandler = { print("BARPROBE path \($0.status) expensive=\($0.isExpensive) constrained=\($0.isConstrained)") }
monitor.start(queue: DispatchQueue(label: "path"))

let plain = URLSessionConfiguration.background(withIdentifier: "bar.background")
plain.isDiscretionary = false
let wifi = URLSessionConfiguration.background(withIdentifier: "bar.wifi")
wifi.isDiscretionary = false
wifi.sessionSendsLaunchEvents = true
wifi.allowsCellularAccess = false
wifi.allowsExpensiveNetworkAccess = false
wifi.allowsConstrainedNetworkAccess = false
wifi.urlCache = nil
let all = [Transfer("default", .ephemeral, url), Transfer("background", plain, url), Transfer("wifi-background", wifi, url)]

var ticks = 0
Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
    ticks += 1
    print("BARPROBE t=\(ticks * 5)s " + all.map(\.line).joined(separator: " "))
    if ticks >= 12 { exit(0) }
}
final class Delegate: UIResponder, UIApplicationDelegate {}
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(Delegate.self))
