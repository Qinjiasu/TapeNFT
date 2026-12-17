import SwiftUI

/// The palette shared by every screen: cool circuit ink by day, deep tape black by night.
/// The five rarity tiers keep the same hues the web board uses.
enum Theme {
    static var bg: Color { .adaptive(light: "F4F6FA", dark: "0A0D13") }
    static var bg2: Color { .adaptive(light: "E9EEF6", dark: "101620") }
    static var card: Color { .adaptive(light: "FFFFFF", dark: "141A24") }
    static var card2: Color { .adaptive(light: "F7F9FC", dark: "1A2130") }
    static var card3: Color { .adaptive(light: "EEF2F8", dark: "1F2836") }

    static var ink: Color { .adaptive(light: "0D1420", dark: "F2F5FA") }
    static var ink2: Color { .adaptive(light: "3B4759", dark: "C3CBD8") }
    static var muted: Color { .adaptive(light: "5A6579", dark: "8A93A4") }
    static var dim: Color { .adaptive(light: "8A94A6", dark: "6C7789") }

    static var line: Color { .adaptive(light: "DFE4EC", dark: "232C3A") }
    static var line2: Color { .adaptive(light: "CBD4E1", dark: "2C374A") }

    static var accent: Color { .adaptive(light: "E4610F", dark: "FF7A1A") }
    static var accent2: Color { .adaptive(light: "B84A00", dark: "FFA24D") }
    static var up: Color { .adaptive(light: "0E7A4E", dark: "3BD68F") }
    static var down: Color { .adaptive(light: "C0281C", dark: "FF6A55") }

    static let corner: CGFloat = 16

    /// Avatar rarity colours: mythic rose, legendary amber, epic violet, rare blue, common slate.
    static func tier(_ tier: Tier) -> Color {
        switch tier {
        case .mythic: return .adaptive(light: "E11D48", dark: "FB7185")
        case .legendary: return .adaptive(light: "B45309", dark: "FBBF24")
        case .epic: return .adaptive(light: "7E22CE", dark: "C084FC")
        case .rare: return .adaptive(light: "1D4ED8", dark: "60A5FA")
        case .common: return .adaptive(light: "57647A", dark: "A8B4C6")
        }
    }

    static func tierSoft(_ tier: Tier) -> Color {
        Theme.tier(tier).opacity(0.14)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// The brand mark behind the icon: deep red lacquer with a warm gold sheen.
    static var brandGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: "3A0B12"), Color(hex: "120A12")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var goldGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: "F3C56B"), Color(hex: "B98A2E")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
