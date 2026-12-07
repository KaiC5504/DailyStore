import SwiftUI

enum Theme {
    static let ground = Color(rgbaHex: "101012")
    static let surface = Color(rgbaHex: "1A1A1D")
    static let text = Color(rgbaHex: "F4F1EA")
    static let textDim = Color(rgbaHex: "A8A49C")
    static let textFaint = text.opacity(0.52)
    static let hairline = text.opacity(0.12)
    static let hairlineStrong = text.opacity(0.2)
    static let heart = Color(rgbaHex: "E5484D")

    static let accent = Color(red: 1.0, green: 0.275, blue: 0.333)
    static let ink = ground
    static let inkRaised = surface
    static let violet = Color(red: 0.47, green: 0.33, blue: 1.0)

    static let heroRadius: CGFloat = 28
    static let cardRadius: CGFloat = 20
    static let tileRadius: CGFloat = 14
    static let chipRadius = tileRadius
    static let gutter: CGFloat = 16

    /// Fixed size like the other fonts, so the pages that must fit one screen don't grow with Dynamic Type.
    static func serif(_ size: CGFloat, italic: Bool = false) -> Font {
        .custom(italic ? "InstrumentSerif-Italic" : "InstrumentSerif-Regular", fixedSize: size)
    }

    /// Small uppercase labels above titles and values; pair with `eyebrowTracking` and `.textCase(.uppercase)`.
    static let eyebrow = Font.system(size: 11.5, weight: .semibold)
    static let eyebrowTracking: CGFloat = 1.15

    /// Tier colour for text. Premium's own colour falls under 4.5:1 on the surface; Select is lightened with it.
    static func tierText(_ hex: String) -> Color {
        switch hex.prefix(6).lowercased() {
        case "d1548d": Color(rgbaHex: "E06A9F")
        case "5a9fe2": Color(rgbaHex: "6AABEA")
        default: Color(rgbaHex: hex)
        }
    }

    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.compressed)
    }

    static func label(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    static let price = Font.system(size: 17, weight: .heavy).monospacedDigit()

    static let fallbackTier = Color(white: 0.55)
    /// Items Riot sells that valorant-api.com hasn't published yet.
    static let newItem = Color(red: 0.95, green: 0.78, blue: 0.38)
    static let owned = Color(red: 0.36, green: 0.9, blue: 0.7)
    static let win = Color(rgbaHex: "7FD8C6")
    static let loss = Color(rgbaHex: "F0868C")
    static let attack = Color(red: 1.0, green: 0.54, blue: 0.36)
    static let defense = Color(red: 0.36, green: 0.72, blue: 1.0)
    static let ability = Color(red: 0.78, green: 0.61, blue: 0.95)
    static let gold = Color(red: 0.95, green: 0.76, blue: 0.31)
    /// The hit figure's second and third most-hit parts; the most-hit part is `win`.
    static let hitMid = Color(red: 0.42, green: 0.39, blue: 0.5)
    static let hitLow = Color(red: 0.24, green: 0.22, blue: 0.31)
}

extension Color {
    /// valorant-api.com tier colors are RRGGBBAA with a faint alpha meant for backgrounds; the alpha is dropped.
    init(rgbaHex hex: String) {
        let value = UInt64(hex.prefix(6), radix: 16) ?? 0x808080
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

enum CurrencyIcon {
    static func url(_ id: String) -> URL {
        URL(string: "https://media.valorant-api.com/currencies/\(id)/displayicon.png")!
    }
}
