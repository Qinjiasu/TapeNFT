import SwiftUI

/// Recent movement, read-only: the freshest asks from the public market feed, and the
/// ownership changes the app has seen between its own chain sweeps.
///
/// A sweep answers “who holds it now”, never “when did it move”, so a move is dated by the
/// sweep that spotted it and is never dressed up with a price the chain does not carry.
struct ActivityView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case newest
        case moves

        var id: String { rawValue }

        var label: String {
            switch self {
            case .newest: return String(localized: "Newest asks")
            case .moves: return String(localized: "Ownership moves")
            }
        }
    }

    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var router: AppRouter

    @State private var mode: Mode = .newest
    @State private var detail: TokenRecord?
    @State private var events: [OwnershipEvent] = []
    @State private var chainBusy = false

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    segmented
                    content
                    footnote
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
            .refreshable { await reload(force: true) }
        }
        .background(Theme.bg.ignoresSafeArea())
        .task {
            if market.snapshot == nil { await market.refresh() }
        }
        .task(id: mode) {
            if mode == .moves { await loadEvents() }
        }
        .sheet(item: $detail) { token in
            TokenDetailView(token: token, listing: market.listing(token.id))
                .environmentObject(market)
                .appAppearance()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Activity")
                    .font(Theme.display(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("Fresh asks and observed ownership moves")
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

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .newest:
            newestSection
        case .moves:
            movesSection
        }
    }

    private var newestSection: some View {
        Group {
            if market.snapshot == nil {
                if market.isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    EmptyNote(symbol: "antenna.radiowaves.left.and.right.slash",
                              title: String(localized: "No market data yet"),
                              message: market.lastError ?? String(localized: "Pull down to try again."))
                }
            } else if let snapshot = market.snapshot, snapshot.freshest.isEmpty {
                EmptyNote(symbol: "clock.arrow.circlepath",
                          title: String(localized: "Nothing listed yet"))
            } else if let snapshot = market.snapshot {
                ForEach(snapshot.freshest) { listing in
                    NewestRow(listing: listing, tier: RarityTable.shared.token(listing.id)?.tier ?? .common) {
                        detail = RarityTable.shared.token(listing.id)
                        Haptics.tap()
                    }
                }
            }
        }
    }

    private var movesSection: some View {
        Group {
            if chainBusy && events.isEmpty {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("Sweeping all 7,000 tokens…")
                        .font(Theme.text(10.5))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else if events.isEmpty {
                EmptyNote(symbol: "arrow.left.arrow.right",
                          title: String(localized: "No moves observed yet"),
                          message: String(localized: "The app compares each ownership sweep with the one before it. The first sweep only records who holds what — a change shows up after the next one."))
            } else {
                ForEach(events) { event in
                    MoveRow(event: event,
                            tier: RarityTable.shared.token(event.tokenID)?.tier ?? .common) { address in
                        router.showHoldings(of: address)
                    } onOpen: {
                        detail = RarityTable.shared.token(event.tokenID)
                        Haptics.tap()
                    }
                }
            }
        }
    }

    private var footnote: some View {
        Text("Asks come from the public OKX Web3 feed; ownership comes from the X Layer chain. Tap an address to look up what that wallet holds — read-only, no wallet connection.")
            .font(Theme.text(9.5))
            .foregroundStyle(Theme.dim)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    // MARK: - Work

    private func reload(force: Bool) async {
        await market.refresh(force: force)
        if mode == .moves { await loadEvents() }
    }

    private func loadEvents() async {
        chainBusy = true
        _ = try? await ChainClient.shared.ownerMap()
        events = await ChainClient.shared.recentEvents()
        chainBusy = false
    }
}

/// One fresh ask.
private struct NewestRow: View {
    let listing: Listing
    let tier: Tier
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                ZStack {
                    Rectangle().fill(Theme.card3)
                    TokenArtwork(tokenID: listing.id, tier: tier, thumb: listing.thumb, maxPixel: 200)
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.tier(tier).opacity(0.3), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("＃\(listing.id)")
                            .font(Theme.mono(12, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text(Fmt.price(listing.price, listing.currency))
                            .font(Theme.mono(11.5, weight: .bold))
                            .foregroundStyle(Theme.accent2)
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 6) {
                        TierBadge(text: tier.avatarName, tier: tier, compact: true)
                        if listing.nand > 0 {
                            Text("NAND \(listing.nand)")
                                .font(Theme.mono(9, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                        Text(Fmt.ago(ms: listing.listedAt))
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
        .buttonStyle(.plain)
    }
}

/// One ownership change between two sweeps.
private struct MoveRow: View {
    let event: OwnershipEvent
    let tier: Tier
    var onAddress: (String) -> Void
    var onOpen: () -> Void

    private var kindLabel: String {
        guard event.touchedMarket else { return String(localized: "Wallet to wallet") }
        let market = ChainClient.marketplaceAddress.lowercased()
        return event.to == market ? String(localized: "Listed on the market") : String(localized: "Bought on the market")
    }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onOpen) {
                ZStack {
                    Rectangle().fill(Theme.card3)
                    TokenArtwork(tokenID: event.tokenID, tier: tier, maxPixel: 120)
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.tier(tier).opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("＃\(event.tokenID)")
                        .font(Theme.mono(12, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(kindLabel)
                        .font(Theme.text(9, weight: .bold))
                        .foregroundStyle(event.touchedMarket ? Theme.accent2 : Theme.muted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(event.touchedMarket ? Theme.accent.opacity(0.12) : Theme.card3))
                    Spacer(minLength: 0)
                    Text(Fmt.ago(ms: Int(event.at.timeIntervalSince1970 * 1000)))
                        .font(Theme.text(9, weight: .medium))
                        .foregroundStyle(Theme.dim)
                }

                HStack(spacing: 5) {
                    AddressChip(address: event.from) { onAddress(event.from) }
                    Image(systemName: "arrow.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.dim)
                    AddressChip(address: event.to) { onAddress(event.to) }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
