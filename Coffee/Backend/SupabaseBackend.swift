import Foundation
import Supabase

/// Where the app's backend lives. The publishable key is meant to ship inside apps:
/// what anyone can read or write is decided by the rules in supabase/migrations.
enum BackendConfig {
    static let url = URL(string: "https://sxosstrwgjxklnjldcxk.supabase.co")!
    static let publishableKey = "sb_publishable_ynSLjg3cKolbuNpK9id0IA_MvjQEOY9"
}

final class SupabaseBackend: Backend {
    private let client: SupabaseClient
    private static let bucket = "media"

    init(url: URL = BackendConfig.url, key: String = BackendConfig.publishableKey) {
        client = SupabaseClient(supabaseURL: url, supabaseKey: key)
    }

    // MARK: Account

    func currentUserID() async -> UUID? {
        try? await client.auth.session.user.id
    }

    func sendCode(to email: String) async throws {
        try await client.auth.signInWithOTP(email: email, shouldCreateUser: true)
    }

    func verify(email: String, code: String) async throws -> UUID {
        try await client.auth.verifyOTP(email: email, token: code, type: .email).user.id
    }

    func signInWithApple(idToken: String, nonce: String) async throws -> UUID {
        try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken, nonce: nonce)
        ).user.id
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    private func currentID() async throws -> UUID {
        try await client.auth.session.user.id
    }

    func profile(_ id: UUID) async throws -> Person {
        let row: ProfileRow = try await client.from("profiles")
            .select("id, name, handle")
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value
        return row.person
    }

    func setName(_ name: String) async throws {
        let me = try await currentID()
        try await client.from("profiles")
            .update(["name": name])
            .eq("id", value: me.uuidString)
            .execute()
    }

    // MARK: Friends

    func circle() async throws -> FriendCircle {
        let me = try await currentID()
        let rows: [FriendshipRow] = try await client.from("friendships")
            .select("requester, addressee, status, requester_profile:profiles!friendships_requester_fkey(id, name, handle), addressee_profile:profiles!friendships_addressee_fkey(id, name, handle)")
            .execute()
            .value
        return FriendshipRow.circle(from: rows, me: me)
    }

    func findPeople(_ query: String) async throws -> [Person] {
        let rows: [ProfileRow] = try await client
            .rpc("find_people", params: ["query": query])
            .execute()
            .value
        return rows.map(\.friend)
    }

    func requestFriend(_ id: UUID) async throws {
        try await client.rpc("request_friend", params: ["target": id.uuidString]).execute()
    }

    func accept(_ id: UUID) async throws {
        let me = try await currentID()
        try await client.from("friendships")
            .update(["status": "accepted"])
            .eq("requester", value: id.uuidString)
            .eq("addressee", value: me.uuidString)
            .execute()
    }

    // MARK: Posts

    private static let postColumns = "id, title, blocks, status, audience, date, author:profiles(id, name, handle)"

    func feed() async throws -> [Post] {
        let me = try await currentID()
        let rows: [PostRow] = try await client.from("posts")
            .select(Self.postColumns)
            .eq("status", value: "published")
            .neq("author_id", value: me.uuidString)
            .order("date", ascending: false)
            .limit(200)
            .execute()
            .value
        return rows.map(\.post)
    }

    func myPosts() async throws -> [Post] {
        let me = try await currentID()
        let rows: [PostRow] = try await client.from("posts")
            .select(Self.postColumns)
            .eq("author_id", value: me.uuidString)
            .order("date", ascending: false)
            .execute()
            .value
        return rows.map(\.post)
    }

    func save(_ post: Post) async throws {
        try await client.from("posts")
            .upsert(PostWrite(post))
            .execute()
    }

    func delete(_ postID: UUID, mediaFiles: [String]) async throws {
        let me = try await currentID()
        try await client.from("posts").delete().eq("id", value: postID.uuidString).execute()
        if !mediaFiles.isEmpty {
            _ = try? await client.storage.from(Self.bucket).remove(paths: mediaFiles.map { "\(me.uuidString.lowercased())/\($0)" })
        }
    }

    // MARK: Media

    func upload(file: String, data: Data, contentType: String) async throws {
        let me = try await currentID()
        let path = "\(me.uuidString.lowercased())/\(file)"
        _ = try await client.storage.from(Self.bucket)
            .upload(path, data: data, options: FileOptions(contentType: contentType, upsert: true))
    }

    func download(file: String, owner: UUID) async throws -> Data {
        try await client.storage.from(Self.bucket).download(path: "\(owner.uuidString.lowercased())/\(file)")
    }
}

// MARK: Rows, as the tables store them

struct ProfileRow: Codable, Equatable {
    var id: UUID
    var name: String
    var handle: String

    var person: Person { Person(id: id, name: name, handle: handle) }
    /// Someone else, as you see them. They may not have picked a name yet.
    var friend: Person { Person(id: id, name: name.isEmpty ? "A friend" : name, handle: handle) }
}

struct FriendshipRow: Codable, Equatable {
    var requester: UUID
    var addressee: UUID
    var status: String
    var requester_profile: ProfileRow?
    var addressee_profile: ProfileRow?

    static func circle(from rows: [FriendshipRow], me: UUID) -> FriendCircle {
        var circle = FriendCircle()
        for row in rows {
            let theyAsked = row.addressee == me
            guard let other = (theyAsked ? row.requester_profile : row.addressee_profile)?.friend else { continue }
            if row.status == "accepted" {
                circle.friends.append(other)
            } else if theyAsked {
                circle.requests.append(other)
            } else {
                circle.sent.append(other)
            }
        }
        circle.friends.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return circle
    }
}

struct PostRow: Codable, Equatable {
    var id: UUID
    var title: String
    var blocks: [Block]
    var status: String
    var audience: [UUID]?
    var date: Date
    var author: ProfileRow?

    var post: Post {
        var post = Post(
            id: id,
            author: author?.friend ?? Person(name: "A friend"),
            title: title,
            date: date,
            blocks: blocks,
            status: status == "published" ? .published : .draft
        )
        post.audience = audience.map { Set($0) }
        return post
    }
}

/// What the app writes. The author is set by the server from the signed-in account.
struct PostWrite: Codable, Equatable {
    var id: UUID
    var title: String
    var blocks: [Block]
    var status: String
    var audience: [UUID]?
    var date: Date
    var updated_at: Date

    init(_ post: Post) {
        id = post.id
        title = post.title
        blocks = post.blocks
        status = post.status == .published ? "published" : "draft"
        audience = post.audience.map { Array($0).sorted { $0.uuidString < $1.uuidString } }
        date = post.date
        updated_at = .now
    }

    // Written out so that "all your friends" sends audience: null instead of leaving the old list.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(blocks, forKey: .blocks)
        try c.encode(status, forKey: .status)
        try c.encode(audience, forKey: .audience)
        try c.encode(date, forKey: .date)
        try c.encode(updated_at, forKey: .updated_at)
    }
}
