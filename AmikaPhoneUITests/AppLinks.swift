// Runs on the macOS CI runner (.github/workflows/ci.yml, compile.yml probes); not compiled in the Linux container.
import XCTest

/// Opening an amika:// link in a UI test. XCUIApplication.open(URL) starts a NEW app process with the same launch
/// arguments: Compile 49037406572 printed a new pid at every link it opened, with no crash report and no end in the
/// simulator's log. A test that opens a link over a state it built (a sheet up, the keyboard up, text typed) would
/// then measure a fresh app, not that state: rounds 51 and 54 of ways-in read "Done takes the sheet" from exactly that.
/// So a link goes through the system with the app left running, as a tap on a link elsewhere opens it (`open`), and
/// the test asserts the process is the same afterwards (`sameProcess`). A test that means to start the app by a link
/// says so (`openStartingANewProcess`) and asserts the process changed. .github/scripts/lint_ui_links.py fails on any
/// other `.open` in the UI-test folders (an allow-list: this type, XCUIDevice.shared.system and the screen helpers),
/// and on an AppLinks open with no process check after it in the same function.
enum AppLinks {
    /// Through the system, the app left running.
    static func open(_ link: String) {
        XCUIDevice.shared.system.open(URL(string: link)!)
    }

    /// XCUIApplication.open: the app is started again in a new process (or started, when it is not running).
    static func openStartingANewProcess(_ app: XCUIApplication, _ link: String) {
        app.open(URL(string: link)!)
    }

    /// The app's process id, from its description ("Application, 0x..., pid: 123, label: ...").
    static func pid(_ app: XCUIApplication) -> String {
        let line = app.debugDescription.components(separatedBy: "\n").first { $0.contains("pid: ") } ?? ""
        return line.components(separatedBy: "pid: ").dropFirst().first?.components(separatedBy: ",").first ?? "?"
    }

    /// The same process as `started`: a new one means the app ended (a crash, or the harness) and started again.
    /// An unread pid ("?", no "pid: " in the description) fails: "?" == "?" would pass with nothing compared.
    static func sameProcess(_ app: XCUIApplication, _ started: String, _ name: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        let now = pid(app)
        print("MEASURE links process \(name) before=\(started) now=\(now) same=\(now == started)")
        read(started, now, name, file: file, line: line)
        XCTAssertEqual(now, started, "the app was started again (a new process) at \(name)", file: file, line: line)
    }

    /// A new process since `started`: for a test whose point is a link that starts the app.
    static func newProcess(_ app: XCUIApplication, _ started: String, _ name: String,
                           file: StaticString = #filePath, line: UInt = #line) {
        let now = pid(app)
        print("MEASURE links process \(name) before=\(started) now=\(now) same=\(now == started)")
        read(started, now, name, file: file, line: line)
        XCTAssertNotEqual(now, started, "the link did not start a new process at \(name)", file: file, line: line)
    }

    private static func read(_ started: String, _ now: String, _ name: String, file: StaticString, line: UInt) {
        XCTAssertNotEqual(started, "?", "no process id was read before \(name)", file: file, line: line)
        XCTAssertNotEqual(now, "?", "no process id was read at \(name)", file: file, line: line)
    }
}
