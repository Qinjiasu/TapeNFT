import SwiftUI

/// One atlas tile: artwork (or the designed fallback), number, ask and both rarity tags.
struct TokenCard: View {
    let row: GalleryRow
    var showPick = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Rectangle().fill(Theme.card3)
                TokenArtwork(tokenID: row.token.id,
                             tier: row.token.tier,
                             thumb: row.listing?.thumb,
                             maxPixel: 360)
            }
            .aspectRatio(1, contentMode: .fit)
            .clipped()

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 3) {
                    Text("＃\(row.token.id)")
                        .font(Theme.mono(11.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                    if showPick, let pick = row.pick, let first = pick.reasons.first {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Theme.accent)
                            .accessibilityLabel(first)
                    }
                }

                Text(priceText)
                    .font(Theme.mono(11, weight: .bold))
                    .foregroundStyle(row.listing == nil ? Theme.dim : Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                HStack(spacing: 3) {
                    TierBadge(text: row.token.tier.avatarName, tier: row.token.tier, compact: true)
                    TierBadge(text: row.netTier.netlistName, tier: row.netTier, compact: true)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.tier(row.token.tier).opacity(0.30), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var priceText: String {
        guard let listing = row.listing else {
            return String(localized: "Not listed")
        }
        return Fmt.price(listing.price, listing.currency)
    }
}
