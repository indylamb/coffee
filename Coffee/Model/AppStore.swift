import SwiftUI
import Observation

/// App state. With a backend, you sign in, and your posts, friends and friends' posts
/// come from the server, with a copy kept on the phone so the app opens instantly and
/// keeps working offline. Without one (tests and previews) it runs on sample content.
@MainActor
@Observable
final class AppStore {
    enum Account: Equatable {
        /// No backend: sample friends and posts, everything stays on the phone.
        case offline
        /// Looking for a saved sign-in.
        case checking
        case signedOut
        /// Signed in for the first time; asks what friends call you.
        case needsName
        case signedIn
    }

    private(set) var account: Account
    private(set) var me: Person
    var friends: [Person]
    var requests: [Person]
    /// People you've asked who haven't answered yet.
    var sent: [Person] = []
    /// Friends' posts, newest first.
    var feed: [Post]
    /// My own posts, published and drafts.
    var mine: [Post]

    @ObservationIgnored let backend: Backend?
    @ObservationIgnored private let saveURL: URL?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// My posts changed on the phone and not yet on the server.
    @ObservationIgnored private var dirty: Set<Post.ID> = []
    /// Posts deleted on the phone, with their media files, not yet deleted on the server.
    @ObservationIgnored private var pendingDeletes: [Post.ID: [String]] = [:]
    /// Media files already uploaded.
    @ObservationIgnored private var uploaded: Set<String> = []
    @ObservationIgnored private var pushes: [Post.ID: Task<Void, Never>] = [:]

