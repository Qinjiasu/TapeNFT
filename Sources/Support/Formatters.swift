import Foundation

/// Number, price, address and time text used across the board.
enum Fmt {
    private static let grouping: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    /// `7000` → `7,000` (grouping follows the device locale).
    static func count(_ value: Int) -> String {
        grouping.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// A price in OKB, trimmed so 0.6621 stays 0.6621 and 12.0 becomes 12.
    static func okb(_ value: Double) -> String {
        guard value > 0 else { return "—" }
        if value >= 1000 { return String(format: "%.0f", value) }
        if value >= 10 { return trimmed(value, digits: 2) }
        return trimmed(value, digits: 4)
    }

    static func price(_ value: Double, _ currency: String = "OKB") -> String {
        guard value > 0 else { return "—" }
        return "\(okb(value)) \(currency)"
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.2f%%", value)
    }

    private static func trimmed(_ value: Double, digits: Int) -> String {
        let text = String(format: "%.\(digits)f", value)
        var out = text
        while out.contains("."), out.hasSuffix("0") {
            out.removeLast()
        }
        if out.hasSuffix(".") { out.removeLast() }
        return out
    }

    /// `0xb8f33765…e5aab0cb` — enough to recognise, short enough for a row.
    static func shortAddress(_ address: String) -> String {
        let clean = address.trimmingCharacters(in: .whitespaces)
        guard clean.count > 12 else { return clean }
        return "\(clean.prefix(6))…\(clean.suffix(4))"
    }

    /// Whole address in 4-char groups, for the screen where it is the subject.
    static func groupedAddress(_ address: String) -> String {
        let clean = address.trimmingCharacters(in: .whitespaces)
        guard clean.count > 10 else { return clean }
        var out = ""
        var index = 0
        for character in clean {
            if index > 0, index % 10 == 0 { out.append("\n") }
            out.append(character)
            index += 1
        }
        return out
    }

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    /// Millisecond timestamp → "3 min. ago".
    static func ago(ms: Int) -> String {
        guard ms > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        return relative.localizedString(for: date, relativeTo: Date())
    }

    static func dateTime(ms: Int) -> String {
        guard ms > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// `1.2 s` / `340 ms` for the "checked just now" line.
    static func duration(_ seconds: TimeInterval) -> String {
        if seconds < 1 { return String(format: "%.0f ms", seconds * 1000) }
        return String(format: "%.1f s", seconds)
    }
}
