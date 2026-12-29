import CoreGraphics
import UIKit

enum WatermarkRenderer {

    static func render(src: UIImage, entry: LookEvent?, meta: PhotoMeta, config: WatermarkConfig) -> UIImage {
        if config.style == .none { return src }

        let w = src.size.width
        let h = src.size.height
        let shortSide = min(w, h)
        let base = max(14, shortSide * 0.025 * CGFloat(config.scale))

        let isLight = config.lightTheme
        let bgColor: UIColor = isLight ? UIColor(red: 0.988, green: 0.984, blue: 0.973, alpha: 1) : UIColor(red: 0.078, green: 0.078, blue: 0.071, alpha: 1)
        let inkColor: UIColor = isLight ? UIColor(red: 0.086, green: 0.086, blue: 0.078, alpha: 1) : UIColor(red: 0.961, green: 0.953, blue: 0.933, alpha: 1)
        let dimColor: UIColor = isLight ? UIColor(red: 0.408, green: 0.400, blue: 0.373, alpha: 1) : UIColor(red: 0.690, green: 0.675, blue: 0.635, alpha: 1)
        let brandColor: UIColor = isLight ? UIColor(red: 0.478, green: 0.463, blue: 0.431, alpha: 1) : UIColor(red: 0.769, green: 0.753, blue: 0.714, alpha: 1)
        let green = UIColor(red: 0.067, green: 0.639, blue: 0.345, alpha: 1)
        let greenSoft = isLight ? UIColor(red: 0.878, green: 0.949, blue: 0.906, alpha: 1) : green.withAlphaComponent(0.18)
        let hairline = isLight ? UIColor(red: 0.086, green: 0.086, blue: 0.078, alpha: 0.12) : UIColor.white.withAlphaComponent(0.16)

        // Strict priority hierarchy: 1 滤镜名称 > 2 滤镜包 > 3 拍摄参数 > 4 SONY | A7C Look Picker
        let lookName = buildLookOnly(entry: entry, config: config)
        let packName = buildPackOnly(entry: entry, config: config)
        let paramsLine = buildParamsLine(entry: entry, meta: meta, config: config)

        let lookFont = UIFont.systemFont(ofSize: base * 1.48, weight: .bold)
        let packFont = UIFont.systemFont(ofSize: base * 0.62, weight: .bold)
        let paramFont = UIFont.systemFont(ofSize: base * 0.58, weight: .regular)

        let lookSz = (lookName as NSString).size(withAttributes: [.font: lookFont])
        let packSz = packName.isEmpty ? .zero : (packName as NSString).size(withAttributes: [.font: packFont])
        let paramSz = paramsLine.isEmpty ? .zero : (paramsLine as NSString).size(withAttributes: [.font: paramFont])
        let brandSz = measureBrandRow(base: base, config: config)
        let hasBrand = brandSz.width > 0

        switch config.style {
        case .polaroid, .centered:
            let side: CGFloat = config.style == .polaroid ? shortSide * 0.044 : 0
            let gap1 = base * 0.34
            let gap2 = base * 0.32
            let gap3 = base * 0.34
            let totalH = lookSz.height
                + (packName.isEmpty ? 0 : gap1 + packSz.height)
                + (paramsLine.isEmpty ? 0 : gap2 + paramSz.height)
                + (hasBrand ? gap3 + brandSz.height : 0)
            let bottom = max(shortSide * (config.style == .polaroid ? 0.21 : 0.16), totalH + base * 2.0)
            let outSize = CGSize(width: w + side * 2, height: h + side + bottom)

            return UIGraphicsImageRenderer(size: outSize).image { ctx in
                let cg = ctx.cgContext
                bgColor.setFill()
                cg.fill(CGRect(origin: .zero, size: outSize))
                src.draw(in: CGRect(x: side, y: side, width: w, height: h))
                if config.style == .polaroid {
                    cg.setStrokeColor(hairline.cgColor)
                    cg.setLineWidth(1.5)
                    cg.stroke(CGRect(x: side, y: side, width: w, height: h))
                } else {
                    hairline.setFill()
                    cg.fill(CGRect(x: 0, y: h, width: w, height: max(1, base * 0.04)))
                }

                var y = side + h + (bottom - totalH) / 2
                drawCenteredText(lookName, font: lookFont, color: inkColor, centerX: outSize.width / 2, y: y)
                y += lookSz.height

                if !packName.isEmpty {
                    y += gap1
                    let label = config.style == .polaroid ? "—  \(packName)  —" : packName
                    drawCenteredText(label, font: packFont, color: green, centerX: outSize.width / 2, y: y)
                    y += packSz.height
                }
                if !paramsLine.isEmpty {
                    y += gap2
                    drawCenteredText(paramsLine, font: paramFont, color: dimColor, centerX: outSize.width / 2, y: y)
                    y += paramSz.height
                }
                if hasBrand {
                    y += gap3
                    drawBrandRow(cg: cg, left: (outSize.width - brandSz.width) / 2, centerY: y + brandSz.height / 2, base: base, config: config, color: brandColor, divColor: hairline)
                }
            }

        case .frame:
            let side: CGFloat = isLight ? 0 : shortSide * 0.022
            let padX = base * 1.45
            let padY = base * 0.95
            let pillPadX = base * 0.55
            let pillPadY = base * 0.22
            let pillH = packName.isEmpty ? 0 : packSz.height + pillPadY * 2
            let pillW = packName.isEmpty ? 0 : packSz.width + pillPadX * 2
            let leftGap = base * 0.30
            let leftH = lookSz.height + (pillH > 0 ? leftGap + pillH : 0)

            let rightGap = base * 0.32
            let rightH = (paramsLine.isEmpty ? 0 : paramSz.height)
                + (!paramsLine.isEmpty && hasBrand ? rightGap : 0)
                + (hasBrand ? brandSz.height : 0)
            let barH = max(base * 3.8, max(leftH, rightH) + padY * 2)
            let outSize = CGSize(width: w + side * 2, height: h + side + barH)

            return UIGraphicsImageRenderer(size: outSize).image { ctx in
                let cg = ctx.cgContext
                bgColor.setFill()
                cg.fill(CGRect(origin: .zero, size: outSize))
                src.draw(in: CGRect(x: side, y: side, width: w, height: h))
                if isLight {
                    hairline.setFill()
                    cg.fill(CGRect(x: 0, y: h, width: outSize.width, height: max(1, base * 0.04)))
                }

                let cy = side + h + barH / 2
                let tx = side + padX
                var ly = cy - leftH / 2
                var nameX = tx

                if !isLight {
                    let dotR = base * 0.20
                    green.setFill()
                    cg.fillEllipse(in: CGRect(x: tx, y: ly + lookSz.height * 0.5 - dotR, width: dotR * 2, height: dotR * 2))
                    nameX = tx + dotR * 2 + base * 0.38
                }
                NSAttributedString(string: lookName, attributes: [.font: lookFont, .foregroundColor: inkColor]).draw(at: CGPoint(x: nameX, y: ly))
                ly += lookSz.height + leftGap

                if !packName.isEmpty {
                    if isLight {
                        let pr = CGRect(x: tx, y: ly, width: pillW, height: pillH)
                        greenSoft.setFill()
                        UIBezierPath(roundedRect: pr, cornerRadius: pillH / 2).fill()
                        NSAttributedString(string: packName, attributes: [.font: packFont, .foregroundColor: green]).draw(at: CGPoint(x: tx + pillPadX, y: ly + pillPadY))
                    } else {
                        NSAttributedString(string: packName, attributes: [.font: packFont, .foregroundColor: dimColor]).draw(at: CGPoint(x: nameX, y: ly + pillPadY))
                    }
                }

                let rightEdge = outSize.width - side - padX
                let fitsTwoCol = (nameX + lookSz.width + max(paramSz.width, brandSz.width) + padX * 1.4) < rightEdge

                if fitsTwoCol {
                    var ry = cy - rightH / 2
                    if !paramsLine.isEmpty {
                        let pCol = isLight ? inkColor : UIColor(red: 0.92, green: 0.91, blue: 0.88, alpha: 1)
                        NSAttributedString(string: paramsLine, attributes: [.font: paramFont, .foregroundColor: pCol]).draw(at: CGPoint(x: rightEdge - paramSz.width, y: ry))
                        ry += paramSz.height + rightGap * 0.5
                        if hasBrand {
                            hairline.setFill()
                            let lw = max(paramSz.width, brandSz.width)
                            cg.fill(CGRect(x: rightEdge - lw, y: ry, width: lw, height: max(1, base * 0.035)))
                            ry += rightGap * 0.5
                        }
                    }
                    if hasBrand {
                        drawBrandRow(cg: cg, left: rightEdge - brandSz.width, centerY: ry + brandSz.height / 2, base: base, config: config, color: brandColor, divColor: hairline)
                    }
                } else if hasBrand {
                    drawBrandRow(cg: cg, left: rightEdge - brandSz.width, centerY: cy + leftH * 0.25, base: base * 0.9, config: config, color: brandColor, divColor: hairline)
                }
            }

        case .pill, .minimal:
            return UIGraphicsImageRenderer(size: src.size).image { ctx in
                let cg = ctx.cgContext
                src.draw(in: CGRect(origin: .zero, size: src.size))
                let margin = shortSide * 0.034
                let rowGap = base * 0.22
                let contentW = max(max(lookSz.width, packSz.width), max(paramSz.width, brandSz.width))
                let contentH = lookSz.height
                    + (packName.isEmpty ? 0 : rowGap + packSz.height)
                    + (paramsLine.isEmpty ? 0 : rowGap + paramSz.height)
                    + (hasBrand ? rowGap + brandSz.height : 0)

                let fgMain = isLight ? UIColor(white: 0.08, alpha: 0.96) : UIColor(white: 0.97, alpha: 0.97)
                let fgSub = isLight ? UIColor(white: 0.28, alpha: 0.86) : UIColor(white: 0.86, alpha: 0.85)
                let fgPack = isLight ? green : UIColor(red: 0.43, green: 0.88, blue: 0.62, alpha: 1)

                let padX = config.style == .pill ? base * 0.92 : 0
                let padY = config.style == .pill ? base * 0.66 : 0
                let x0 = margin
                let y0 = h - margin - contentH - padY * 2

                if config.style == .pill {
                    let box = CGRect(x: x0, y: y0, width: contentW + padX * 2, height: contentH + padY * 2)
                    let pBg = isLight ? UIColor(red: 0.988, green: 0.984, blue: 0.973, alpha: 0.84) : UIColor(red: 0.07, green: 0.07, blue: 0.06, alpha: 0.72)
                    let pPath = UIBezierPath(roundedRect: box, cornerRadius: base * 0.42)
                    pBg.setFill()
                    pPath.fill()
                    hairline.setStroke()
                    pPath.lineWidth = max(1, base * 0.04)
                    pPath.stroke()
                }

                let tx = x0 + padX
                var cy = y0 + padY
                NSAttributedString(string: lookName, attributes: [.font: lookFont, .foregroundColor: fgMain]).draw(at: CGPoint(x: tx, y: cy))
                cy += lookSz.height
                if !packName.isEmpty {
                    cy += rowGap
                    NSAttributedString(string: packName, attributes: [.font: packFont, .foregroundColor: fgPack]).draw(at: CGPoint(x: tx, y: cy))
                    cy += packSz.height
                }
                if !paramsLine.isEmpty {
                    cy += rowGap
                    NSAttributedString(string: paramsLine, attributes: [.font: paramFont, .foregroundColor: fgSub]).draw(at: CGPoint(x: tx, y: cy))
                    cy += paramSz.height
                }
                if hasBrand {
                    cy += rowGap
                    drawBrandRow(cg: cg, left: tx, centerY: cy + brandSz.height / 2, base: base * 0.9, config: config, color: fgSub, divColor: hairline)
                }
            }

        case .none:
            return src
        }
    }

