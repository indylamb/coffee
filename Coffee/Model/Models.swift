import SwiftUI

struct Person: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    /// Short code friends type to find you, like "maple-4821". Only for real accounts.
    var handle: String?
    var initial: String { String(name.prefix(1)) }

    init(id: UUID = UUID(), name: String, handle: String? = nil) {
        self.id = id
        self.name = name
        self.handle = handle
    }
}

/// One piece of a post, placed on the 6-column board. Positions are in grid units:
/// x and w in columns (0..<6), y and h in 16pt rows.
struct Block: Identifiable, Hashable, Codable {
    enum Kind: String, CaseIterable, Hashable, Codable {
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
    /// The tone shown while a photo or video loads, or when there is no media (sample posts).
    var placeholderHex: UInt32 = 0xC9A77F
    /// File name of the photo or video in the app's media folder (see MediaStore).
    var mediaFile: String?

    var placeholder: Color { Color(hex: placeholderHex) }
    var mediaURL: URL? { mediaFile.map(MediaStore.url(for:)) }

    init(id: UUID = UUID(), kind: Kind, x: Int, y: Int, w: Int, h: Int, text: String = "", placeholder: UInt32 = 0xC9A77F, mediaFile: String? = nil) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.w = w
        self.h = h
        self.text = text
        self.placeholderHex = placeholder
        self.mediaFile = mediaFile
    }
}

struct Post: Identifiable, Hashable, Codable {
    enum Status: Hashable, Codable { case published, draft }

    let id: UUID
    var author: Person
    var title: String
    var date: Date
    var blocks: [Block]
    var status: Status = .published
    /// Who can see it: nil means all your friends.
    var audience: Set<Person.ID>?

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

