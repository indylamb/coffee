import Foundation

/// Everything the app asks of the server. `SupabaseBackend` is the real one; tests use a fake.
/// The web companion will talk to the same tables (see supabase/migrations).
protocol Backend: AnyObject, Sendable {
    /// The signed-in account, if a session is saved on the phone.
    func currentUserID() async -> UUID?

    /// Emails a six-digit sign-in code. Creates the account the first time.
    func sendCode(to email: String) async throws
    /// Checks the code and signs in. Returns the account id.
    func verify(email: String, code: String) async throws -> UUID
    /// Signs in with the token from Sign in with Apple. Creates the account the first time.
    func signInWithApple(idToken: String, nonce: String) async throws -> UUID
    func signOut() async throws

    func profile(_ id: UUID) async throws -> Person
    func setName(_ name: String) async throws

    func circle() async throws -> FriendCircle
    func findPeople(_ query: String) async throws -> [Person]
    /// Asks someone to be friends. If they had already asked you, you become friends.
    func requestFriend(_ id: UUID) async throws
    func accept(_ id: UUID) async throws

    /// Friends' published posts you're allowed to see, newest first.
    func feed() async throws -> [Post]
    /// Your own posts, drafts included.
    func myPosts() async throws -> [Post]
    func save(_ post: Post) async throws
    func delete(_ postID: UUID, mediaFiles: [String]) async throws

    func upload(file: String, data: Data, contentType: String) async throws
    func download(file: String, owner: UUID) async throws -> Data
}

/// Your friends, the requests waiting for you, and the ones you've sent.
struct FriendCircle: Equatable {
    var friends: [Person] = []
    var requests: [Person] = []
    var sent: [Person] = []
}

enum MediaType {
    static func contentType(for file: String) -> String {
        switch (file as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "heic": return "image/heic"
        case "mp4", "m4v": return "video/mp4"
        default: return "video/quicktime"
        }
    }
}
