import SwiftUI

struct ForYouView: View {
    @Environment(Store.self) private var store
    @Binding var path: NavigationPath
    @State private var isComposing = false

    var body: some View {
        NavigationStack(path: $path) {
            List(store.forMe) { RecommendationLink(rec: $0) }
                .overlay {
                    if store.forMe.isEmpty {
                        ContentUnavailableView(store.archived.isEmpty ? "No Recommendations Yet" : "No New Recommendations",
                                               systemImage: "tray",
                                               description: Text("Recommendations from your friends show up here."))
                    }
                }
                .navigationTitle("For You")
                .appDestinations()
                .navigationDestination(for: ArchivedPage.self) { _ in ArchivedView() }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        NavigationLink(value: ArchivedPage()) { Label("Archived", systemImage: "archivebox") }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("New Recommendation", systemImage: "plus") { isComposing = true }
                    }
                }
                .sheet(isPresented: $isComposing) { ComposeView() }
        }
    }
}

/// Opened by value like every other page. Mixing in a view-based link puts pages in the wrong order.
private struct ArchivedPage: Hashable {}

/// Friends' recommendations you moved out of For You.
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
