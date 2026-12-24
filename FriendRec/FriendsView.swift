import SwiftUI

/// Your friend list, opened from Profile.
struct FriendsView: View {
    @Environment(Store.self) private var store
    @State private var isAdding = false

    var body: some View {
        List(store.friends) { friend in
            NavigationLink(value: friend.id) { PersonLabel(person: friend) }
        }
        .overlay {
            if store.friends.isEmpty {
                ContentUnavailableView("No Friends Yet", systemImage: "person.2",
                                       description: Text("Add friends to trade recommendations."))
            }
        }
        .navigationTitle("Friends")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Add Friend", systemImage: "person.badge.plus") { isAdding = true }
        }
        .sheet(isPresented: $isAdding) { AddFriendView() }
    }
}

struct PersonLabel: View {
    let person: Person

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: person.name, photo: person.photo)
            VStack(alignment: .leading) {
                Text(person.name)
                Text("@\(person.username)").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

struct AddFriendView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var results: [Person] {
        guard !search.isEmpty else { return store.nonFriends }
        return store.nonFriends.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.username.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List(results) { person in
                HStack {
                    PersonLabel(person: person)
                    Spacer()
                    Button("Add") { store.addFriend(person.id) }.buttonStyle(.bordered)
                }
            }
            .overlay {
                if results.isEmpty {
                    ContentUnavailableView("No People Found", systemImage: "magnifyingglass")
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Name or username")
            .navigationTitle("Add Friend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct PersonView: View {
    @Environment(Store.self) private var store
    let personID: String
    @State private var isConfirmingRemoval = false

    var body: some View {
        if let person = store.person(personID) {
            let isFriend = store.isFriend(personID)
            List {
                Section {
                    HStack(spacing: 12) {
                        Avatar(name: person.name, photo: person.photo, size: 48)
                        VStack(alignment: .leading) {
                            Text("@\(person.username)")
                            if let counts = store.friendCounts(of: personID) {
                                Text("^[\(counts.total) friend](inflect: true) · \(counts.mutual) mutual")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                }

                Section("Their recommendations") {
                    let theirs = store.recommendations(from: personID, visibleTo: Store.myID)
                    if theirs.isEmpty {
                        Text(isFriend ? "Nothing yet" : "Add \(person.name) to see their recommendations.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(theirs) { RecommendationLink(rec: $0, showsAuthor: false) }
                }

                if isFriend {
                    Section("What they can see from you") {
                        let yours = store.recommendations(from: Store.myID, visibleTo: personID)
                        if yours.isEmpty { Text("Nothing yet").foregroundStyle(.secondary) }
                        ForEach(yours) { RecommendationLink(rec: $0, showsAuthor: false) }
                    }
                }

                Section("Friends") {
                    if person.showsFriends {
                        let others = store.people(person.friendIDs)
                        if others.isEmpty { Text("No friends yet").foregroundStyle(.secondary) }
                        ForEach(others) { other in
                            if other.id == Store.myID {
                                PersonLabel(person: other)
                            } else {
                                NavigationLink(value: other.id) { PersonLabel(person: other) }
                            }
                        }
                    } else {
                        Label("This friend list is private", systemImage: "lock").foregroundStyle(.secondary)
                    }
                }

                Section {
                    if isFriend {
                        Button("Remove Friend", role: .destructive) { isConfirmingRemoval = true }
                            .confirmationDialog("Remove \(person.name)?", isPresented: $isConfirmingRemoval,
                                                titleVisibility: .visible) {
                                Button("Remove Friend", role: .destructive) { store.removeFriend(personID) }
                            } message: {
                                Text("You'll stop seeing each other's recommendations.")
                            }
                    } else {
                        Button("Add Friend") { store.addFriend(personID) }
                    }
                }
            }
            .navigationTitle(person.name)
        }
    }
}
