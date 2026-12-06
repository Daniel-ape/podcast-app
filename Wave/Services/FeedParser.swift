import Foundation

/// Läser ett podcast-RSS-flöde och gör om det till Podcast + Episode.
final class FeedParser: NSObject, XMLParserDelegate {
    struct Result {
        var podcast: Podcast
        var episodes: [Episode]
    }

    private let feedURL: String
    private var channelTitle = ""
    private var channelAuthor = ""
    private var channelImage: String?
    private var channelSummary = ""
    private var channelCategory: String?
    private var episodes: [Episode] = []

    private var inItem = false
    private var inImageTag = false
    private var text = ""
    private var item: [String: String] = [:]
    private var itemImage: String?
    private var itemEnclosure: String?

    init(feedURL: String) {
        self.feedURL = feedURL
    }

    static func normalize(_ input: String) -> String {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("feed://") { s = "https://" + String(s.dropFirst(7)) }
        if s.lowercased().hasPrefix("itpc://") || s.lowercased().hasPrefix("pcast://") {
            if let r = s.range(of: "://") { s = "https://" + String(s[r.upperBound...]) }
        }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        return s
    }

    static func fetch(feedURL: String) async throws -> Result {
        guard let url = URL(string: feedURL) else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.setValue("Athena/1.0 (iPhone; podcast app)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 30
        let (data, _) = try await URLSession.shared.data(for: req)
        return try FeedParser(feedURL: feedURL).parse(data)
    }

    func parse(_ data: Data) throws -> Result {
        let parser = XMLParser(data: data)
        parser.delegate = self
        let ok = parser.parse()
        if !ok && episodes.isEmpty {
            throw parser.parserError ?? URLError(.cannotParseResponse)
        }
        if channelTitle.isEmpty && episodes.isEmpty {
            throw URLError(.cannotParseResponse)
        }
        let podcast = Podcast(
            feedURL: feedURL,
            title: channelTitle.isEmpty ? "Podcast" : channelTitle,
            author: channelAuthor,
            artworkURL: channelImage,
            summary: channelSummary.strippedHTML,
            category: channelCategory
        )
        let eps = episodes.map { e -> Episode in
            var e = e
            e.podcastTitle = podcast.title
            if e.artworkURL == nil { e.artworkURL = channelImage }
            return e
        }
        let sorted = eps.sorted { ($0.pubDate ?? .distantPast) > ($1.pubDate ?? .distantPast) }
        return Result(podcast: podcast, episodes: sorted)
    }

    // MARK: XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        text = ""
        switch elementName {
        case "item", "entry":
            inItem = true
            item = [:]
            itemImage = nil
            itemEnclosure = nil
        case "enclosure":
            if inItem, let u = attributeDict["url"] {
                let type = attributeDict["type"] ?? ""
                if itemEnclosure == nil || type.hasPrefix("audio") { itemEnclosure = u }
            }
        case "itunes:image":
            if let href = attributeDict["href"] {
                if inItem { itemImage = href } else { channelImage = href }
            }
        case "image":
            if !inItem { inImageTag = true }
        case "itunes:category":
            if !inItem, channelCategory == nil { channelCategory = attributeDict["text"] }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let s = String(data: CDATABlock, encoding: .utf8) { text += s }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if inItem {
            switch elementName {
            case "item", "entry":
                inItem = false
                if let audio = itemEnclosure {
                    let guid = (item["guid"]?.isEmpty == false ? item["guid"] : nil) ?? audio
                    let summary = item["description"] ?? item["itunes:summary"] ?? item["content:encoded"]
                    let ep = Episode(
                        id: feedURL + "#" + guid,
                        podcastFeed: feedURL,
                        podcastTitle: channelTitle,
                        title: item["title"] ?? "Avsnitt",
                        summary: summary?.strippedHTML,
                        audioURL: audio,
                        pubDate: FeedParser.parseDate(item["pubDate"] ?? item["published"]),
                        duration: FeedParser.parseDuration(item["itunes:duration"]),
                        artworkURL: itemImage
                    )
                    episodes.append(ep)
                }
            default:
                if !value.isEmpty && item[elementName] == nil { item[elementName] = value }
            }
        } else {
            switch elementName {
            case "title":
                if channelTitle.isEmpty && !inImageTag { channelTitle = value }
            case "itunes:author":
                if channelAuthor.isEmpty { channelAuthor = value }
            case "description", "itunes:summary":
                if channelSummary.isEmpty && !inImageTag { channelSummary = value }
            case "url":
                if inImageTag && channelImage == nil && !value.isEmpty { channelImage = value }
            case "image":
                inImageTag = false
            default:
                break
            }
        }
        text = ""
    }

    // MARK: Hjälpare

    private static let dateFormatters: [DateFormatter] = {
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss Z",
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "EEE, d MMM yyyy HH:mm:ss zzz",
            "EEE, dd MMM yyyy HH:mm Z",
            "dd MMM yyyy HH:mm:ss Z",
            "yyyy-MM-dd'T'HH:mm:ssZZZZZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZZZZZ"
        ]
        return formats.map { fmt in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = fmt
            return f
        }
    }()

    static func parseDate(_ s: String?) -> Date? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        for f in dateFormatters {
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    static func parseDuration(_ s: String?) -> TimeInterval? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        let parts = s.split(separator: ":").compactMap { Double($0) }
        guard !parts.isEmpty else { return nil }
        let total = parts.reduce(0) { $0 * 60 + $1 }
        return total > 0 ? total : nil
    }
}
