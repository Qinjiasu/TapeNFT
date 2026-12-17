import SwiftUI
import UIKit

/// The creator's X profile, kept on every screen that carries the brand.
struct FollowButton: View {
    var compact = false

    private var url: URL { URL(string: "https://x.com/Qgg1688")! }

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 4) {
                Text("𝕏")
                    .font(.system(size: 12.5, weight: .black))
                if !compact {
                    Text("Follow @Qgg1688")
                        .font(Theme.text(11.5, weight: .bold))
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 17).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(Theme.line, lineWidth: 1))
        }
        .accessibilityLabel(String(localized: "Follow @Qgg1688 on X"))
    }
}

/// Wrap for `UIActivityViewController` — used to share a picture that only exists once
/// the button is pressed.
struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}
