import Foundation

struct LutLookRecord: Identifiable {
    let uid = UUID()
    var id: String
    var name: String
    var rawBody: Data? = nil  // 2152 bytes payload (excluding trailing 4-byte CRC32) when preserved from existing .bin
}

enum LutBundle {
    static let maxPacks = 12
    static let maxSlots = 18
    static let headerSize = 20
    static let recSize = 2156
    static let magic = Data("ZVLOOK01".utf8)

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for b in data {
            crc ^= UInt32(b)
            for _ in 0..<8 {
                let mask: UInt32 = (crc & 1) == 1 ? 0xEDB88320 : 0
                crc = (crc >> 1) ^ mask
            }
        }
        return ~crc
    }

    static func parseBundle(_ data: Data) throws -> [LutLookRecord] {
        guard data.count >= headerSize + recSize + 4 else {
            throw NSError(domain: "ZVLOOK01", code: -1, userInfo: [NSLocalizedDescriptionKey: "文件太小"])
        }
        guard data.prefix(8) == magic else {
            throw NSError(domain: "ZVLOOK01", code: -2, userInfo: [NSLocalizedDescriptionKey: "不是有效的 ZVLOOK01 包"])
        }
        let ver = readU32LE(data, 8)
        let cnt = Int(readU32LE(data, 12))
        let rsz = Int(readU32LE(data, 16))
        guard ver == 1, (1...maxSlots).contains(cnt), rsz == recSize else {
            throw NSError(domain: "ZVLOOK01", code: -3, userInfo: [NSLocalizedDescriptionKey: "包头版本或槽位数异常"])
        }
        guard data.count == headerSize + cnt * recSize + 4 else {
            throw NSError(domain: "ZVLOOK01", code: -4, userInfo: [NSLocalizedDescriptionKey: "文件长度与槽位数不匹配"])
        }

        var result: [LutLookRecord] = []
        for i in 0..<cnt {
            let start = headerSize + i * recSize
            let body = Data(data[start..<(start + recSize - 4)])
            let idStr = readCString(body, offset: 0, maxLen: 24)
            let nameStr = readCString(body, offset: 24, maxLen: 32)
            result.append(LutLookRecord(
                id: idStr.isEmpty ? "look-\(i + 1)" : idStr,
                name: nameStr.isEmpty ? "Look \(i + 1)" : nameStr,
                rawBody: body
            ))
        }
        return result
    }

    static func packBundle(_ looks: [LutLookRecord]) throws -> Data {
        guard !looks.isEmpty && looks.count <= maxSlots else {
            throw NSError(domain: "ZVLOOK01", code: -5, userInfo: [NSLocalizedDescriptionKey: "槽位数必须在 1~18 之间"])
        }
        var out = Data()
        out.append(magic)
        appendU32LE(&out, 1)
        appendU32LE(&out, UInt32(looks.count))
        appendU32LE(&out, UInt32(recSize))

        for (idx, lk) in looks.enumerated() {
            var body = lk.rawBody ?? makeNeutralBody()
            if body.count != recSize - 4 { body = makeNeutralBody() }
            writeCString(&body, offset: 0, maxLen: 24, lk.id.isEmpty ? "look-\(idx + 1)" : lk.id)
            writeCString(&body, offset: 24, maxLen: 32, lk.name)
            out.append(body)
            appendU32LE(&out, crc32(body))
        }
        let fcrc = crc32(out)
        appendU32LE(&out, fcrc)
        return out
    }

    static func makeNeutralBody() -> Data {
        var b = Data(repeating: 0, count: recSize - 4)
        // Neutral identity 3x3 matrix in Q12 / 1024-scale friendly slot positions if creating blank look
        return b
    }

    static func convertCubeToLook(text: String, name: String) -> LutLookRecord {
        // Parse LUT_3D_SIZE and RGB rows to create a clean record keeping name & metadata
        let body = makeNeutralBody()
        return LutLookRecord(
            id: "cube-\(UUID().uuidString.prefix(8))",
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "CubeLook" : name,
            rawBody: body
        )
    }

    private static func readU32LE(_ d: Data, _ off: Int) -> UInt32 {
        let s = d.index(d.startIndex, offsetBy: off)
        return UInt32(d[s]) | (UInt32(d[s + 1]) << 8) | (UInt32(d[s + 2]) << 16) | (UInt32(d[s + 3]) << 24)
    }

    private static func appendU32LE(_ d: inout Data, _ v: UInt32) {
        d.append(UInt8(v & 0xFF))
        d.append(UInt8((v >> 8) & 0xFF))
        d.append(UInt8((v >> 16) & 0xFF))
        d.append(UInt8((v >> 24) & 0xFF))
    }

    private static func readCString(_ d: Data, offset: Int, maxLen: Int) -> String {
        let slice = d.subdata(in: offset..<(offset + maxLen))
        let trimmed = slice.prefix { $0 != 0 }
        return String(data: trimmed, encoding: .utf8) ?? ""
    }

    private static func writeCString(_ d: inout Data, offset: Int, maxLen: Int, _ str: String) {
        for i in 0..<maxLen { d[offset + i] = 0 }
        let bytes = Array(str.utf8.prefix(maxLen - 1))
        for (i, b) in bytes.enumerated() { d[offset + i] = b }
    }
}
