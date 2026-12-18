import SwiftUI

/// Your circle: search to add, requests to accept, and everyone you're friends with.
struct FriendsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""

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
                    TextField("Find a friend by name or number", text: $query)
                        .font(CoffeeFont.body)
                        .foregroundStyle(Color.ink)
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondaryPill))
                .padding(.bottom, 26)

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

                Button("Invite someone by link") {}
                    .buttonStyle(.secondaryPill)
                    .padding(.top, 20)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.paper)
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
