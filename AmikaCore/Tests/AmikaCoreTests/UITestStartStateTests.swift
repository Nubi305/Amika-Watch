import Foundation
import Testing
@testable import AmikaCore

@Suite("UI tests' named starting states (-AmikaStartState)")
struct UITestStartStateTests {
    @Test func readsTheNameAfterTheArgument() {
        #expect(UITestStartState.named(in: ["-AmikaUITest", "-AmikaStartState", "lite"]) == .lite)
        #expect(UITestStartState.named(in: ["-AmikaStartState", "mindReady", "-UIPreferredContentSizeCategoryName", "x"]) == .mindReady)
        #expect(UITestStartState.named(in: ["-AmikaStartState", "plain"]) == .plain)
    }

    @Test func noArgumentNoNameOrAnUnknownNameIsNoState() {
        #expect(UITestStartState.named(in: []) == nil)
        #expect(UITestStartState.named(in: ["-AmikaStartState"]) == nil)
        #expect(UITestStartState.named(in: ["-AmikaStartState", "Lite"]) == nil)
        #expect(UITestStartState.named(in: ["-AmikaStartStates", "lite"]) == nil)
    }

    @Test func liteIsAFirstRunFinishedLiveWithLaterAndJustThisIPhone() throws {
        let flow = try #require(UITestStartState.lite.savedFlow)
        #expect(flow.step == .done)
        #expect(flow.mode == .live)
        #expect(flow.endsLive)
        #expect(flow.mindChoice == .later)
        #expect(flow.macChoice == .phoneOnly)
        #expect(!UITestStartState.lite.mindPresent)
    }

    @Test func mindReadyIsAFirstRunFinishedLiveWithHerMindChosenAndPresent() throws {
        let flow = try #require(UITestStartState.mindReady.savedFlow)
        #expect(flow.step == .done)
        #expect(flow.mode == .live)
        #expect(flow.mindChoice == .download)
        #expect(flow.macChoice == .phoneOnly)
        #expect(UITestStartState.mindReady.mindPresent)
    }

    @Test func plainSavesNoFirstRun() {
        #expect(UITestStartState.plain.savedFlow == nil)
        #expect(!UITestStartState.plain.mindPresent)
    }

    @Test func aSavedStateSurvivesTheAppsOwnEncoding() throws {
        for state in UITestStartState.allCases {
            guard let flow = state.savedFlow else { continue }
            let back = try JSONDecoder().decode(OnboardingFlow.self, from: JSONEncoder().encode(flow))
            #expect(back == flow, "\(state)")
        }
    }
}
