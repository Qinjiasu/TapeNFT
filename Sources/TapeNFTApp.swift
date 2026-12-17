import SwiftUI

@main
struct TapeNFTApp: App {
    @StateObject private var appearance = AppearanceStore.shared
    @StateObject private var market = MarketStore()
    @StateObject private var portfolio = PortfolioStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appearance.colorScheme)
                .environmentObject(appearance)
                .environmentObject(market)
                .environmentObject(portfolio)
                .tint(Theme.accent)
        }
    }
}
