import SwiftUI
import Observation

/// In-memory app state with sample content. Swap for a real backend later
/// (the web companion will share it), keeping these method names.
@Observable
final class AppStore {
    let me = Person(name: "Indy")
    var friends: [Person]
    var requests: [Person]
    /// Friends' posts, newest first.
    var feed: [Post]
    /// My own posts, published and drafts.
    var mine: [Post]

    init() {
        let maya = Person(name: "Maya Okafor")
        let sam = Person(name: "Sam Reyes")
        let june = Person(name: "Grandma June")
        let priya = Person(name: "Priya Nair")
        friends = [june, maya, priya, sam]
        requests = [Person(name: "Alex Chen")]
        feed = SampleData.feed(maya: maya, sam: sam, june: june)
        mine = SampleData.mine(me: me)
    }

    var published: [Post] { mine.filter { $0.status == .published } }
    var drafts: [Post] { mine.filter { $0.status == .draft } }

    func accept(_ person: Person) {
        requests.removeAll { $0.id == person.id }
        friends.append(person)
        friends.sort { $0.name < $1.name }
    }

    /// Drafts save on their own: call this whenever the composer changes.
    func saveDraft(_ post: Post) {
        var draft = post
        draft.status = .draft
        upsert(draft)
    }

    func share(_ post: Post, to audience: Audience) {
        var published = post
        published.status = .published
        published.date = .now
        upsert(published)
        // Audience goes to the backend once there is one.
        _ = audience
    }

    private func upsert(_ post: Post) {
        if let i = mine.firstIndex(where: { $0.id == post.id }) {
            mine[i] = post
        } else {
            mine.insert(post, at: 0)
        }
    }
}

enum SampleData {
    static func date(_ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day)) ?? .now
    }

    static func feed(maya: Person, sam: Person, june: Person) -> [Post] {
        [
            Post(author: maya, title: "Back from Lisbon, mostly in one piece", date: date(12, 12), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 6, text: "We spent the first week mostly walking. Up the hills, down the hills, back up for pastries we had walked past on the way down. Theo learned to say obrigado and then said it to everyone, including a pigeon."),
                Block(kind: .photo, x: 0, y: 6, w: 6, h: 14, placeholder: Color(hex: 0xC9A77F)),
                Block(kind: .text, x: 0, y: 20, w: 6, h: 5, text: "The second week it rained, which turned out to be the best part. We found a tiny bookshop with one chair and took turns in it."),
                Block(kind: .photo, x: 0, y: 25, w: 3, h: 9, placeholder: Color(hex: 0x8FA3A8)),
                Block(kind: .photo, x: 3, y: 25, w: 3, h: 9, placeholder: Color(hex: 0xB87B5E)),
            ]),
            Post(author: sam, title: "New job, same terrible coffee machine", date: date(12, 3), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 5, text: "Three weeks in. The people are kind, the commute is a podcast and a half, and I have finally stopped getting lost on the fourth floor."),
                Block(kind: .photo, x: 0, y: 5, w: 3, h: 9, placeholder: Color(hex: 0xA3A68A)),
                Block(kind: .video, x: 3, y: 5, w: 3, h: 9, placeholder: Color(hex: 0x7E6A5C)),
            ]),
            Post(author: june, title: "The tomatoes came in", date: date(9, 2), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 4, text: "Forty pounds, give or take. If you are reading this, you are getting some."),
                Block(kind: .photo, x: 0, y: 4, w: 6, h: 12, placeholder: Color(hex: 0xB0694F)),
            ]),
        ]
    }

    static func mine(me: Person) -> [Post] {
        [
            Post(author: me, title: "A quiet end to a loud year", date: date(12, 12), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 4, text: "Moved twice, learned to make bread that is actually bread, and started this."),
                Block(kind: .photo, x: 0, y: 4, w: 6, h: 12, placeholder: Color(hex: 0xBF9B79)),
            ]),
            Post(author: me, title: "Camping, in the rain, on purpose", date: date(9, 21), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "The tent held. Our dignity did not."),
                Block(kind: .photo, x: 0, y: 3, w: 6, h: 12, placeholder: Color(hex: 0x8FA38A)),
            ]),
            Post(author: me, title: "Half a year, a photo dump", date: date(6, 30), blocks: [
                Block(kind: .photo, x: 0, y: 0, w: 6, h: 12, placeholder: Color(hex: 0xC9A77F)),
            ]),
            Post(author: me, title: "Christmas at the lake", date: date(12, 15), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "Body"),
            ], status: .draft),
        ]
    }

    /// The Lisbon draft from the canvas, used when the composer opens empty in previews.
    static func lisbonBoard() -> [Block] {
        [
            Block(kind: .photo, x: 0, y: 0, w: 4, h: 12, placeholder: Color(hex: 0xC9A77F)),
            Block(kind: .note, x: 4, y: 0, w: 2, h: 4, text: "the one-chair\nbookshop"),
            Block(kind: .arrow, x: 4, y: 4, w: 1, h: 3),
            Block(kind: .text, x: 0, y: 12, w: 6, h: 5, text: "The second week it rained, which turned out to be the best part. We found a tiny bookshop with one chair and took turns in it."),
            Block(kind: .photo, x: 0, y: 17, w: 3, h: 9, placeholder: Color(hex: 0x8FA3A8)),
            Block(kind: .video, x: 3, y: 17, w: 3, h: 9, placeholder: Color(hex: 0x6F5A4B)),
            Block(kind: .audio, x: 0, y: 26, w: 6, h: 4, text: "1:18"),
            Block(kind: .text, x: 0, y: 30, w: 6, h: 3, text: "Home now. Laundry is winning."),
        ]
    }
}
