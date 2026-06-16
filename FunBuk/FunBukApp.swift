import SwiftUI

@main
struct FunBukApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var online = OnlineStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(online)
        }
    }
}
