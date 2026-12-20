import Foundation
import Testing
@testable import AmikaCore

// everywhere (docs/briefs/everywhere.md): the rules her surfaces on the iPhone and the Watch follow. Every clock is
// fixed (New York); made-up lines and events only.

@Suite("everywhere step 1: her messages look like her")
struct HerMessageTests {
    @Test func herLinesAndRecapsAreHerMessagesTheirRemindersAreNot() {
        #expect(HerMessage.isHers(identifier: SpeaksFirstPlan.identifierPrefix + "morning-20261221"))
        #expect(HerMessage.isHers(identifier: SpeaksFirstPlan.identifierPrefix + "checkin-1"))
        #expect(HerMessage.isHers(identifier: RecapKind.identifierPrefix + "evening-1798000000"))
        #expect(!HerMessage.isHers(identifier: "amika-reminder-b1"))
        #expect(!HerMessage.isHers(identifier: AlertNotificationContent.identifierPrefix + "a1"))
        #expect(!HerMessage.isHers(identifier: "amika-hourly-9"))
    }

    @Test func oneThreadForEverythingSheSaysFirst() {
        #expect(HerMessage.threadIdentifier == SpeaksFirstPlan.threadIdentifier)
        #expect(HerMessage.conversationIdentifier == HerMessage.threadIdentifier)
    }

    @Test func theRecapsIdentifierUsesItsPrefix() {
        let at = Date(timeIntervalSince1970: 1_798_000_000)
        let item = ProactiveItem.recap(.evening, text: "A made-up recap.", at: at)
        #expect(item.id.hasPrefix(RecapKind.identifierPrefix))
        #expect(HerMessage.isHers(identifier: item.id))
    }

    @Test func herFaceComesFromThePackOrTheStandInAndPlainWithoutTheEntitlement() {
        #expect(HerMessage.style(entitled: true, packFace: true) == .communication(.pack))
        #expect(HerMessage.style(entitled: true, packFace: false) == .communication(.standIn))
        #expect(HerMessage.style(entitled: false, packFace: true) == .plain)
        #expect(HerMessage.style(entitled: false, packFace: false) == .plain)
    }

    @Test func replyingToHerGoesThroughTheTurnDoorAsATalk() {
        let route = NotificationRouter.route(category: NotificationCatalog.first, action: NotificationCatalog.answerHer,
                                             userInfo: [:], text: "  a made-up answer ")
        #expect(route == .talk(text: "a made-up answer"))
    }

    @Test func theSetupLinesSayWhatEachMissingPieceWouldAdd() {
        let none = EverywhereSetup.lines(appGroupShared: false, communicationEntitled: false)
        #expect(none == [EverywhereSetup.appGroupMissing, EverywhereSetup.communicationMissing])
        let both = EverywhereSetup.lines(appGroupShared: true, communicationEntitled: true)
        #expect(both == [EverywhereSetup.appGroupPresent, EverywhereSetup.communicationPresent])
        #expect(EverywhereSetup.lines(appGroupShared: nil, communicationEntitled: false) == [EverywhereSetup.communicationMissing])
        for line in none + both { #expect(!line.contains("group.") && !line.contains("TEAM")) }
    }

    @Test func theAppGroupLineFollowsTheDeviceDaysFlags() {
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: false, suffix: nil, container: nil, widgetSameGroup: nil)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: false, widgetSameGroup: true)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: false)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: nil)) == nil)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: true)) == true)
    }
}
