import SwiftUI

@main
struct FriendRecApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

private struct MainView: View {
    private enum Page { case forYou, add, profile }

    @State private var page = Page.forYou
    @State private var isComposing = false
    @State private var forYouPath = NavigationPath()

    /// Add is a button that looks like a tab: it opens the form and leaves you where you were.
    private var selection: Binding<Page> {
        Binding(get: { page }, set: { new in
            if new == .add { isComposing = true } else { page = new }
        })
    }

    var body: some View {
        TabView(selection: selection) {
            Tab("For You", systemImage: "tray", value: .forYou) { ForYouView(path: $forYouPath) }
            Tab("Add", systemImage: "plus", value: .add) { Color.clear }
            Tab("Profile", systemImage: "person.crop.circle", value: .profile) { ProfileView() }
        }
        .sheet(isPresented: $isComposing) {
            ComposeView {
                forYouPath = NavigationPath()
                page = .forYou
            }
        }
    }
}
