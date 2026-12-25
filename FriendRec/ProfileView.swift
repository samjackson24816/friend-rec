import SwiftUI

/// Opened by value like every other page, so pages stack in the right order.
private struct FriendListPage: Hashable {}

struct ProfileView: View {
    @Environment(Store.self) private var store
    @State private var path = NavigationPath()
    @State private var isConfirmingReset = false
    @State private var isEditing = false
    @State private var isAddingFriend = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    HStack(spacing: 16) {
                        Avatar(name: store.me.name, photo: store.me.photo, size: 64)
                        VStack(alignment: .leading) {
                            Text(store.me.name).font(.title3.weight(.semibold))
                            Text("@\(store.me.username)").foregroundStyle(.secondary)
                        }
                    }
                }

                if !store.incoming.isEmpty {
                    Section("Friend requests") {
                        ForEach(store.people(store.incoming)) { person in
                            HStack {
                                PersonLabel(person: person)
                                Spacer()
                                Button("Decline") { store.declineRequest(person.id) }.buttonStyle(.bordered)
                                Button("Accept") { store.acceptFriend(person.id) }.buttonStyle(.borderedProminent)
                            }
                        }
                    }
                }

                Section {
                    Button("Add Friend") { isAddingFriend = true }
                    NavigationLink("View Friend List", value: FriendListPage())
                    Toggle("Show My Friends", isOn: Binding(
                        get: { store.me.showsFriends }, set: { store.setShowsFriends($0) }))
                } header: {
                    Text("Friends")
                } footer: {
                    Text(store.me.showsFriends
                         ? "Anyone can see your list."
                         : "Your list is hidden. You still appear on other people's lists if they show theirs.")
                }

                Section("Your recommendations") {
                    if store.mine.isEmpty { Text("Nothing yet").foregroundStyle(.secondary) }
                    ForEach(store.mine) { rec in
                        RecommendationLink(rec: rec, showsAuthor: false)
                    }
                }

                Section {
                    Button("Reset Sample Data", role: .destructive) { isConfirmingReset = true }
                        .confirmationDialog("Reset everything?", isPresented: $isConfirmingReset,
                                            titleVisibility: .visible) {
                            Button("Reset", role: .destructive) { store.resetToSampleData() }
                        } message: {
                            Text("Your posts and friend changes will be deleted.")
                        }
                } footer: {
                    Text("For testing. This draft uses made-up friends and stores everything on this device.")
                }
            }
            .navigationTitle("Profile")
            .toolbar { Button("Edit") { isEditing = true } }
            .sheet(isPresented: $isEditing) { EditProfileView(me: store.me) }
            .sheet(isPresented: $isAddingFriend) { AddFriendView() }
            .appDestinations()
            .navigationDestination(for: FriendListPage.self) { _ in FriendsView() }
        }
        .environment(\.openPerson) { path.append($0) }
    }
}
