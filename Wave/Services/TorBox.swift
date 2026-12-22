import Foundation

/// TorBox (debrid): skickar magnetlänkar och torrenter från debrid-källorna dit och ger fasta länkar till ljudfilerna.
/// Nyckeln sparas i nyckelringen och skickas bara till api.torbox.app.
enum TorBox {
    static let base = "https://api.torbox.app/v1/api"

    static var key: String? { Keychain.get("torbox").flatMap { $0.isEmpty ? nil : $0 } }
    static func setKey(_ k: String?) { Keychain.set(k?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? k!.trimmingCharacters(in: .whitespacesAndNewlines) : nil, for: "torbox") }

    struct File: Identifiable, Hashable {
        let id: Int
        let name: String
        let size: Double
        var shortName: String { (name as NSString).lastPathComponent }
    }

    enum Failure: LocalizedError {
        case noKey, notReady(Double), noAudio, api(String)
        var errorDescription: String? {
            switch self {
            case .noKey: return I18n.t("Lägg till din TorBox-nyckel under Inställningar → Källor → TorBox")
            case .notReady(let p): return I18n.t("TorBox hämtar boken (# %). Försök igen om en stund.").replacingOccurrences(of: "#", with: "\(Int(p * 100))")
            case .noAudio: return I18n.t("Det finns inga ljudfiler i den här torrenten")
            case .api(let m): return "TorBox: " + m
            }
        }
    }

    private static let audio = ["mp3", "m4a", "m4b", "aac", "ogg", "opus", "flac", "wav"]

    /// Fast länk till en fil (TorBox skickar vidare till själva filen)
    static func streamURL(torrent: Int, file: Int) -> String {
        "\(base)/torrents/requestdl?token=\(key ?? "")&torrent_id=\(torrent)&file_id=\(file)&redirect=true"
    }

    /// Kontot (knappen Testa): e-post och abonnemang
    static func account() async throws -> String {
        let d = try await get("/user/me?settings=false")
        let data = d["data"] as? [String: Any] ?? [:]
        let email = data["email"] as? String ?? ""
        let plan = (data["plan"] as? NSNumber).map { ["Gratis", "Essential", "Pro", "Standard"][min(max($0.intValue, 0), 3)] } ?? ""
        return [email, I18n.t(plan)].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Lägger till länken i TorBox (om den inte redan finns) och svarar med ljudfilerna när de är klara
    static func audioFiles(for link: String, name: String, trackers: [String]) async throws -> (torrent: Int, files: [File]) {
        guard key != nil else { throw Failure.noKey }
        let hash = infoHash(link)
        var id: Int? = nil
        // Finns den redan i kontot? Då behövs ingen ny
        if let hash, let list = try? await get("/torrents/mylist?bypass_cache=true")["data"] as? [[String: Any]] {
            id = list.first(where: { ($0["hash"] as? String)?.lowercased() == hash })?["id"] as? Int
        }
        if id == nil { id = try await create(link, name: name, trackers: trackers, hash: hash) }
        guard let id else { throw Failure.api(I18n.t("Kunde inte lägga till länken")) }
        // Väntar en stund (cachade torrenter är klara direkt)
        for attempt in 0..<10 {
            let d = try await get("/torrents/mylist?id=\(id)&bypass_cache=true")
            let t = d["data"] as? [String: Any] ?? [:]
            let ready = (t["download_present"] as? Bool) == true || (t["download_finished"] as? Bool) == true
            if ready {
                let files = (t["files"] as? [[String: Any]] ?? []).compactMap { f -> File? in
                    guard let fid = f["id"] as? Int, let n = f["name"] as? String ?? f["short_name"] as? String else { return nil }
                    guard audio.contains((n as NSString).pathExtension.lowercased()) else { return nil }
                    return File(id: fid, name: n, size: (f["size"] as? NSNumber)?.doubleValue ?? 0)
                }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                if files.isEmpty { throw Failure.noAudio }
                return (id, files)
            }
            if attempt == 9 { throw Failure.notReady((t["progress"] as? NSNumber)?.doubleValue ?? 0) }
            try await Task.sleep(nanoseconds: 3_000_000_000)
        }
        throw Failure.notReady(0)
    }

    // MARK: Anrop

    private static func create(_ link: String, name: String, trackers: [String], hash: String?) async throws -> Int {
        var magnet: String? = nil
        var torrentData: Data? = nil
        if link.lowercased().hasPrefix("magnet:") {
            magnet = link
        } else if let hash, link.count == 40 || link.count == 32 {
            magnet = "magnet:?xt=urn:btih:\(hash)&dn=\(name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
        } else if let u = URL(string: link), u.scheme?.hasPrefix("http") == true {
            torrentData = try await URLSession.shared.data(from: u).0
        } else {
            throw Failure.api(I18n.t("Okänd länktyp"))
        }
        if var m = magnet {
            for t in trackers { m += "&tr=" + (t.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? t) }
            magnet = m
        }
        let boundary = "athena-\(UUID().uuidString)"
        var body = Data()
        func field(_ k: String, _ v: String) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n".utf8))
        }
        if let magnet { field("magnet", magnet) }
        if let torrentData {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"book.torrent\"\r\nContent-Type: application/x-bittorrent\r\n\r\n".utf8))
            body.append(torrentData)
            body.append(Data("\r\n".utf8))
        }
        field("name", name)
        field("seed", "3")
        field("allow_zip", "false")
        body.append(Data("--\(boundary)--\r\n".utf8))
        var r = request("/torrents/createtorrent")
        r.httpMethod = "POST"
        r.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        r.httpBody = body
        let d = try await send(r)
        if let id = (d["data"] as? [String: Any])?["torrent_id"] as? Int { return id }
        throw Failure.api(d["detail"] as? String ?? d["error"] as? String ?? I18n.t("Kunde inte lägga till länken"))
    }

    private static func request(_ path: String) -> URLRequest {
        var r = URLRequest(url: URL(string: base + path)!)
        r.timeoutInterval = 30
        r.setValue("Bearer \(key ?? "")", forHTTPHeaderField: "Authorization")
        r.setValue("Athena/1.0 (podcast app)", forHTTPHeaderField: "User-Agent")
        return r
    }

    private static func get(_ path: String) async throws -> [String: Any] {
        guard key != nil else { throw Failure.noKey }
        return try await send(request(path))
    }

    private static func send(_ r: URLRequest) async throws -> [String: Any] {
        let (data, _) = try await URLSession.shared.data(for: r)
        guard let d = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.api(I18n.t("Oväntat svar")) }
        if (d["success"] as? Bool) == false {
            throw Failure.api(d["detail"] as? String ?? d["error"] as? String ?? I18n.t("Oväntat svar"))
        }
        return d
    }

    /// Hashen ur en magnetlänk eller en ren hash (små bokstäver), annars nil
    static func infoHash(_ link: String) -> String? {
        let l = link.trimmingCharacters(in: .whitespaces)
        if l.range(of: #"^[A-Fa-f0-9]{40}$"#, options: .regularExpression) != nil { return l.lowercased() }
        if let r = l.range(of: #"btih:([A-Za-z0-9]{32,40})"#, options: .regularExpression) {
            return String(l[r].dropFirst(5)).lowercased()
        }
        return nil
    }
}
