import StoreKit
import SwiftUI

/// Settings: appearance, the creator's profile, rating, and the plain statement of what
/// this app is (and is not) allowed to do.
struct SettingsView: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @Environment(\.requestReview) private var requestReview

    @State private var share: SharePayload?

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    private var table: RarityTable { .shared }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 12) {
                    appearanceCard
                    creatorCard
                    supportCard
                    readOnlyCard
                    aboutCard
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 28)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(item: $share) { payload in
            ActivitySheet(items: payload.items)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Settings")
                    .font(Theme.display(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("Appearance, creator and the read-only rules")
                    .font(Theme.text(9.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 4)
            ThemeToggleButton()
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var appearanceCard: some View {
        SectionCard(title: String(localized: "Appearance"),
                    subtitle: String(localized: "Follow the system, or pin day / night. The header ☀️ / 🌙 switches with one tap.")) {
            AppearancePicker()
        }
    }

    private var creatorCard: some View {
        SectionCard(title: String(localized: "Creator")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image("BrandIcon")
                        .resizable()
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("@Qgg1688")
                            .font(Theme.mono(13, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text("Tape NFT · a read-only atlas for TapeCode-Test1")
                            .font(Theme.text(10))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }

                FollowButton()

                Button {
                    let text = String(localized: "Tape NFT — a read-only atlas for TapeCode-Test1 on X Layer: floors, both rarity axes and any wallet's holdings. https://qinjiasu.github.io/TapeNFT/")
                    share = SharePayload(items: [text])
                    Haptics.tap()
                } label: {
                    Label(String(localized: "Recommend to a friend"), systemImage: "person.2.fill")
                        .font(Theme.text(12, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card2))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var supportCard: some View {
        SectionCard(title: String(localized: "Support the app")) {
            VStack(spacing: 9) {
                Button {
                    requestReview()
                    Haptics.tap()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Rate Tape NFT")
                                .font(Theme.text(12, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            Text("A rating helps more collectors find the atlas.")
                                .font(Theme.text(9.5))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.dim)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.card2))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var readOnlyCard: some View {
        SectionCard(title: String(localized: "Read-only by design")) {
            VStack(alignment: .leading, spacing: 7) {
                bullet("wallet.slash", String(localized: "No wallet connection, no WalletConnect, no key or seed phrase anywhere in the app."))
                bullet("signature", String(localized: "Nothing can be signed, minted, bought, sold or transferred from here."))
                bullet("creditcard", String(localized: "No in-app purchase and no link to any marketplace or token sale."))
                bullet("hand.raised", String(localized: "Holding a token unlocks nothing; every feature is free for everyone."))
                bullet("eye", String(localized: "Only public data is read: the OKX Web3 market feed and the X Layer chain."))
            }
        }
    }

    private var aboutCard: some View {
        SectionCard(title: String(localized: "About")) {
            VStack(spacing: 8) {
                detailRow(String(localized: "Version"), version)
                detailRow(String(localized: "Supply"), Fmt.count(table.supply))
                detailRow(String(localized: "Rarity table"), table.builtAt.isEmpty ? "—" : table.builtAt)
                detailRow(String(localized: "Holders"), Fmt.count(table.holderTotal))

                Rectangle().fill(Theme.line).frame(height: 1)

                Link(destination: URL(string: "https://qinjiasu.github.io/TapeNFT/privacy-policy.html")!) {
                    linkRow(String(localized: "Privacy policy"))
                }
                Link(destination: URL(string: "https://qinjiasu.github.io/TapeNFT/support.html")!) {
                    linkRow(String(localized: "Technical support"))
                }

                Text("TapeCode-Test1 is a third-party collection on X Layer. This is an unofficial, non-commercial viewer: artwork and names belong to their creators, and the app claims no affiliation with the collection or any marketplace.")
                    .font(Theme.text(9.5))
                    .foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    private func bullet(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 15)
            Text(text)
                .font(Theme.text(10.5))
                .foregroundStyle(Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.text(11.5))
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 8)
            Text(value)
                .font(Theme.mono(11.5, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
    }

    private func linkRow(_ title: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Theme.text(12, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.dim)
        }
        .padding(.vertical, 2)
    }
}
