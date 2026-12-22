import Foundation
import Security

// MARK: - Egna källor (som tillägg i Cinder och Pageturner)
//
// En källa är en JSON-fil som beskriver hur Athena ska fråga ett API: adressen, svaret och vilka fält som är vad.
// Metadatakällor ger bokinfo (titel, författare, omslag) och sektioner till Utforska.
// Nedladdningskällor letar upp ljudfiler eller RSS-flöden för en bok.
// Formatet är samma som Cinder Reader använder, så deras JSON-filer går att importera direkt.
// Två tillägg: ett fält i "mapping" kan vara en mall med {fält} (t.ex. en omslagsadress),
// och en nedladdning som är ett RSS-flöde öppnas som en ljudbok med kapitel.

enum SourceKind: String, Codable, CaseIterable {
    case metadata, download

    var title: String { self == .metadata ? "Metadatakällor" : "Nedladdningskällor" }
}

/// En importerad källa: JSON-texten och om den är på
struct SourceItem: Codable, Identifiable, Hashable {
    var id: String
    var kind: SourceKind
    var raw: String
    var enabled: Bool = true
    var builtIn: Bool = false
    /// Adressen den importerades från, så att den går att uppdatera
    var originURL: String? = nil

    var json: [String: Any] { (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [String: Any] ?? [:] }
    var name: String { json["name"] as? String ?? id }
    var version: String { json["version"] as? String ?? "" }
    var summary: String { json["description"] as? String ?? "" }
    var isDebrid: Bool { (json["type"] as? String) == "debrid" }
    var auth: [String: Any]? { json["auth"] as? [String: Any] }
    var needsKey: Bool { (auth?["userProvided"] as? Bool) == true && (auth?["type"] as? String ?? "none") != "none" }
    var hasDiscover: Bool {
        guard kind == .metadata else { return false }
        return ((json["capabilities"] as? [String: Any])?["discover"] as? Bool) == true
    }
}

/// En bok från en metadatakälla
struct SourceBook: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var author: String
    var cover: String?
    var description: String?
    var year: String?
    var genres: [String] = []
    var seriesName: String?
    var sourceName: String
}

/// En sektion i Utforska (från en metadatakälla)
struct SourceSection: Identifiable {
    let id: String
    let title: String
    let books: [SourceBook]
}

/// En fil från en nedladdningskälla
struct SourceFile: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var url: String
    var format: String?
    var quality: String?
    var size: Double?
    var date: String?
    var sourceID: String
    var sourceName: String
    var isDebrid: Bool
    /// Källan har ett andra steg (downloadResolve) som ger den riktiga filadressen
    var needsResolve: Bool

    enum Kind { case feed, audio, debrid, other }

    var kind: Kind {
        if isDebrid { return .debrid }
        let f = (format ?? "").lowercased()
        let u = url.lowercased().components(separatedBy: "?").first ?? ""
        if ["rss", "xml", "feed", "podcast"].contains(f) || u.contains("/rss") || u.hasSuffix(".xml") || u.hasSuffix(".rss") { return .feed }
        let audio = ["mp3", "m4a", "m4b", "aac", "ogg", "opus", "flac", "wav"]
        if audio.contains(f) || audio.contains(where: { u.hasSuffix("." + $0) }) || needsResolve { return .audio }
        return .other
    }
}

enum SourceError: LocalizedError {
    case badConfig(String), insecureAuth, missingKey, badResponse

    var errorDescription: String? {
        switch self {
        case .badConfig(let s): return I18n.t("Felaktig källa") + ": " + s
        case .insecureAuth: return I18n.t("Källor med nyckel måste använda https")
        case .missingKey: return I18n.t("Källan behöver en API-nyckel")
        case .badResponse: return I18n.t("Källan svarade inte som väntat")
        }
    }
}

