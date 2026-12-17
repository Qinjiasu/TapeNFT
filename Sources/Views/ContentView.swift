import SwiftUI

struct ContentView: View {
    @StateObject private var router = AppRouter()

    var body: some View {
        TabView(selection: $router.tab) {
            GalleryView()
                .tabItem { Label("Gallery", systemImage: "square.grid.2x2.fill") }
                .tag(AppRouter.Tab.gallery)

            ActivityView()
                .tabItem { Label("Activity", systemImage: "waveform.path.ecg") }
                .tag(AppRouter.Tab.activity)

            PortfolioView()
                .tabItem { Label("Portfolio", systemImage: "wallet.pass.fill") }
                .tag(AppRouter.Tab.portfolio)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(AppRouter.Tab.settings)
        }
        .tint(Theme.accent)
        .environmentObject(router)
        .toolbarBackground(Theme.card, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}
