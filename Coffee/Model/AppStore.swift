import SwiftUI
import Observation

/// App state. Your own posts, friends and requests are saved on the phone between
/// launches; friends' posts are sample content until there is a backend (which the
/// web companion will share). Keep these method names when the backend arrives.
@Observable
final class AppStore {
    private(set) var me: Person
    var friends: [Person]
    var requests: [Person]
    /// Friends' posts, newest first.
    var feed: [Post]
    /// My own posts, published and drafts.
    var mine: [Post]

    @ObservationIgnored private let saveURL: URL?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    /// Pass nil for a store that never touches disk (previews and tests).
    init(saveURL: URL? = AppStore.defaultSaveURL) {
        self.saveURL = saveURL
        let maya = Person(name: "Maya Okafor")
        let sam = Person(name: "Sam Reyes")
        let june = Person(name: "Grandma June")
        feed = SampleData.feed(maya: maya, sam: sam, june: june)

        if let saveURL, let saved = try? AppStore.load(from: saveURL) {
            me = saved.me
            friends = saved.friends
            requests = saved.requests
            mine = saved.mine
        } else {
            let me = Person(name: "Indy")
            self.me = me
            friends = [june, maya, Person(name: "Priya Nair"), sam]
            requests = [Person(name: "Alex Chen")]
            mine = SampleData.mine(me: me)
        }
    }

    static var defaultSaveURL: URL {
        URL.documentsDirectory.appending(path: "coffee.json")
    }

    var published: [Post] { mine.filter { $0.status == .published }.sorted { $0.date > $1.date } }
    var drafts: [Post] { mine.filter { $0.status == .draft }.sorted { $0.date > $1.date } }

    func accept(_ person: Person) {
        requests.removeAll { $0.id == person.id }
        friends.append(person)
        friends.sort { $0.name < $1.name }
        save()
    }

    /// Drafts save on their own: call this whenever the composer changes.
    /// An untouched new post (no title, no words, no media) isn't kept.
    func saveDraft(_ post: Post) {
        var draft = post
        draft.status = .draft
        if draft.isEmpty {
            mine.removeAll { $0.id == draft.id }
        } else {
            upsert(draft)
        }
        save()
    }

    func share(_ post: Post) {
        var published = post
        published.status = .published
        published.date = .now
        upsert(published)
        save()
    }

    func delete(_ post: Post) {
        mine.removeAll { $0.id == post.id }
        for file in post.blocks.compactMap(\.mediaFile) { MediaStore.remove(file) }
        save()
    }

    private func upsert(_ post: Post) {
        if let i = mine.firstIndex(where: { $0.id == post.id }) {
            mine[i] = post
        } else {
            mine.insert(post, at: 0)
        }
    }

    // MARK: Saving

    struct Saved: Codable {
        var me: Person
        var friends: [Person]
        var requests: [Person]
        var mine: [Post]
    }

    static func load(from url: URL) throws -> Saved {
        try JSONDecoder().decode(Saved.self, from: Data(contentsOf: url))
    }

    /// Writes right away. Call when the app goes to the background.
    func saveNow() throws {
        pendingSave?.cancel()
        guard let saveURL else { return }
        let snapshot = Saved(me: me, friends: friends, requests: requests, mine: mine)
        try JSONEncoder().encode(snapshot).write(to: saveURL, options: .atomic)
    }

    /// Writes shortly after the last change, off the main thread, so typing stays smooth.
    private func save() {
        guard let saveURL else { return }
        let snapshot = Saved(me: me, friends: friends, requests: requests, mine: mine)
        pendingSave?.cancel()
        pendingSave = Task.detached(priority: .utility) {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: saveURL, options: .atomic)
        }
    }
}

extension Post {
    var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && blocks.allSatisfy { $0.kind == .text && $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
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
                Block(kind: .photo, x: 0, y: 6, w: 6, h: 14, placeholder: 0xC9A77F),
                Block(kind: .text, x: 0, y: 20, w: 6, h: 5, text: "The second week it rained, which turned out to be the best part. We found a tiny bookshop with one chair and took turns in it."),
                Block(kind: .photo, x: 0, y: 25, w: 3, h: 9, placeholder: 0x8FA3A8),
                Block(kind: .photo, x: 3, y: 25, w: 3, h: 9, placeholder: 0xB87B5E),
            ]),
            Post(author: sam, title: "New job, same terrible coffee machine", date: date(12, 3), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 5, text: "Three weeks in. The people are kind, the commute is a podcast and a half, and I have finally stopped getting lost on the fourth floor."),
                Block(kind: .photo, x: 0, y: 5, w: 3, h: 9, placeholder: 0xA3A68A),
                Block(kind: .video, x: 3, y: 5, w: 3, h: 9, placeholder: 0x7E6A5C),
            ]),
            Post(author: june, title: "The tomatoes came in", date: date(9, 2), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 4, text: "Forty pounds, give or take. If you are reading this, you are getting some."),
                Block(kind: .photo, x: 0, y: 4, w: 6, h: 12, placeholder: 0xB0694F),
            ]),
        ]
    }

    static func mine(me: Person) -> [Post] {
        [
            Post(author: me, title: "A quiet end to a loud year", date: date(12, 12), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 4, text: "Moved twice, learned to make bread that is actually bread, and started this."),
                Block(kind: .photo, x: 0, y: 4, w: 6, h: 12, placeholder: 0xBF9B79),
            ]),
            Post(author: me, title: "Camping, in the rain, on purpose", date: date(9, 21), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "The tent held. Our dignity did not."),
                Block(kind: .photo, x: 0, y: 3, w: 6, h: 12, placeholder: 0x8FA38A),
            ]),
            Post(author: me, title: "Half a year, a photo dump", date: date(6, 30), blocks: [
                Block(kind: .photo, x: 0, y: 0, w: 6, h: 12, placeholder: 0xC9A77F),
            ]),
            Post(author: me, title: "Christmas at the lake", date: date(12, 15), blocks: [
                Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "Body"),
            ], status: .draft),
        ]
    }

    /// The Lisbon draft from the canvas, used when the composer opens empty in previews.
    static func lisbonBoard() -> [Block] {
        [
            Block(kind: .photo, x: 0, y: 0, w: 4, h: 12, placeholder: 0xC9A77F),
            Block(kind: .note, x: 4, y: 0, w: 2, h: 4, text: "the one-chair\nbookshop"),
            Block(kind: .arrow, x: 4, y: 4, w: 1, h: 3),
            Block(kind: .text, x: 0, y: 12, w: 6, h: 5, text: "The second week it rained, which turned out to be the best part. We found a tiny bookshop with one chair and took turns in it."),
            Block(kind: .photo, x: 0, y: 17, w: 3, h: 9, placeholder: 0x8FA3A8),
            Block(kind: .video, x: 3, y: 17, w: 3, h: 9, placeholder: 0x6F5A4B),
            Block(kind: .audio, x: 0, y: 26, w: 6, h: 4, text: "1:18"),
            Block(kind: .text, x: 0, y: 30, w: 6, h: 3, text: "Home now. Laundry is winning."),
        ]
    }
}
