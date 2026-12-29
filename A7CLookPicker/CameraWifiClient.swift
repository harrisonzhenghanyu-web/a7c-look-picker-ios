import Foundation

struct RemotePhoto: Codable {
    let name: String
    let size: Int64
    let dir: String?
}

struct RemotePhotosResp: Codable {
    let ok: Bool
    let photos: [RemotePhoto]?
    let hasMore: Bool?
    let nextOffset: Int?
}

struct RemotePack: Codable, Identifiable {
    var id: String { name }
    let name: String
    let size: Int64
}

struct RemotePacksResp: Codable {
    let ok: Bool
    let packs: [RemotePack]?
}

enum CameraWifiClient {
    private static func enc(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)?
            .replacingOccurrences(of: "+", with: "%2B")
            .replacingOccurrences(of: "&", with: "%26") ?? s
    }

    static func cacheDir(sub: String) -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent(sub)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    static func checkStatus(host: String) async -> Bool {
        guard let url = URL(string: "\(host)/api/status") else { return false }
        var req = URLRequest(url: url)
        req.timeoutInterval = 1.5
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    static func listPhotos(host: String) async throws -> [RemotePhoto] {
        var result: [RemotePhoto] = []
        var seen = Set<String>()
        var offset = 0
        let pageSize = 300
        var page = 0
        var hasMore = true

        while hasMore && page < 50 {
            page += 1
            guard let url = URL(string: "\(host)/api/photos?offset=\(offset)&limit=\(pageSize)") else {
                throw URLError(.badURL)
            }
            var req = URLRequest(url: url)
            req.timeoutInterval = 10
            let (data, _) = try await URLSession.shared.data(for: req)
            let decoded = try JSONDecoder().decode(RemotePhotosResp.self, from: data)
            let items = decoded.photos ?? []
            for p in items {
                let key = "\(p.dir ?? "100MSDCF")/\(p.name)"
                if seen.insert(key).inserted {
                    result.append(p)
                }
            }
            let next = decoded.nextOffset ?? (offset + items.count)
            hasMore = (decoded.hasMore ?? false) && !items.isEmpty && next > offset
            offset = next
        }
        return result
    }

    static func fetchHead(host: String, name: String, dir: String) async throws -> Data {
        let q = "name=\(enc(name))&dir=\(enc(dir))"
        guard let url = URL(string: "\(host)/api/head?\(q)") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "A7CWifi", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        return data
    }

    static func downloadPhoto(host: String, name: String, dir: String) async throws -> URL {
        let dst = cacheDir(sub: "wifi_photos").appendingPathComponent("\(dir)_\(name)")
        if FileManager.default.fileExists(atPath: dst.path),
           let attr = try? FileManager.default.attributesOfItem(atPath: dst.path),
           (attr[.size] as? Int64 ?? 0) > 0 {
            return dst
        }
        let q = "name=\(enc(name))&dir=\(enc(dir))"
        guard let url = URL(string: "\(host)/api/photo?\(q)") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 30
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "A7CWifi", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        try data.write(to: dst, options: .atomic)
        return dst
    }

    static func listPacks(host: String) async throws -> [RemotePack] {
        guard let url = URL(string: "\(host)/api/packs") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 5
        let (data, _) = try await URLSession.shared.data(for: req)
        let decoded = try JSONDecoder().decode(RemotePacksResp.self, from: data)
        return (decoded.packs ?? []).sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    static func getPack(host: String, name: String) async throws -> Data {
        guard let url = URL(string: "\(host)/api/pack?name=\(enc(name))") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "A7CWifi", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        return data
    }

    static func uploadPack(host: String, name: String, blob: Data) async throws {
        guard let url = URL(string: "\(host)/api/pack?name=\(enc(name))") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.httpBody = blob
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            let body = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let msg = body.isEmpty ? "HTTP \(http.statusCode)" : "HTTP \(http.statusCode)：\(body)"
            throw NSError(domain: "A7CWifi", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }

    static func deletePack(host: String, name: String) async throws {
        guard let url = URL(string: "\(host)/api/pack?name=\(enc(name))") else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.timeoutInterval = 6
        let (_, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "A7CWifi", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
    }
}
