import SwiftUI
import UIKit

@main
struct WaveApp: App {
    @StateObject private var library: Library
    @StateObject private var player: Player
    @StateObject private var catalog = CatalogService()

    init() {
        // Inga rullningslister vid sidan när man scrollar
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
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
                .scrollIndicators(.hidden)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
    }
}
