import SwiftUI

/// Your own posts. Published by default, Drafts one tap away. Settings live behind the gear.
struct JournalView: View {
    @Environment(AppStore.self) private var store
    var onWrite: () -> Void
    var onOpenDraft: (Post) -> Void

    @State private var showingDrafts = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        Avatar(person: store.me, size: 56)
                        Text(store.me.name).font(CoffeeFont.newsreader(21)).foregroundStyle(Color.ink)
                    }
                    SegmentedPills(left: "Published", right: "Drafts", rightSelected: $showingDrafts)

                    let posts = showingDrafts ? store.drafts : store.published
                    VStack(spacing: 0) {
                        Divider().overlay(Color.rule)
                        if posts.isEmpty {
                            Text(showingDrafts ? "No drafts. Anything you start saves here on its own." : "Nothing published yet.")
                                .font(CoffeeFont.body)
                                .foregroundStyle(Color.inkSoft)
                                .padding(.vertical, 24)
                        }
                        ForEach(posts) { post in
                            if post.status == .draft {
                                Button { onOpenDraft(post) } label: { JournalRow(post: post) }
                                    .buttonStyle(.plain)
                            } else {
                                NavigationLink(value: post) { JournalRow(post: post) }
                                    .buttonStyle(.plain)
                            }
                            Divider().overlay(Color.rule)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Text("Journal").font(CoffeeFont.screenTitle).foregroundStyle(Color.ink)
                    Spacer()
                    Button(action: onWrite) { Image(systemName: "pencil") }
                        .buttonStyle(.icon)
                        .accessibilityLabel("Write a post")
                    NavigationLink(value: "settings") { Image(systemName: "gearshape") }
                        .buttonStyle(.icon)
                        .accessibilityLabel("Settings")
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
            .navigationDestination(for: String.self) { _ in SettingsView() }
        }
    }
}

struct JournalRow: View {
    let post: Post

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                SmallCapsLabel(post.monthLabel)
                Text(post.title.isEmpty ? "Untitled" : post.title)
                    .font(CoffeeFont.cardTitle)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                if !post.excerpt.isEmpty {
                    Text(post.excerpt)
                        .font(CoffeeFont.body)
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if let first = post.media.first {
                MediaImage(block: first)
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
        .padding(.vertical, 18)
        .contentShape(Rectangle())
    }
}

/// Two options in a soft beige track; the chosen one sits on white.
struct SegmentedPills: View {
    let left: String
    let right: String
    @Binding var rightSelected: Bool

    var body: some View {
        HStack(spacing: 4) {
            segment(left, selected: !rightSelected) { rightSelected = false }
            segment(right, selected: rightSelected) { rightSelected = true }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondaryPill))
    }

    private func segment(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(CoffeeFont.newsreader(15))
                .foregroundStyle(selected ? Color.ink : Color.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.card)
                            .shadow(color: Color.ink.opacity(0.06), radius: 2, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct Avatar: View {
    let person: Person
    var size: CGFloat = 44

    var body: some View {
        Circle()
            .fill(Color.secondaryPill)
            .frame(width: size, height: size)
            .overlay {
                Text(person.initial)
                    .font(CoffeeFont.newsreader(size * 0.42))
                    .foregroundStyle(Color.ink)
            }
            .accessibilityHidden(true)
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings").font(CoffeeFont.screenTitle).foregroundStyle(Color.ink).padding(.bottom, 16)
            ForEach(["Your name and photo", "Notifications", "Privacy", "Sign out"], id: \.self) { row in
                Text(row).font(CoffeeFont.body).foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                Divider().overlay(Color.rule)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.icon)
                    .accessibilityLabel("Back")
                Spacer()
            }
            .padding(.horizontal, 8)
        }
        .background(Color.paper)
        .toolbar(.hidden, for: .navigationBar)
    }
}
