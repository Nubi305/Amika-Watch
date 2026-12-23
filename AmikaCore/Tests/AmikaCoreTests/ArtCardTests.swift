import Testing
@testable import AmikaCore

/// No art pack (docs/briefs/alive-phone.md, step 5): the card shows only with no pack, once, never in care.
@Suite struct ArtCardTests {
    @Test func showsOnlyWithNoPackNotDoneAndNoCare() {
        #expect(ArtCard.shows(packKept: false, done: false, care: false))
        #expect(!ArtCard.shows(packKept: true, done: false, care: false))
        #expect(!ArtCard.shows(packKept: false, done: true, care: false))
        #expect(!ArtCard.shows(packKept: false, done: false, care: true))
    }

    @Test func onceDoneItStaysDoneEvenWhenThePackIsRemoved() {
        #expect(!ArtCard.done(dismissed: false, packKept: false, wasDone: false))
        #expect(ArtCard.done(dismissed: true, packKept: false, wasDone: false))
        #expect(ArtCard.done(dismissed: false, packKept: true, wasDone: false))
        // A pack kept once, then removed: still done, the card does not come back.
        let afterPack = ArtCard.done(dismissed: false, packKept: true, wasDone: false)
        #expect(ArtCard.done(dismissed: false, packKept: false, wasDone: afterPack))
        #expect(!ArtCard.shows(packKept: false, done: afterPack, care: false))
    }

    @Test func theStepsNameTheImportButton() {
        #expect(ArtCard.steps.count == 3)
        #expect(ArtCard.steps.contains { $0.contains(ArtCard.importTitle) })
        #expect(ArtCard.title == "Bring her to life: import her art")
    }
}
