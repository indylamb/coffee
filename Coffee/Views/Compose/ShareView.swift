import SwiftUI

/// The calm last step: see how the post shows up, choose who sees it, then Share.
struct ShareView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let post: Post
    /// Closes the whole composer once the post is shared or kept as a draft.
    var onDone: () -> Void

    @State private var everyone = true
    @State private var chosen: Set<Person.ID> = []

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
                        choice("Just a few", selected: !everyone) { withAnimation(.easeOut(duration: 0.2)) { everyone = false } }
                        Divider().overlay(Color.rule)
                        if !everyone {
                            ForEach(store.friends) { friend in
                                friendRow(friend)
                                Divider().overlay(Color.rule)
                            }
                            .padding(.leading, 32)
                            .transition(.opacity)
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
            VStack(spacing: 4) {
                Button("Share") {
                    var shared = post
                    shared.audience = everyone ? nil : chosen
                    store.share(shared)
                    onDone()
                }
                .buttonStyle(.primaryPill)
                .disabled(!everyone && chosen.isEmpty)
                .opacity(!everyone && chosen.isEmpty ? 0.4 : 1)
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

    private func friendRow(_ friend: Person) -> some View {
        let on = chosen.contains(friend.id)
        return Button {
            if on { chosen.remove(friend.id) } else { chosen.insert(friend.id) }
        } label: {
            HStack(spacing: 12) {
                Avatar(person: friend, size: 32)
                Text(friend.name).font(CoffeeFont.body).foregroundStyle(Color.ink)
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(on ? Color.primaryPill : Color.ink.opacity(0.35))
            }
            .frame(height: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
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
