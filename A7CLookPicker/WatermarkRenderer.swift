import CoreGraphics
import UIKit

enum WatermarkRenderer {

    static func render(src: UIImage, entry: LookEvent?, meta: PhotoMeta, config: WatermarkConfig) -> UIImage {
        if config.style == .none { return src }

        let w = src.size.width
        let h = src.size.height
        let base = min(w, h)
        let s = CGFloat(config.scale)

        let bgColor: UIColor = config.lightTheme ? UIColor(red: 0.976, green: 0.972, blue: 0.961, alpha: 1) : UIColor(red: 0.086, green: 0.090, blue: 0.110, alpha: 1)
        let inkColor: UIColor = config.lightTheme ? UIColor(red: 0.086, green: 0.086, blue: 0.078, alpha: 1) : UIColor(red: 0.96, green: 0.965, blue: 0.98, alpha: 1)
        let dimColor: UIColor = config.lightTheme ? UIColor(red: 0.42, green: 0.41, blue: 0.38, alpha: 1) : UIColor(red: 0.65, green: 0.68, blue: 0.74, alpha: 1)
        let accentColor = config.lightTheme ? UIColor(red: 0.68, green: 0.48, blue: 0.16, alpha: 1) : UIColor(red: 0.91, green: 0.66, blue: 0.28, alpha: 1)

        let title = buildTitle(entry: entry, config: config)
        let sub = buildSub(entry: entry, meta: meta, config: config)

        switch config.style {
        case .polaroid, .centered, .frame:
            let sidePad: CGFloat = config.style == .polaroid ? base * 0.048 : (config.style == .centered ? base * 0.068 : 0)
            let topPad: CGFloat = config.style == .polaroid ? base * 0.048 : (config.style == .centered ? base * 0.068 : 0)
            let bottomH: CGFloat = max(base * 0.15 * s, 96)
            let outSize = CGSize(width: w + sidePad * 2, height: h + topPad + bottomH)

            let renderer = UIGraphicsImageRenderer(size: outSize)
            return renderer.image { ctx in
                let cg = ctx.cgContext
                bgColor.setFill()
                cg.fill(CGRect(origin: .zero, size: outSize))
                src.draw(in: CGRect(x: sidePad, y: topPad, width: w, height: h))

                let bandY = topPad + h
                let innerL = sidePad + max(base * 0.036, 24)
                let innerR = outSize.width - sidePad - max(base * 0.036, 24)

                if config.style == .centered {
                    // Centered gallery layout
                    var cy = bandY + bottomH * 0.18
                    if config.showPrefix {
                        let bSize = drawBracketBadge(cg: cg, text: "A7C · LOOK PICKER", fontSize: base * 0.018 * s, centerX: outSize.width / 2, y: cy, textColor: dimColor, bracketColor: accentColor)
                        cy += bSize.height + bottomH * 0.08
                    }
                    if config.showLogo {
                        let sf = UIFont(name: "TimesNewRomanPS-BoldMT", size: base * 0.032 * s) ?? .boldSystemFont(ofSize: base * 0.032 * s)
                        drawCenteredText("SONY", font: sf, color: inkColor, centerX: outSize.width / 2, y: cy, kern: base * 0.004)
                        cy += sf.lineHeight * 0.92
                    }
                    let tf = UIFont.systemFont(ofSize: base * 0.028 * s, weight: .bold)
                    drawCenteredText(title, font: tf, color: inkColor, centerX: outSize.width / 2, y: cy)
                    cy += tf.lineHeight * 1.05
                    if !sub.isEmpty {
                        let subF = UIFont.systemFont(ofSize: base * 0.017 * s, weight: .regular)
                        drawCenteredText(sub, font: subF, color: dimColor, centerX: outSize.width / 2, y: cy)
                    }
                } else {
                    // Polaroid & Frame classic left/right layout
                    let topY = bandY + bottomH * 0.22
                    if config.showPrefix {
                        _ = drawBracketBadge(cg: cg, text: "A7C · LOOK PICKER", fontSize: base * 0.017 * s, x: innerL, y: topY, textColor: dimColor, bracketColor: accentColor)
                    }
                    if config.showLogo {
                        let sf = UIFont(name: "TimesNewRomanPS-BoldMT", size: base * 0.036 * s) ?? .boldSystemFont(ofSize: base * 0.036 * s)
                        let attrs: [NSAttributedString.Key: Any] = [.font: sf, .foregroundColor: inkColor, .kern: base * 0.004]
                        let str = NSAttributedString(string: "SONY", attributes: attrs)
                        let sz = str.size()
                        str.draw(at: CGPoint(x: innerR - sz.width, y: topY - sz.height * 0.1))
                    }
                    let tf = UIFont.systemFont(ofSize: base * 0.030 * s, weight: .bold)
                    let tStr = NSAttributedString(string: title, attributes: [.font: tf, .foregroundColor: inkColor])
                    tStr.draw(at: CGPoint(x: innerL, y: bandY + bottomH * 0.50))
                    if !sub.isEmpty {
                        let subF = UIFont.systemFont(ofSize: base * 0.017 * s, weight: .regular)
                        let sStr = NSAttributedString(string: sub, attributes: [.font: subF, .foregroundColor: dimColor])
                        sStr.draw(at: CGPoint(x: innerL, y: bandY + bottomH * 0.74))
                    }
                }
            }

        case .pill, .minimal:
            let renderer = UIGraphicsImageRenderer(size: src.size)
            return renderer.image { ctx in
                let cg = ctx.cgContext
                src.draw(in: CGRect(origin: .zero, size: src.size))
                let pad = base * 0.04
                let tf = UIFont.systemFont(ofSize: base * 0.024 * s, weight: .bold)
                let subF = UIFont.systemFont(ofSize: base * 0.015 * s, weight: .regular)
                let tColor: UIColor = config.lightTheme ? .black : .white
                let sColor: UIColor = config.lightTheme ? UIColor(white: 0.25, alpha: 1) : UIColor(white: 0.85, alpha: 1)

                let tSz = (title as NSString).size(withAttributes: [.font: tf])
                let sSz = sub.isEmpty ? .zero : (sub as NSString).size(withAttributes: [.font: subF])
                let bw = max(tSz.width, sSz.width) + pad * 0.9
                let bh = tSz.height + (sub.isEmpty ? 0 : sSz.height + 6) + pad * 0.65
                let box = CGRect(x: pad, y: h - pad - bh, width: bw, height: bh)

                if config.style == .pill {
                    let pillBg = config.lightTheme ? UIColor(white: 1, alpha: 0.86) : UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 0.78)
                    let path = UIBezierPath(roundedRect: box, cornerRadius: base * 0.016)
                    pillBg.setFill()
                    path.fill()
                }
                let tx = box.minX + pad * 0.45
                var ty = box.minY + pad * 0.32
                NSAttributedString(string: title, attributes: [.font: tf, .foregroundColor: tColor]).draw(at: CGPoint(x: tx, y: ty))
                ty += tSz.height + 4
                if !sub.isEmpty {
                    NSAttributedString(string: sub, attributes: [.font: subF, .foregroundColor: sColor]).draw(at: CGPoint(x: tx, y: ty))
                }
                cg.flush()
            }

        case .none:
            return src
        }
    }

    private static func buildTitle(entry: LookEvent?, config: WatermarkConfig) -> String {
        guard let e = entry else { return "A7C Look" }
        if e.isOff { return "原片 · Stock" }
        var parts: [String] = []
        if config.showPack && !e.pack.isEmpty { parts.append(e.pack) }
        parts.append(e.lookName)
        var text = parts.joined(separator: " · ")
        if config.showSlot && e.slot > 0 { text += "  #\(e.slot)" }
        return text
    }

    private static func buildSub(entry: LookEvent?, meta: PhotoMeta, config: WatermarkConfig) -> String {
        var parts: [String] = []
        if let e = entry, !e.isOff, config.showStrength {
            parts.append("强度 \(e.strength)%")
        }
        if config.showExif && !meta.exifLine.isEmpty {
            parts.append(meta.exifLine)
        }
        if config.showTime && !meta.captureTime.isEmpty {
            parts.append(meta.captureTime)
        }
        return parts.joined(separator: "  |  ")
    }

    private static func drawCenteredText(_ text: String, font: UIFont, color: UIColor, centerX: CGFloat, y: CGFloat, kern: CGFloat = 0) {
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: kern])
        let sz = str.size()
        str.draw(at: CGPoint(x: centerX - sz.width / 2, y: y))
    }

    private static func drawBracketBadge(cg: CGContext, text: String, fontSize: CGFloat, x: CGFloat, y: CGFloat, textColor: UIColor, bracketColor: UIColor) -> CGSize {
        let font = UIFont.systemFont(ofSize: fontSize, weight: .bold)
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor, .kern: fontSize * 0.14])
        let sz = str.size()
        let px = fontSize * 0.72
        let py = fontSize * 0.34
        let arm = fontSize * 0.75
        let w = sz.width + px * 2
        let h = sz.height + py * 2

        cg.setStrokeColor(bracketColor.cgColor)
        cg.setLineWidth(max(2, fontSize * 0.12))
        // Top-left ⌈
        cg.move(to: CGPoint(x: x, y: y + arm))
        cg.addLine(to: CGPoint(x: x, y: y))
        cg.addLine(to: CGPoint(x: x + arm, y: y))
        cg.strokePath()
        // Bottom-right ⌋
        cg.move(to: CGPoint(x: x + w - arm, y: y + h))
        cg.addLine(to: CGPoint(x: x + w, y: y + h))
        cg.addLine(to: CGPoint(x: x + w, y: y + h - arm))
        cg.strokePath()

        str.draw(at: CGPoint(x: x + px, y: y + py))
        return CGSize(width: w, height: h)
    }

    private static func drawBracketBadge(cg: CGContext, text: String, fontSize: CGFloat, centerX: CGFloat, y: CGFloat, textColor: UIColor, bracketColor: UIColor) -> CGSize {
        let font = UIFont.systemFont(ofSize: fontSize, weight: .bold)
        let str = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor, .kern: fontSize * 0.14])
        let sz = str.size()
        let totalW = sz.width + fontSize * 1.44
        return drawBracketBadge(cg: cg, text: text, fontSize: fontSize, x: centerX - totalW / 2, y: y, textColor: textColor, bracketColor: bracketColor)
    }
}
