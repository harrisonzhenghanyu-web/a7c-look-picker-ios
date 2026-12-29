import Foundation
import ImageIO
import UIKit

enum ExifAndThumb {

    static func parseArtist(_ raw: String) -> LookEvent? {
        let s = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\0")))
        guard !s.isEmpty else { return nil }
        let parts = s.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
        guard parts.count >= 2, parts[0].trimmingCharacters(in: .whitespaces).uppercased() == "A7C" else { return nil }
        let p1 = parts[1].trimmingCharacters(in: .whitespaces)
        if p1.uppercased() == "OFF" || p1.uppercased() == "STOCK" {
            return LookEvent(pack: "", slot: 0, lookName: "Stock", strength: 0, isOff: true)
        }
        guard parts.count >= 4 else { return nil }
        var pack = p1
        if pack.lowercased() == "builtin" { pack = "内置默认包" }
        if pack.lowercased().hasSuffix(".bin") { pack = String(pack.dropLast(4)) }
        let slot = Int(parts[2].trimmingCharacters(in: .whitespaces)) ?? 0
        let look = parts[3].trimmingCharacters(in: .whitespaces)
        let strength = parts.count >= 5 ? (Int(parts[4].trimmingCharacters(in: .whitespaces)) ?? 100) : 100
        let isOff = look.lowercased() == "stock" || look.lowercased() == "off" || strength == 0
        return LookEvent(pack: pack, slot: slot, lookName: look.isEmpty ? "未知滤镜" : look, strength: strength, isOff: isOff)
    }

    /**
     * 直接解析 JPEG APP1 TIFF IFD0 中的 Artist (0x013B) 原始字节并按 UTF-8 解码，
     * 避免 iOS ImageIO 将中文 UTF-8 误当作 ASCII/Latin-1 导致滤镜名乱码或丢失。
     */
    static func extractRawArtistUTF8(from data: Data) -> String? {
        let bytes = [UInt8](data)
        guard bytes.count >= 16, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }

