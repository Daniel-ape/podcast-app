import Foundation

/// Ett kapitel inne i ett avsnitt: var det börjar (sekunder) och vad det heter
struct Chapter: Identifiable, Hashable {
    let start: Double
    let title: String
    var id: Double { start }
}

/// Hittar kapitlen i ett avsnitt:
/// 1. från flödets podcast:chapters (en JSON-fil med kapitel, Podcasting 2.0)
/// 2. annars från tidsstämplar i beskrivningen, t.ex. "00:00 Intro 12:34 Nyheterna"
enum Chapters {
    private static var cache: [String: [Chapter]] = [:]

    static func load(_ e: Episode) async -> [Chapter] {
        if let hit = cache[e.id] { return hit }
        var list: [Chapter] = []
        if let s = e.chaptersURL, let url = URL(string: s) {
            list = await fromJSON(url)
        }
        if list.count < 2 { list = fromDescription(e.summary, duration: e.duration) }
        cache[e.id] = list
        return list
    }

    private static func fromJSON(_ url: URL) async -> [Chapter] {
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = obj["chapters"] as? [[String: Any]] else { return [] }
        let list = arr.compactMap { c -> Chapter? in
            // Kapitel som bara är bilder eller länkar (toc: false) visas inte i listan
            if (c["toc"] as? Bool) == false { return nil }
            guard let start = (c["startTime"] as? NSNumber)?.doubleValue else { return nil }
            let title = (c["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return Chapter(start: start, title: title.isEmpty ? "Kapitel" : title)
        }
        return list.sorted { $0.start < $1.start }
    }

    /// Tidsstämplar i beskrivningen. Minst tre i stigande ordning krävs, annars är det troligen inga kapitel.
    static func fromDescription(_ text: String?, duration: Double?) -> [Chapter] {
        guard let text, !text.isEmpty else { return [] }
        let pattern = #"(?<![\d:])\(?\[?((?:\d{1,2}:)?\d{1,2}:\d{2})\]?\)?"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        let matches = re.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard matches.count >= 3 else { return [] }
        var out: [Chapter] = []
        for (i, m) in matches.enumerated() {
            let stamp = ns.substring(with: m.range(at: 1))
            let parts = stamp.split(separator: ":").compactMap { Double($0) }
            let secs = parts.reduce(0) { $0 * 60 + $1 }
            let from = m.range.location + m.range.length
            let to = i + 1 < matches.count ? matches[i + 1].range.location : ns.length
            guard to > from else { continue }
            var title = ns.substring(with: NSRange(location: from, length: to - from))
            // Bara första raden, utan skiljetecken i början
            title = String(title.split(separator: "\n").first ?? "")
            title = title.trimmingCharacters(in: CharacterSet(charactersIn: " -–—:|•·)]\t"))
            if title.count > 80 { title = String(title.prefix(78)) + "…" }
            if let d = duration, d > 0, secs > d { continue }
            if let last = out.last, secs <= last.start { continue }
            out.append(Chapter(start: secs, title: title.isEmpty ? "Kapitel \(out.count + 1)" : title))
        }
        return out.count >= 3 ? out : []
    }

    /// Kapitlet som spelas vid tiden t
    static func current(_ list: [Chapter], at t: Double) -> Int? {
        list.lastIndex { $0.start <= t + 0.5 }
    }
}

/// Delningslänkar med tidsstämpel. Länken går till en liten sida på Athenas webbplats som spelar avsnittet
/// från rätt ställe i webbläsaren och har en knapp för att öppna det i appen (athena://play?...).
enum ShareLinks {
    static let base = "https://daniel-ape.github.io/podcast-app/listen.html"

    static func url(for e: Episode, at t: Double) -> URL {
        var c = URLComponents(string: base)!
        c.queryItems = [
            URLQueryItem(name: "f", value: e.podcastFeed),
            URLQueryItem(name: "e", value: e.id),
            URLQueryItem(name: "t", value: String(Int(max(0, t)))),
            URLQueryItem(name: "u", value: e.audioURL),
            URLQueryItem(name: "ti", value: e.title),
            URLQueryItem(name: "p", value: e.podcastTitle),
            URLQueryItem(name: "a", value: e.artworkURL),
        ].filter { $0.value != nil }
        return c.url ?? URL(string: base)!
    }

    static func message(for e: Episode, at t: Double) -> String {
        I18n.t("Lyssna på \"#1\" från #2").replacingOccurrences(of: "#1", with: e.title)
            .replacingOccurrences(of: "#2", with: max(0, t).clock)
    }

    /// Läser en länk som öppnar appen: athena://play?f=…&e=…&t=…
    static func parse(_ url: URL) -> (feed: String, episode: String, time: Double)? {
        guard url.scheme == "athena", let c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let f = c.queryItems?.first(where: { $0.name == "f" })?.value,
              let e = c.queryItems?.first(where: { $0.name == "e" })?.value else { return nil }
        let t = Double(c.queryItems?.first(where: { $0.name == "t" })?.value ?? "0") ?? 0
        return (f, e, t)
    }
}
