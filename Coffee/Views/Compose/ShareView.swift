import SwiftUI

/// The calm last step: see how the post shows up, choose who sees it, then Share.
struct ShareView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let post: Post
    /// Closes the whole composer once the post is shared or kept as a draft.
    var onDone: () -> Void

    @State private var everyone = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ready to share")
                        .font(CoffeeFont.screenTitle)
                        .foregroundStyle(Color.ink)
                        .padding(.bottom, 10)
                    PostCard(post: post, showsAuthor: true)
                    SmallCapsLabel("This is how it shows up in your friends' feed.")
                        .padding(.bottom, 18)
                    SmallCapsLabel("Who sees it")
                    VStack(spacing: 0) {
                        Divider().overlay(Color.rule)
                        choice("All your friends", selected: everyone) { everyone = true }
                        Divider().overlay(Color.rule)
                        choice("Just a few", selected: !everyone) { everyone = false }
                        Divider().overlay(Color.rule)
                    }
                }
                .padding(.horizontal, 24)
            }
            VStack(spacing: 4) {
                Button("Share") {
                    store.share(post, to: .allFriends)
                    onDone()
                }
                .buttonStyle(.primaryPill)
                Button("Keep as a draft") {
                    store.saveDraft(post)
                    onDone()
                }
                .buttonStyle(.quiet)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 28)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.icon)
                    .accessibilityLabel("Back to writing")
                Spacer()
            }
            .padding(.horizontal, 8)
        }
        .background(Color.paper)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .strokeBorder(Color.ink.opacity(selected ? 1 : 0.45), lineWidth: 1.5)
                    .overlay { if selected { Circle().fill(Color.ink).padding(5) } }
                    .frame(width: 20, height: 20)
                Text(title).font(CoffeeFont.body).foregroundStyle(Color.ink)
                Spacer()
            }
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
