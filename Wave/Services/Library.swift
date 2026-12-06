import Foundation
import SwiftUI
import CryptoKit

struct LibraryStore: Codable {
    var subscriptions: [Podcast] = []
    var episodesByFeed: [String: [Episode]] = [:]
    var progress: [String: Double] = [:]
    var played: Set<String> = []
    var queue: [Episode] = []
    var downloads: [Episode] = []
    var saved: [Episode]? = nil
    var history: [Episode]? = nil
    var listenedSeconds: Double? = nil
    var finishedCount: Int? = nil
    var introSkip: [String: Int]? = nil
}

@MainActor
final class Library: ObservableObject {
    @Published private(set) var subscriptions: [Podcast] = []
    @Published private(set) var episodesByFeed: [String: [Episode]] = [:]
    /// Inte @Published: tiden sparas ofta under uppspelning och skulle annars rita om alla listor
    private(set) var progress: [String: Double] = [:]
    @Published private(set) var played: Set<String> = []
    @Published private(set) var queue: [Episode] = []
    @Published private(set) var downloads: [Episode] = []
    @Published private(set) var downloading: Set<String> = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var saved: [Episode] = []
    @Published private(set) var history: [Episode] = []
    @Published private(set) var finishedCount = 0
    @Published private(set) var introSkip: [String: Int] = [:]
    /// Lyssnad tid i sekunder (publiceras inte varje sekund för att spara batteri)
    private(set) var listenedSeconds: Double = 0

    private var saveTask: Task<Void, Never>?

    nonisolated static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    nonisolated static var storeURL: URL {
        documents.appendingPathComponent("library.json")
    }

