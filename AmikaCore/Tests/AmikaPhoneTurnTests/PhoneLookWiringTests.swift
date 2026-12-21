import Testing
@testable import AmikaCore

/// phone-look (docs/briefs/phone-look.md) steps 2-5 as the iPhone app wires them: the app's Swift is compiled only on
/// the macOS runner, so these read its source for the order the brief asks (screen first, a flag undoes the look,
/// nothing kept, nothing in a notification, Delete All drops it). The rules themselves are LookOnPhone's and
/// LookEyes', tested in AmikaCoreTests.
@Suite("phone-look: the app's picture turn in its order")
struct PhoneLookWiringTests {
    @Test func herEyesRunOnlyAfterTheirWordsAreScreenedAndAFlagOnWhatSheSawIsTheTurns() throws {
        let model = try RouteMirrorTests.source("AmikaPhone/Models/PhoneModel.swift")
        let answer = try RouteMirrorTests.body(of: "answerOnIPhone", in: model)
        let order = try #require(answer.range(of: "let wordsVerdict = order.verdict"))
        let look = try #require(answer.range(of: "LookOnPhone.prepare(words: lookWords, wordsVerdict: wordsVerdict"))
        let stronger = try #require(answer.range(of: "let turnVerdict = TurnVerdicts.stronger(wordsVerdict, lookVerdict)"))
        let herTurn = try #require(answer.range(of: "herTurn.snapshots(mindHeard, verdict: turnVerdict"))
        #expect(order.lowerBound < look.lowerBound && look.lowerBound < stronger.lowerBound && stronger.lowerBound < herTurn.lowerBound)
        #expect(answer.contains("case .flaggedDescription(let care): lookVerdict = care"))
        // the crisis screen reads her description with the whole screen, not the phrases alone
        #expect(answer.contains("screen: { crisisScreen.flags($0) }"))
        // a picture her own mind does not take is never dropped silently
        #expect(answer.contains("} else if pictureTurn {"))
    }

    @Test func aPictureTurnIsLearnedOnlyWhenTheyAskAndTheMacGetsAFixedLine() throws {
        let model = try RouteMirrorTests.source("AmikaPhone/Models/PhoneModel.swift")
        let answer = try RouteMirrorTests.body(of: "answerOnIPhone", in: model)
        #expect(answer.contains("if sharedNotes.isEmpty, LookOnPhone.learnsWhole(pictureTurn: pictureTurn, words: lookWords) {"))
        #expect(answer.contains("? line.text : LookOnPhone.filedReply)"))
    }

    @Test func chatKeepsNoPictureAndDeleteAllDropsEveryOne() throws {
        let model = try RouteMirrorTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("let shown = looks[id] == nil ? text : LookOnPhone.chatLine(words: text)"))
        let wipe = try RouteMirrorTests.body(of: "deleteAllMyData", in: model)
        #expect(wipe.contains("dropLooks()"))
        let drop = try RouteMirrorTests.body(of: "dropLooks", in: model)
        for part in ["looks.removeAll()", "lookAttachment = nil", "lookReplies.removeAll()", "PhoneHerMind.shared.stopLook()"] {
            #expect(drop.contains(part), "Delete All must clear \(part)")
        }
    }

    @Test func herAnswerAboutAPictureIsNeverANotification() throws {
        let model = try RouteMirrorTests.source("AmikaPhone/Models/PhoneModel.swift")
        let guarded = try #require(model.range(of: "if LookOnPhone.notifies(handoffText: handoff.text, lookReplies: lookReplies) {"))
        let deliver = try #require(model.range(of: "Task { await PhoneHandoffNotifier.deliver(handoff) }"))
        #expect(guarded.lowerBound < deliver.lowerBound)
    }

    @Test func thePictureIsReadAsPixelsOffTheMainThreadAndNeverWritten() throws {
        let look = try RouteMirrorTests.source("AmikaPhone/Services/PhoneLook.swift")
        // ImageIO's thumbnail of the pixels: no EXIF, GPS or other metadata goes on, and nothing is cached
        #expect(look.contains("kCGImageSourceCreateThumbnailWithTransform"))
        #expect(look.contains("kCGImageSourceShouldCache"))
        #expect(look.contains("Task.detached"))
        #expect(!look.contains(".write(to:"), "a picture is never written to disk")
        let mind = try RouteMirrorTests.source("AmikaPhone/Services/PhoneMind.swift")
        let lookBody = try RouteMirrorTests.body(of: "look", in: mind)
        #expect(lookBody.contains("Thread.detachNewThread"), "the projector loads on her own thread, never the main one")
        #expect(lookBody.contains("onToken: @escaping @Sendable (String) -> Bool"))
    }
}
