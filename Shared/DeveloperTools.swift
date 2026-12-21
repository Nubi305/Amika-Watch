// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// store-ready step 2 (HIG 3): the Lab, Debug Info and debug counters are developer tools. They are compiled in only
// when the build setting AMIKA_DEVELOPER_TOOLS is YES (project.yml turns it into the Swift condition of the same
// name): YES for Debug, sideloads and TestFlight builds; NO for an App Store build (testflight.yml's `store_build`).
// Where they are compiled in, they show only under About > Developer once the person turns the Developer tools
// switch on; it is off by default. Every view that reaches a tool does so inside `#if AMIKA_DEVELOPER_TOOLS`
// (lint_store_build.py fails the gate otherwise).
import Foundation

enum DeveloperTools {
    /// The switch's UserDefaults key. A UI test that needs the tools passes `-amika.developerTools YES` (the argument
    /// domain: read for that launch only, never written).
    static let defaultsKey = "amika.developerTools"
    /// The switch's label and the footer under it.
    static let switchTitle = "Developer tools"
    static let footer = "Measurements and diagnostics for testing builds. Off by default; not in the App Store version."

    #if AMIKA_DEVELOPER_TOOLS
    static let compiledIn = true
    #else
    static let compiledIn = false
    #endif

    /// UI tests (`-AmikaUITestDeveloperReset`): the switch as a first install has it, off, whatever a test before
    /// this one left. Called first in each app's init.
    static func resetForUITests(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains("-AmikaUITestDeveloperReset") else { return }
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
