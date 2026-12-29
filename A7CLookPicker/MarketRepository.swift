import CryptoKit
import Foundation
import UIKit

struct MarketPack: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let fileName: String
    let author: String
    let version: String
    let category: [String]
    let description: String
    let looks: [String]
    let sizeBytes: Int64
    let sha256: String
    let downloadUrl: String
    let coverBeforeUrl: String
    let coverAfterUrl: String
    let camera: [String]

    enum CodingKeys: String, CodingKey {
        case id, name, fileName, author, version, category, description, looks, sizeBytes, sha256, downloadUrl, coverBeforeUrl, coverAfterUrl, camera
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        fileName = (try? c.decode(String.self, forKey: .fileName)) ?? "\(id).bin"
        author = (try? c.decode(String.self, forKey: .author)) ?? "匿名"
        version = (try? c.decode(String.self, forKey: .version)) ?? "1.0.0"
        category = (try? c.decode([String].self, forKey: .category)) ?? []
        description = (try? c.decode(String.self, forKey: .description)) ?? ""
        looks = (try? c.decode([String].self, forKey: .looks)) ?? []
        sizeBytes = (try? c.decode(Int64.self, forKey: .sizeBytes)) ?? 0
        sha256 = (try? c.decode(String.self, forKey: .sha256))?.lowercased() ?? ""
        downloadUrl = try c.decode(String.self, forKey: .downloadUrl)
        coverBeforeUrl = (try? c.decode(String.self, forKey: .coverBeforeUrl)) ?? ""
        coverAfterUrl = (try? c.decode(String.self, forKey: .coverAfterUrl)) ?? ""
        camera = (try? c.decode([String].self, forKey: .camera)) ?? []
    }
}

struct MarketCatalog: Codable {
    let schemaVersion: Int
    let updatedAt: String
    let packs: [MarketPack]
}

enum MarketRepository {
    static let defaultCatalogURL = "https://raw.githubusercontent.com/harrisonzhenghanyu-web/a7c-look-market/main/catalog.json"
    static let jsDelivrCatalogURL = "https://cdn.jsdelivr.net/gh/harrisonzhenghanyu-web/a7c-look-market@main/catalog.json"
    private static let catalogURLKey = "market_catalog_url"
    private static let metaFileName = "downloaded_meta.json"

    static var catalogURL: String {
        get {
            let s = UserDefaults.standard.string(forKey: catalogURLKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return s.isEmpty ? defaultCatalogURL : s
        }
        set {
            let s = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.set(s.isEmpty ? defaultCatalogURL : s, forKey: catalogURLKey)
        }
    }

    private static func dir(_ sub: String = "") -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("lut_market", isDirectory: true)
        let target = sub.isEmpty ? base : base.appendingPathComponent(sub, isDirectory: true)
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        return target
    }

    static func safeFileName(_ raw: String) -> String {
        let bad = CharacterSet(charactersIn: "\\/:*?\"<>|")
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: bad).joined(separator: "_")
        if cleaned.isEmpty { return "market_pack.bin" }
        return cleaned.lowercased().hasSuffix(".bin") ? cleaned : "\(cleaned).bin"
    }

    static func cachedPackURL(_ pack: MarketPack) -> URL {
        dir("packs").appendingPathComponent(safeFileName(pack.fileName))
    }

    static func isDownloaded(_ pack: MarketPack) -> Bool {
        let url = cachedPackURL(pack)
        guard let attr = try? FileManager.default.attributesOfItem(atPath: url.path),
              let sz = attr[.size] as? Int64 else { return false }
        return sz > Int64(LutBundle.headerSize + LutBundle.recSize)
    }

    private static func readMeta() -> [String: String] {
        let url = dir().appendingPathComponent(metaFileName)
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return obj
    }

    private static func saveMeta(packId: String, version: String) {
        var meta = readMeta()
        meta[packId] = version
        if let data = try? JSONEncoder().encode(meta) {
            try? data.write(to: dir().appendingPathComponent(metaFileName), options: .atomic)
        }
    }

    static func hasUpdate(_ pack: MarketPack) -> Bool {
        guard isDownloaded(pack), let localVer = readMeta()[pack.id], !pack.version.isEmpty else {
            return false
        }
        return localVer != pack.version
    }

    static func readCachedCatalog() -> MarketCatalog? {
        let url = dir().appendingPathComponent("catalog.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(MarketCatalog.self, from: data)
    }

    static func fetchCatalog(urlString: String) async throws -> MarketCatalog {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw NSError(domain: "Market", code: -1, userInfo: [NSLocalizedDescriptionKey: "清单地址无效"])
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "Market", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "请求清单失败 HTTP \(http.statusCode)"])
        }
        let catalog = try JSONDecoder().decode(MarketCatalog.self, from: data)
        try? data.write(to: dir().appendingPathComponent("catalog.json"), options: .atomic)
        return catalog
    }

    static func downloadPack(_ pack: MarketPack) async throws -> URL {
        guard let url = URL(string: pack.downloadUrl) else {
            throw NSError(domain: "Market", code: -1, userInfo: [NSLocalizedDescriptionKey: "下载地址无效"])
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "Market", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "下载失败 HTTP \(http.statusCode)"])
        }
        if !pack.sha256.isEmpty {
            let digest = sha256Hex(data)
            if digest.lowercased() != pack.sha256.lowercased() {
                throw NSError(domain: "Market", code: -2, userInfo: [NSLocalizedDescriptionKey: "SHA-256 校验未通过"])
            }
        }
        // Strictly validate ZVLOOK01 v1 header & length
        _ = try LutBundle.parseBundle(data)
        let dst = cachedPackURL(pack)
        try data.write(to: dst, options: .atomic)
        saveMeta(packId: pack.id, version: pack.version)
        return dst
    }

    static func loadImage(urlString: String) async -> UIImage? {
        guard !urlString.isEmpty, let url = URL(string: urlString) else { return nil }
        let key = sha256Hex(Data(urlString.utf8)).prefix(24) + ".img"
        let cached = dir("images").appendingPathComponent(String(key))
        if FileManager.default.fileExists(atPath: cached.path),
           let data = try? Data(contentsOf: cached),
           let img = UIImage(data: data) {
            return img
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let img = UIImage(data: data) else {
            return nil
        }
        try? data.write(to: cached, options: .atomic)
        return img
    }

    static func sha256Hex(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
