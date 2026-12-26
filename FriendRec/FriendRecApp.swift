import SwiftUI

@main
struct FriendRecApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            Group {
                if store.hasChosenUsername { MainView() } else { ChooseUsernameView() }
            }
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

private struct MainView: View {
    private enum Page { case forYou, add, profile }

    @Environment(Store.self) private var store
    @State private var page = Page.forYou
    @State private var forYouPath = NavigationPath()
    /// Changing this empties the Add form. Otherwise it keeps what's typed while you look at other tabs.
    @State private var draftID = UUID()

    var body: some View {
        TabView(selection: $page) {
            Tab("Recs For You", systemImage: "tray", value: .forYou) {
                ForYouView(path: $forYouPath) { page = .add }
            }
            Tab("Add", systemImage: "plus", value: .add) {
                ComposeView(onClear: { draftID = UUID() }, onPost: {
                    draftID = UUID()
                    forYouPath = NavigationPath()
                    page = .forYou
                })
                .id(draftID)
            }
            Tab("Profile", systemImage: "person.crop.circle", value: .profile) { ProfileView() }
                .badge(store.incoming.count)
        }
    }
}
