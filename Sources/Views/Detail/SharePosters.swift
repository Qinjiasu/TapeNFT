import SwiftUI
import UIKit

/// The 1080 × 1350 "attribute floor" poster: the whole board in one picture.
struct FloorBoardPoster: View {
    let stats: MarketStats
    let avatarFloors: [Tier: Double]
    let netlistFloors: [Tier: Double]
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Text("𝕏")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(Color(hex: "120A12"))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.goldGradient))
                VStack(alignment: .leading, spacing: 1) {
                    Text("TAPE NFT")
                        .font(.system(size: 19, weight: .black, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(.white)
                    Text("TapeCode-Test1 · X Layer")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.62))
                }
                Spacer(minLength: 0)
                Text("READ-ONLY ATLAS")
                    .font(.system(size: 7.5, weight: .black, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(Color(hex: "F3C56B"))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .overlay(Capsule().stroke(Color(hex: "F3C56B").opacity(0.5), lineWidth: 0.8))
            }

            Text("Attribute floors")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.66))
                .padding(.top, 22)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.okb(stats.floor))
                    .font(.system(size: 52, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: "FFD08A"))
                Text("OKB")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: "F3C56B"))
            }
            .padding(.top, 2)

            HStack(spacing: 16) {
                metric(String(localized: "Listed"), Fmt.count(stats.listed))
                metric(String(localized: "Listing rate"), Fmt.percent(stats.listingRate))
                metric(String(localized: "Top offer"), Fmt.okb(stats.offer))
                metric(String(localized: "Supply"), Fmt.count(stats.supply))
            }
            .padding(.top, 12)

            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 1)
                .padding(.vertical, 16)

            HStack(alignment: .top, spacing: 22) {
                floorColumn(title: String(localized: "Avatar"), floors: avatarFloors, name: { $0.avatarName })
                floorColumn(title: String(localized: "Netlist"), floors: netlistFloors, name: { $0.netlistName })
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("@Qgg1688")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: "F3C56B"))
                    Text("x.com/Qgg1688")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.5))
                }
                Spacer(minLength: 0)
                Text(date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.45))
            }
        }
        .padding(30)
        .frame(width: 540, height: 675, alignment: .leading)
        .background(
            ZStack {
                Theme.brandGradient
                Circle()
                    .fill(Color(hex: "F3C56B").opacity(0.16))
                    .frame(width: 300, height: 300)
                    .blur(radius: 60)
                    .offset(x: 190, y: -250)
            }
        )
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 7, weight: .heavy, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Color.white.opacity(0.45))
            Text(value)
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .foregroundStyle(.white)
        }
    }

    private func floorColumn(title: String, floors: [Tier: Double], name: (Tier) -> String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.45))
            ForEach(Tier.displayOrder) { tier in
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.tier(tier))
                        .frame(width: 5, height: 5)
                    Text(name(tier))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.86))
                    Spacer(minLength: 6)
                    Text(floors[tier].map { Fmt.okb($0) } ?? "——")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(hex: "FFD08A"))
                }
                .frame(width: 210)
            }
        }
    }
}

/// The 1080 × 1350 card for one token: artwork, both rarities and the ask.
struct TokenPoster: View {
    let token: TokenRecord
    let netTier: Tier
    let netlist: NetlistGroup
    let listing: Listing?
    let rank: Int
    let artwork: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Rectangle().fill(Theme.card3)
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(colors: [Theme.tier(token.tier).opacity(0.35), Theme.card3],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text("＃\(token.id)")
                        .font(.system(size: 44, weight: .black, design: .monospaced))
                        .foregroundStyle(Theme.ink.opacity(0.5))
                }
            }
            .frame(width: 480, height: 480)
            .clipped()
            .overlay(alignment: .topLeading) {
                Text("TAPE NFT")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .padding(14)
            }

            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text("＃\(token.id)")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Text(listing.map { Fmt.price($0.price, $0.currency) } ?? String(localized: "Not listed"))
                        .font(.system(size: 19, weight: .black, design: .monospaced))
                        .foregroundStyle(Theme.accent2)
                }

                HStack(spacing: 6) {
                    badge(token.tier.avatarName, color: Theme.tier(token.tier))
                    badge(netTier.netlistName, color: Theme.tier(netTier))
                    if token.tier >= .rare, netTier >= .rare {
                        badge(String(localized: "Double rare"), color: Theme.accent)
                    }
                }

                Rectangle().fill(Theme.line).frame(height: 1)

                HStack(spacing: 18) {
                    row(String(localized: "NAND gates"), "\(netlist.nand)")
                    row(String(localized: "Netlist edition"), "\(token.editionIndex)/\(netlist.of)")
                    if rank > 0 {
                        row(String(localized: "Rarity rank"), "#\(rank)")
                    }
                }

                Spacer(minLength: 0)

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("@Qgg1688")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundStyle(Theme.accent2)
                        Text("Tape NFT · read-only atlas")
                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    Text("TapeCode-Test1")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 22)
            .padding(.bottom, 26)
            .frame(width: 480, alignment: .leading)
        }
        .frame(width: 540, height: 675, alignment: .topLeading)
        .background(Theme.card)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(color.opacity(0.14)))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(color.opacity(0.34), lineWidth: 0.8))
    }

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 8, weight: .heavy, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(.system(size: 14, weight: .heavy, design: .monospaced))
                .foregroundStyle(Theme.ink)
        }
    }
}

/// Renders the two posters into PNGs the share sheet can hand to any app.
@MainActor
enum ShareCards {
    static func floorBoard(stats: MarketStats,
                           avatarFloors: [Tier: Double],
                           netlistFloors: [Tier: Double]) -> UIImage? {
        let poster = FloorBoardPoster(stats: stats,
                                      avatarFloors: avatarFloors,
                                      netlistFloors: netlistFloors,
                                      date: Date())
        let renderer = ImageRenderer(content: poster)
        renderer.scale = 2
        renderer.isOpaque = true
        return renderer.uiImage
    }

    static func token(token: TokenRecord,
                      netTier: Tier,
                      netlist: NetlistGroup,
                      listing: Listing?,
                      rank: Int,
                      artwork: UIImage?) -> UIImage? {
        let poster = TokenPoster(token: token,
                                 netTier: netTier,
                                 netlist: netlist,
                                 listing: listing,
                                 rank: rank,
                                 artwork: artwork)
        let renderer = ImageRenderer(content: poster)
        renderer.scale = 2
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
