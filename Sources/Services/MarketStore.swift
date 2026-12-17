import Combine
import Foundation

/// Holds the live market snapshot and the answers the gallery needs from it.
@MainActor
final class MarketStore: ObservableObject {
    @Published private(set) var snapshot: MarketSnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: String?

    private let client = OKXClient()
    private var loadTask: Task<Void, Never>?

    var stats: MarketStats? { snapshot?.stats }

    func listing(_ tokenID: Int) -> Listing? { snapshot?.listing(tokenID) }

    func floor(_ tier: Tier) -> Double? {
        guard let value = snapshot?.avatarFloors[tier], value > 0 else { return nil }
        return value
    }

    func netlistFloor(_ tier: Tier) -> Double? {
        guard let value = snapshot?.netlistFloors[tier], value > 0 else { return nil }
        return value
    }

    /// Loads (or reloads) the market. A tap on refresh always forces a fresh read.
    func refresh(force: Bool = false) async {
        if let task = loadTask, !force {
            await task.value
            return
        }
        loadTask?.cancel()

        if !force, let at = snapshot?.fetchedAt, Date().timeIntervalSince(at) < 45 {
            return
        }

        isLoading = true
        lastError = nil

        let task = Task { [weak self] in
            guard let self else { return }
            await self.load()
        }
        loadTask = task
        await task.value
    }

    /// One read of the market: asks and sales together, then the snapshot.
    private func load() async {
        do {
            async let asks = client.buyNow()
            async let sales = client.recentSales()
            let listings = try await asks
            let sold = (try? await sales) ?? []
            snapshot = build(listings: listings, sales: sold)
            isLoading = false
        } catch {
            isLoading = false
            lastError = error.localizedDescription
        }
    }

    // MARK: - Building

    private func build(listings: [Listing], sales: [SaleRow]) -> MarketSnapshot {
        let table = RarityTable.shared
        let supply = table.supply > 0 ? table.supply : 7000

        var avatarFloors: [Tier: Double] = [:]
        var netlistFloors: [Tier: Double] = [:]
        for listing in listings where listing.price > 0 {
            guard let token = table.token(listing.id) else { continue }
            lower(&avatarFloors, token.tier, listing.price)
            lower(&netlistFloors, table.netTier(token), listing.price)
        }

        let floor = listings.first(where: { $0.price > 0 })?.price ?? 0
        let offers = listings.map(\.offer).filter { $0 > 0 }
        var bestOffer = offers.max() ?? 0
        var offerCurrency = listings.first(where: { $0.offer == bestOffer && !$0.offerCurrency.isEmpty })?.offerCurrency ?? "WOKB"
        if !offers.isEmpty {
            // OKX repeats the collection-wide bid on every token, so the most common
            // value is the collection offer; a rare one-off bid does not move it.
            let counts = Dictionary(offers.map { ($0, 1) }, uniquingKeysWith: +)
            if let top = counts.max(by: { $0.value < $1.value }), Double(top.value) >= max(3, Double(offers.count) * 0.2) {
                bestOffer = top.key
                if let currency = listings.first(where: { $0.offer == top.key && !$0.offerCurrency.isEmpty })?.offerCurrency {
                    offerCurrency = currency
                }
            }
        }

        let stats = MarketStats(floor: floor,
                                listed: listings.count,
                                offer: bestOffer,
                                offerCurrency: offerCurrency,
                                supply: supply)

        let freshest = listings
            .filter { $0.listedAt > 0 }
            .sorted { $0.listedAt > $1.listedAt }

        return MarketSnapshot(stats: stats,
                              listings: listings,
                              sales: sales,
                              freshest: Array(freshest.prefix(40)),
                              avatarFloors: avatarFloors,
                              netlistFloors: netlistFloors,
                              fetchedAt: Date(),
                              isStale: false)
    }

    private func lower(_ map: inout [Tier: Double], _ tier: Tier, _ price: Double) {
        if let current = map[tier], current <= price { return }
        map[tier] = price
    }
}
