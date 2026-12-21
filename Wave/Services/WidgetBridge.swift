import Foundation
import UIKit
import WidgetKit

/// Sparar avsnittet man lyssnar på till hemskärmswidgeten (via den delade appgruppen).
/// Fungerar bara om appen är signerad med appgruppen; annars visar widgeten "Öppna Athena".
enum WidgetBridge {
    private static let groupID = "group.com.danielape.wave"
    private static var lastArt: String?

    static func update(_ e: Episode?, position: Double, duration: Double) {
        guard let d = UserDefaults(suiteName: groupID) else { return }
        guard let e else { return }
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
    }
}
