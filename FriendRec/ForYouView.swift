import SwiftUI

struct ForYouView: View {
    @Environment(Store.self) private var store
    @Binding var path: NavigationPath
    let openAdd: () -> Void
    @State private var isAddingFriend = false

    var body: some View {
        NavigationStack(path: $path) {
            List(store.forMe) { RecommendationLink(rec: $0) }
                .overlay {
                    if store.forMe.isEmpty && store.friends.isEmpty {
                        ContentUnavailableView {
                            Label("Add Your Friends", systemImage: "person.2")
                        } description: {
                            Text("Their recommendations show up here once they accept.")
                        } actions: {
                            Button("Find People") { isAddingFriend = true }.buttonStyle(.borderedProminent)
                        }
                    } else if store.forMe.isEmpty {
                        ContentUnavailableView(store.archived.isEmpty ? "No Recommendations Yet" : "No New Recommendations",
                                               systemImage: "tray",
                                               description: Text("Recommendations for you show up here."))
                    }
                }
                .navigationTitle("Recs For You")
                .appDestinations()
                .navigationDestination(for: ArchivedPage.self) { _ in ArchivedView() }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        NavigationLink(value: ArchivedPage()) { Label("Archived", systemImage: "archivebox") }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("New Recommendation", systemImage: "plus") { openAdd() }
                    }
                }
                .sheet(isPresented: $isAddingFriend) { AddFriendView() }
        }
        .environment(\.openPerson) { path.append($0) }
    }
}

/// Opened by value like every other page. Mixing in a view-based link puts pages in the wrong order.
private struct ArchivedPage: Hashable {}

/// Friends' recommendations you moved out of Recs For You.
private struct ArchivedView: View {
    @Environment(Store.self) private var store

    var body: some View {
        List(store.archived) { RecommendationLink(rec: $0) }
            .overlay {
                if store.archived.isEmpty {
                    ContentUnavailableView("Nothing Archived", systemImage: "archivebox",
                                           description: Text("Swipe left on a recommendation to archive it."))
                }
            }
            .navigationTitle("Archived")
            .navigationBarTitleDisplayMode(.inline)
    }
}
