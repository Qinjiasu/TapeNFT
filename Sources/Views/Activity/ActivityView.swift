import SwiftUI

/// Recent market movement: completed sales and the freshest asks. Both are read-only
/// lists, and every address in them opens the holdings lookup.
struct ActivityView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case sales
        case newest

        var id: String { rawValue }

        var label: String {
            switch self {
            case .sales: return String(localized: "Sales")
            case .newest: return String(localized: "New listings")
            }
        }
    }

    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var router: AppRouter

    @State private var mode: Mode = .sales
    @State private var detail: TokenRecord?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    segmented
                    if market.snapshot == nil {
                        if market.isLoading {
                            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                        } else {
                            EmptyNote(symbol: "antenna.radiowaves.left.and.right.slash",
                                      title: String(localized: "No market data yet"),
                                      message: market.lastError ?? String(localized: "Pull down to try again."))
                        }
                    } else if rows.isEmpty {
                        EmptyNote(symbol: "clock.arrow.circlepath",
                                  title: String(localized: "Nothing here yet"),
                                  message: String(localized: "The feed refreshes every time you pull down."))
                    } else {
                        ForEach(rows) { row in
                            ActivityRow(row: row, mode: mode) {
                                open(row.row)
                            } onAddress: { address in
                                router.showHoldings(of: address)
                            }
                        }
                    }

                    Text("Sales come from the public OKX Web3 feed; ownership comes from the X Layer chain. Addresses open a read-only holdings lookup.")
                        .font(Theme.text(9.5))
                        .foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
            .refreshable { await market.refresh(force: true) }
        }
        .background(Theme.bg.ignoresSafeArea())
        .task {
            if market.snapshot == nil { await market.refresh() }
        }
        .sheet(item: $detail) { token in
            TokenDetailView(token: token, listing: market.listing(token.id))
                .environmentObject(market)
                .appAppearance()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Activity")
                    .font(Theme.display(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("Completed sales and the newest asks")
                    .font(Theme.text(9.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 4)
            FollowButton(compact: true)
            ThemeToggleButton()
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var segmented: some View {
        HStack(spacing: 6) {
            ForEach(Mode.allCases) { option in
                Button {
                    mode = option
                    Haptics.select()
                } label: {
                    Text(option.label)
                        .font(Theme.text(12, weight: mode == option ? .bold : .semibold))
                        .foregroundStyle(mode == option ? Color.white : Theme.ink2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(mode == option ? Theme.accent : Theme.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(mode == option ? Color.clear : Theme.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var rows: [Row] {
        guard let snapshot = market.snapshot else { return [] }
        switch mode {
        case .sales:
            return snapshot.sales.map { sale in
                let token = RarityTable.shared.token(sale.tokenID)
                return Row(id: sale.id,
                           row: .sale(sale),
                           token: token,
                           title: "＃\(sale.tokenID)",
                           price: Fmt.price(sale.price, sale.currency),
                           time: sale.time,
                           address: sale.buyer,
                           thumb: sale.thumb,
                           tier: token?.tier ?? .common)
            }
        case .newest:
            return snapshot.freshest.map { listing in
                let token = RarityTable.shared.token(listing.id)
                return Row(id: "new-\(listing.id)-\(listing.listedAt)",
                           row: .listing(listing),
                           token: token,
                           title: "＃\(listing.id)",
                           price: Fmt.price(listing.price, listing.currency),
                           time: listing.listedAt,
                           address: "",
                           thumb: listing.thumb,
                           tier: token?.tier ?? .common)
            }
        }
    }

    struct Row: Identifiable {
        enum Kind {
            case sale(SaleRow)
            case listing(Listing)
        }

        let id: String
        let row: Kind
        let token: TokenRecord?
        let title: String
        let price: String
        let time: Int
        let address: String
        let thumb: URL?
        let tier: Tier
    }

    private func open(_ kind: Row.Kind) {
        switch kind {
        case .sale(let sale):
            if let token = RarityTable.shared.token(sale.tokenID) {
                detail = token
            }
        case .listing(let listing):
            if let token = RarityTable.shared.token(listing.id) {
                detail = token
            }
        }
        Haptics.tap()
    }
}

/// One row of the feed.
private struct ActivityRow: View {
    let row: ActivityView.Row
    let mode: ActivityView.Mode
    var onOpen: () -> Void
    var onAddress: (String) -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onOpen) {
                ZStack {
                    Rectangle().fill(Theme.card3)
                    TokenArtwork(tokenID: row.token?.id ?? 0, tier: row.tier, thumb: row.thumb, maxPixel: 200)
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.tier(row.tier).opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(row.title)
                        .font(Theme.mono(12, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(row.price)
                        .font(Theme.mono(11.5, weight: .bold))
                        .foregroundStyle(Theme.accent2)
                }
                HStack(spacing: 6) {
                    Text(mode == .sales ? String(localized: "Buyer") : String(localized: "Listed"))
                        .font(Theme.text(9, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                    if mode == .sales, !row.address.isEmpty {
                        AddressChip(address: row.address) { onAddress(row.address) }
                    }
                    Spacer(minLength: 0)
                    Text(Fmt.ago(ms: row.time))
                        .font(Theme.text(9.5, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
