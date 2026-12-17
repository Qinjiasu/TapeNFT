import Foundation

/// Sort orders for the atlas grid.
enum GallerySort: String, CaseIterable, Identifiable {
    case priceAsc
    case priceDesc
    case newest
    case nandDesc
    case rankAsc
    case idAsc

    var id: String { rawValue }

    var label: String {
        switch self {
        case .priceAsc: return String(localized: "Price: low to high")
        case .priceDesc: return String(localized: "Price: high to low")
        case .newest: return String(localized: "Newest listed")
        case .nandDesc: return String(localized: "Most NAND gates")
        case .rankAsc: return String(localized: "Best rarity rank")
        case .idAsc: return String(localized: "Token number")
        }
    }
}

/// Everything the grid filters by.
struct GalleryFilters: Hashable {
    var avatar: Tier?
    var netlist: Tier?
    var listedOnly = true
    var highNAND = false
    var valuePicks = false
    var query = ""
    var sort: GallerySort = .priceAsc
}

/// Why a listing is flagged as a mispriced pick.
struct ValuePick {
    let reasons: [String]
    let ratio: Double
}

/// One row of the grid.
struct GalleryRow: Identifiable {
    let token: TokenRecord
    let netTier: Tier
    let listing: Listing?
    let pick: ValuePick?

    var id: Int { token.id }
}

/// Turns the filters into rows. Kept out of the view so the grid stays a view.
enum GalleryEngine {
    static func rows(filters: GalleryFilters,
                     market: MarketSnapshot?,
                     table: RarityTable = .shared) -> [GalleryRow] {
        let queryDigits = filters.query.filter { $0.isNumber }
        let floor = market?.stats.floor ?? 0

        var out: [GalleryRow] = []

        // Cheap path: nothing that could pull in unlisted tokens, so walk the asks only.
        let listingOnly = filters.listedOnly && filters.avatar == nil && filters.netlist == nil
            && queryDigits.isEmpty && !filters.valuePicks && !filters.highNAND

        if listingOnly, let market {
            for listing in market.listings {
                guard let token = table.token(listing.id) else { continue }
                out.append(GalleryRow(token: token,
                                      netTier: table.netTier(token),
                                      listing: listing,
                                      pick: nil))
            }
        } else {
            for token in table.tokens {
                let listing = market?.listing(token.id)
                if filters.listedOnly && listing == nil { continue }
                if let avatar = filters.avatar, token.tier != avatar { continue }
                let netTier = table.netTier(token)
                if let netlist = filters.netlist, netTier != netlist { continue }
                let nand = listing?.nand ?? table.netlist(token).nand
                if filters.highNAND && nand < 150 { continue }
                if !queryDigits.isEmpty && !String(token.id).contains(queryDigits) { continue }

                var pick: ValuePick?
                if filters.valuePicks {
                    pick = valuePick(token: token, netTier: netTier, listing: listing, floor: floor, market: market)
                    if pick == nil { continue }
                }
                out.append(GalleryRow(token: token, netTier: netTier, listing: listing, pick: pick))
            }
        }

        if filters.valuePicks {
            out.sort { ($0.pick?.ratio ?? 0) > ($1.pick?.ratio ?? 0) }
        } else {
            sort(&out, by: filters.sort)
        }
        return out
    }

    /// A listing is a value pick when it is a common avatar carrying an epic-or-better
    /// netlist, a double rare, or a near-floor token with a big netlist.
    static func valuePick(token: TokenRecord,
                          netTier: Tier,
                          listing: Listing?,
                          floor: Double,
                          market: MarketSnapshot?) -> ValuePick? {
        guard let listing, listing.price > 0 else { return nil }
        var reasons: [String] = []

        if token.tier == .common, netTier >= .epic {
            if netTier == .mythic {
                reasons.append(String(localized: "Common avatar · Mythic netlist"))
            } else {
                reasons.append(String(format: String(localized: "Common avatar · %@ netlist"), netTier.netlistName))
            }
        }
        if token.tier >= .rare, netTier >= .rare {
            reasons.append(String(localized: "Double rare"))
        }
        if floor > 0, listing.price <= floor * 1.5, listing.nand >= 250 {
            reasons.append(String(format: String(localized: "NAND %lld"), listing.nand))
        }
        guard !reasons.isEmpty else { return nil }

        let estimate = market?.estimate(token) ?? listing.price
        let ratio = listing.price > 0 ? estimate / listing.price : 1
        return ValuePick(reasons: reasons, ratio: ratio)
    }

    private static func sort(_ rows: inout [GalleryRow], by order: GallerySort) {
        switch order {
        case .priceAsc:
            rows.sort { a, b in
                switch (a.listing?.price, b.listing?.price) {
                case let (left?, right?): return left == right ? a.id > b.id : left < right
                case (nil, _?): return false
                case (_?, nil): return true
                default: return a.id < b.id
                }
            }
        case .priceDesc:
            rows.sort { a, b in
                switch (a.listing?.price, b.listing?.price) {
                case let (left?, right?): return left == right ? a.id < b.id : left > right
                case (nil, _?): return false
                case (_?, nil): return true
                default: return a.id < b.id
                }
            }
        case .newest:
            rows.sort { a, b in
                let left = a.listing?.listedAt ?? 0
                let right = b.listing?.listedAt ?? 0
                return left == right ? a.id < b.id : left > right
            }
        case .nandDesc:
            rows.sort { a, b in
                let left = a.listing?.nand ?? 0
                let right = b.listing?.nand ?? 0
                return left == right ? a.id < b.id : left > right
            }
        case .rankAsc:
            rows.sort { a, b in
                let left = (a.listing?.rank ?? 0) == 0 ? Int.max : (a.listing?.rank ?? Int.max)
                let right = (b.listing?.rank ?? 0) == 0 ? Int.max : (b.listing?.rank ?? Int.max)
                return left == right ? a.id < b.id : left < right
            }
        case .idAsc:
            rows.sort { $0.id < $1.id }
        }
    }
}
