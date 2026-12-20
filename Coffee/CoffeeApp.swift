import SwiftUI

@main
struct CoffeeApp: App {
    @State private var store = AppStore(backend: SupabaseBackend())
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.mediaFetcher, { [store] file, owner in await store.fetchMedia(file, owner: owner) })
                .preferredColorScheme(.light)
                .task { await store.start() }
        }
        .onChange(of: scenePhase) { old, phase in
            if phase != .active {
                try? store.saveNow()
            } else if old == .background {
                Task { await store.refresh() }
            }
        }
    }
}

enum Tab: CaseIterable {
    case feed, journal, friends

    var symbol: String {
        switch self {
        case .feed: return "cup.and.heat.waves"
        case .journal: return "book.closed"
        case .friends: return "person.2"
        }
    }

    var title: String {
        switch self {
        case .feed: return "Feed"
        case .journal: return "Journal"
        case .friends: return "Friends"
        }
    }
}

struct RootView: View {
    @State private var loading = true
    @State private var tab: Tab = .feed
    @State private var composing: Post?

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            if loading {
                LoadingView { withAnimation(.easeOut(duration: 0.4)) { loading = false } }
                    .transition(.opacity)
            } else if store.account == .checking {
                Color.paper.ignoresSafeArea()
            } else if store.account == .signedOut {
                SignInView().transition(.opacity)
            } else if store.account == .needsName {
                NameView().transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    Group {
                        switch tab {
                        case .feed: FeedView(onWrite: startPost)
                        case .journal: JournalView(onWrite: startPost, onOpenDraft: { composing = $0 })
                        case .friends: FriendsView()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    CoffeeTabBar(selection: $tab)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: store.account)
        .fullScreenCover(item: $composing) { post in
            ComposeView(post: post)
                .environment(store)
        }
    }

    @Environment(AppStore.self) private var store

    private func startPost() {
        composing = Post(author: store.me, title: "", date: .now, blocks: [
            Block(kind: .text, x: 0, y: 0, w: 6, h: 3, text: ""),
        ], status: .draft)
    }
}

/// Three icons, no labels, a hairline on top. Same paper as the screen.
struct CoffeeTabBar: View {
    @Binding var selection: Tab

    var body: some View {
        HStack {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                } label: {
                    Image(systemName: selection == tab ? tab.symbol + ".fill" : tab.symbol)
                        .font(.system(size: 21, weight: .light))
                        .foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.top, 6)
        .background(Color.paper)
        .overlay(alignment: .top) { Rectangle().fill(Color.rule).frame(height: 1) }
    }
}
