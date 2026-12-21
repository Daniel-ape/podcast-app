import Foundation
import UIKit
import WidgetKit

/// Sparar avsnittet man lyssnar på till hemskärmswidgeten (via den delade appgruppen).
/// Fungerar bara om appen är signerad med appgruppen; annars visar widgeten "Öppna Athena".
enum WidgetBridge {
    private static let groupID = "group.com.danielape.wave"
    private static var lastArt: String?

    static func update(_ e: Episode?, position: Double, duration: Double) {
        guard let e else { return }
        guard let d = UserDefaults(suiteName: groupID) else { upload(e, position: position, duration: duration); return }
        d.set(e.title, forKey: "w.title")
        d.set(e.podcastTitle, forKey: "w.podcast")
        d.set(duration > 0 ? position / duration : 0, forKey: "w.progress")
        d.set(max(0, Int((duration - position) / 60)), forKey: "w.left")
        if lastArt != e.artworkURL, let s = e.artworkURL, let url = URL(string: s),
           let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
            lastArt = s
            Task.detached {
                if let (data, _) = try? await URLSession.shared.data(from: url), let img = UIImage(data: data) {
                    let small = img.preparingThumbnail(of: CGSize(width: 300, height: 300)) ?? img
                    try? small.jpegData(compressionQuality: 0.8)?.write(to: dir.appendingPathComponent("widget-art.jpg"))
                }
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        upload(e, position: position, duration: duration)
    }

    /// Reservväg när appgruppen inte följer med vid signeringen (Sideloadly med gratis Apple-ID):
    /// avsnittet sparas i databasen under telefonens leverantörs-ID, som widgeten också kan läsa.
    private static func upload(_ e: Episode, position: Double, duration: Double) {
        guard let device = UIDevice.current.identifierForVendor?.uuidString,
              let url = URL(string: Config.supabaseURL + "/rest/v1/widget_state") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        let body: [String: Any?] = [
            "device": device, "title": e.title, "podcast": e.podcastTitle, "art": e.artworkURL,
            "progress": duration > 0 ? min(1, position / duration) : 0,
            "minutes_left": max(0, Int((duration - position) / 60)),
            "updated_at": ISO8601DateFormatter().string(from: Date()),
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body.compactMapValues { $0 })
        URLSession.shared.dataTask(with: req) { _, _, _ in
            Task { @MainActor in WidgetCenter.shared.reloadAllTimelines() }
        }.resume()
    }
}
