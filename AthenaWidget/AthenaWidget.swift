import WidgetKit
import SwiftUI
import AppIntents

/// Det appen har skickat till widgeten (via databasen)
struct WidgetEpisode {
    let title: String
    let podcast: String
    let playing: Bool
    let position: Double
    let duration: Double
    let rate: Double
    /// När appen skickade uppgifterna (för att räkna fram var man är nu medan det spelas)
    let updated: Date
    let image: UIImage?

    /// Var i avsnittet man är just nu
    func positionNow(_ now: Date = .now) -> Double {
        guard playing else { return position }
        return min(duration, position + now.timeIntervalSince(updated) * rate)
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let episode: WidgetEpisode?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, episode: WidgetEpisode(title: "Avsnittets titel", podcast: "Podden", playing: false,
                                                 position: 1200, duration: 3000, rate: 1, updated: .now, image: nil))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        Task { completion(Entry(date: .now, episode: await fetch() ?? placeholder(in: context).episode)) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let e = await fetch()
            // Spelar det: tidslinjen rör sig av sig själv, ny koll när avsnittet tar slut (eller om en kvart)
            var next = Date.now.addingTimeInterval(15 * 60)
            if let e, e.playing, e.rate > 0 {
                next = min(next, Date.now.addingTimeInterval(max(30, (e.duration - e.positionNow()) / e.rate)))
            }
            completion(Timeline(entries: [Entry(date: .now, episode: e)], policy: .after(next)))
        }
    }

    private func fetch() async -> WidgetEpisode? {
        guard let device = UIDevice.current.identifierForVendor?.uuidString,
              let url = URL(string: Config.supabaseURL + "/rest/v1/widget_state?device=eq.\(device)&select=*") else { return nil }
        var req = URLRequest(url: url)
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        req.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let row = rows.first, let title = row["title"] as? String else { return nil }
        var image: UIImage?
        if let s = row["art"] as? String, let u = URL(string: s), let (img, _) = try? await URLSession.shared.data(from: u) {
            image = UIImage(data: img)?.preparingThumbnail(of: CGSize(width: 300, height: 300))
        }
        let num = { (k: String) in (row[k] as? NSNumber)?.doubleValue ?? 0 }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let s = row["updated_at"] as? String ?? ""
        let updated = f.date(from: s) ?? ISO8601DateFormatter().date(from: s) ?? .now
        var duration = num("duration")
        if duration <= 0 { duration = max(1, num("minutes_left") * 60 / max(0.01, 1 - num("progress"))) }
        var position = num("position")
        if position <= 0 { position = num("progress") * duration }
        return WidgetEpisode(title: title, podcast: row["podcast"] as? String ?? "", playing: row["playing"] as? Bool ?? false,
                             position: position, duration: duration, rate: max(0.5, num("rate") == 0 ? 1 : num("rate")),
                             updated: updated, image: image)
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
        .widgetURL(URL(string: "athena://open"))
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

    /// Tidslinjen. Medan det spelas rör den sig av sig själv (räknas av systemet, sekund för sekund).
    @ViewBuilder private func bar(_ e: WidgetEpisode) -> some View {
        let now = Date.now
        if e.playing, e.duration > 0 {
            let start = now.addingTimeInterval(-e.positionNow(now) / e.rate)
            let end = start.addingTimeInterval(e.duration / e.rate)
            ProgressView(timerInterval: start...max(end, now.addingTimeInterval(1)), countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear)
                .tint(gold)
        } else {
            ProgressView(value: e.duration > 0 ? min(1, e.position / e.duration) : 0)
                .progressViewStyle(.linear)
                .tint(gold)
        }
    }

    /// Tid kvar: räknar ner live medan det spelas
    @ViewBuilder private func timeLeft(_ e: WidgetEpisode) -> some View {
        let now = Date.now
        if e.playing, e.duration > 0 {
            Text(timerInterval: now...now.addingTimeInterval(max(1, (e.duration - e.positionNow(now)) / e.rate)), countsDown: true)
                .monospacedDigit()
        } else {
            Text("\(max(0, Int((e.duration - e.position) / 60))) min")
        }
    }

    private func playButton(_ e: WidgetEpisode, size: CGFloat) -> some View {
        Button(intent: WidgetPlayPauseIntent()) {
            Image(systemName: e.playing ? "pause.fill" : "play.fill")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(navy)
                .frame(width: size, height: size)
                .background(gold, in: Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
    }

    private func skipButton(_ seconds: Int) -> some View {
        Button(intent: WidgetSkipIntent(seconds: seconds)) {
            Image(systemName: seconds < 0 ? "gobackward.30" : "goforward.30")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
        }
        .buttonStyle(.plain)
    }

    private func small(_ e: WidgetEpisode) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                art(e, 50)
                Spacer()
                playButton(e, size: 40)
            }
            Spacer(minLength: 0)
            Text(e.title).font(.caption.weight(.bold)).lineLimit(2).foregroundStyle(.white)
            bar(e)
        }
    }

    private func medium(_ e: WidgetEpisode) -> some View {
        HStack(spacing: 14) {
            art(e, 112)
            VStack(alignment: .leading, spacing: 4) {
                Text(e.title).font(.subheadline.weight(.bold)).lineLimit(2).foregroundStyle(.white)
                Text(e.podcast).font(.caption).lineLimit(1).foregroundStyle(.white.opacity(0.65))
                Spacer(minLength: 0)
                bar(e)
                HStack {
                    timeLeft(e).font(.caption2).foregroundStyle(.white.opacity(0.65))
                    Spacer()
                    skipButton(-30)
                    playButton(e, size: 40)
                    skipButton(30)
                }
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
        .description("Avsnittet du lyssnar på: spela, pausa och hoppa direkt från hemskärmen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
