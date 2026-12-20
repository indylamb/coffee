import SwiftUI

/// Friends' posts as calm cards, about a third of the screen each. No counts, no likes, no timestamps.
struct FeedView: View {
    @Environment(AppStore.self) private var store
    var onWrite: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(store.feed) { post in
                        NavigationLink(value: post) {
                            PostCard(post: post, showsAuthor: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .refreshable { await store.refresh() }
            .overlay {
                if store.feed.isEmpty {
                    Text("When friends share something, it shows up here.")
                        .font(CoffeeFont.body)
                        .foregroundStyle(Color.inkSoft)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Wordmark()
                    Spacer()
                    Button(action: onWrite) { Image(systemName: "pencil") }
                        .buttonStyle(.icon)
                        .accessibilityLabel("Write a post")
                }
                .padding(.leading, 20)
                .padding(.trailing, 8)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .background(Color.paper)
            }
            .background(Color.paper)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Post.self) { ReaderView(post: $0) }
        }
    }
}

/// Name, title, a few lines, and up to three photo previews.
struct PostCard: View {
    let post: Post
    var showsAuthor: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsAuthor { SmallCapsLabel(post.author.name) }
            Text(post.title)
                .font(CoffeeFont.cardTitle)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
            if !post.excerpt.isEmpty {
                Text(post.excerpt)
                    .font(CoffeeFont.body)
                    .foregroundStyle(Color.ink)
                    .lineSpacing(4)
                    .lineLimit(3)
            }
            if !post.media.isEmpty {
                MediaStrip(media: post.media)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .contentShape(Rectangle())
        .environment(\.mediaOwner, post.author.id)
    }
}

/// Up to three tiles; the last one says how many more there are.
struct MediaStrip: View {
    let media: [Block]
    var height: CGFloat = 84

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(media.prefix(3).enumerated()), id: \.element.id) { index, block in
                MediaImage(block: block)
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay {
                        if index == 2 && media.count > 3 {
                            Text("+\(media.count - 3)")
                                .font(CoffeeFont.body)
                                .foregroundStyle(.white.opacity(0.9))
                        } else if block.kind == .video {
                            PlayBadge(size: 30)
                        }
                    }
            }
        }
    }
}

struct PlayBadge: View {
    var size: CGFloat = 36
    var body: some View {
        Circle()
            .fill(.white.opacity(0.92))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "play.fill")
                    .font(.system(size: size * 0.36))
                    .foregroundStyle(Color.ink)
                    .offset(x: size * 0.04)
            }
            .accessibilityLabel("Video")
    }
}
