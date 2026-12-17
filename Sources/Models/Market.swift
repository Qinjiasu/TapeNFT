import Foundation

/// One live ask from the official OKX Web3 secondary market (read-only data, no order is placed).
struct Listing: Identifiable, Hashable {
    let id: Int
    let price: Double
    let currency: String
    let nand: Int
    let rank: Int
    let listedAt: Int
    let offer: Double
    let offerCurrency: String
    let thumb: URL?

    var isListed: Bool { price > 0 }
}

/// A completed sale: buyer address, price and time. The seller side is not published
/// by the market endpoint, so the board never invents one.
struct SaleRow: Identifiable, Hashable {
    let tokenID: Int
    let price: Double
    let currency: String
    let time: Int
    let buyer: String
    let thumb: URL?

    var id: String { "\(tokenID)-\(time)" }
}

/// Headline numbers for the collection.
struct MarketStats: Hashable {
    let floor: Double
    let listed: Int
    let offer: Double
    let offerCurrency: String
    let supply: Int

    var listingRate: Double {
        guard supply > 0 else { return 0 }
        return Double(listed) / Double(supply) * 100
    }

    var unlisted: Int { max(0, supply - listed) }
}

/// One snapshot of the market, plus the per-tier floors the five-colour rows need.
struct MarketSnapshot {
    let stats: MarketStats
    let listings: [Listing]
    let sales: [SaleRow]
    let freshest: [Listing]
    let avatarFloors: [Tier: Double]
    let netlistFloors: [Tier: Double]
    let fetchedAt: Date
    let isStale: Bool

    private let listingIndex: [Int: Listing]

    init(stats: MarketStats,
         listings: [Listing],
         sales: [SaleRow],
         freshest: [Listing],
         avatarFloors: [Tier: Double],
         netlistFloors: [Tier: Double],
         fetchedAt: Date,
         isStale: Bool) {
        self.stats = stats
        self.listings = listings
        self.sales = sales
        self.freshest = freshest
        self.avatarFloors = avatarFloors
        self.netlistFloors = netlistFloors
        self.fetchedAt = fetchedAt
        self.isStale = isStale

        var index: [Int: Listing] = [:]
        index.reserveCapacity(listings.count)
        for listing in listings where index[listing.id] == nil {
            index[listing.id] = listing
        }
        listingIndex = index
    }

    func listing(_ tokenID: Int) -> Listing? { listingIndex[tokenID] }

    /// Asking price, or the best comparable floor when the token is not listed:
    /// the higher of its avatar-tier floor and its netlist-tier floor.
    func estimate(_ token: TokenRecord, table: RarityTable = .shared) -> Double {
        if let listing = listing(token.id) { return listing.price }
        let avatar = avatarFloors[token.tier] ?? 0
        let net = netlistFloors[table.netTier(token)] ?? 0
        return max(avatar, net)
    }
}
