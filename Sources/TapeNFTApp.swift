import SwiftUI

@main
struct TapeNFTApp: App {
    @StateObject private var appearance = AppearanceStore()
    @StateObject private var market = MarketStore()
    @StateObject private var portfolio = PortfolioStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appearance)
                .environmentObject(market)
                .environmentObject(portfolio)
                .appAppearance()
                .tint(Theme.accent)
        }
    }
}
