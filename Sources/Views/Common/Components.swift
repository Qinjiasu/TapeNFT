import SwiftUI
import UIKit

/// Artwork with a designed fallback: when a token has no photo yet, the tile still
/// reads as part of the atlas — tier colour, circuit hairlines and the token number.
struct TokenArtwork: View {
    let tokenID: Int
    let tier: Tier
    var thumb: URL? = nil
    var maxPixel: CGFloat = 420
    /// Fetching the full official artwork costs a big download, so only the screens the
    /// user opened on purpose (detail, portfolio) ask for it; the long grid stays light.
    var allowArtwork = false

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                placeholder
            }
        }
        .clipped()
        .task(id: tokenID) {
            await load()
        }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Theme.tier(tier).opacity(0.34), Theme.card3],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            GeometryReader { geo in
                Path { path in
                    let step = geo.size.width / 5
                    var x = step
                    while x < geo.size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += step
                    }
                    var y = step
                    while y < geo.size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += step
                    }
                }
                .stroke(Theme.tier(tier).opacity(0.16), lineWidth: 0.5)
            }
            VStack(spacing: 2) {
                Text("＃\(tokenID)")
                    .font(Theme.mono(15, weight: .bold))
                    .foregroundStyle(Theme.ink.opacity(0.82))
                Text(tier.avatarName)
                    .font(Theme.text(9, weight: .bold))
                    .foregroundStyle(Theme.tier(tier))
            }
        }
    }

    private func load() async {
        if let url = thumb, let cached = ArtworkLoader.shared.cached("thumb-" + url.absoluteString) {
            image = cached
            return
        }
        if let url = thumb, let loaded = await ArtworkLoader.shared.thumb(url: url, maxPixel: maxPixel) {
            withAnimation(.easeOut(duration: 0.18)) { image = loaded }
            return
        }
        guard allowArtwork else { return }
        if let loaded = await ArtworkLoader.shared.artwork(tokenID: tokenID, maxPixel: maxPixel) {
            withAnimation(.easeOut(duration: 0.18)) { image = loaded }
        }
    }
}

/// The little coloured name tag for one rarity tier.
struct TierBadge: View {
    let text: String
    let tier: Tier
    var compact = false

    var body: some View {
        Text(text)
            .font(Theme.text(compact ? 9 : 10.5, weight: .bold))
            .foregroundStyle(Theme.tier(tier))
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 1.5 : 3)
            .background(
                RoundedRectangle(cornerRadius: compact ? 5 : 7, style: .continuous)
                    .fill(Theme.tierSoft(tier))
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 5 : 7, style: .continuous)
                    .stroke(Theme.tier(tier).opacity(0.32), lineWidth: 0.8)
            )
            .lineLimit(1)
    }
}

/// A headline number with its caption.
struct StatTile: View {
    let title: String
    let value: String
    var caption: String? = nil
    var tint: Color = Theme.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Theme.text(10, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            Text(value)
                .font(Theme.mono(15, weight: .bold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let caption {
                Text(caption)
                    .font(Theme.text(9, weight: .medium))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

/// A white card with an optional small heading.
struct SectionCard<Content: View>: View {
    var title: String?
    var subtitle: String?
    var padding: CGFloat
    private let content: Content

    init(title: String? = nil, subtitle: String? = nil, padding: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.text(13, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(Theme.text(10.5))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

/// A tappable short address: every address in the board leads to the holdings lookup.
struct AddressChip: View {
    let address: String
    var label: String? = nil
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                if let label {
                    Text(label)
                        .font(Theme.text(9.5, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                }
                Text(Fmt.shortAddress(address))
                    .font(Theme.mono(10.5, weight: .semibold))
                    .foregroundStyle(Theme.accent2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(Theme.dim)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Theme.accent.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .disabled(address.isEmpty)
    }
}

/// The chip used by every filter row.
struct FilterChip: View {
    let title: String
    var detail: String? = nil
    var isOn: Bool
    var tint: Color = Theme.accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(Theme.text(11.5, weight: isOn ? .bold : .semibold))
                if let detail {
                    Text(detail)
                        .font(Theme.mono(10, weight: .bold))
                        .opacity(0.9)
                }
            }
            .foregroundStyle(isOn ? Color.white : Theme.ink2)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(isOn ? tint : Theme.card)
            )
            .overlay(
                Capsule().stroke(isOn ? Color.clear : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// A quiet, centred placeholder for empty or failed states.
struct EmptyNote: View {
    let symbol: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.dim)
            Text(title)
                .font(Theme.text(13, weight: .semibold))
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(Theme.text(11))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }
}
