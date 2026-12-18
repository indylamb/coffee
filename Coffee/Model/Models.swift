import SwiftUI

struct Person: Identifiable, Hashable {
    let id: UUID
    var name: String
    var initial: String { String(name.prefix(1)) }

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// One piece of a post, placed on the 6-column board. Positions are in grid units:
/// x and w in columns (0..<6), y and h in 16pt rows.
struct Block: Identifiable, Hashable {
    enum Kind: String, CaseIterable, Hashable {
        case text, photo, video, audio, note, arrow

        var title: String { rawValue.capitalized }
    }

    let id: UUID
    var kind: Kind
    var x: Int
    var y: Int
    var w: Int
    var h: Int
    var text: String = ""
    /// Stand-in for real media until photo and video picking is wired up.
    var placeholder: Color = Color(hex: 0xC9A77F)

    init(id: UUID = UUID(), kind: Kind, x: Int, y: Int, w: Int, h: Int, text: String = "", placeholder: Color = Color(hex: 0xC9A77F)) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.w = w
        self.h = h
        self.text = text
        self.placeholder = placeholder
    }
}

struct Post: Identifiable, Hashable {
    enum Status: Hashable { case published, draft }

    let id: UUID
    var author: Person
    var title: String
    var date: Date
    var blocks: [Block]
    var status: Status = .published

    init(id: UUID = UUID(), author: Person, title: String, date: Date, blocks: [Block], status: Status = .published) {
        self.id = id
        self.author = author
        self.title = title
        self.date = date
        self.blocks = blocks
        self.status = status
    }

    /// First text block, for the feed card excerpt.
    var excerpt: String {
        blocks.sorted { ($0.y, $0.x) < ($1.y, $1.x) }.first { $0.kind == .text }?.text ?? ""
    }

    /// Photos and videos, in reading order, for the card previews.
    var media: [Block] {
        blocks.filter { $0.kind == .photo || $0.kind == .video }
            .sorted { ($0.y, $0.x) < ($1.y, $1.x) }
    }

    /// "December" style label. No timestamps anywhere in the app.
    var monthLabel: String { date.formatted(.dateTime.month(.wide)) }
}

/// Who a post goes to.
enum Audience: Hashable {
    case allFriends
    case some(Set<Person.ID>)
}
