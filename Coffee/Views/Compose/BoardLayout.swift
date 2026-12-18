import SwiftUI

/// The composer's layout rules, kept free of UI so they can be unit tested.
/// The board has 6 columns and 16pt rows.
enum BoardLayout {
    static let columns = 6
    static let rowHeight: CGFloat = 16

    static func overlaps(_ a: Block, _ b: Block) -> Bool {
        a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
    }

    /// Keeps the held block where it is and pushes everything it touches down, cascading.
    /// Always call it with the layout from when the drag began, so pushed blocks spring
    /// back when the held block moves away.
    static func settle(_ blocks: [Block], holding heldID: Block.ID) -> [Block] {
        var placed: [Block] = []
        var result: [Block.ID: Block] = [:]
        if let held = blocks.first(where: { $0.id == heldID }) {
            placed.append(held)
            result[held.id] = held
        }
        let rest = blocks.filter { $0.id != heldID }.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
        for block in rest {
            var moved = block
            var hit = true
            while hit {
                hit = false
                for other in placed where overlaps(moved, other) {
                    moved.y = other.y + other.h
                    hit = true
                }
            }
            placed.append(moved)
            result[moved.id] = moved
        }
        return blocks.compactMap { result[$0.id] }
    }

    /// Floats blocks up into gaps so nothing is left stranded after a drop.
    static func compact(_ blocks: [Block]) -> [Block] {
        var placed: [Block] = []
        var result: [Block.ID: Block] = [:]
        for block in blocks.sorted(by: { ($0.y, $0.x) < ($1.y, $1.x) }) {
            var moved = block
            while moved.y > 0 {
                var probe = moved
                probe.y -= 1
                if placed.contains(where: { overlaps(probe, $0) }) { break }
                moved = probe
            }
            placed.append(moved)
            result[moved.id] = moved
        }
        return blocks.compactMap { result[$0.id] }
    }

    /// Where a new block goes: full left, below everything else.
    static func bottom(of blocks: [Block]) -> Int {
        blocks.map { $0.y + $0.h }.max() ?? 0
    }

    /// Default size for each kind of block when added from the + button.
    static func newBlock(_ kind: Block.Kind, below blocks: [Block]) -> Block {
        let y = bottom(of: blocks)
        switch kind {
        case .text: return Block(kind: .text, x: 0, y: y, w: 6, h: 3, text: "")
        case .photo: return Block(kind: .photo, x: 0, y: y, w: 3, h: 9, placeholder: .init(hex: 0xA3A68A))
        case .video: return Block(kind: .video, x: 0, y: y, w: 6, h: 11, placeholder: .init(hex: 0x7E6A5C))
        case .audio: return Block(kind: .audio, x: 0, y: y, w: 6, h: 4, text: "0:42")
        case .note: return Block(kind: .note, x: 0, y: y, w: 2, h: 3, text: "a note")
        case .arrow: return Block(kind: .arrow, x: 0, y: y, w: 1, h: 3)
        }
    }
}
