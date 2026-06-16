import SwiftUI

enum Theme {
    static let bgTop = Color(red: 0.07, green: 0.075, blue: 0.10)
    static let bgBottom = Color(red: 0.05, green: 0.055, blue: 0.08)
    static let accent = Color(red: 0.95, green: 0.17, blue: 0.32)
    static let accent2 = Color(red: 0.95, green: 0.17, blue: 0.32)
    static let win = Color(red: 0.30, green: 0.80, blue: 0.48)
    static let lose = Color(red: 0.95, green: 0.30, blue: 0.30)
    static let coin = Color(red: 0.98, green: 0.75, blue: 0.22)
    static let surface = Color.white.opacity(0.055)

    /// Płaski akcent (nazwa historyczna — używana w całej aplikacji).
    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accent], startPoint: .top, endPoint: .bottom)
    }
}

/// Tło aplikacji — ciemna powierzchnia z poświatami i delikatną teksturą.
struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.bgTop, Theme.bgBottom], startPoint: .top, endPoint: .bottom)

            // neonowe poświaty w rogach
            Circle()
                .fill(Theme.accent.opacity(0.16))
                .frame(width: 360, height: 360)
                .blur(radius: 120)
                .offset(x: -150, y: -320)
            Circle()
                .fill(Color(red: 0.2, green: 0.45, blue: 1.0).opacity(0.13))
                .frame(width: 380, height: 380)
                .blur(radius: 130)
                .offset(x: 160, y: 300)

            // subtelna tekstura (ukośne linie)
            Image("Texture")
                .resizable(resizingMode: .tile)
                .opacity(0.6)
                .blendMode(.screen)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Karta: Liquid Glass na iOS 26+, materiał na starszych. Stonowana.
    @ViewBuilder
    func glassCard(corner: CGFloat = 14) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: corner))
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: corner))
                .overlay(
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .capsule)
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
    }
}
