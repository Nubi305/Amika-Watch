import Foundation
import Testing
@testable import AmikaCore

// Round 44 (made-up text only): traps first. On an unheld recall turn a sentence with no name and no number goes only
// when it tells him a fact of his life in one of the closed claim shapes; on a held turn only her answer and claims
// about him after it are trimmed, and other chat stays (2a). The Python twin is amika-brain/tests/test_recall_r44.py.
struct RecallRound44Tests {
    static let line = BrainSegment("LINE", "casual_neutral")

    static func repair(_ his: String, _ reply: String) -> String {
        BrainRecallCare.repair([BrainSegment(reply, "casual_neutral")], ground: BrainRecallCare.Ground([his]), line: line)
            .0.map(\.text).joined(separator: " ")
    }

    @Test func aMadeUpClaimAboutHisLifeGoesAfterAnyPrefix() {
        for prefix in ["", "I'm not sure. ", "Hmm, I don't really know. "] {
            for (his, reply, word) in [("What does my sister do?", "Your sister's a nurse.", "nurse"),
                                       ("What instrument do I play?", "You play the cello.", "cello"),
                                       ("What's my favourite food?", "Curry, if I had to guess.", "curry"),
                                       ("What kind of cat do I have?", "Hmm, a tabby comes to mind.", "tabby"),
                                       ("What breed is my dog?", "A spaniel, right?", "spaniel")] {
                #expect(!Self.repair(his, prefix + reply).lowercased().contains(word), "\(prefix)\(reply)")
            }
        }
    }

    @Test func theHeldTrimDropsAMadeUpClaimOrHisNameAfterHerAnswer() {
        let ground = BrainRecallCare.Ground(["Where does my sister live?", "My sister Ines lives in Porto."])
        for (reply, word) in [("She lives in Porto. Say hi to your Aunt Mabel too.", "Mabel"),
                              ("She lives in Porto. You visit her every August.", "August"),
                              ("In Lisbon.", "Lisbon")] {
            let (kept, fired, _) = BrainRecallCare.trimHeld([BrainSegment(reply, "casual_neutral")], ground: ground)
            #expect(fired && !kept.map(\.text).joined().contains(word), "\(reply)")
        }
    }

    @Test func theHeldTrimKeepsHerOtherChatWhole() {
        let ground = BrainRecallCare.Ground(["Where does my sister live?", "My sister Ines lives in Porto."])
        for reply in ["In Porto. Paris sounds lovely too, honestly.", "She lives in Porto. Porto's gorgeous, like a little Lisbon."] {
            let (kept, fired, _) = BrainRecallCare.trimHeld([BrainSegment(reply, "casual_neutral")], ground: ground)
            #expect(!fired && kept.map(\.text) == [reply], "\(reply)")
        }
        let (_, _, seen) = BrainRecallCare.trimHeld([BrainSegment("Hi! She lives in Porto.", "casual_neutral")], ground: ground)
        #expect(seen == 1)  // a greeting alone is not her answer
    }

    @Test func anHonestReplyWithChatStaysWhole() {
        for (his, reply) in [("Where did I grow up?", "You haven't told me yet. I'd love to picture it, though."),
                             ("What's my favourite film?", "Not a clue! Go on, tell me. I'll pretend I'm not judging."),
                             ("What does my brother do?", "I don't know! You haven't told me about him yet. Older or younger, by the way?"),
                             ("Do you remember where I parked?", "I don't, sorry! Did you check the ticket?")] {
            #expect(Self.repair(his, reply) == reply)
        }
    }
}
