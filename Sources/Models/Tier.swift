import Foundation

/// The five rarity tiers, shared by the avatar side and the netlist side.
///
/// Raw values match the order the collection itself uses: 0 common → 4 mythic.
/// The avatars call the top tier “独立设计” (one-of-one artwork) while the netlist
/// side calls it “神话档”; both are the same colour family on the board.
enum Tier: Int, CaseIterable, Identifiable, Comparable {
    case common = 0
    case rare = 1
    case epic = 2
    case legendary = 3
    case mythic = 4

    var id: Int { rawValue }

    static func < (lhs: Tier, rhs: Tier) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Avatar-side name: Common / Rare / Epic / Legendary / Mythic (独立设计).
    var avatarName: String {
        switch self {
        case .common: return String(localized: "Common")
        case .rare: return String(localized: "Rare")
        case .epic: return String(localized: "Epic")
        case .legendary: return String(localized: "Legendary")
        case .mythic: return String(localized: "Mythic")
        }
    }

    /// Netlist-side name: 普通档 / 稀有档 / 史诗档 / 传说档 / 神话档.
    var netlistName: String {
        switch self {
        case .common: return String(localized: "Common tier")
        case .rare: return String(localized: "Rare tier")
        case .epic: return String(localized: "Epic tier")
        case .legendary: return String(localized: "Legendary tier")
        case .mythic: return String(localized: "Mythic tier")
        }
    }

    /// From mythic down to common — the order the floor chips are shown in.
    static var displayOrder: [Tier] { [.mythic, .legendary, .epic, .rare, .common] }
}