@MainActor
final class SourceStore: ObservableObject {
    static let shared = SourceStore()
    @Published private(set) var items: [SourceItem] = []

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("sources.json")
    }

    init() {
        if let d = try? Data(contentsOf: Self.fileURL), let saved = try? JSONDecoder().decode([SourceItem].self, from: d) {
            items = saved
        }
        // De inbyggda källorna finns alltid (de kan stängas av men inte tas bort)
        for b in Self.builtIns.reversed() where !items.contains(where: { $0.id == b.id }) { items.insert(b, at: 0) }
        for b in Self.builtIns { if let i = items.firstIndex(where: { $0.id == b.id }) { items[i].raw = b.raw } }
        // Torrent- och debrid-sökningar stöds inte längre
        items.removeAll { $0.kind == .download && ["torrent", "debrid", "magnet"].contains(($0.json["type"] as? String ?? "").lowercased()) }
    }

    func list(_ kind: SourceKind) -> [SourceItem] { items.filter { $0.kind == kind } }
    func enabled(_ kind: SourceKind) -> [SourceItem] { items.filter { $0.kind == kind && $0.enabled } }

    private func save() {
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: Self.fileURL, options: .atomic) }
    }

    func setEnabled(_ item: SourceItem, _ on: Bool) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i].enabled = on
        save()
    }

    func remove(_ item: SourceItem) {
        guard !item.builtIn else { return }
        items.removeAll { $0.id == item.id }
        Keychain.set(nil, for: "source." + item.id)
        save()
    }

    /// Lägger till eller ersätter en källa från JSON-text. Returnerar källan.
    /// En fil kan innehålla en källa, en lista med källor eller {"sources": [...]}.
    @discardableResult
    func importJSON(_ text: String, kind: SourceKind, origin: String? = nil) throws -> [SourceItem] {
        guard let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { throw SourceError.badConfig(I18n.t("Det är inte JSON")) }
        var configs: [[String: Any]] = []
        if let a = obj as? [[String: Any]] { configs = a }
        else if let d = obj as? [String: Any], let a = (d["sources"] ?? d["addons"] ?? d["providers"]) as? [[String: Any]] { configs = a }
        else if let d = obj as? [String: Any] { configs = [d] }
        var added: [SourceItem] = []
        for c in configs {
            try Self.validate(c, kind: kind)
            let id = c["id"] as! String
            let data = try JSONSerialization.data(withJSONObject: c, options: [.prettyPrinted, .sortedKeys])
            let item = SourceItem(id: id, kind: kind, raw: String(decoding: data, as: UTF8.self), originURL: origin)
            if let i = items.firstIndex(where: { $0.id == id }) {
                guard !items[i].builtIn else { continue }
                items[i] = item
            } else {
                items.append(item)
            }
            added.append(item)
        }
        if added.isEmpty { throw SourceError.badConfig(I18n.t("Ingen källa hittades i filen")) }
        save()
        return added
    }

    func importURL(_ s: String, kind: SourceKind) async throws -> [SourceItem] {
        guard let url = URL(string: s.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme?.hasPrefix("http") == true else {
            throw SourceError.badConfig(I18n.t("Ogiltig adress"))
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try importJSON(String(decoding: data, as: UTF8.self), kind: kind, origin: url.absoluteString)
    }

    static func validate(_ c: [String: Any], kind: SourceKind) throws {
        guard c["id"] is String, c["name"] is String else { throw SourceError.badConfig(I18n.t("id och name saknas")) }
        if kind == .metadata {
            let caps = c["capabilities"] as? [String: Any] ?? ["search": c["search"] != nil, "discover": c["discover"] != nil]
            if (caps["search"] as? Bool) == true, c["search"] == nil { throw SourceError.badConfig("search") }
            if (caps["discover"] as? Bool) == true, c["discover"] == nil { throw SourceError.badConfig("discover") }
            if c["search"] == nil && c["discover"] == nil { throw SourceError.badConfig(I18n.t("Det här är ingen metadatakälla")) }
        } else {
            guard c["request"] is [String: Any], c["response"] is [String: Any] else {
                throw SourceError.badConfig(I18n.t("Det här är ingen nedladdningskälla"))
            }
            // Torrentsökningar tas inte emot (egna torrenter läggs till under Mina TorBox-filer)
            if ["torrent", "debrid", "magnet"].contains((c["type"] as? String ?? "").lowercased()) {
                throw SourceError.badConfig(I18n.t("Torrent- och debrid-sökningar stöds inte. Egna torrenter lägger du till under Mina TorBox-filer."))
            }
        }
    }

    // MARK: Sökning

    /// Söker böcker i alla påslagna metadatakällor
    func searchBooks(_ query: String) async -> [SourceBook] {
        var all: [SourceBook] = []
        for s in enabled(.metadata) {
            guard let search = s.json["search"] as? [String: Any] else { continue }
            if let r = try? await SourceEngine.fetchBooks(source: s, block: search, fallbackResponse: nil, vars: ["QUERY": query, "PAGE": "1"]) {
                all += r
            }
        }
        return all
    }

    /// Sektionerna till Utforska från alla påslagna metadatakällor
    func discoverSections() async -> [SourceSection] {
        var out: [SourceSection] = []
        for s in enabled(.metadata) where s.hasDiscover {
            let json = s.json
            let sections = (json["discover"] as? [String: Any])?["sections"] as? [[String: Any]] ?? []
            let searchResponse = (json["search"] as? [String: Any])?["response"] as? [String: Any]
            for sec in sections {
                if let r = try? await SourceEngine.fetchBooks(source: s, block: sec, fallbackResponse: searchResponse, vars: ["PAGE": "1"]), !r.isEmpty {
                    out.append(SourceSection(id: s.id + "." + (sec["id"] as? String ?? UUID().uuidString), title: sec["title"] as? String ?? s.name, books: r))
                }
            }
        }
        return out
    }

    /// Letar efter filer till en bok i alla påslagna nedladdningskällor
    func findFiles(for book: SourceBook) async -> [SourceFile] { await findFilesWithReport(for: book).files }

    /// Letar i alla nedladdningskällor och berättar hur det gick i var och en (visas när inget hittas)
    func findFilesWithReport(for book: SourceBook) async -> (files: [SourceFile], report: [String]) {
        var all: [SourceFile] = []
        var report: [String] = []
        for s in enabled(.download) {
            do {
                let r = try await SourceEngine.fetchFiles(source: s, book: book)
                all += r
                report.append(s.name + ": " + I18n.t("# träffar").replacingOccurrences(of: "#", with: "\(r.count)"))
            } catch {
                report.append(s.name + ": " + error.localizedDescription)
            }
        }
        return (all, report)
    }

    /// Kör en provsökning och svarar med antal träffar (knappen Testa)
    func test(_ s: SourceItem) async -> Result<Int, Error> {
        do {
            if s.kind == .metadata {
                let json = s.json
                if let search = json["search"] as? [String: Any] {
                    return .success(try await SourceEngine.fetchBooks(source: s, block: search, fallbackResponse: nil, vars: ["QUERY": "harry potter", "PAGE": "1"]).count)
                }
                let sec = ((json["discover"] as? [String: Any])?["sections"] as? [[String: Any]])?.first ?? [:]
                return .success(try await SourceEngine.fetchBooks(source: s, block: sec, fallbackResponse: nil, vars: ["PAGE": "1"]).count)
            }
            let book = SourceBook(title: "Pride and Prejudice", author: "Jane Austen", sourceName: "")
            return .success(try await SourceEngine.fetchFiles(source: s, book: book, applyMatching: false).count)
        } catch {
            return .failure(error)
        }
    }

    /// Den inbyggda nyckeln för en källa (sparad i nyckelringen)
    func key(for s: SourceItem) -> String? { Keychain.get("source." + s.id) }
    func setKey(_ k: String?, for s: SourceItem) { Keychain.set(k?.isEmpty == true ? nil : k, for: "source." + s.id) }

    // MARK: Inbyggda källor

    static let builtIns: [SourceItem] = [
        SourceItem(id: "open-library", kind: .metadata, raw: #"""
        {"id":"open-library","name":"Open Library","version":"1.0.0","description":"Böcker, omslag och författare från Open Library",
         "capabilities":{"search":true,"discover":true},
         "search":{"request":{"method":"GET","url":"https://openlibrary.org/search.json?q={QUERY}&limit=30&fields=title,author_name,cover_i,first_publish_year,subject"},
           "response":{"type":"json","resultsPath":"docs","mapping":{"title":"title","author":"author_name.0","authors":"author_name",
             "cover":"https://covers.openlibrary.org/b/id/{cover_i}-L.jpg","publishedYear":"first_publish_year","genres":"subject"}}},
         "discover":{"sections":[
           {"id":"classics","title":"Klassiker","request":{"method":"GET","url":"https://openlibrary.org/subjects/classic_literature.json?limit=20"}},
           {"id":"fantasy","title":"Fantasy","request":{"method":"GET","url":"https://openlibrary.org/subjects/fantasy.json?limit=20"}},
           {"id":"mystery","title":"Deckare","request":{"method":"GET","url":"https://openlibrary.org/subjects/mystery_and_detective_stories.json?limit=20"}},
           {"id":"scifi","title":"Science fiction","request":{"method":"GET","url":"https://openlibrary.org/subjects/science_fiction.json?limit=20"}}],
           "response":{"type":"json","resultsPath":"works","mapping":{"title":"title","author":"authors.0.name",
             "cover":"https://covers.openlibrary.org/b/id/{cover_id}-L.jpg","publishedYear":"first_publish_year"}}}}
        """#, builtIn: true),
        SourceItem(id: "librivox", kind: .download, raw: #"""
        {"id":"librivox","name":"LibriVox","version":"1.0.0","type":"directDownload",
         "description":"Gratis ljudböcker vars upphovsrätt har gått ut, inlästa av frivilliga",
         "request":{"method":"GET","url":"https://librivox.org/api/feed/audiobooks/?title=%5E{SHORT_TITLE}&format=json&limit=20"},
         "fallbackRequest":{"method":"GET","url":"https://librivox.org/api/feed/audiobooks/?author=%5E{AUTHOR_LAST}&format=json&limit=200"},
         "response":{"type":"json","resultsPath":"books","mapping":{"title":"title","url":"url_rss","date":"copyright_year","quality":"totaltime"}},
         "matching":{"field":"title","threshold":0.5,"algorithm":"fuzzy"}}
        """#, builtIn: true),
    ]
}

// MARK: - Motorn: frågar ett API enligt en källas JSON och läser svaret

enum SourceEngine {
    /// Hämtar böcker med ett "request"/"response"-block (sökning eller en Utforska-sektion)
    static func fetchBooks(source: SourceItem, block: [String: Any], fallbackResponse: [String: Any]?, vars: [String: String]) async throws -> [SourceBook] {
        guard let req = block["request"] as? [String: Any] else { throw SourceError.badConfig("request") }
        let resp = (block["response"] as? [String: Any]) ?? fallbackResponse ?? (source.json["discover"] as? [String: Any])?["response"] as? [String: Any]
        guard let response = resp else { throw SourceError.badConfig("response") }
        let root = try await send(req, source: source, vars: vars)
        let mapping = response["mapping"] as? [String: Any] ?? [:]
        return results(root, path: response["resultsPath"] as? String).compactMap { r in
            guard let title = string(r, mapping["title"]), !title.isEmpty else { return nil }
            let author = string(r, mapping["author"]) ?? strings(r, mapping["authors"]).first ?? ""
            return SourceBook(title: title, author: author,
                              cover: string(r, mapping["cover"]),
                              description: string(r, mapping["description"]),
                              year: string(r, mapping["publishedYear"]),
                              genres: Array(strings(r, mapping["genres"]).prefix(5)),
                              seriesName: string(r, mapping["seriesName"]),
                              sourceName: source.name)
        }
    }

    /// Letar filer till en bok i en nedladdningskälla
    static func fetchFiles(source: SourceItem, book: SourceBook, applyMatching: Bool = true) async throws -> [SourceFile] {
        let json = source.json
        guard let req = json["request"] as? [String: Any], let response = json["response"] as? [String: Any] else {
            throw SourceError.badConfig("request")
        }
        let mapping = response["mapping"] as? [String: Any] ?? [:]
        let pag = json["pagination"] as? [String: Any]
        let start = (pag?["startAt"] as? Int) ?? 1
        let maxPages = min((pag?["maxPages"] as? Int) ?? 1, 5)
        var files: [SourceFile] = []
        for page in start..<(start + maxPages) {
            let vars = baseVars(book).merging(["PAGE": String(page)]) { $1 }
            let root = try await send(req, source: source, vars: vars)
            let rows = results(root, path: response["resultsPath"] as? String)
            if rows.isEmpty { break }
            for r in rows {
                guard let title = string(r, mapping["title"]), let url = string(r, mapping["url"]), !url.isEmpty else { continue }
                var link = url
                if source.isDebrid, let tpl = json["debridLinkTemplate"] as? String { link = fill(tpl, r) ?? url }
                files.append(SourceFile(title: title, url: link, format: string(r, mapping["format"]), quality: string(r, mapping["quality"]),
                                        size: number(r, mapping["size"]), date: string(r, mapping["date"]),
                                        sourceID: source.id, sourceName: source.name, isDebrid: source.isDebrid,
                                        needsResolve: json["downloadResolve"] != nil))
            }
            if let more = pag?["hasMorePath"] as? String, (value(root, more) as? Bool) == false { break }
        }
        guard applyMatching else { return files }
        var matched = match(files, json: json, book: book)
        // Reservsökning (Athenas tillägg till formatet): t.ex. på författarens efternamn när titeln inte gav något
        if matched.isEmpty, let fb = json["fallbackRequest"] as? [String: Any] {
            let root = (try? await send(fb, source: source, vars: baseVars(book).merging(["PAGE": "1"]) { $1 })) ?? [:]
            let more = results(root, path: response["resultsPath"] as? String).compactMap { r -> SourceFile? in
                guard let title = string(r, mapping["title"]), let url = string(r, mapping["url"]), !url.isEmpty else { return nil }
                return SourceFile(title: title, url: url, format: string(r, mapping["format"]), quality: string(r, mapping["quality"]),
                                  size: number(r, mapping["size"]), date: string(r, mapping["date"]),
                                  sourceID: source.id, sourceName: source.name, isDebrid: source.isDebrid,
                                  needsResolve: json["downloadResolve"] != nil)
            }
            matched = match(more, json: json, book: book)
        }
        return matched
    }

    /// Variablerna till en boksökning. SHORT_TITLE är titeln utan undertitel och utan "The/A/An" först.
    static func baseVars(_ book: SourceBook) -> [String: String] {
        var short = book.title.components(separatedBy: CharacterSet(charactersIn: ":;(–[")).first ?? book.title
        short = short.replacingOccurrences(of: #"^(?i)(the|a|an)\s+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        let last = book.author.components(separatedBy: " ").last(where: { !$0.isEmpty }) ?? book.author
        return ["TITLE": book.title, "SHORT_TITLE": short, "AUTHOR": book.author, "AUTHOR_LAST": last,
                "YEAR": book.year ?? "", "SERIES": book.seriesName ?? "", "QUERY": book.title + " " + book.author]
    }

    static func match(_ files: [SourceFile], json: [String: Any], book: SourceBook) -> [SourceFile] {
        let m = json["matching"] as? [String: Any]
        let field = m?["field"] as? String ?? "title"
        let threshold = (m?["threshold"] as? Double) ?? 0.5
        let algorithm = m?["algorithm"] as? String ?? "fuzzy"
        let target = field == "author" ? book.author : (baseVars(book)["SHORT_TITLE"] ?? book.title)
        return files.filter { f in
            let v = field == "title" ? f.title : (field == "url" ? f.url : f.title)
            return matches(target, v, algorithm: algorithm, threshold: threshold)
        }
    }

    /// Andra steget (downloadResolve): byter ett id mot den riktiga filadressen
    static func resolve(_ file: SourceFile) async throws -> String {
        guard file.needsResolve else { return file.url }
        let all = await SourceStore.shared.items
        guard let source = all.first(where: { $0.id == file.sourceID }),
              let res = source.json["downloadResolve"] as? [String: Any],
              let req = res["request"] as? [String: Any] else { return file.url }
        let root = try await send(req, source: source, vars: ["DOWNLOAD_ID": file.url])
        if let s = root as? String { return s }
        let response = res["response"] as? [String: Any]
        let mapping = response?["mapping"] as? [String: Any]
        let row = results(root, path: response?["resultsPath"] as? String).first ?? (root as? [String: Any] ?? [:])
        if let u = string(row, mapping?["url"] ?? "url") { return u }
        for k in ["url", "download", "downloadUrl", "link"] { if let u = string(row, k) { return u } }
        throw SourceError.badResponse
    }

    // MARK: Anrop

    static func send(_ req: [String: Any], source: SourceItem, vars: [String: String]) async throws -> Any {
        guard let rawURL = req["url"] as? String else { throw SourceError.badConfig("url") }
        var vars = vars
        let auth = source.auth
        let authType = auth?["type"] as? String ?? "none"
        var key: String? = nil
        if authType != "none" {
            if (auth?["userProvided"] as? Bool) == true {
                key = await SourceStore.shared.key(for: source)
            } else {
                key = (auth?["key"] ?? auth?["value"]) as? String
            }
            if key == nil && rawURL.contains("{USER_API_KEY}") == false && (auth?["userProvided"] as? Bool) == true { throw SourceError.missingKey }
        }
        vars["USER_API_KEY"] = key ?? ""
        guard let url = URL(string: template(rawURL, vars, encode: true)) else { throw SourceError.badConfig("url") }
        if authType != "none" && url.scheme != "https" { throw SourceError.insecureAuth }
        var r = URLRequest(url: url)
        r.httpMethod = (req["method"] as? String ?? "GET").uppercased()
        r.timeoutInterval = Double((req["timeout"] as? Int) ?? 30000) / 1000
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.setValue("Athena/1.0 (podcast app)", forHTTPHeaderField: "User-Agent")
        for (k, v) in req["headers"] as? [String: String] ?? [:] { r.setValue(template(v, vars, encode: false), forHTTPHeaderField: k) }
        if let key {
            switch authType {
            case "apiKey": r.setValue(key, forHTTPHeaderField: auth?["headerName"] as? String ?? "X-API-Key")
            case "bearer": r.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
            case "basic": r.setValue("Basic " + Data(key.utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
            default: break
            }
        }
        if let body = req["body"] {
            let text: String
            if let s = body as? String { text = s }
            else { text = String(decoding: (try? JSONSerialization.data(withJSONObject: body)) ?? Data(), as: UTF8.self) }
            r.httpBody = Data(template(text, vars.mapValues(jsonEscape), encode: false).utf8)
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: r)
        if let h = response as? HTTPURLResponse, !(200..<300).contains(h.statusCode), h.statusCode != 404 { throw SourceError.badResponse }
        if let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) { return obj }
        return String(decoding: data, as: UTF8.self)
    }

    /// Byter {VARIABEL} mot värden. Variabler som inte används tas bort.
    static func template(_ s: String, _ vars: [String: String], encode: Bool) -> String {
        var out = s
        for (k, v) in vars {
            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "&+=?#/")
            let value = encode ? (v.addingPercentEncoding(withAllowedCharacters: allowed) ?? v) : v
            out = out.replacingOccurrences(of: "{\(k)}", with: value)
        }
        return out.replacingOccurrences(of: #"\{[A-Z_]+\}"#, with: "", options: .regularExpression)
    }

    static func jsonEscape(_ s: String) -> String {
        let d = (try? JSONSerialization.data(withJSONObject: [s])) ?? Data()
        let t = String(decoding: d, as: UTF8.self)
        return String(t.dropFirst(2).dropLast(2))
    }

    // MARK: Läsa svaret

    static func results(_ root: Any, path: String?) -> [[String: Any]] {
        let node = (path == nil || path == "" || path == ".") ? root : value(root, path!)
        if let a = node as? [[String: Any]] { return a }
        if let d = node as? [String: Any] { return [d] }
        return []
    }

    /// Hämtar ett värde med punktnotation: "author_name.0", "volumeInfo.imageLinks.thumbnail"
    static func value(_ root: Any, _ path: String) -> Any? {
        if path.isEmpty || path == "." { return root }
        if let d = root as? [String: Any], let direct = d[path] { return direct }   // nycklar som själva innehåller punkter
        var cur: Any? = root
        for part in path.split(separator: ".").map(String.init) {
            if let d = cur as? [String: Any] { cur = d[part] }
            else if let a = cur as? [Any], let i = Int(part), a.indices.contains(i) { cur = a[i] }
            else { return nil }
        }
        return cur
    }

    /// En mall som "https://covers.openlibrary.org/b/id/{cover_i}-L.jpg". Saknas ett fält blir hela värdet tomt.
    static func fill(_ tpl: String, _ row: [String: Any]) -> String? {
        guard let re = try? NSRegularExpression(pattern: #"\{([^{}]+)\}"#) else { return nil }
        var out = tpl
        for m in re.matches(in: tpl, range: NSRange(tpl.startIndex..., in: tpl)).reversed() {
            guard let r = Range(m.range(at: 1), in: tpl), let full = Range(m.range, in: out) else { continue }
            guard let v = text(value(row, String(tpl[r]))), !v.isEmpty else { return nil }
            out.replaceSubrange(full, with: v)
        }
        return out
    }

    static func string(_ row: [String: Any], _ spec: Any?) -> String? {
        guard let spec = spec as? String, !spec.isEmpty else { return nil }
        if spec.contains("{") { return fill(spec, row) }
        return text(value(row, spec))
    }

    static func strings(_ row: [String: Any], _ spec: Any?) -> [String] {
        guard let spec = spec as? String, let v = value(row, spec) else { return [] }
        if let a = v as? [Any] { return a.compactMap { text($0) } }
        return text(v).map { [$0] } ?? []
    }

    static func number(_ row: [String: Any], _ spec: Any?) -> Double? {
        guard let spec = spec as? String, let v = value(row, spec) else { return nil }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }

    static func text(_ v: Any?) -> String? {
        switch v {
        case let s as String: return s.trimmingCharacters(in: .whitespacesAndNewlines)
        case let n as NSNumber: return n.stringValue
        case let a as [Any]: return a.compactMap { text($0) }.first
        case let d as [String: Any]: return text(d["name"] ?? d["value"] ?? d["text"])
        default: return nil
        }
    }

    // MARK: Matchning

    static func matches(_ target: String, _ candidate: String, algorithm: String, threshold: Double) -> Bool {
        let a = EpisodeSearch.fold(target), b = EpisodeSearch.fold(candidate)
        switch algorithm {
        case "exact": return a == b
        case "contains": return b.contains(a) || a.contains(b)
        default:
            let words = { (s: String) in Set(s.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count > 1 }) }
            let wa = words(a), wb = words(b)
            guard !wa.isEmpty else { return true }
            return Double(wa.intersection(wb).count) / Double(wa.count) >= threshold
        }
    }
}

// MARK: - Nyckelringen (API-nycklar till källorna)

enum Keychain {
    static func set(_ value: String?, for account: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: account,
                                kSecAttrService as String: "com.danielape.wave.sources"]
        SecItemDelete(q as CFDictionary)
        guard let value else { return }
        var add = q
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: account,
                                kSecAttrService as String: "com.danielape.wave.sources",
                                kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(decoding: d, as: UTF8.self)
    }
}
