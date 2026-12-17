import Foundation

/// Lenient readers for the JSON the Web3 endpoints hand back: numbers may arrive as
/// `Double`, `Int` or `String` depending on the field, so nothing here force-casts.
enum JSONBridge {
    static func int(_ any: Any?) -> Int? {
        switch any {
        case let number as NSNumber: return number.intValue
        case let text as String: return Int(text)
        default: return nil
        }
    }

    static func double(_ any: Any?) -> Double? {
        switch any {
        case let number as NSNumber: return number.doubleValue
        case let text as String: return Double(text)
        default: return nil
        }
    }

    static func string(_ any: Any?) -> String? {
        switch any {
        case let text as String: return text
        case let number as NSNumber: return number.stringValue
        default: return nil
        }
    }

    static func dictionary(_ any: Any?) -> [String: Any]? {
        any as? [String: Any]
    }

    static func array(_ any: Any?) -> [[String: Any]]? {
        any as? [[String: Any]]
    }
}

enum MarketError: LocalizedError {
    case badStatus(Int)
    case unreadableResponse

    var errorDescription: String? {
        switch self {
        case .badStatus(let code):
            return String(format: String(localized: "The market answered with HTTP %lld."), code)
        case .unreadableResponse:
            return String(localized: "The market sent something this app could not read.")
        }
    }
}

/// Read-only client for the public OKX Web3 secondary-market feed.
///
/// It only ever asks for *data about* listings (`stateIn: ["buyNow"]`). No order,
/// no signing, no wallet — the app has no code path that could place a trade.
struct OKXClient {
    static let projectID = 20687112

    private static let endpoint = URL(string: "https://web3.okx.com/priapi/v1/nft/secondary/market")!
    private static let pageSize = 50

    private static let headers: [String: String] = [
        "Content-Type": "application/json",
        "Accept": "application/json",
        "Origin": "https://web3.okx.com",
        "Referer": "https://web3.okx.com/zh-hans/nft",
        "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
            + "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    ]

    private let session: URLSession

    init(session: URLSession = OKXClient.defaultSession) {
        self.session = session
    }

    static let defaultSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 40
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    // MARK: - Public data

    /// Every current ask, cheapest first, de-duplicated by token.
    func buyNow(maxPages: Int = 10) async throws -> [Listing] {
        var seen: Set<Int> = []
        var out: [Listing] = []
        var cursor = ""
        for page in 1...maxPages {
            let result = try await marketPage(state: "buyNow", page: page, cursor: cursor)
            for item in result.list {
                guard let listing = makeListing(item) else { continue }
                guard seen.insert(listing.id).inserted else { continue }
                out.append(listing)
            }
            if result.list.count < Self.pageSize || result.cursor.isEmpty { break }
            cursor = result.cursor
        }
        out.sort { $0.price < $1.price }
        return out
    }

    /// The most recent completed sales.
    func recentSales(maxPages: Int = 3) async throws -> [SaleRow] {
        var seen: Set<Int> = []
        var out: [SaleRow] = []
        var cursor = ""
        for page in 1...maxPages {
            let result = try await marketPage(state: "sold", page: page, cursor: cursor)
            for item in result.list {
                guard let sale = makeSale(item) else { continue }
                guard seen.insert(sale.tokenID).inserted else { continue }
                out.append(sale)
            }
            if result.list.count < Self.pageSize || result.cursor.isEmpty { break }
            cursor = result.cursor
        }
        out.sort { $0.time > $1.time }
        return out
    }

    // MARK: - Transport

    private struct Page {
        let list: [[String: Any]]
        let cursor: String
    }

    private func marketPage(state: String, page: Int, cursor: String) async throws -> Page {
        var body: [String: Any] = [
            "projectIn": [Self.projectID],
            "pageNum": page,
            "pageSize": Self.pageSize,
            "sortBy": "eventTimeDesc",
            "stateIn": [state]
        ]
        if !cursor.isEmpty { body["cursor"] = cursor }

        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        for (key, value) in Self.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw MarketError.badStatus(http.statusCode)
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = JSONBridge.dictionary(root["data"]) else {
            throw MarketError.unreadableResponse
        }
        return Page(list: JSONBridge.array(payload["list"]) ?? [],
                    cursor: JSONBridge.string(payload["cursor"]) ?? "")
    }

    // MARK: - Mapping

    private func makeListing(_ item: [String: Any]) -> Listing? {
        guard let tokenID = JSONBridge.int(item["tokenId"]), tokenID > 0 else { return nil }
        let sale = JSONBridge.dictionary(item["sale"])
        guard let price = JSONBridge.double(sale?["price"]), price > 0 else { return nil }

        var rank = 0
        if let rarities = JSONBridge.array(item["openRarity"]),
           let first = rarities.first,
           let value = JSONBridge.int(first["rank"]) {
            rank = value
        }

        let props = properties(item["specialProperties"])
        let nand = Int(props["NAND (N)"] ?? "") ?? 100
        let offer = JSONBridge.dictionary(item["bestOffer"])

        return Listing(id: tokenID,
                       price: price,
                       currency: JSONBridge.string(sale?["currency"]) ?? "OKB",
                       nand: nand,
                       rank: rank,
                       listedAt: JSONBridge.int(sale?["lastTime"]) ?? 0,
                       offer: JSONBridge.double(offer?["price"]) ?? 0,
                       offerCurrency: JSONBridge.string(offer?["currency"]) ?? "WOKB",
                       thumb: thumbURL(JSONBridge.string(item["coverUrl"]) ?? JSONBridge.string(item["thumbnailUrl"])))
    }

    private func makeSale(_ item: [String: Any]) -> SaleRow? {
        guard let tokenID = JSONBridge.int(item["tokenId"]), tokenID > 0 else { return nil }
        let last = JSONBridge.dictionary(item["lastPrice"])
        guard let price = JSONBridge.double(last?["price"]), price > 0 else { return nil }
        return SaleRow(tokenID: tokenID,
                       price: price,
                       currency: JSONBridge.string(last?["currency"]) ?? "OKB",
                       time: JSONBridge.int(last?["expiration"]) ?? 0,
                       buyer: (JSONBridge.string(item["ownerAddress"]) ?? "").lowercased(),
                       thumb: thumbURL(JSONBridge.string(item["coverUrl"])))
    }

    /// `specialProperties` arrives as a JSON string: `[{"name":"稀有等级","key":"史诗"}, …]`.
    private func properties(_ any: Any?) -> [String: String] {
        guard let text = JSONBridge.string(any),
              let data = text.data(using: .utf8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return [:]
        }
        var out: [String: String] = [:]
        for row in rows {
            if let name = JSONBridge.string(row["name"]), let key = JSONBridge.string(row["key"]) {
                out[name] = key
            }
        }
        return out
    }

    /// The CDN accepts an on-the-fly resize; asking for a 360 px webp keeps the grid light.
    private func thumbURL(_ raw: String?) -> URL? {
        guard var text = raw, text.hasPrefix("http") else { return nil }
        if !text.contains("x-oss-process") {
            text += text.contains("?")
                ? "&x-oss-process=image/resize,w_360,type_6/format,webp/ignore-error,1"
                : "?x-oss-process=image/resize,w_360,type_6/format,webp/ignore-error,1"
        }
        return URL(string: text)
    }
}
