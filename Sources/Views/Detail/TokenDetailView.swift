import SwiftUI
import UIKit

/// One token, opened from the atlas: artwork, both rarities, the ask, the on-chain owner
/// and a shareable card. Nothing here can buy, bid or connect anything.
struct TokenDetailView: View {
    let token: TokenRecord
    let listing: Listing?

    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var artwork: UIImage?
    @State private var owner: String?
    @State private var ownerError: String?
    @State private var share: SharePayload?
    @State private var isRendering = false

    private var table: RarityTable { .shared }
    private var netlist: NetlistGroup { table.netlist(token) }
    private var netTier: Tier { table.netTier(token) }
    private var liveListing: Listing? { market.listing(token.id) ?? listing }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hero
                    rarityCard
                    marketCard
                    ownerCard
                    actions
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("＃\(token.id)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(String(localized: "Close")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        makeShareCard()
                    } label: {
                        if isRendering {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    .disabled(isRendering)
                    .accessibilityLabel(String(localized: "Share this token card"))
                }
            }
        }
        .task {
            artwork = await ArtworkLoader.shared.artwork(tokenID: token.id, maxPixel: 1080)
        }
        .task {
            await loadOwner()
        }
        .sheet(item: $share) { payload in
            ActivitySheet(items: payload.items)
        }
    }

    // MARK: - Sections

    private var hero: some View {
        ZStack {
            Rectangle().fill(Theme.card3)
            TokenArtwork(tokenID: token.id, tier: token.tier, thumb: liveListing?.thumb, maxPixel: 900, allowArtwork: true)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.tier(token.tier).opacity(0.34), lineWidth: 1)
        )
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 5) {
                TierBadge(text: token.tier.avatarName, tier: token.tier)
                TierBadge(text: netTier.netlistName, tier: netTier)
            }
            .padding(12)
        }
    }

    private var rarityCard: some View {
        SectionCard(title: String(localized: "Rarity")) {
            VStack(spacing: 8) {
                detailRow(String(localized: "Avatar tier"),
                          "\(token.tier.avatarName) · \(Fmt.count(table.avatarCounts[token.tier] ?? 0)) / \(Fmt.count(table.supply))")
                detailRow(String(localized: "Netlist tier"),
                          "\(netTier.netlistName) · \(String(format: String(localized: "%lld tokens share it"), netlist.of))")
                detailRow(String(localized: "Netlist edition"), "\(token.editionIndex) / \(netlist.of)")
                detailRow(String(localized: "NAND gates"), Fmt.count(netlist.nand))
                detailRow(String(localized: "Latch bits"), "\(netlist.latch)")
                if let rank = liveListing?.rank, rank > 0 {
                    detailRow(String(localized: "OpenRarity rank"), "#\(rank)")
                }
            }
        }
    }

    private var marketCard: some View {
        SectionCard(title: String(localized: "Market")) {
            VStack(spacing: 8) {
                if let listing = liveListing {
                    detailRow(String(localized: "Ask"), Fmt.price(listing.price, listing.currency))
                    detailRow(String(localized: "Listed"), Fmt.ago(ms: listing.listedAt))
                } else {
                    detailRow(String(localized: "Ask"), String(localized: "Not listed"))
                    if let snapshot = market.snapshot {
                        detailRow(String(localized: "Tier floor estimate"),
                                  Fmt.price(snapshot.estimate(token)))
                    }
                }
                detailRow(String(localized: "Floor"),
                          market.stats.map { Fmt.price($0.floor) } ?? "—")
                Text("Read-only. This app shows public market data and never places, cancels or signs an order.")
                    .font(Theme.text(9.5))
                    .foregroundStyle(Theme.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var ownerCard: some View {
        SectionCard(title: String(localized: "On-chain owner")) {
            VStack(alignment: .leading, spacing: 6) {
                if let owner {
                    AddressChip(address: owner, label: String(localized: "Owner")) {
                        dismiss()
                        router.showHoldings(of: owner)
                    }
                    Text(String(localized: "Read straight from the contract with ownerOf — the app holds no key and can move nothing."))
                        .font(Theme.text(9.5))
                        .foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let ownerError {
                    Text(ownerError)
                        .font(Theme.text(10.5))
                        .foregroundStyle(Theme.muted)
                } else {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text("Reading the chain…")
                            .font(Theme.text(10.5))
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button {
                makeShareCard()
            } label: {
                Text("Share this token card")
                    .font(Theme.text(12.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.accent))
            }
            .buttonStyle(.plain)
            .disabled(isRendering)

            FollowButton()
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(Theme.text(11.5))
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 6)
            Text(value)
                .font(Theme.mono(11.5, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: - Work

    private func loadOwner() async {
        do {
            owner = try await ChainClient.shared.owner(of: token.id)
        } catch {
            ownerError = error.localizedDescription
        }
    }

    private func makeShareCard() {
        guard !isRendering else { return }
        isRendering = true
        let image = ShareCards.token(token: token,
                                     netTier: netTier,
                                     netlist: netlist,
                                     listing: liveListing,
                                     rank: liveListing?.rank ?? 0,
                                     artwork: artwork)
        isRendering = false
        guard let image else { return }
        let text = "\(String(localized: "Tape NFT · rarity card"))\n＃\(token.id) · \(token.tier.avatarName) / \(netTier.netlistName)\n@Qgg1688 · x.com/Qgg1688"
        share = SharePayload(items: [image, text])
        Haptics.tap()
    }
}
