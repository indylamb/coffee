import XCTest
@testable import Coffee

final class BoardLayoutTests: XCTestCase {
    private func noOverlaps(_ blocks: [Block], file: StaticString = #filePath, line: UInt = #line) {
        for (i, a) in blocks.enumerated() {
            for b in blocks[(i + 1)...] {
                XCTAssertFalse(BoardLayout.overlaps(a, b), "\(a.kind) overlaps \(b.kind)", file: file, line: line)
            }
        }
    }

    func testDroppingOntoABlockPushesItDown() {
        let photo = Block(kind: .photo, x: 0, y: 0, w: 6, h: 10)
        var text = Block(kind: .text, x: 0, y: 10, w: 6, h: 4)
        let start = [photo, text]

        // Drag the text block up so it sits where the photo is.
        text.y = 2
        let settled = BoardLayout.settle(start.map { $0.id == text.id ? text : $0 }, holding: text.id)

        XCTAssertEqual(settled.first { $0.id == text.id }?.y, 2, "the held block stays where it is held")
        XCTAssertEqual(settled.first { $0.id == photo.id }?.y, 6, "the photo is pushed below it")
        noOverlaps(settled)
    }

    func testPushesCascade() {
        let a = Block(kind: .photo, x: 0, y: 0, w: 6, h: 4)
        let b = Block(kind: .text, x: 0, y: 4, w: 6, h: 4)
        let c = Block(kind: .audio, x: 0, y: 8, w: 6, h: 4)
        var held = Block(kind: .note, x: 0, y: 0, w: 6, h: 3)
        let start = [a, b, c, held]
        held.y = 0
        let settled = BoardLayout.settle(start.map { $0.id == held.id ? held : $0 }, holding: held.id)
        noOverlaps(settled)
        XCTAssertEqual(settled.first { $0.id == c.id }?.y, 11)
    }

    func testBlocksSpringBackWhenYouMoveAway() {
        let photo = Block(kind: .photo, x: 0, y: 0, w: 3, h: 6)
        var note = Block(kind: .note, x: 3, y: 0, w: 3, h: 3)
        let start = [photo, note]

        // Over the photo: it gets pushed.
        note.x = 0
        let pushed = BoardLayout.settle(start.map { $0.id == note.id ? note : $0 }, holding: note.id)
        XCTAssertEqual(pushed.first { $0.id == photo.id }?.y, 3)

        // Back to the empty column, laid out from the same starting snapshot: the photo returns.
        note.x = 3
        let back = BoardLayout.settle(start.map { $0.id == note.id ? note : $0 }, holding: note.id)
        XCTAssertEqual(back.first { $0.id == photo.id }?.y, 0)
    }

    func testCompactFloatsBlocksUpIntoGaps() {
        let a = Block(kind: .photo, x: 0, y: 0, w: 3, h: 6)
        let b = Block(kind: .text, x: 3, y: 9, w: 3, h: 3)
        let c = Block(kind: .text, x: 0, y: 20, w: 6, h: 3)
        let compacted = BoardLayout.compact([a, b, c])
        XCTAssertEqual(compacted.first { $0.id == b.id }?.y, 0)
        XCTAssertEqual(compacted.first { $0.id == c.id }?.y, 6)
        noOverlaps(compacted)
    }

    func testSampleBoardHasNoOverlaps() {
        noOverlaps(SampleData.lisbonBoard())
    }

    func testNewBlocksGoAtTheBottom() {
        let board = SampleData.lisbonBoard()
        let added = BoardLayout.newBlock(.photo, below: board)
        XCTAssertEqual(added.y, BoardLayout.bottom(of: board))
        noOverlaps(board + [added])
    }
}
