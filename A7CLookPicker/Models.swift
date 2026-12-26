import Foundation
import SwiftUI

struct LookEvent: Equatable, Hashable {
    var pack: String
    var slot: Int
    var lookName: String
    var strength: Int
    var tweaks: String = ""
    var isOff: Bool = false

    var displayLabel: String {
        if isOff { return "原片" }
        let p = pack.isEmpty ? "内置默认包" : pack
        return "\(p) · \(lookName)"
    }
}

struct PhotoMeta: Equatable {
    var filename: String
    var captureTime: String = ""
    var camera: String = ""
    var focalLength: String = ""
    var aperture: String = ""
    var shutter: String = ""
    var iso: String = ""
    var artistRaw: String = ""

    var exifLine: String {
        [camera, focalLength, aperture, shutter, iso]
            .filter { !$0.isEmpty }
            .joined(separator: "  ·  ")
    }
}

struct PhotoItem: Identifiable, Equatable {
    let id = UUID()
    var fileURL: URL
    var thumbImage: UIImage?
    var meta: PhotoMeta
    var entry: LookEvent?
    var status: String = "EXIF直读"

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool {
        lhs.id == rhs.id && lhs.entry == rhs.entry && lhs.status == rhs.status
    }
}

struct GalleryEntry: Identifiable {
    let id: String
    let name: String
    let sizeBytes: Int64
    let isWifi: Bool
    let wifiDir: String
    let localURL: URL?
    var thumb: UIImage?
    var meta: PhotoMeta?
    var entry: LookEvent?
    var status: String = ""
    var selected: Bool = false

    var filterLabel: String {
        guard let ev = entry else { return "未标注" }
        return ev.displayLabel
    }

    var shortBadge: String {
        entry?.lookName ?? ""
    }
}

enum WatermarkStyle: String, CaseIterable, Identifiable {
    case polaroid = "拍立得"
    case centered = "居中框"
    case frame = "相框"
    case pill = "角标"
    case minimal = "极简"
    case none = "无水印"
    var id: String { rawValue }
}

struct WatermarkConfig: Equatable {
    var style: WatermarkStyle = .polaroid
    var lightTheme: Bool = true
    var showPrefix: Bool = true
    var showLogo: Bool = true
    var showPack: Bool = true
    var showSlot: Bool = false
    var showStrength: Bool = true
    var showTweaks: Bool = false
    var showExif: Bool = true
    var showTime: Bool = false
    var scale: Double = 1.0
}

@MainActor
final class AppStore: ObservableObject {
    @Published var wifiHost: String = UserDefaults.standard.string(forKey: "wifi_host") ?? "http://192.168.122.1:7790" {
        didSet { UserDefaults.standard.set(wifiHost, forKey: "wifi_host") }
    }
    @Published var wifiOnline: Bool = false
    @Published var savedNames: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "saved_names") ?? [])
    @Published var handoffItems: [PhotoItem] = []
    @Published var navigateToWatermark: Bool = false

    func markSaved(_ names: [String]) {
        for n in names { savedNames.insert(n) }
        UserDefaults.standard.set(Array(savedNames), forKey: "saved_names")
    }

    func refreshWifiStatus() {
        let host = wifiHost
        Task {
            let ok = await CameraWifiClient.checkStatus(host: host)
            self.wifiOnline = ok
        }
    }
}
