import Foundation

/// One live TapeCode-Test1 token, straight from the official tokenURI metadata.
struct TokenRecord: Identifiable, Hashable {
    let id: Int
    let tier: Tier
    let groupID: Int
    let editionIndex: Int
}

/// A distinct circuit netlist: how many tokens share it, its gate count and latch bit.
struct NetlistGroup: Hashable {
    let of: Int
    let nand: Int
    let latch: Int
}

/// The whole static atlas: 7,000 tokens, their avatar rarity, their netlist rarity and
/// the official artwork hash of each token.
///
/// Everything here is read-only and baked into the app at build time from the official
/// metadata host, so the atlas still browses with no network at all. Nothing mutates after
/// `init`, which is why it can be shared across actors safely.
final class RarityTable: @unchecked Sendable {
    static let shared = RarityTable()

    let supply: Int
    let tokens: [TokenRecord]
    let groups: [NetlistGroup]
    let builtAt: String
    let holderTotal: Int

    private(set) var byID: [Int: TokenRecord] = [:]
    private(set) var avatarCounts: [Tier: Int] = [:]
    private(set) var netlistCounts: [Tier: Int] = [:]
    private(set) var artworkHash: [Int: String] = [:]

    private static let artworkHost = "https://nft.taperelay.com/tct1/img/"

    private init() {
        let parsed = RarityTable.loadStatic()
        supply = parsed.supply
        tokens = parsed.tokens
        groups = parsed.groups
        builtAt = parsed.built
        holderTotal = parsed.holderTotal

        var index: [Int: TokenRecord] = [:]
        index.reserveCapacity(tokens.count)
        var avatars: [Tier: Int] = [:]
        var netlists: [Tier: Int] = [:]
        for token in tokens {
            index[token.id] = token
            avatars[token.tier, default: 0] += 1
            netlists[RarityTable.tier(ofGroup: parsed.groups[safe: token.groupID]?.of ?? 0), default: 0] += 1
        }
        byID = index
        avatarCounts = avatars
        netlistCounts = netlists
        artworkHash = RarityTable.loadArtwork()
    }

    // MARK: - Lookups

    func token(_ id: Int) -> TokenRecord? { byID[id] }

    func netlist(_ token: TokenRecord) -> NetlistGroup {
        groups[safe: token.groupID] ?? NetlistGroup(of: 0, nand: 0, latch: 0)
    }

    func netTier(_ token: TokenRecord) -> Tier {
        RarityTable.tier(ofGroup: netlist(token).of)
    }

    func artworkURL(_ id: Int) -> URL? {
        guard let hash = artworkHash[id] else { return nil }
        return URL(string: RarityTable.artworkHost + hash + ".png")
    }

    var catalogByID: [Int] { tokens.map(\.id) }

    // MARK: - Rules

    /// Netlist rarity by how many tokens share the same circuit:
    /// 1 → mythic, 5–6 → legendary, 24–25 → epic, 50 → rare, anything else → common.
    static func tier(ofGroup of: Int) -> Tier {
        switch of {
        case 1: return .mythic
        case 5, 6: return .legendary
        case 24, 25: return .epic
        case 50: return .rare
        default: return .common
        }
    }

    // MARK: - Loading

    private struct StaticFile: Decodable {
        let supply: Int
        let groups: [[Int]]
        let tokens: String
        let built: String?
        let holderTotal: Int?

        enum CodingKeys: String, CodingKey {
            case supply, groups, tokens, built
            case holderTotal = "holder_total"
        }
    }

    private struct Parsed {
        var supply: Int
        var tokens: [TokenRecord]
        var groups: [NetlistGroup]
        var built: String
        var holderTotal: Int
    }

    private static func loadStatic() -> Parsed {
        guard let url = Bundle.main.url(forResource: "rarity", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(StaticFile.self, from: data) else {
            return Parsed(supply: 0, tokens: [], groups: [], built: "", holderTotal: 0)
        }

        var groups: [NetlistGroup] = []
        groups.reserveCapacity(file.groups.count)
        for raw in file.groups {
            groups.append(NetlistGroup(of: raw[safe: 0] ?? 0,
                                       nand: raw[safe: 1] ?? 0,
                                       latch: raw[safe: 2] ?? 0))
        }

        var tokens: [TokenRecord] = []
        tokens.reserveCapacity(file.supply)
        for chunk in file.tokens.split(separator: "|") {
            let parts = chunk.split(separator: ",")
            guard parts.count == 4,
                  let id = Int(parts[0]),
                  let code = Int(parts[1]),
                  let group = Int(parts[2]),
                  let edition = Int(parts[3]) else { continue }
            tokens.append(TokenRecord(id: id,
                                      tier: Tier(rawValue: code) ?? .common,
                                      groupID: group,
                                      editionIndex: edition))
        }
        tokens.sort { $0.id < $1.id }

        return Parsed(supply: file.supply,
                      tokens: tokens,
                      groups: groups,
                      built: file.built ?? "",
                      holderTotal: file.holderTotal ?? 0)
    }

    /// `id sha256` per line, written at build time from the official metadata.
    private static func loadArtwork() -> [Int: String] {
        guard let url = Bundle.main.url(forResource: "artwork", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [:] }
        var map: [Int: String] = [:]
        map.reserveCapacity(7000)
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ")
            guard parts.count == 2, let id = Int(parts[0]) else { continue }
            map[id] = String(parts[1])
        }
        return map
    }
}

extension Array {
    /// Safe indexing so a malformed table can never crash the board.
    subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
