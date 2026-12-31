import SwiftUI

@main
struct CarteFedeltaApp: App {
    @StateObject private var store = CardStore()
    @StateObject private var shopping = ShoppingListStore()
    @StateObject private var seen = SeenFlyersStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(shopping)
                .environmentObject(seen)
        }
    }
}
