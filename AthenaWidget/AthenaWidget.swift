import WidgetKit
import SwiftUI

/// Det appen sparar till widgeten (i den delade appgruppen)
struct WidgetEpisode {
    let title: String
    let podcast: String
    let progress: Double
    let minutesLeft: Int
    let image: UIImage?
}

private let groupID = "group.com.danielape.wave"

struct Entry: TimelineEntry {
    let date: Date
    let episode: WidgetEpisode?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, episode: WidgetEpisode(title: "Avsnittets titel", podcast: "Podden", progress: 0.4, minutesLeft: 23, image: nil))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, episode: load() ?? placeholder(in: context).episode))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // Appen säger till när något ändras; annars en koll var 15:e minut
        let next = Date.now.addingTimeInterval(15 * 60)
        if let local = load() {
            completion(Timeline(entries: [Entry(date: .now, episode: local)], policy: .after(next)))
            return
        }
        // Ingen delad appgrupp (sideloadad med gratis Apple-ID): hämta från databasen i stället
        Task {
            let remote = await fetchRemote()
            completion(Timeline(entries: [Entry(date: .now, episode: remote)], policy: .after(next)))
        }
    }

    private func fetchRemote() async -> WidgetEpisode? {
        guard let device = UIDevice.current.identifierForVendor?.uuidString,
              let url = URL(string: Config.supabaseURL + "/rest/v1/widget_state?device=eq.\(device)&select=*") else { return nil }
        var req = URLRequest(url: url)
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let row = rows.first, let title = row["title"] as? String else { return nil }
        var image: UIImage?
        if let s = row["art"] as? String, let u = URL(string: s), let (img, _) = try? await URLSession.shared.data(from: u) {
            image = UIImage(data: img)?.preparingThumbnail(of: CGSize(width: 300, height: 300))
        }
        return WidgetEpisode(title: title, podcast: row["podcast"] as? String ?? "",
                             progress: (row["progress"] as? NSNumber)?.doubleValue ?? 0,
                             minutesLeft: (row["minutes_left"] as? NSNumber)?.intValue ?? 0, image: image)
    }

    private func load() -> WidgetEpisode? {
        guard let d = UserDefaults(suiteName: groupID), let title = d.string(forKey: "w.title") else { return nil }
        var image: UIImage?
        if let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
            image = UIImage(contentsOfFile: dir.appendingPathComponent("widget-art.jpg").path)
        }
        return WidgetEpisode(title: title, podcast: d.string(forKey: "w.podcast") ?? "",
                             progress: d.double(forKey: "w.progress"), minutesLeft: d.integer(forKey: "w.left"), image: image)
    }
}

private let gold = Color(red: 0.788, green: 0.698, blue: 0.486)
private let navy = Color(red: 0.020, green: 0.035, blue: 0.086)

struct WidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        Group {
            if let e = entry.episode {
                if family == .systemSmall { small(e) } else { medium(e) }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "headphones").font(.title).foregroundStyle(gold)
                    Text("Öppna Athena och börja lyssna").font(.caption).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8))
                }
            }
        }
        .widgetURL(URL(string: "athena://resume"))
        .containerBackground(for: .widget) {
            ZStack {
                navy
                if let img = entry.episode?.image {
                    Image(uiImage: img).resizable().scaledToFill().blur(radius: 30).opacity(0.45)
                }
                LinearGradient(colors: [.clear, navy.opacity(0.8)], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private func art(_ e: WidgetEpisode, _ size: CGFloat) -> some View {
        Group {
            if let img = e.image { Image(uiImage: img).resizable().scaledToFill() } else { gold.opacity(0.3) }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.16, style: .continuous))
    }

    private func bar(_ e: WidgetEpisode) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(gold).frame(width: g.size.width * max(0.03, min(1, e.progress)))
            }
        }
        .frame(height: 4)
    }

    private func small(_ e: WidgetEpisode) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                art(e, 52)
                Spacer()
                Image(systemName: "play.circle.fill").font(.system(size: 28)).foregroundStyle(gold)
            }
            Spacer(minLength: 0)
            Text(e.title).font(.caption.weight(.bold)).lineLimit(2).foregroundStyle(.white)
            bar(e)
        }
    }

    private func medium(_ e: WidgetEpisode) -> some View {
        HStack(spacing: 14) {
            art(e, 110)
            VStack(alignment: .leading, spacing: 4) {
                Text("FORTSÄTT LYSSNA").font(.caption2.weight(.heavy)).foregroundStyle(gold)
                Text(e.title).font(.subheadline.weight(.bold)).lineLimit(2).foregroundStyle(.white)
                Text(e.podcast).font(.caption).lineLimit(1).foregroundStyle(.white.opacity(0.65))
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    bar(e)
                    Text("\(e.minutesLeft) min").font(.caption2.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
                }
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text("Spela")
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(navy)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(gold, in: Capsule())
            }
        }
    }
}

@main
struct AthenaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AthenaContinue", provider: Provider()) { entry in
            WidgetView(entry: entry)
        }
        .configurationDisplayName("Fortsätt lyssna")
        .description("Avsnittet du lyssnar på, ett tryck bort.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
