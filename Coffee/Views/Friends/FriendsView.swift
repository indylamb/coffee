import SwiftUI

/// Your circle: search to add, requests to accept, and everyone you're friends with.
struct FriendsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var found: [Person] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Friends")
                    .font(CoffeeFont.screenTitle)
                    .foregroundStyle(Color.ink)
                    .padding(.top, 14)
                    .padding(.bottom, 16)

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(Color.inkSoft)
                    TextField("Find a friend by name or code", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(CoffeeFont.body)
                        .foregroundStyle(Color.ink)
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondaryPill))
                .padding(.bottom, 26)

                if !newPeople.isEmpty {
                    SmallCapsLabel("People").padding(.bottom, 8)
                    Divider().overlay(Color.rule)
                    ForEach(newPeople) { person in
                        row(person) {
                            if store.sent.contains(where: { $0.id == person.id }) {
                                Text("Asked").font(CoffeeFont.button).foregroundStyle(Color.inkSoft)
                            } else {
                                Button("Add") { withAnimation { store.requestFriend(person) } }
                                    .buttonStyle(.primaryPill)
                            }
                        }
                        Divider().overlay(Color.rule)
                    }
                    Spacer().frame(height: 26)
                }

                if !store.requests.isEmpty {
                    SmallCapsLabel("Requests").padding(.bottom, 8)
                    Divider().overlay(Color.rule)
                    ForEach(store.requests) { person in
                        row(person) {
                            Button("Accept") { withAnimation { store.accept(person) } }
                                .buttonStyle(.primaryPill)
                        }
                        Divider().overlay(Color.rule)
                    }
                    .padding(.bottom, 0)
                    Spacer().frame(height: 26)
                }

                SmallCapsLabel("Friends").padding(.bottom, 8)
                Divider().overlay(Color.rule)
                ForEach(filtered) { person in
                    row(person) { EmptyView() }
                    Divider().overlay(Color.rule)
                }

                if !store.sent.isEmpty && query.isEmpty {
                    ForEach(store.sent) { person in
                        row(person) {
                            Text("Asked").font(CoffeeFont.button).foregroundStyle(Color.inkSoft)
                        }
                        Divider().overlay(Color.rule)
                    }
                }

                if let handle = store.me.handle {
                    ShareLink(item: "Come read my letters on Coffee. Find me with my code: \(handle)") {
                        Text("Invite someone")
                    }
                    .buttonStyle(.secondaryPill)
                    .padding(.top, 20)
                    SmallCapsLabel("Your code is \(handle)")
                        .padding(.top, 12)
                } else {
                    Button("Invite someone by link") {}
                        .buttonStyle(.secondaryPill)
                        .padding(.top, 20)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.paper)
        .refreshable { await store.refresh() }
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            found = await store.findPeople(query)
        }
    }

    /// Search results who aren't already friends or waiting on you.
    private var newPeople: [Person] {
        let known = Set((store.friends + store.requests).map(\.id))
        return found.filter { !known.contains($0.id) }
    }

    private var filtered: [Person] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? store.friends : store.friends.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    private func row<Trailing: View>(_ person: Person, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 14) {
            Avatar(person: person, size: 44)
            Text(person.name).font(CoffeeFont.body).foregroundStyle(Color.ink)
            Spacer()
            trailing()
        }
        .frame(minHeight: 68)
    }
}
