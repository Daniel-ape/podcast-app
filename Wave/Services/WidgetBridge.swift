import Foundation
import UIKit
import WidgetKit

/// Skickar det man lyssnar på till hemskärmswidgeten.
/// Appgruppen följer inte med när appen sideloadas med ett gratis Apple-ID, så uppgifterna sparas i databasen
/// (tabellen widget_state) under telefonens leverantörs-ID, som widgeten också kan läsa.
enum WidgetBridge {
    private static var pending: Task<Void, Never>?

    static func update(_ e: Episode?, position: Double, duration: Double, playing: Bool = false, rate: Double = 1) {
        guard let e else { return }
        // Flera ändringar i rad (t.ex. snabba hopp) skickas som en
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            await upload(e, position: position, duration: duration, playing: playing, rate: rate)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private static func upload(_ e: Episode, position: Double, duration: Double, playing: Bool, rate: Double) async {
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
            "playing": playing, "position": position, "duration": duration, "rate": rate,
            "updated_at": ISO8601DateFormatter().string(from: Date()),
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body.compactMapValues { $0 })
        _ = try? await URLSession.shared.data(for: req)
    }
}
