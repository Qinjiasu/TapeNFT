import SwiftUI
import UIKit

/// Appearance: follow the system, or pin light / dark. The pinned choice is remembered.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return String(localized: "System")
        case .light: return String(localized: "Light")
        case .dark: return String(localized: "Dark")
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@MainActor
final class AppearanceStore: ObservableObject {
    static let shared = AppearanceStore()

    static let defaultsKey = "tapenft.appearance"

    private let defaults: UserDefaults

    @Published private(set) var mode: AppAppearance = .system

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.string(forKey: Self.defaultsKey) ?? ""
        mode = AppAppearance(rawValue: stored) ?? .system
    }

    var colorScheme: ColorScheme? { mode.colorScheme }

    func select(_ next: AppAppearance) {
        guard next != mode else { return }
        mode = next
        defaults.set(next.rawValue, forKey: Self.defaultsKey)
    }

    /// The one-tap ☀️ / 🌙 button in the header.
    func toggle(currentlyDark: Bool) {
        select(currentlyDark ? .light : .dark)
    }
}

private struct AppearanceModifier: ViewModifier {
    @ObservedObject private var appearance = AppearanceStore.shared

    func body(content: Content) -> some View {
        content.preferredColorScheme(appearance.colorScheme)
    }
}

extension View {
    /// Lets a sheet or popover follow the same appearance as the main screen.
    func appAppearance() -> some View {
        modifier(AppearanceModifier())
    }
}

/// ☀️ / 🌙 in the top bar: shows a moon while light, a sun while dark.
struct ThemeToggleButton: View {
    var size: CGFloat = 34

    @EnvironmentObject private var appearance: AppearanceStore
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool {
        switch appearance.mode {
        case .dark: return true
        case .light: return false
        case .system: return colorScheme == .dark
        }
    }

    var body: some View {
        Button {
            appearance.toggle(currentlyDark: isDark)
            Haptics.tap()
        } label: {
            Image(systemName: isDark ? "sun.max.fill" : "moon.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(isDark ? Color(hex: "E0B25C") : Theme.ink2)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size / 2).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: size / 2).stroke(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDark ? String(localized: "Switch to light mode") : String(localized: "Switch to dark mode"))
    }
}

/// Settings: the three-way choice, as three chips.
struct AppearancePicker: View {
    var tint: Color = Theme.accent

    @EnvironmentObject private var appearance: AppearanceStore

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppAppearance.allCases) { mode in
                chip(mode)
            }
        }
    }

    private func chip(_ mode: AppAppearance) -> some View {
        let isOn = appearance.mode == mode
        return Button {
            appearance.select(mode)
            Haptics.tap()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: mode.symbol)
                    .font(.system(size: 13, weight: .semibold))
                Text(mode.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .foregroundStyle(isOn ? Color.white : Theme.ink2)
            .background(RoundedRectangle(cornerRadius: 10).fill(isOn ? tint : Theme.card2))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isOn ? Color.clear : Theme.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mode.label)
    }
}

/// Small shared feedback so taps feel physical.
enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
