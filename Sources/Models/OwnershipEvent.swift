import Foundation

/// One ownership change seen between two chain sweeps.
///
/// The chain can answer “who holds this token now”, not “when did it move”, so an event is
/// stamped with the sweep that noticed it. No price is attached: a sale and a plain
/// wallet-to-wallet transfer look identical from `ownerOf` alone, and this app does not guess.
struct OwnershipEvent: Codable, Identifiable, Hashable {
    let tokenID: Int
    let from: String
    let to: String
    let at: Date

    var id: String { "\(tokenID)-\(at.timeIntervalSince1970)" }

    /// True when the token moved through the marketplace contract (listed, or bought).
    var touchedMarket: Bool {
        let market = ChainClient.marketplaceAddress.lowercased()
        return from.lowercased() == market || to.lowercased() == market
    }
}
