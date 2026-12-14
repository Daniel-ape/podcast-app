import Foundation

/// Används bara när GitHub tar skärmbilder i simulatorn: appen startas med `-shot <skärm>`.
/// Vid vanlig användning gör den ingenting.
enum Shot {
    static let screen: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-shot"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()

    static var isActive: Bool { screen != nil }

    /// Välkomstsidan som ska visas, t.ex. "onboarding2" → 2
    static var onboardingPage: Int? {
        guard let s = screen, s.hasPrefix("onboarding") else { return nil }
        return Int(s.dropFirst("onboarding".count))
    }

    static let openSettings = Notification.Name("shotOpenSettings")
    static let openDiscover = Notification.Name("shotOpenDiscover")
}
