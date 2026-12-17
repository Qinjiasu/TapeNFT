import SwiftUI
import UIKit

/// Preview + share for the whole-board floor poster.
struct FloorBoardSheet: View {
    @EnvironmentObject private var market: MarketStore
    @Environment(\.dismiss) private var dismiss

    @State private var image: UIImage?
    @State private var share: SharePayload?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Theme.line, lineWidth: 1)
                            )
                            .shadow(color: Color.black.opacity(0.18), radius: 16, y: 8)
                    } else if market.snapshot == nil {
                        EmptyNote(symbol: "chart.bar.doc.horizontal",
                                  title: String(localized: "The board is still loading"),
                                  message: String(localized: "Pull the gallery down to refresh the market, then try again."))
                    } else {
                        ProgressView()
                            .padding(.vertical, 60)
                    }

                    Text("A 1080 × 1350 picture with both five-tier floor rows, the floor price and the collection stats. Watermarked with @Qgg1688.")
                        .font(Theme.text(11))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Share the floor board")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(String(localized: "Close")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let image {
                            share = SharePayload(items: [image, shareText])
                            Haptics.tap()
                        }
                    } label: {
                        Text("Share")
                            .fontWeight(.bold)
                    }
                    .disabled(image == nil)
                }
            }
        }
        .task { render() }
        .sheet(item: $share) { payload in
            ActivitySheet(items: payload.items)
        }
    }

    private var shareText: String {
        "\(String(localized: "Tape NFT · attribute floors"))\n@Qgg1688 · x.com/Qgg1688"
    }

    private func render() {
        guard image == nil, let snapshot = market.snapshot else { return }
        image = ShareCards.floorBoard(stats: snapshot.stats,
                                      avatarFloors: snapshot.avatarFloors,
                                      netlistFloors: snapshot.netlistFloors)
    }
}