    nonisolated static var downloadsDir: URL {
        let d = documents.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    init() {
        if let data = try? Data(contentsOf: Library.storeURL),
           let s = try? JSONDecoder().decode(LibraryStore.self, from: data) {
            subscriptions = s.subscriptions
            episodesByFeed = s.episodesByFeed
            progress = s.progress
            played = s.played
            queue = s.queue
            downloads = s.downloads
            saved = s.saved ?? []
            history = s.history ?? []
            listenedSeconds = s.listenedSeconds ?? 0
            finishedCount = s.finishedCount ?? 0
            introSkip = s.introSkip ?? [:]
        }
    }

    func save() {
        saveTask?.cancel()
        let feeds = Set(subscriptions.map { $0.feedURL })
        let store = LibraryStore(
            subscriptions: subscriptions,
            episodesByFeed: episodesByFeed.filter { feeds.contains($0.key) },
            progress: progress,
            played: played,
            queue: queue,
            downloads: downloads,
            saved: saved,
            history: history,
            listenedSeconds: listenedSeconds,
            finishedCount: finishedCount,
            introSkip: introSkip
        )
        let url = Library.storeURL
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            if let data = try? JSONEncoder().encode(store) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    // MARK: Prenumerationer

    func isSubscribed(_ p: Podcast) -> Bool {
        subscriptions.contains { $0.feedURL == p.feedURL }
    }

    func toggleSubscription(_ p: Podcast) {
        if isSubscribed(p) {
            subscriptions.removeAll { $0.feedURL == p.feedURL }
        } else {
            subscriptions.insert(p, at: 0)
            Task { await refresh(p) }
        }
        save()
    }

    /// Lägg till ett podcastflöde via RSS-länk. Returnerar podcasten om det lyckades.
    func addFeed(_ input: String) async throws -> Podcast {
        let url = FeedParser.normalize(input)
        let result = try await FeedParser.fetch(feedURL: url)
        episodesByFeed[url] = result.episodes
        if let i = subscriptions.firstIndex(where: { $0.feedURL == url }) {
            subscriptions[i] = result.podcast
        } else {
            subscriptions.insert(result.podcast, at: 0)
        }
        save()
        return result.podcast
    }

    @discardableResult
    func refresh(_ p: Podcast) async -> FeedParser.Result? {
        do {
            let r = try await FeedParser.fetch(feedURL: p.feedURL)
            episodesByFeed[p.feedURL] = r.episodes
            if UserDefaults.standard.bool(forKey: "autoDownload"), isSubscribed(p),
               let newest = r.episodes.first, isNew(newest), !isDownloaded(newest) {
                download(newest)
            }
            if let i = subscriptions.firstIndex(where: { $0.feedURL == p.feedURL }) {
                var updated = r.podcast
                if updated.artworkURL == nil { updated.artworkURL = subscriptions[i].artworkURL }
                if updated.category == nil { updated.category = subscriptions[i].category }
                subscriptions[i] = updated
            }
            save()
            return r
        } catch {
            return nil
        }
    }

    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        let pods = subscriptions
        await withTaskGroup(of: Void.self) { group in
            for p in pods {
                group.addTask { _ = await self.refresh(p) }
            }
        }
        isRefreshing = false
    }

    var latestEpisodes: [Episode] {
        subscriptions
            .flatMap { Array((episodesByFeed[$0.feedURL] ?? []).prefix(15)) }
            .sorted { ($0.pubDate ?? .distantPast) > ($1.pubDate ?? .distantPast) }
    }

    var inProgress: [Episode] {
        var seen = Set<String>()
        let all = episodesByFeed.values.flatMap { $0 } + downloads
        return all.filter { e in
            guard (progress[e.id] ?? 0) > 15, !played.contains(e.id), !seen.contains(e.id) else { return false }
            seen.insert(e.id)
            return true
        }
    }

    // MARK: Uppspelning

    func position(for e: Episode) -> Double { progress[e.id] ?? 0 }

    func setProgress(_ t: Double, for e: Episode, persist: Bool = false, notify: Bool = true) {
        if notify { objectWillChange.send() }
        progress[e.id] = t
        if persist { save() }
    }

    func isPlayed(_ e: Episode) -> Bool { played.contains(e.id) }

    func setPlayed(_ e: Episode, _ value: Bool) {
        if value {
            played.insert(e.id)
            progress[e.id] = nil
        } else {
            played.remove(e.id)
        }
        save()
    }

    /// Nytt = publicerat senaste veckan, inte spelat och inte påbörjat
    func isNew(_ e: Episode) -> Bool {
        guard let d = e.pubDate else { return false }
        return Date().timeIntervalSince(d) < 7 * 86400 && !isPlayed(e) && position(for: e) <= 15
    }

    func newCount(_ feed: String) -> Int {
        (episodesByFeed[feed] ?? []).filter { isNew($0) }.count
    }

    // MARK: Kö

    func enqueue(_ e: Episode) {
        queue.removeAll { $0.id == e.id }
        queue.append(e)
        save()
    }

    func playNext(_ e: Episode) {
        queue.removeAll { $0.id == e.id }
        queue.insert(e, at: 0)
        save()
    }

    func dequeue(_ e: Episode) {
        guard queue.contains(where: { $0.id == e.id }) else { return }
        queue.removeAll { $0.id == e.id }
        save()
    }

    func popNext() -> Episode? {
        guard !queue.isEmpty else { return nil }
        let e = queue.removeFirst()
        save()
        return e
    }

    func moveQueue(from: IndexSet, to: Int) {
        queue.move(fromOffsets: from, toOffset: to)
        save()
    }

    func removeQueue(at offsets: IndexSet) {
        queue.remove(atOffsets: offsets)
        save()
    }

    /// Håller följda poddar i takt med katalogen: borttagna poddar försvinner,
    /// namn och kategori uppdateras om admin ändrat dem.
    func syncWithCatalog(_ catalog: [Podcast]) {
        let byFeed = Dictionary(catalog.map { ($0.feedURL, $0) }, uniquingKeysWith: { a, _ in a })
        let updated = subscriptions.compactMap { p -> Podcast? in
            guard let c = byFeed[p.feedURL] else { return nil }
            var n = p
            n.title = c.title
            if !c.author.isEmpty { n.author = c.author }
            if c.category != nil { n.category = c.category }
            if n.artworkURL == nil { n.artworkURL = c.artworkURL }
            n.catalogID = c.catalogID
            return n
        }
        if updated != subscriptions {
            subscriptions = updated
            save()
        }
    }

    // MARK: Sparade, historik och statistik

    func isSaved(_ e: Episode) -> Bool { saved.contains { $0.id == e.id } }

    func toggleSaved(_ e: Episode) {
        if isSaved(e) { saved.removeAll { $0.id == e.id } } else { saved.insert(e, at: 0) }
        save()
    }

    func addToHistory(_ e: Episode) {
        history.removeAll { $0.id == e.id }
        history.insert(e, at: 0)
        if history.count > 100 { history.removeLast(history.count - 100) }
        save()
    }

    func clearHistoryList() {
        history = []
        save()
    }

    func addListened(_ seconds: Double) {
        listenedSeconds += seconds
    }

    func markFinished(_ e: Episode) {
        if !played.contains(e.id) { finishedCount += 1 }
        setPlayed(e, true)
    }

    func markAll(_ feed: String, played value: Bool) {
        for e in episodesByFeed[feed] ?? [] {
            if value { played.insert(e.id); progress[e.id] = nil } else { played.remove(e.id) }
        }
        save()
    }

    func setIntroSkip(_ feed: String, seconds: Int) {
        introSkip[feed] = seconds > 0 ? seconds : nil
        save()
    }

    var listenedLabel: String {
        let m = Int(listenedSeconds) / 60
        return m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min"
    }

    // MARK: Inställningar och data

    func clearHistory() {
        progress = [:]
        played = []
        save()
    }

    func resetAll() {
        for e in downloads { try? FileManager.default.removeItem(at: Library.fileURL(for: e)) }
        subscriptions = []
        episodesByFeed = [:]
        progress = [:]
        played = []
        queue = []
        downloads = []
        saved = []
        history = []
        listenedSeconds = 0
        finishedCount = 0
        introSkip = [:]
        save()
    }

    /// Skapar en OPML-fil med alla prenumerationer och returnerar dess adress
    func exportOPML() -> URL? {
        func x(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let body = subscriptions.map { "<outline type=\"rss\" text=\"\(x($0.title))\" title=\"\(x($0.title))\" xmlUrl=\"\(x($0.feedURL))\"/>" }
            .joined(separator: "\n")
        let xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<opml version=\"2.0\"><head><title>Athena-prenumerationer</title></head><body>\n\(body)\n</body></opml>"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("wave-poddar.opml")
        do {
            try xml.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Läser en OPML-fil och prenumererar på poddarna i den. Returnerar antal nya.
    func importOPML(from url: URL) async -> Int {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return 0 }
        let found = OPMLParser.parse(data)
        var added: [Podcast] = []
        for (title, feed) in found where !subscriptions.contains(where: { $0.feedURL == feed }) {
            let p = Podcast(feedURL: feed, title: title, author: "", artworkURL: nil, summary: nil)
            subscriptions.append(p)
            added.append(p)
        }
        save()
        for p in added { await refresh(p) }
        return added.count
    }

    // MARK: Nedladdningar

    nonisolated static func fileURL(for e: Episode) -> URL {
        let hash = SHA256.hash(data: Data(e.id.utf8)).map { String(format: "%02x", $0) }.joined()
        let ext = (URL(string: e.audioURL)?.pathExtension ?? "").lowercased()
        let safeExt = ["mp3", "m4a", "aac", "mp4", "wav"].contains(ext) ? ext : "mp3"
        return downloadsDir.appendingPathComponent(hash + "." + safeExt)
    }

    func isDownloaded(_ e: Episode) -> Bool {
        downloads.contains { $0.id == e.id }
    }

    func localURL(for e: Episode) -> URL? {
        guard isDownloaded(e) else { return nil }
        let u = Library.fileURL(for: e)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    func download(_ e: Episode) {
        guard !downloading.contains(e.id), !isDownloaded(e), let url = URL(string: e.audioURL) else { return }
        downloading.insert(e.id)
        let dest = Library.fileURL(for: e)
        Task {
            do {
                let (tmp, _) = try await URLSession.shared.download(from: url)
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: tmp, to: dest)
                downloads.removeAll { $0.id == e.id }
                downloads.insert(e, at: 0)
            } catch {
                // misslyckades – användaren kan försöka igen
            }
            downloading.remove(e.id)
            save()
        }
    }

    func deleteDownload(_ e: Episode) {
        try? FileManager.default.removeItem(at: Library.fileURL(for: e))
        downloads.removeAll { $0.id == e.id }
        save()
    }
}

/// Enkel läsare för OPML-filer (poddlistor från andra appar)
final class OPMLParser: NSObject, XMLParserDelegate {
    private var items: [(String, String)] = []

    static func parse(_ data: Data) -> [(String, String)] {
        let delegate = OPMLParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        guard elementName.lowercased() == "outline" else { return }
        let feed = attributeDict["xmlUrl"] ?? attributeDict["xmlurl"] ?? attributeDict["XMLURL"]
        guard let feed, !feed.isEmpty else { return }
        let title = attributeDict["title"] ?? attributeDict["text"] ?? "Podcast"
        items.append((title, feed))
    }
}
