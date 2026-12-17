import Foundation
import SwiftUI
import UIKit

extension UIColor {
    /// Build a colour from `#FF7A1A` or `FF7A1A`; anything unreadable falls back to deep ink.
    convenience init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") {
            value.removeFirst()
        }
        var raw: UInt64 = 0
        guard value.count == 6, Scanner(string: value).scanHexInt64(&raw) else {
            self.init(red: 0.06, green: 0.07, blue: 0.09, alpha: 1)
            return
        }
        let red = CGFloat((raw & 0xFF0000) >> 16) / 255
        let green = CGFloat((raw & 0x00FF00) >> 8) / 255
        let blue = CGFloat(raw & 0x0000FF) / 255
        self.init(red: red, green: green, blue: blue, alpha: 1)
    }
}

extension Color {
    init(hex: String) {
        self.init(uiColor: UIColor(hex: hex))
    }

    /// One colour with a light and a dark value, following the system appearance.
    static func adaptive(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}
