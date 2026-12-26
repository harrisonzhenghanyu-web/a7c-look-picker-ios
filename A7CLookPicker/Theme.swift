import SwiftUI
import UIKit

enum Palette {
    static let paper = Color(hex: 0xF5F3EE)
    static let white = Color.white
    static let alt = Color(hex: 0xEBE8E0)
    static let line = Color(hex: 0xDEDAD1)
    static let ink = Color(hex: 0x161614)
    static let inkDim = Color(hex: 0x68665F)
    static let inkMute = Color(hex: 0x96938A)
    static let green = Color(hex: 0x11A358)
    static let greenSoft = Color(hex: 0xE0F2E7)
    static let amber = Color(hex: 0xF2B729)
    static let amberSoft = Color(hex: 0xFDF3D6)
    static let red = Color(hex: 0xD64844)
    static let redSoft = Color(hex: 0xFCE8E7)
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

enum Haptics {
    static func tap() {
        let g = UIImpactFeedbackGenerator(style: .light)
        g.impactOccurred()
    }

    static func confirm() {
        let g = UIImpactFeedbackGenerator(style: .medium)
        g.impactOccurred()
    }

    static func success() {
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.success)
    }

    static func error() {
        let g = UINotificationFeedbackGenerator()
        g.notificationOccurred(.error)
    }
}