    private static func buildLookOnly(entry: LookEvent?, config: WatermarkConfig) -> String {
        guard let e = entry else { return "未标注滤镜" }
        if e.isOff { return "Standard 原片" }
        let name = e.lookName.isEmpty ? "未知滤镜" : e.lookName
        return (config.showSlot && e.slot > 0) ? String(format: "#%02d %@", e.slot, name) : name
    }

    private static func buildPackOnly(entry: LookEvent?, config: WatermarkConfig) -> String {
        guard let e = entry, !e.isOff, config.showPack else { return "" }
        return e.pack.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func buildParamsLine(entry: LookEvent?, meta: PhotoMeta, config: WatermarkConfig) -> String {
        var parts: [String] = []
        if config.showExif && !meta.exifLine.isEmpty { parts.append(meta.exifLine) }
        if let e = entry, !e.isOff, config.showStrength, e.strength > 0, e.strength != 100 {
            parts.append("强度 \(e.strength)%")
        }
        if config.showTime && !meta.captureTime.isEmpty { parts.append(meta.captureTime) }
        return parts.joined(separator: "   ")
    }

    private static func measureBrandRow(base: CGFloat, config: WatermarkConfig) -> CGSize {
        let sonyFont = UIFont(name: "TimesNewRomanPS-BoldMT", size: base * 0.56) ?? .boldSystemFont(ofSize: base * 0.56)
        let sonySz = config.showLogo ? ("SONY" as NSString).size(withAttributes: [.font: sonyFont, .kern: base * 0.06]) : .zero
        let logoImg = config.showPrefix ? UIImage(named: "LogoA7C") : nil
        let artH = base * 1.15
        let artW: CGFloat = {
            guard let img = logoImg, img.size.height > 0 else { return 0 }
            return artH * (img.size.width / img.size.height)
        }()
        let hasGap = config.showLogo && artW > 0
        let gap = hasGap ? base * 0.28 : 0
        let divW = hasGap ? max(1.5, base * 0.045) : 0
        return CGSize(width: sonySz.width + (hasGap ? gap * 2 + divW : 0) + artW, height: max(sonySz.height, artW > 0 ? artH : 0))
    }

    private static func drawBrandRow(cg: CGContext, left: CGFloat, centerY: CGFloat, base: CGFloat, config: WatermarkConfig, color: UIColor, divColor: UIColor) {
        let sonyFont = UIFont(name: "TimesNewRomanPS-BoldMT", size: base * 0.56) ?? .boldSystemFont(ofSize: base * 0.56)
        let sonyAttrs: [NSAttributedString.Key: Any] = [.font: sonyFont, .foregroundColor: color, .kern: base * 0.06]
        let sonySz = config.showLogo ? ("SONY" as NSString).size(withAttributes: sonyAttrs) : .zero
        let logoImg = config.showPrefix ? UIImage(named: "LogoA7C")?.withRenderingMode(.alwaysTemplate) : nil
        let artH = base * 1.15
        let artW: CGFloat = {
            guard let img = logoImg, img.size.height > 0 else { return 0 }
            return artH * (img.size.width / img.size.height)
        }()
        let hasGap = config.showLogo && artW > 0
        let gap = hasGap ? base * 0.28 : 0
        let divW = hasGap ? max(1.5, base * 0.045) : 0

        var x = left
        if config.showLogo {
            ("SONY" as NSString).draw(at: CGPoint(x: x, y: centerY - sonySz.height / 2), withAttributes: sonyAttrs)
            x += sonySz.width
            if hasGap {
                let dx = x + gap
                divColor.setFill()
                cg.fill(CGRect(x: dx, y: centerY - sonySz.height * 0.42, width: divW, height: sonySz.height * 0.84))
                x = dx + divW + gap
            }
        }
        if let img = logoImg, artW > 0 {
            let tinted = img.withTintColor(color, renderingMode: .alwaysOriginal)
            tinted.draw(in: CGRect(x: x, y: centerY - artH / 2, width: artW, height: artH))
        }
    }

    private static func drawCenteredText(_ text: String, font: UIFont, color: UIColor, centerX: CGFloat, y: CGFloat) {
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let sz = str.size()
        str.draw(at: CGPoint(x: centerX - sz.width / 2, y: y))
    }
}
