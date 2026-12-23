import SwiftUI
import UIKit

@main
struct WaveApp: App {
    @StateObject private var library: Library
    @StateObject private var player: Player
    @StateObject private var catalog = CatalogService()
    /// Appens språk (sv, fi, en). Byts det byggs hela appen om på det nya språket.
    @AppStorage("lang") private var lang = "sv"

    init() {
        I18n.install()
        // Inga rullningslister vid sidan när man scrollar
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
        if Shot.isActive {
            UserDefaults.standard.set(Shot.onboardingPage == nil, forKey: "onboarded")
            if Shot.onboardingPage == nil { UserDefaults.standard.set("Daniel", forKey: "userName") }
            // look_<tema>_<accent>_<meny>, t.ex. look_oled_blue_spotify. Andra bilder: standardutseendet.
            let look = (Shot.screen ?? "").hasPrefix("look_") ? (Shot.screen ?? "").split(separator: "_").map(String.init) : []
            // playertheme_<tema>: spelaren med det temat
            let pt = (Shot.screen ?? "").hasPrefix("playertheme_") ? String((Shot.screen ?? "").dropFirst(12)) : nil
            UserDefaults.standard.set(pt ?? (look.count > 1 ? look[1] : "athena"), forKey: "appTheme")
            UserDefaults.standard.set(look.count > 2 ? look[2] : "gold", forKey: "accent")
            UserDefaults.standard.set(look.count > 3 ? look[3] : "ios26", forKey: "dockStyle")
            // player_apple, player_spotify: spelaren i den stilen
            UserDefaults.standard.set((Shot.screen ?? "").hasPrefix("player_") ? String((Shot.screen ?? "").dropFirst(7)) : "athena", forKey: "playerStyle")
            // Statistikbilden: en påhittad tid som sparats med tystnadshopp
            UserDefaults.standard.set(Shot.screen == "pick_stats" ? 2580.0 : 0.0, forKey: "silenceSaved")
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
            Group {
                if let s = Shot.screen, s.hasPrefix("pick_"), s != "pick_stats" {
                    ShotPickerScreen(kind: String(s.dropFirst(5)))
                } else {
                    RootView()
                }
            }
                // Bara språket bygger om appen; tema och accentfärg byts direkt via Appearance
                .id(lang)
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
