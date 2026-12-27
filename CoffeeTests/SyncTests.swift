import XCTest
@testable import Coffee

/// A pretend server, so sync can be tested without the network.
final class FakeBackend: Backend, @unchecked Sendable {
    var userID: UUID?
    var profiles: [UUID: Person] = [:]
    var circleValue = FriendCircle()
    var feedPosts: [Post] = []
    var saved: [UUID: Post] = [:]
    var deleted: [UUID] = []
    var uploads: [String] = []
    var requested: [UUID] = []
    var accepted: [UUID] = []
    var failSaves = false

    struct Failure: Error {}

    func currentUserID() async -> UUID? { userID }
    func sendCode(to email: String) async throws {}
    func verify(email: String, code: String) async throws -> UUID {
        guard code == "123456" else { throw Failure() }
        let id = userID ?? UUID()
        userID = id
        if profiles[id] == nil { profiles[id] = Person(id: id, name: "", handle: "maple-0001") }
        return id
    }
    func signInWithApple(idToken: String, nonce: String) async throws -> UUID {
        guard idToken == "apple-token" else { throw Failure() }
        return try await verify(email: "", code: "123456")
    }
    func signOut() async throws { userID = nil }
    func profile(_ id: UUID) async throws -> Person {
        guard let p = profiles[id] else { throw Failure() }
        return p
    }
    func setName(_ name: String) async throws {
        guard let id = userID else { throw Failure() }
        profiles[id]?.name = name
    }
    func circle() async throws -> FriendCircle { circleValue }
    func findPeople(_ query: String) async throws -> [Person] { [] }
    func requestFriend(_ id: UUID) async throws { requested.append(id) }
    func accept(_ id: UUID) async throws { accepted.append(id) }
    func feed() async throws -> [Post] { feedPosts }
    func myPosts() async throws -> [Post] { Array(saved.values) }
    func save(_ post: Post) async throws {
        if failSaves { throw Failure() }
        saved[post.id] = post
    }
    func delete(_ postID: UUID, mediaFiles: [String]) async throws {
        saved[postID] = nil
        deleted.append(postID)
    }
    func upload(file: String, data: Data, contentType: String) async throws { uploads.append(file) }
    func download(file: String, owner: UUID) async throws -> Data { Data() }
}

@MainActor
final class SyncTests: XCTestCase {
    private func signedInStore(_ backend: FakeBackend, name: String = "Indy") async throws -> AppStore {
        let store = AppStore(saveURL: nil, backend: backend)
        await store.start()
        XCTAssertEqual(store.account, .signedOut)
        try await store.verify(email: "me@example.com", code: "123456")
        XCTAssertEqual(store.account, .needsName)
        try await store.setName(name)
        XCTAssertEqual(store.account, .signedIn)
        return store
    }

    func testSignInAsksForANameOnce() async throws {
        let backend = FakeBackend()
        let store = try await signedInStore(backend)
        XCTAssertEqual(store.me.name, "Indy")
        XCTAssertEqual(store.me.handle, "maple-0001")
        XCTAssertTrue(store.feed.isEmpty, "No sample posts once you have an account")

        let again = AppStore(saveURL: nil, backend: backend)
        await again.start()
        XCTAssertEqual(again.account, .signedIn)
        XCTAssertEqual(again.me.name, "Indy")
    }

    func testSignInWithAppleSuggestsTheName() async throws {
        let store = AppStore(saveURL: nil, backend: FakeBackend())
        await store.start()
        try await store.signInWithApple(idToken: "apple-token", nonce: "n", givenName: "Indy")
        XCTAssertEqual(store.account, .needsName)
        XCTAssertEqual(store.suggestedName, "Indy")
    }

    func testWrongCodeStaysSignedOut() async {
        let store = AppStore(saveURL: nil, backend: FakeBackend())
        await store.start()
        do {
            try await store.verify(email: "me@example.com", code: "000000")
            XCTFail("Should have thrown")
        } catch {}
        XCTAssertEqual(store.account, .signedOut)
    }

