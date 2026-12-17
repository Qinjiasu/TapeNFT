import Foundation

enum ChainError: LocalizedError {
    case http(Int)
    case rpc(String)
    case unreadable

    var errorDescription: String? {
        switch self {
        case .http(let code):
            return String(format: String(localized: "X Layer RPC answered with HTTP %lld."), code)
        case .rpc(let message):
            return message
        case .unreadable:
            return String(localized: "X Layer RPC sent something this app could not read.")
        }
    }
}

/// Read-only access to the X Layer chain: who owns each of the 7,000 tokens.
///
/// Only two calls exist here — `ownerOf(uint256)` through Multicall3, and a single
/// `ownerOf` for one token. There is no signer, no key, no transaction, no wallet.
/// That is the whole point: this app can *see* ownership and can never touch it.
actor ChainClient {
    static let shared = ChainClient()

    static let rpcURL = URL(string: "https://rpc.xlayer.tech")!
    static let multicallAddress = "0xcA11bde05977b3631167028862bE2a173976CA11"
    static let contractAddress = "0x0e91460d6823c711643e650a9a4c0cc21de41614"
    /// The marketplace contract tokens move through when they are listed or bought.
    static let marketplaceAddress = "0xa7fd99748ce527eadc0bdac60cba8a4ef4090f7c"

    private static let chunkSize = 1200
    private static let parallel = 4

    private var cachedOwners: [Int: String] = [:]
    private var cachedAt: Date?

    private let memoryLifetime: TimeInterval = 600

    // MARK: - Public

    /// Owner of every token, sweeping the chain the first time and then keeping the map warm.
    func ownerMap(force: Bool = false) async throws -> [Int: String] {
        let supply = RarityTable.shared.supply
        if !force,
           let at = cachedAt,
           Date().timeIntervalSince(at) < memoryLifetime,
           cachedOwners.count == supply {
            return cachedOwners
        }

        if !force, cachedOwners.count != supply, let restored = Self.restoreCache(), Self.isFresh(restored.at) {
            cachedOwners = restored.map
            cachedAt = restored.at
            return restored.map
        }

        let ids = RarityTable.shared.tokens.map(\.id)
        var map: [Int: String] = [:]
        map.reserveCapacity(ids.count)

        var chunks: [[Int]] = []
        var start = 0
        while start < ids.count {
            let end = min(start + Self.chunkSize, ids.count)
            chunks.append(Array(ids[start..<end]))
            start = end
        }

        try await withThrowingTaskGroup(of: [Int: String].self) { group in
            var next = 0
            var running = 0
            while running < Self.parallel, next < chunks.count {
                let chunk = chunks[next]
                group.addTask { try await ChainClient.fetchOwners(ids: chunk) }
                next += 1
                running += 1
            }
            while let partial = try await group.next() {
                map.merge(partial) { current, _ in current }
                if next < chunks.count {
                    let chunk = chunks[next]
                    group.addTask { try await ChainClient.fetchOwners(ids: chunk) }
                    next += 1
                }
            }
        }

        guard !map.isEmpty else { throw ChainError.unreadable }
        let previous = cachedOwners.isEmpty ? (Self.restoreCache()?.map ?? [:]) : cachedOwners
        cachedOwners = map
        cachedAt = Date()
        Self.record(eventsFrom: previous, to: map)
        Self.persistCache(map)
        return map
    }

    /// Current owner of one token, for the detail sheet.
    func owner(of tokenID: Int) async throws -> String {
        if let known = cachedOwners[tokenID] { return known }
        let calldata = Data([0x63, 0x52, 0x21, 0x1e]) + Self.word(UInt64(tokenID))
        let result = try await Self.ethCall(to: Self.contractAddress, data: calldata)
        guard let bytes = Self.hexBytes(result), bytes.count >= 32 else { throw ChainError.unreadable }
        return "0x" + bytes.suffix(20).map { String(format: "%02x", $0) }.joined()
    }

    /// Ownership changes observed between sweeps, newest first. The chain only tells us
    /// who holds a token now, so a move is dated by the moment the sweep noticed it.
    func recentEvents() -> [OwnershipEvent] {
        Self.loadEvents()
    }

    // MARK: - Sweep

    private static func fetchOwners(ids: [Int]) async throws -> [Int: String] {
        let calldata = aggregate3Calldata(ids)
        let hex = try await ethCall(to: multicallAddress, data: calldata)
        let results = decodeAggregate3(hex)
        var out: [Int: String] = [:]
        out.reserveCapacity(ids.count)
        for (index, entry) in results.enumerated() {
            guard index < ids.count, entry.ok, entry.data.count == 32 else { continue }
            let address = "0x" + entry.data.suffix(20).map { String(format: "%02x", $0) }.joined()
            out[ids[index]] = address
        }
        return out
    }

    private static func aggregate3Calldata(_ ids: [Int]) -> Data {
        var heads = Data()
        var tails = Data()
        var cursor = UInt64(32 * ids.count)
        for id in ids {
            heads.append(word(cursor))
            var call = Data([0x63, 0x52, 0x21, 0x1e])
            call.append(word(UInt64(id)))

            var tuple = Data()
            tuple.append(addressWord(contractAddress))
            tuple.append(word(1))
            tuple.append(word(96))
            tuple.append(word(UInt64(call.count)))
            tuple.append(call)
            let padding = (32 - call.count % 32) % 32
            if padding > 0 { tuple.append(Data(repeating: 0, count: padding)) }

            tails.append(tuple)
            cursor += UInt64(tuple.count)
        }

        var out = Data([0x82, 0xad, 0x56, 0xcb])
        out.append(word(32))
        out.append(word(UInt64(ids.count)))
        out.append(heads)
        out.append(tails)
        return out
    }

    private struct CallResult {
        let ok: Bool
        let data: Data
    }

    private static func decodeAggregate3(_ hex: String) -> [CallResult] {
        guard let bytes = hexBytes(hex) else { return [] }
        // The result is `(bool, bytes)[]`: word 0 points at the array, then its length.
        let array = readWord(bytes, 0)
        let length = readWord(bytes, array)
        guard length > 0, length < 100_000 else { return [] }
        let area = array + 32

        var out: [CallResult] = []
        out.reserveCapacity(length)
        for index in 0..<length {
            let entry = area + readWord(bytes, area + index * 32)
            let ok = readWord(bytes, entry) == 1
            let bytesOffset = readWord(bytes, entry + 32)
            let lengthAt = entry + bytesOffset
            let dataLength = readWord(bytes, lengthAt)
            let start = lengthAt + 32
            guard dataLength >= 0, start + dataLength <= bytes.count else {
                out.append(CallResult(ok: false, data: Data()))
                continue
            }
            out.append(CallResult(ok: ok, data: Data(bytes[start..<(start + dataLength)])))
        }
        return out
    }

    // MARK: - RPC

    private static func ethCall(to address: String, data: Data) async throws -> String {
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "id": 1,
            "method": "eth_call",
            "params": [["to": address, "data": "0x" + data.map { String(format: "%02x", $0) }.joined()], "latest"]
        ]
        var request = URLRequest(url: rpcURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("TapeNFT/1.0 (iOS; read-only)", forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (payload, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw ChainError.http(http.statusCode)
        }
        guard let root = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            throw ChainError.unreadable
        }
        if let error = root["error"] as? [String: Any] {
            throw ChainError.rpc(JSONBridge.string(error["message"]) ?? String(localized: "The chain rejected the read."))
        }
        guard let result = root["result"] as? String, result.count > 2 else {
            throw ChainError.unreadable
        }
        return result
    }

    // MARK: - Byte helpers

    private static func word(_ value: UInt64) -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        var remaining = value
        var index = 31
        while remaining > 0, index >= 0 {
            bytes[index] = UInt8(remaining & 0xff)
            remaining >>= 8
            index -= 1
        }
        return Data(bytes)
    }

    private static func addressWord(_ address: String) -> Data {
        var text = address.lowercased()
        if text.hasPrefix("0x") { text.removeFirst(2) }
        var bytes = [UInt8](repeating: 0, count: 32)
        let digits = Array(text)
        var position = 0
        var index = 0
        while index + 1 < digits.count, position < 20 {
            let pair = String(digits[index...index + 1])
            bytes[12 + position] = UInt8(pair, radix: 16) ?? 0
            position += 1
            index += 2
        }
        return Data(bytes)
    }

    private static func hexBytes(_ hex: String) -> [UInt8]? {
        var text = hex
        if text.hasPrefix("0x") || text.hasPrefix("0X") { text.removeFirst(2) }
        guard text.count % 2 == 0 else { return nil }
        var out: [UInt8] = []
        out.reserveCapacity(text.count / 2)
        let characters = Array(text)
        var index = 0
        while index + 1 < characters.count {
            guard let byte = UInt8(String(characters[index...index + 1]), radix: 16) else { return nil }
            out.append(byte)
            index += 2
        }
        return out
    }

    private static func readWord(_ bytes: [UInt8], _ offset: Int) -> Int {
        guard offset >= 0, offset + 32 <= bytes.count else { return 0 }
        var value: UInt64 = 0
        for index in (offset + 24)..<(offset + 32) {
            value = (value << 8) | UInt64(bytes[index])
        }
        return Int(value)
    }

    // MARK: - On-disk cache

    private struct CacheFile: Codable {
        let at: Date
        let map: [String: String]
    }

    private static var cacheURL: URL? {
        guard let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("tapenft-owners.json")
    }

    private static func restoreCache() -> (map: [Int: String], at: Date)? {
        guard let url = cacheURL,
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(CacheFile.self, from: data),
              !file.map.isEmpty else { return nil }
        var map: [Int: String] = [:]
        map.reserveCapacity(file.map.count)
        for (key, value) in file.map {
            if let id = Int(key) { map[id] = value }
        }
        return (map, file.at)
    }

    private static func record(eventsFrom previous: [Int: String], to current: [Int: String]) {
        guard !previous.isEmpty, !current.isEmpty else { return }
        var events = loadEvents()
        let now = Date()
        var added = 0
        for (tokenID, owner) in current {
            guard let before = previous[tokenID], before.lowercased() != owner.lowercased() else { continue }
            events.insert(OwnershipEvent(tokenID: tokenID,
                                         from: before.lowercased(),
                                         to: owner.lowercased(),
                                         at: now), at: 0)
            added += 1
        }
        guard added > 0 else { return }
        if events.count > 300 { events = Array(events.prefix(300)) }
        saveEvents(events)
    }

    private static var eventsURL: URL? {
        guard let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("tapenft-events.json")
    }

    static func loadEvents() -> [OwnershipEvent] {
        guard let url = eventsURL,
              let data = try? Data(contentsOf: url),
              let events = try? JSONDecoder().decode([OwnershipEvent].self, from: data) else { return [] }
        return events
    }

    private static func saveEvents(_ events: [OwnershipEvent]) {
        guard let url = eventsURL, let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func persistCache(_ map: [Int: String]) {
        guard let url = cacheURL else { return }
        var rows: [String: String] = [:]
        rows.reserveCapacity(map.count)
        for (key, value) in map { rows[String(key)] = value }
        let file = CacheFile(at: Date(), map: rows)
        guard let data = try? JSONEncoder().encode(file) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

private extension ChainClient {
    /// True when a cached sweep is recent enough to show without hitting the chain.
    static func isFresh(_ date: Date) -> Bool {
        Date().timeIntervalSince(date) < 1800
    }
}
