import Foundation
import Testing
@testable import AmikaCore

/// The lead's decision on Chat: follow at the newest line, stay put once they scrolled up, their Send comes back.
@Suite("Chat follows the newest line, and stays where they scrolled")
struct ChatFollowingTests {
    /// The rules behind a reference, so #expect can call them (a mutating call on a value does not compile there).
    private final class Chat {
        private var rules = ChatFollowing()
        var following: Bool { rules.following }
        func saw(_ spot: ChatFollowing.Spot) -> Bool { rules.saw(spot) }
        func moved(by mover: ChatFollowing.Mover) { rules.moved(by: mover) }
        func newLine(fromThem: Bool) -> Bool { rules.newLine(fromThem: fromThem) }
        func goToNewest() { rules.goToNewest() }
        func showCard() { rules.showCard() }
        func cardIsShown() { rules.cardIsShown() }
    }

    /// A 600 pt window whose bottom is `above` points over the end of `height` points of chat.
    private func spot(_ height: Double, above: Double = 0, room: Double = 600) -> ChatFollowing.Spot {
        ChatFollowing.Spot(visibleBottom: height - above, contentHeight: height, room: room)
    }

    private func scrolledUp() -> Chat {
        let chat = Chat()
        _ = chat.saw(spot(2_000))
        chat.moved(by: .finger)
        _ = chat.saw(spot(2_000, above: 300))
        chat.moved(by: .none)
        return chat
    }

    @Test func atTheNewestLineItFollowsNewLinesAndHerWords() {
        let chat = Chat()
        #expect(!chat.saw(spot(2_000)))
        #expect(chat.newLine(fromThem: false))
        // Her words wrap onto a new line: the chat is taller and its end is below the screen.
        #expect(chat.saw(spot(2_022, above: 22)))
        #expect(!chat.saw(spot(2_022)), "there: nothing to scroll")
        // The keyboard takes room.
        #expect(chat.saw(spot(2_022, above: 300, room: 300)))
        #expect(chat.following)
    }

    /// Tokens that change no height ask for nothing.
    @Test func wordsOnTheSameLineScrollNothing() {
        let chat = Chat()
        _ = chat.saw(spot(2_000, above: 22))
        #expect(!chat.saw(spot(2_000.2, above: 22)))
    }

    @Test func scrolledUpItStaysPutWhateverComes() {
        let chat = scrolledUp()
        #expect(!chat.following)
        #expect(!chat.newLine(fromThem: false))
        for height in stride(from: 2_022.0, through: 2_400, by: 22) {
            #expect(!chat.saw(spot(height, above: height - 1_700)))
        }
        #expect(!chat.saw(spot(2_400, above: 1_000, room: 300)))
        #expect(!chat.following)
    }

    /// Her words keep coming while they drag: the drag wins, even when the end was already below the screen.
    @Test func aDragWhileHerWordsStreamIsNeverPulledBack() {
        let chat = Chat()
        _ = chat.saw(spot(2_000))
        #expect(chat.saw(spot(2_022, above: 22)))
        chat.moved(by: .finger)
        #expect(!chat.saw(spot(2_044, above: 90)))
        chat.moved(by: .none)
        #expect(!chat.saw(spot(2_066, above: 112)))
        #expect(!chat.following)
    }

    @Test func aSmallScrollUpOfOneLineIsKept() {
        let chat = Chat()
        _ = chat.saw(spot(2_000))
        chat.moved(by: .finger)
        _ = chat.saw(spot(2_000, above: 20))
        chat.moved(by: .none)
        #expect(!chat.following && !chat.newLine(fromThem: false))
    }

    @Test func theirSendTheWayBackAndScrollingDownAllFollowAgain() {
        let sent = scrolledUp()
        #expect(sent.newLine(fromThem: true) && sent.following)
        #expect(sent.saw(spot(2_100, above: 400)))

        let tapped = scrolledUp()
        tapped.goToNewest()
        #expect(tapped.following && tapped.saw(spot(2_022, above: 322)))

        let back = scrolledUp()
        back.moved(by: .finger)
        _ = back.saw(spot(2_000))
        back.moved(by: .none)
        #expect(back.following)
    }

    /// Sent while their scroll still glides: its last frames do not undo the Send.
    @Test func aSendDuringAGlideStillGoesToTheNewestLine() {
        let chat = scrolledUp()
        chat.moved(by: .finger)
        #expect(chat.newLine(fromThem: true))
        #expect(chat.saw(spot(2_060, above: 360)))
        chat.moved(by: .none)
        #expect(chat.following)
    }

    /// The crisis card's numbers stay on screen: growth under them pulls nothing, and only a move of theirs lets go.
    @Test func theCrisisCardIsHeld() {
        let chat = Chat()
        _ = chat.saw(spot(2_000))
        chat.showCard()
        #expect(!chat.saw(spot(2_900, above: 900)))
        #expect(!chat.saw(spot(2_900, above: 500)))
        chat.cardIsShown()
        #expect(!chat.following)
        #expect(!chat.saw(spot(2_950, above: 550)))
        #expect(chat.newLine(fromThem: true))
    }

    /// A tap on the status bar (or VoiceOver) scrolls away; iOS making room for the keyboard does not.
    @Test func anAnimatedScrollIsTheirsUnlessTheRoomChanged() {
        let tapped = Chat()
        _ = tapped.saw(spot(2_000))
        tapped.moved(by: .other)
        _ = tapped.saw(spot(2_000, above: 1_000))
        tapped.moved(by: .none)
        #expect(!tapped.following)

        let keyboard = Chat()
        _ = keyboard.saw(spot(2_000))
        keyboard.moved(by: .other)
        #expect(keyboard.saw(spot(2_000, above: 150, room: 450)))
        #expect(keyboard.saw(spot(2_000, above: 300, room: 300)))
        keyboard.moved(by: .none)
        #expect(keyboard.following)
    }
}