    func testSharingReachesTheServer() async throws {
        let backend = FakeBackend()
        let store = try await signedInStore(backend)
        let post = Post(author: store.me, title: "Snow day", date: .now, blocks: [Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "It snowed.")])
        store.share(post)
        await store.refresh()
        XCTAssertEqual(backend.saved[post.id]?.status, .published)
        XCTAssertEqual(backend.saved[post.id]?.title, "Snow day")
    }

    func testUnsentChangesSurviveARefresh() async throws {
        let backend = FakeBackend()
        let store = try await signedInStore(backend)
        backend.failSaves = true
        var post = Post(author: store.me, title: "Offline", date: .now, blocks: [Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "On a plane.")])
        store.share(post)
        await store.refresh()
        XCTAssertTrue(store.published.contains { $0.id == post.id }, "Kept on the phone while the server is unreachable")

        backend.failSaves = false
        post.title = "Landed"
        store.share(post)
        await store.refresh()
        XCTAssertEqual(backend.saved[post.id]?.title, "Landed")
        XCTAssertEqual(store.published.first { $0.id == post.id }?.title, "Landed")
    }

    func testDeletingRemovesItFromTheServer() async throws {
        let backend = FakeBackend()
        let store = try await signedInStore(backend)
        let post = Post(author: store.me, title: "Oops", date: .now, blocks: [Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: "Wrong photo.")])
        store.share(post)
        await store.refresh()
        XCTAssertNotNil(backend.saved[post.id])
        store.delete(post)
        await store.refresh()
        XCTAssertNil(backend.saved[post.id])
        XCTAssertFalse(store.mine.contains { $0.id == post.id })
    }

    func testFriendsAndFeedComeFromTheServer() async throws {
        let backend = FakeBackend()
        let maya = Person(name: "Maya")
        let alex = Person(name: "Alex")
        backend.circleValue = FriendCircle(friends: [maya], requests: [alex], sent: [])
        backend.feedPosts = [Post(author: maya, title: "Lisbon", date: .now, blocks: [])]
        let store = try await signedInStore(backend)
        XCTAssertEqual(store.friends, [maya])
        XCTAssertEqual(store.requests, [alex])
        XCTAssertEqual(store.feed.map(\.title), ["Lisbon"])

        store.accept(alex)
        XCTAssertTrue(store.friends.contains(alex))
        XCTAssertTrue(store.requests.isEmpty)
    }

    func testCircleFromFriendshipRows() {
        let me = UUID(), a = UUID(), b = UUID(), c = UUID()
        func profile(_ id: UUID, _ name: String) -> ProfileRow { ProfileRow(id: id, name: name, handle: "h-\(name)") }
        let rows = [
            FriendshipRow(requester: me, addressee: a, status: "accepted", requester_profile: profile(me, "Me"), addressee_profile: profile(a, "Ann")),
            FriendshipRow(requester: b, addressee: me, status: "pending", requester_profile: profile(b, "Ben"), addressee_profile: profile(me, "Me")),
            FriendshipRow(requester: me, addressee: c, status: "pending", requester_profile: profile(me, "Me"), addressee_profile: profile(c, "")),
        ]
        let circle = FriendshipRow.circle(from: rows, me: me)
        XCTAssertEqual(circle.friends.map(\.name), ["Ann"])
        XCTAssertEqual(circle.requests.map(\.name), ["Ben"])
        XCTAssertEqual(circle.sent.map(\.name), ["A friend"])
    }

    func testAllFriendsIsSentAsNull() throws {
        let post = Post(author: Person(name: "Me"), title: "Hi", date: .now, blocks: [])
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(PostWrite(post))) as? [String: Any]
        XCTAssertTrue(json?["audience"] is NSNull)
        XCTAssertEqual(json?["status"] as? String, "published")
    }
}