    /// Pass nil for a store that never touches disk (previews and tests).
    init(saveURL: URL? = AppStore.defaultSaveURL, backend: Backend? = nil) {
        self.saveURL = saveURL
        self.backend = backend
        let saved = saveURL.flatMap { try? AppStore.load(from: $0) }

        if backend != nil {
            account = .checking
            if let saved, saved.accountID != nil {
                me = saved.me
                friends = saved.friends
                requests = saved.requests
                sent = saved.sent ?? []
                feed = saved.feed ?? []
                mine = saved.mine
                dirty = saved.dirty ?? []
                pendingDeletes = saved.pendingDeletes ?? [:]
                uploaded = saved.uploaded ?? []
            } else {
                me = Person(name: "")
                friends = []
                requests = []
                feed = []
                mine = []
            }
            return
        }

        account = .offline
        let maya = Person(name: "Maya Okafor")
        let sam = Person(name: "Sam Reyes")
        let june = Person(name: "Grandma June")
        feed = SampleData.feed(maya: maya, sam: sam, june: june)
        if let saved {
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

    nonisolated static var defaultSaveURL: URL {
        URL.documentsDirectory.appending(path: "coffee.json")
    }

    var published: [Post] { mine.filter { $0.status == .published }.sorted { $0.date > $1.date } }
    var drafts: [Post] { mine.filter { $0.status == .draft }.sorted { $0.date > $1.date } }
    var isOnline: Bool { backend != nil && (account == .signedIn || account == .needsName) }

    // MARK: Signing in

    /// Call once at launch: picks up a saved sign-in, or asks for one.
    func start() async {
        guard let backend, account == .checking else { return }
        if let id = await backend.currentUserID() {
            await signedIn(as: id)
        } else {
            account = .signedOut
        }
    }

    func sendCode(to email: String) async throws {
        try await backend?.sendCode(to: email.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func verify(email: String, code: String) async throws {
        guard let backend else { return }
        let id = try await backend.verify(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            code: code.filter(\.isNumber)
        )
        await signedIn(as: id)
    }

    /// The first name Apple shared on a first Sign in with Apple, to fill in the name step.
    private(set) var suggestedName = ""

    func signInWithApple(idToken: String, nonce: String, givenName: String?) async throws {
        guard let backend else { return }
        let id = try await backend.signInWithApple(idToken: idToken, nonce: nonce)
        suggestedName = givenName ?? ""
        await signedIn(as: id)
    }

    func setName(_ name: String) async throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        try await backend?.setName(name)
        me.name = name
        for i in mine.indices { mine[i].author.name = name }
        if account == .needsName { account = .signedIn }
        save()
    }

    func signOut() async {
        try? await backend?.signOut()
        pushes.values.forEach { $0.cancel() }
        pushes = [:]
        reset(to: Person(name: ""))
        account = .signedOut
        if let saveURL { try? FileManager.default.removeItem(at: saveURL) }
    }

    private func signedIn(as id: UUID) async {
        if me.id != id { reset(to: Person(id: id, name: "")) }
        account = me.name.isEmpty ? .needsName : .signedIn
        await refresh()
    }

    private func reset(to person: Person) {
        me = person
        friends = []
        requests = []
        sent = []
        feed = []
        mine = []
        dirty = []
        pendingDeletes = [:]
        uploaded = []
    }

    // MARK: Syncing

    /// Sends anything changed on the phone, then fetches friends and posts.
    /// Safe to call often: on launch, when the app comes back, on pull to refresh.
    func refresh() async {
        guard let backend, isOnline else { return }
        for (id, files) in pendingDeletes {
            if (try? await backend.delete(id, mediaFiles: files)) != nil { pendingDeletes[id] = nil }
        }
        for id in dirty { await push(id) }

        if let profile = try? await backend.profile(me.id) {
            me = profile
            account = profile.name.isEmpty ? .needsName : .signedIn
        }
        if let circle = try? await backend.circle() {
            friends = circle.friends
            requests = circle.requests
            sent = circle.sent
        }
        if let posts = try? await backend.feed() { feed = posts }
        if let posts = try? await backend.myPosts() { mine = merge(server: posts) }
        save()
    }

    /// The server's copy of my posts, except where the phone has newer changes.
    func merge(server: [Post]) -> [Post] {
        let local = Dictionary(mine.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var merged = server
            .filter { pendingDeletes[$0.id] == nil }
            .map { dirty.contains($0.id) ? (local[$0.id] ?? $0) : $0 }
        let onServer = Set(server.map(\.id))
        merged += mine.filter { dirty.contains($0.id) && !onServer.contains($0.id) }
        return merged.sorted { $0.date > $1.date }
    }

    private func schedulePush(_ id: Post.ID, after delay: Duration) {
        guard isOnline else { return }
        pushes[id]?.cancel()
        pushes[id] = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.push(id)
        }
    }

    /// Uploads a post's new photos and videos, then the post itself.
    private func push(_ id: Post.ID) async {
        guard let backend, let post = mine.first(where: { $0.id == id }) else { return }
        do {
            for file in post.blocks.compactMap(\.mediaFile) where !uploaded.contains(file) {
                let url = MediaStore.url(for: file)
                let data = try await Task.detached(priority: .utility) { try Data(contentsOf: url, options: .mappedIfSafe) }.value
                try await backend.upload(file: file, data: data, contentType: MediaType.contentType(for: file))
                uploaded.insert(file)
            }
            try await backend.save(post)
            // Only clear it if nothing changed while it was sending.
            if mine.first(where: { $0.id == id }) == post { dirty.remove(id) }
            save()
        } catch {
            // Stays in `dirty`; the next refresh tries again.
        }
    }

    /// Makes sure a friend's photo or video is on the phone. Returns true if it is.
    func fetchMedia(_ file: String, owner: UUID) async -> Bool {
        let url = MediaStore.url(for: file)
        if FileManager.default.fileExists(atPath: url.path) { return true }
        guard let backend, isOnline, let data = try? await backend.download(file: file, owner: owner) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    // MARK: Friends

    func accept(_ person: Person) {
        requests.removeAll { $0.id == person.id }
        friends.append(person)
        friends.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        save()
        guard let backend, isOnline else { return }
        Task {
            try? await backend.accept(person.id)
            await refresh()
        }
    }

    func requestFriend(_ person: Person) {
        guard let backend, isOnline, !sent.contains(where: { $0.id == person.id }) else { return }
        sent.append(person)
        Task {
            try? await backend.requestFriend(person.id)
            await refresh()
        }
    }

    func findPeople(_ query: String) async -> [Person] {
        guard let backend, isOnline else { return [] }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3 else { return [] }
        return (try? await backend.findPeople(q)) ?? []
    }

    // MARK: Writing

    /// Drafts save on their own: call this whenever the composer changes.
    /// An untouched new post (no title, no words, no media) isn't kept.
    func saveDraft(_ post: Post) {
        var draft = post
        draft.status = .draft
        if draft.isEmpty {
            if mine.contains(where: { $0.id == draft.id }) {
                delete(draft)
            }
            return
        }
        upsert(draft)
        markChanged(draft.id, after: .seconds(2))
        save()
    }

    func share(_ post: Post) {
        var published = post
        published.status = .published
        published.date = .now
        upsert(published)
        markChanged(published.id, after: .zero)
        save()
    }

    func delete(_ post: Post) {
        mine.removeAll { $0.id == post.id }
        pushes[post.id]?.cancel()
        pushes[post.id] = nil
        dirty.remove(post.id)
        let files = post.blocks.compactMap(\.mediaFile)
        for file in files { MediaStore.remove(file) }
        if let backend, isOnline {
            pendingDeletes[post.id] = files
            Task {
                if (try? await backend.delete(post.id, mediaFiles: files)) != nil {
                    pendingDeletes[post.id] = nil
                    save()
                }
            }
        }
        save()
    }

    private func markChanged(_ id: Post.ID, after delay: Duration) {
        guard backend != nil else { return }
        dirty.insert(id)
        schedulePush(id, after: delay)
    }

    private func upsert(_ post: Post) {
        if let i = mine.firstIndex(where: { $0.id == post.id }) {
            mine[i] = post
        } else {
            mine.insert(post, at: 0)
        }
    }

    // MARK: Saving on the phone

    struct Saved: Codable {
        var me: Person
        var friends: [Person]
        var requests: [Person]
        var mine: [Post]
        // Added with the backend; missing in older saves.
        var accountID: UUID?
        var sent: [Person]?
        var feed: [Post]?
        var dirty: Set<Post.ID>?
        var pendingDeletes: [Post.ID: [String]]?
        var uploaded: Set<String>?
    }

    static func load(from url: URL) throws -> Saved {
        try JSONDecoder().decode(Saved.self, from: Data(contentsOf: url))
    }

    private var snapshot: Saved {
        Saved(
            me: me, friends: friends, requests: requests, mine: mine,
            accountID: backend == nil || account == .signedOut ? nil : me.id,
            sent: sent, feed: backend == nil ? nil : feed,
            dirty: dirty, pendingDeletes: pendingDeletes, uploaded: uploaded
        )
    }

    /// Writes right away. Call when the app goes to the background.
    func saveNow() throws {
        pendingSave?.cancel()
        guard let saveURL, account != .signedOut, account != .checking else { return }
        try JSONEncoder().encode(snapshot).write(to: saveURL, options: .atomic)
    }

    /// Writes shortly after the last change, off the main thread, so typing stays smooth.
    private func save() {
        guard let saveURL, account != .signedOut, account != .checking else { return }
        let current = self.snapshot
        pendingSave?.cancel()
        pendingSave = Task.detached(priority: .utility) {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(current) else { return }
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
