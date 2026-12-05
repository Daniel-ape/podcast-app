import Foundation

/// Sök i Apple Podcasts-katalogen (gratis, ingen nyckel behövs).
enum PodcastAPI {
    private struct SearchResponse: Decodable { let results: [Item] }
    private struct Item: Decodable {
        let collectionName: String?
        let artistName: String?
        let artworkUrl600: String?
        let artworkUrl100: String?
        let feedUrl: String?
        let primaryGenreName: String?
    }

    private struct TopResponse: Decodable {
        let feed: Feed
        struct Feed: Decodable { let results: [Entry] }
        struct Entry: Decodable { let id: String }
    }

    static func search(_ term: String) async throws -> [Podcast] {
        var c = URLComponents(string: "https://itunes.apple.com/search")!
        c.queryItems = [
            URLQueryItem(name: "media", value: "podcast"),
            URLQueryItem(name: "entity", value: "podcast"),
            URLQueryItem(name: "limit", value: "40"),
            URLQueryItem(name: "term", value: term)
        ]
        guard let url = c.url else { return [] }
        let (data, _) = try await URLSession.shared.data(from: url)
        return map(try JSONDecoder().decode(SearchResponse.self, from: data).results)
    }

    static func top(country: String) async throws -> [Podcast] {
        guard let url = URL(string: "https://rss.applemarketingtools.com/api/v2/\(country)/podcasts/top/30/podcasts.json") else { return [] }
        let (data, _) = try await URLSession.shared.data(from: url)
        let ids = try JSONDecoder().decode(TopResponse.self, from: data).feed.results.map { $0.id }
        guard !ids.isEmpty,
              let lookup = URL(string: "https://itunes.apple.com/lookup?entity=podcast&id=\(ids.joined(separator: ","))")
        else { return [] }
        let (d2, _) = try await URLSession.shared.data(from: lookup)
        return map(try JSONDecoder().decode(SearchResponse.self, from: d2).results)
    }

    private static func map(_ items: [Item]) -> [Podcast] {
        var seen = Set<String>()
        return items.compactMap { i in
            guard let feed = i.feedUrl, let name = i.collectionName, !seen.contains(feed) else { return nil }
            seen.insert(feed)
            return Podcast(feedURL: feed, title: name, author: i.artistName ?? "",
                           artworkURL: i.artworkUrl600 ?? i.artworkUrl100, summary: nil,
                           category: i.primaryGenreName)
        }
    }
}
