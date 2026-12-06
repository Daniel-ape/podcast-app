import SwiftUI

@main
struct WaveApp: App {
    @StateObject private var library: Library
    @StateObject private var player: Player
    @StateObject private var catalog = CatalogService()

    init() {
        if Shot.isActive {
            UserDefaults.standard.set(Shot.onboardingPage == nil, forKey: "onboarded")
            if Shot.onboardingPage == nil { UserDefaults.standard.set("Daniel", forKey: "userName") }
        }
        let lib = Library()
        _library = StateObject(wrappedValue: lib)
        _player = StateObject(wrappedValue: Player(library: lib))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(player.clock)
                .environmentObject(catalog)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
    }
}
