import Foundation

/// Används bara när GitHub tar skärmbilder i simulatorn: appen startas med `-shot <skärm>`.
/// Vid vanlig användning gör den ingenting.
enum Shot {
    /// Felsökning av skärmbilderna: skriver till Documents/shotlog.txt (som skriptet skriver ut i loggen)
    static func log(_ text: String) {
        guard screen != nil, let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = dir.appendingPathComponent("shotlog.txt")
        let line = "\(Date().timeIntervalSince1970) \(text)\n"
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
        else { try? Data(line.utf8).write(to: url) }
    }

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
