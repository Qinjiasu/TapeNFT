import SwiftUI

/// "My wallet" — but read-only: type any address, see what it holds and what the
/// collection is worth at today's floors. No wallet is ever connected.
struct PortfolioView: View {
    @EnvironmentObject private var portfolio: PortfolioStore
    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var router: AppRouter

    @State private var detail: TokenRecord?

    private let columns = [GridItem(.adaptive(minimum: 96, maximum: 150), spacing: 8)]

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    lookupCard
                    if let error = portfolio.errorText {
                        Text(error)
                            .font(Theme.text(11))
                            .foregroundStyle(Theme.down)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let active = portfolio.active {
                        summarySection(active: active)
                        holdingsSection
                    } else {
                        EmptyNote(symbol: "wallet.pass",
                                  title: String(localized: "Watch any wallet"),
                                  message: String(localized: "Type an address or tap the example. The lookup reads ownership from the chain and never connects a wallet."))
                    }
                    disclaimer
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .task {
            if market.snapshot == nil { await market.refresh() }
        }
        .task(id: router.pendingAddress) {
            guard let pending = router.pendingAddress else { return }
            portfolio.input = pending
            router.pendingAddress = nil
            await portfolio.lookUp(pending, market: market.snapshot)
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
                Text("Portfolio")
                    .font(Theme.display(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("Read-only holdings lookup")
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

    // MARK: - Lookup

    private var lookupCard: some View {
        SectionCard(title: String(localized: "Wallet address"),
                    subtitle: String(localized: "Any EVM address. Nothing is signed, nothing leaves your phone except the address you type.")) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    TextField("0x…", text: $portfolio.input)
                        .font(Theme.mono(12, weight: .semibold))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card2))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.line, lineWidth: 1))

                    Button {
                        Task { await portfolio.lookUp(market: market.snapshot) }
                    } label: {
                        Text("Look up")
                            .font(Theme.text(12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .frame(height: 36)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.accent))
                    }
                    .buttonStyle(.plain)
                    .disabled(portfolio.isBusy)
                }

                HStack(spacing: 6) {
                    Button {
                        portfolio.useExample()
                        Haptics.tap()
                    } label: {
                        Text("Example address")
                            .font(Theme.text(10.5, weight: .semibold))
                            .foregroundStyle(Theme.accent2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Theme.accent.opacity(0.10)))
                    }
                    .buttonStyle(.plain)

                    if portfolio.canSave {
                        Button {
                            portfolio.saveActive()
                        } label: {
                            Label(String(localized: "Save"), systemImage: "star")
                                .font(Theme.text(10.5, weight: .semibold))
                                .foregroundStyle(Theme.ink2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Theme.card2))
                        }
                        .buttonStyle(.plain)
                    }

                    if portfolio.isBusy {
                        HStack(spacing: 5) {
                            ProgressView().controlSize(.mini)
                            Text("Reading the chain…")
                                .font(Theme.text(10))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if !portfolio.saved.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(portfolio.saved, id: \.self) { address in
                                Button {
                                    portfolio.input = address
                                    Task { await portfolio.lookUp(address, market: market.snapshot) }
                                    Haptics.tap()
                                } label: {
                                    Text(Fmt.shortAddress(address))
                                        .font(Theme.mono(10, weight: .semibold))
                                        .foregroundStyle(Theme.ink2)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(Theme.card2))
                                        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        portfolio.forget(address)
                                    } label: {
                                        Label(String(localized: "Remove"), systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 1)
                    }
                }
            }
        }
    }

    // MARK: - Result

    private func summarySection(active: String) -> some View {
        let summary = portfolio.summary(market: market.snapshot)
        return SectionCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Fmt.shortAddress(active))
                            .font(Theme.mono(13, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        if let checked = portfolio.checkedAt {
                            Text(String(format: String(localized: "Checked at %@"), Fmt.clock(checked)))
                                .font(Theme.text(9.5))
                                .foregroundStyle(Theme.dim)
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        portfolio.forget(active)
                    } label: {
                        Image(systemName: portfolio.saved.contains(active) ? "star.fill" : "star")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(portfolio.saved.contains(active) ? Theme.accent : Theme.dim)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 7) {
                    StatTile(title: String(localized: "Holdings"),
                             value: Fmt.count(summary.count),
                             tint: Theme.ink)
                    StatTile(title: String(localized: "Listed"),
                             value: Fmt.count(summary.listedCount))
                    StatTile(title: String(localized: "Estimated value"),
                             value: Fmt.okb(summary.totalOKB),
                             tint: Theme.accent2)
                }

                if summary.count > 0 {
                    HStack(spacing: 3) {
                        ForEach(summary.tierCounts) { entry in
                            if entry.count > 0 {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Theme.tier(entry.tier))
                                    .frame(height: 7)
                                    .frame(maxWidth: .infinity)
                                    .overlay(alignment: .center) {
                                        Text("\(entry.count)")
                                            .font(Theme.mono(8, weight: .bold))
                                            .foregroundStyle(.white.opacity(0.95))
                                    }
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach(summary.tierCounts) { entry in
                            if entry.count > 0 {
                                HStack(spacing: 3) {
                                    Circle().fill(Theme.tier(entry.tier)).frame(width: 5, height: 5)
                                    Text(entry.tier.avatarName)
                                        .font(Theme.text(8.5, weight: .semibold))
                                        .foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var holdingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Holdings")
                    .font(Theme.text(11, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
                if portfolio.holdings.isEmpty, !portfolio.isBusy {
                    Text("No TapeCode-Test1 in this wallet")
                        .font(Theme.text(10))
                        .foregroundStyle(Theme.dim)
                }
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(portfolio.holdings, id: \.self) { tokenID in
                    if let token = RarityTable.shared.token(tokenID) {
                        Button {
                            detail = token
                            Haptics.tap()
                        } label: {
                            let netTier = RarityTable.shared.netTier(token)
                            let listing = market.listing(tokenID)
                            VStack(alignment: .leading, spacing: 0) {
                                ZStack {
                                    Rectangle().fill(Theme.card3)
                                    TokenArtwork(tokenID: tokenID,
                                                 tier: token.tier,
                                                 thumb: listing?.thumb,
                                                 maxPixel: 320,
                                                 allowArtwork: true)
                                }
                                .aspectRatio(1, contentMode: .fit)
                                .clipped()

                                VStack(alignment: .leading, spacing: 3) {
                                    Text("＃\(tokenID)")
                                        .font(Theme.mono(10.5, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                    Text(listing.map { Fmt.price($0.price, $0.currency) } ?? String(localized: "Not listed"))
                                        .font(Theme.mono(9.5, weight: .semibold))
                                        .foregroundStyle(listing == nil ? Theme.dim : Theme.ink2)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                    HStack(spacing: 3) {
                                        TierBadge(text: token.tier.avatarName, tier: token.tier, compact: true)
                                        TierBadge(text: netTier.netlistName, tier: netTier, compact: true)
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 5)
                            }
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Theme.tier(token.tier).opacity(0.3), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var disclaimer: some View {
        Text("Estimated value uses the asking price for listed tokens and the tier floor for the rest. It is a read-only estimate, not an offer, and not financial advice.")
            .font(Theme.text(9.5))
            .foregroundStyle(Theme.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}