        var pos = 2
        while pos + 4 < bytes.count, bytes[pos] == 0xFF {
            let marker = bytes[pos + 1]
            if marker == 0xDA || marker == 0xD9 { break }
            let segLen = (Int(bytes[pos + 2]) << 8) | Int(bytes[pos + 3])
            if segLen < 2 { break }

            if marker == 0xE1, pos + 10 < bytes.count {
                // Check "Exif\0\0"
                if bytes[pos + 4] == 0x45, bytes[pos + 5] == 0x78, bytes[pos + 6] == 0x69,
                   bytes[pos + 7] == 0x66, bytes[pos + 8] == 0x00, bytes[pos + 9] == 0x00 {
                    let ts = pos + 10
                    guard ts + 8 <= bytes.count else { return nil }
                    let le = (bytes[ts] == 0x49 && bytes[ts + 1] == 0x49)
                    let be = (bytes[ts] == 0x4D && bytes[ts + 1] == 0x4D)
                    guard le || be else { return nil }

                    func u16(_ o: Int) -> Int {
                        guard o >= 0 && o + 2 <= bytes.count else { return 0 }
                        return le
                            ? (Int(bytes[o]) | (Int(bytes[o + 1]) << 8))
                            : ((Int(bytes[o]) << 8) | Int(bytes[o + 1]))
                    }
                    func u32(_ o: Int) -> Int {
                        guard o >= 0 && o + 4 <= bytes.count else { return 0 }
                        return le
                            ? (Int(bytes[o]) | (Int(bytes[o + 1]) << 8) | (Int(bytes[o + 2]) << 16) | (Int(bytes[o + 3]) << 24))
                            : ((Int(bytes[o]) << 24) | (Int(bytes[o + 1]) << 16) | (Int(bytes[o + 2]) << 8) | Int(bytes[o + 3]))
                    }

                    guard u16(ts + 2) == 0x002A else { return nil }
                    let ifd0Off = ts + u32(ts + 4)
                    guard ifd0Off + 2 <= bytes.count else { return nil }
                    let count = u16(ifd0Off)
                    for i in 0..<count {
                        let eOff = ifd0Off + 2 + i * 12
                        guard eOff + 12 <= bytes.count else { break }
                        let tag = u16(eOff)
                        if tag == 0x013B {
                            let type = u16(eOff + 2)
                            let cnt = u32(eOff + 4)
                            let elemSize: Int
                            switch type {
                            case 1, 2, 7: elemSize = 1
                            case 3: elemSize = 2
                            case 4, 9: elemSize = 4
                            case 5, 10: elemSize = 8
                            default: elemSize = 1
                            }
                            let total = elemSize * cnt
                            let vOff = total <= 4 ? (eOff + 8) : (ts + u32(eOff + 8))
                            guard vOff >= 0 && vOff + cnt <= bytes.count && cnt > 0 else { return nil }
                            let rawSlice = Data(bytes[vOff..<(vOff + cnt)])
                            let trimmed = rawSlice.prefix { $0 != 0 }
                            if let s = String(data: trimmed, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                                return s
                            }
                        }
                    }
                    return nil
                }
            }
            pos += 2 + segLen
        }
        return nil
    }

    static func parseHead(data: Data, filename: String) -> (meta: PhotoMeta, entry: LookEvent?, thumb: UIImage?) {
        var meta = PhotoMeta(filename: filename)
        var thumb: UIImage? = nil

        if let rawArtist = extractRawArtistUTF8(from: data) {
            meta.artistRaw = rawArtist
        }

        if let src = CGImageSourceCreateWithData(data as CFData, nil) {
            if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
                if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                    if meta.artistRaw.isEmpty, let artist = tiff[kCGImagePropertyTIFFArtist] as? String {
                        meta.artistRaw = artist
                    }
                    if let model = tiff[kCGImagePropertyTIFFModel] as? String {
                        meta.camera = model.trimmingCharacters(in: .whitespaces)
                    }
                }
                if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                    if let dt = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
                        meta.captureTime = dt
                    }
                    if let fl = exif[kCGImagePropertyExifFocalLength] as? Double {
                        meta.focalLength = "\(Int(fl.rounded()))mm"
                    }
                    if let fn = exif[kCGImagePropertyExifFNumber] as? Double {
                        meta.aperture = String(format: "f/%.1f", fn).replacingOccurrences(of: ".0", with: "")
                    }
                    if let et = exif[kCGImagePropertyExifExposureTime] as? Double, et > 0 {
                        meta.shutter = et < 1.0 ? "1/\(Int((1.0 / et).rounded()))s" : String(format: "%.1fs", et).replacingOccurrences(of: ".0", with: "")
                    }
                    if let isos = exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber], let first = isos.first {
                        meta.iso = "ISO \(first.intValue)"
                    }
                }
            }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageIfAbsent: false,
                kCGImageSourceCreateThumbnailFromImageAlways: false,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 400
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                thumb = UIImage(cgImage: cg)
            }
        }
        // Fallback: extract embedded FFD8 FF .. FFD9 JPEG thumbnail
        if thumb == nil {
            thumb = extractEmbeddedJPEG(from: data)
        }
        let entry = parseArtist(meta.artistRaw)
        return (meta, entry, thumb)
    }

    static func parseFullFile(url: URL) -> (meta: PhotoMeta, entry: LookEvent?, thumb: UIImage?) {
        let filename = url.lastPathComponent
        var meta = PhotoMeta(filename: filename)

        if let fh = try? FileHandle(forReadingFrom: url) {
            defer { try? fh.close() }
            if let head = try? fh.read(upToCount: 131072), !head.isEmpty,
               let rawArtist = extractRawArtistUTF8(from: head) {
                meta.artistRaw = rawArtist
            }
        }

        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return (meta, parseArtist(meta.artistRaw), nil)
        }
        if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                if meta.artistRaw.isEmpty {
                    meta.artistRaw = (tiff[kCGImagePropertyTIFFArtist] as? String) ?? ""
                }
                meta.camera = ((tiff[kCGImagePropertyTIFFModel] as? String) ?? "").trimmingCharacters(in: .whitespaces)
            }
            if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                meta.captureTime = (exif[kCGImagePropertyExifDateTimeOriginal] as? String) ?? ""
                if let fl = exif[kCGImagePropertyExifFocalLength] as? Double { meta.focalLength = "\(Int(fl.rounded()))mm" }
                if let fn = exif[kCGImagePropertyExifFNumber] as? Double { meta.aperture = String(format: "f/%.1f", fn).replacingOccurrences(of: ".0", with: "") }
                if let et = exif[kCGImagePropertyExifExposureTime] as? Double, et > 0 {
                    meta.shutter = et < 1.0 ? "1/\(Int((1.0 / et).rounded()))s" : String(format: "%.1fs", et).replacingOccurrences(of: ".0", with: "")
                }
                if let isos = exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber], let first = isos.first {
                    meta.iso = "ISO \(first.intValue)"
                }
            }
        }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320
        ]
        let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary).map { UIImage(cgImage: $0) }
        return (meta, parseArtist(meta.artistRaw), thumb)
    }

    static func decodeOrientedImage(url: URL, maxPixel: Int = 1800) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(contentsOfFile: url.path)
    }

    private static func extractEmbeddedJPEG(from data: Data) -> UIImage? {
        let bytes = [UInt8](data)
        var pos = 2
        while pos < bytes.count - 3 {
            guard let soi = (pos..<(bytes.count - 2)).first(where: { bytes[$0] == 0xFF && bytes[$0 + 1] == 0xD8 && bytes[$0 + 2] == 0xFF }) else {
                return nil
            }
            if let eoi = ((soi + 3)..<(bytes.count - 1)).first(where: { bytes[$0] == 0xFF && bytes[$0 + 1] == 0xD9 }), eoi + 2 > soi + 256 {
                let slice = Data(bytes[soi..<(eoi + 2)])
                if let img = UIImage(data: slice) { return img }
            }
            pos = soi + 3
        }
        return nil
    }
}
