import Foundation
import ImageIO
import UIKit

enum ExifAndThumb {

    static func parseArtist(_ raw: String) -> LookEvent? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        let parts = s.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
        guard parts.count >= 4, parts[0] == "A7C" else { return nil }
        var pack = parts[1].trimmingCharacters(in: .whitespaces)
        if pack.lowercased() == "builtin" { pack = "内置默认包" }
        if pack.lowercased().hasSuffix(".bin") { pack = String(pack.dropLast(4)) }
        let slot = Int(parts[2]) ?? 0
        let look = parts[3].trimmingCharacters(in: .whitespaces)
        let strength = parts.count >= 5 ? (Int(parts[4]) ?? 100) : 100
        let isOff = look.lowercased() == "stock" || look.lowercased() == "off" || strength == 0
        return LookEvent(pack: pack, slot: slot, lookName: look.isEmpty ? "未知滤镜" : look, strength: strength, isOff: isOff)
    }

    static func parseHead(data: Data, filename: String) -> (meta: PhotoMeta, entry: LookEvent?, thumb: UIImage?) {
        var meta = PhotoMeta(filename: filename)
        var thumb: UIImage? = nil

        if let src = CGImageSourceCreateWithData(data as CFData, nil) {
            if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
                if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                    if let artist = tiff[kCGImagePropertyTIFFArtist] as? String {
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
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return (PhotoMeta(filename: filename), nil, nil)
        }
        var meta = PhotoMeta(filename: filename)
        if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            if let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                meta.artistRaw = (tiff[kCGImagePropertyTIFFArtist] as? String) ?? ""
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
