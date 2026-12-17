import Combine
import Foundation

/// Summary of one watched wallet's holdings, computed from the static atlas plus the
/// live market — never from a wallet connection.
struct TierCount: Identifiable {
    let tier: Tier
    let count: Int

    var id: Int { tier.rawValue }
}

struct PortfolioSummary {
    let count: Int
    let listedCount: Int
    let totalOKB: Double
    let tierCounts: [TierCount]

    static let empty = PortfolioSummary(count: 0, listedCount: 0, totalOKB: 0, tierCounts: [])
}

/// The "my wallet" screen: look up any address, read-only, and keep a few favourites.
@MainActor
final class PortfolioStore: ObservableObject {
    static let example = "0xb8f33765f559e90b15b4c3187c4f9cb0e5aab0cb"

    @Published var input: String = ""
    @Published private(set) var active: String?
    @Published private(set) var holdings: [Int] = []
    @Published private(set) var prices: [Int: Double] = [:]
    @Published private(set) var isBusy = false
    @Published private(set) var errorText: String?
    @Published private(set) var checkedAt: Date?
    @Published private(set) var saved: [String] = []

    private let defaults: UserDefaults
    private let savedKey = "tapenft.watch.addresses"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        saved = defaults.stringArray(forKey: savedKey) ?? []
    }

    // MARK: - Lookup

    /// `0x` + 40 hex characters, lower-cased. Anything else is rejected before a request.
    static func normalize(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard text.hasPrefix("0x"), text.count == 42 else { return nil }
        let digits = text.dropFirst(2)
        guard digits.allSatisfy({ $0.isHexDigit }) else { return nil }
        return text
    }

    func useExample() {
        input = Self.example
    }

    func lookUp(_ raw: String? = nil, market: MarketSnapshot?) async {
        let candidate = raw ?? input
        guard let address = Self.normalize(candidate) else {
            errorText = String(localized: "Enter a 0x address with 40 hex characters.")
            Haptics.warning()
            return
        }
        input = address
        isBusy = true
        errorText = nil
        active = address

        do {
            let owners = try await ChainClient.shared.ownerMap()
            var found: [Int] = []
            for (tokenID, owner) in owners where owner.lowercased() == address {
                found.append(tokenID)
            }
            found.sort()

            var listed: [Int: Double] = [:]
            if let market {
                for tokenID in found {
                    if let listing = market.listing(tokenID) {
                        listed[tokenID] = listing.price
                    }
                }
            }

            holdings = found
            prices = listed
            checkedAt = Date()
            isBusy = false
            Haptics.success()
        } catch {
            isBusy = false
            errorText = error.localizedDescription
        }
    }

    // MARK: - Saved wallets

    var canSave: Bool {
        guard let active else { return false }
        return !saved.contains(active)
    }

    func saveActive() {
        guard let active, !saved.contains(active) else { return }
        saved.insert(active, at: 0)
        if saved.count > 12 { saved.removeLast(saved.count - 12) }
        defaults.set(saved, forKey: savedKey)
        Haptics.tap()
    }

    func forget(_ address: String) {
        saved.removeAll { $0.caseInsensitiveCompare(address) == .orderedSame }
        defaults.set(saved, forKey: savedKey)
    }

    // MARK: - Summary

    func summary(market: MarketSnapshot?) -> PortfolioSummary {
        guard !holdings.isEmpty else { return .empty }
        let table = RarityTable.shared
        var counts: [Tier: Int] = [:]
        var total = 0.0
        for tokenID in holdings {
            guard let token = table.token(tokenID) else { continue }
            counts[token.tier, default: 0] += 1
            if let price = prices[tokenID] {
                total += price
            } else if let market {
                total += market.estimate(token)
            }
        }
        return PortfolioSummary(count: holdings.count,
                                listedCount: prices.count,
                                totalOKB: total,
                                tierCounts: Tier.displayOrder.map { TierCount(tier: $0, count: counts[$0] ?? 0) })
    }
}

/// Which tab is showing, plus a way for the activity feed to hand an address to the
/// portfolio lookup ("tap an address to see what it holds").
@MainActor
final class AppRouter: ObservableObject {
    enum Tab: Hashable {
        case gallery
        case activity
        case portfolio
        case settings
    }

    @Published var tab: Tab = .gallery
    @Published var pendingAddress: String?

    func showHoldings(of address: String) {
        guard !address.isEmpty else { return }
        pendingAddress = address
        tab = .portfolio
    }
}
