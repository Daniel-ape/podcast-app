import SwiftUI
import UIKit

@main
struct WaveApp: App {
    @StateObject private var library: Library
    @StateObject private var player: Player
    @StateObject private var catalog = CatalogService()
    /// Appens språk (sv, fi, en). Byts det byggs hela appen om på det nya språket.
    @AppStorage("lang") private var lang = "sv"
    /// Temat (athena, oled, dynamic). Byts det byggs appen om med de nya färgerna.
    @AppStorage("appTheme") private var theme = "athena"
    @AppStorage("accent") private var accent = "gold"

    init() {
        I18n.install()
        // Inga rullningslister vid sidan när man scrollar
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
        if Shot.isActive {
            UserDefaults.standard.set(Shot.onboardingPage == nil, forKey: "onboarded")
            if Shot.onboardingPage == nil { UserDefaults.standard.set("Daniel", forKey: "userName") }
        }
        CastManager.setup()
        // Systemets egna texter och nästa start följer också språket som valts i appen
        let chosen = UserDefaults.standard.string(forKey: "lang") ?? "sv"
        UserDefaults.standard.set([chosen], forKey: "AppleLanguages")
        let lib = Library()
        NewEpisodes.library = lib
        _library = StateObject(wrappedValue: lib)
        _player = StateObject(wrappedValue: Player(library: lib))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(lang + theme + accent)
                // Text("…"), Button("…") osv. slås upp i appens valda språk (sv/fi/en.lproj)
                .environment(\.locale, Locale(identifier: lang))
                // Spara språket för systemet direkt, så att det gäller även efter nästa start
                .onChange(of: lang) { _, new in UserDefaults.standard.set([new], forKey: "AppleLanguages") }
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(player.clock)
                .environmentObject(catalog)
                .scrollIndicators(.hidden)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
        }
        // Notiser om nya avsnitt: iOS väcker appen i bakgrunden då och då
        .backgroundTask(.appRefresh(NewEpisodes.taskID)) {
            await NewEpisodes.runInBackground()
        }
    }
}
